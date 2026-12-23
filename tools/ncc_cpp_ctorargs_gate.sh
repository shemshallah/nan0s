#!/bin/sh
# ncc_cpp_ctorargs_gate.sh - direct constructor argument conversions:
#  - p_ctor_args_emit snapshots parser/IR/frame/temp state per nesting depth
#    (NCC_CTORSNAP 16 x 160 words saving W_IRPC, W_LOCALB, W_GLOBP, W_TMPN,
#    W_XT_N, W_TG_N, W_GUARD_N, W_CLEAN_N and W_STRP; per-depth NCC_CTA_FLAGS
#    holds reparse/brace bits and NCC_CTA_SYM holds the selected symbol);
#  - after normal argument parse and overload selection, the selected
#    constructor's parameters are scanned: reference parameters are left as
#    already bound, by-value parameters are compared against the masked
#    recorded argument types (0x1FFFFFFF), and any mismatch restores the
#    snapshot, resets per-depth argument state/word count and reparses the
#    argument list with the selected parameter types;
#  - the reparse pass (pcr_l) drives each by-value argument through
#    try_refconv_lvalue_cast, p_emit_rv, derived-to-base class-subobject
#    slicing (ctor_arg_class_slice checks base access via pointer types and
#    adjusts one-word or far-pair addresses) and px_cast_stack, requiring
#    class-involved conversions to actually produce the target type; nested
#    constructor calls restore the enclosing brace delimiter and snapshots
#    keep runtime side effects single-evaluation;
#  - class by-value constructor arguments use a one-word object address (far
#    lvalue pairs drop their high word), fixing mixed scalar/class parameter
#    word counts and strides while reference arguments remain pointer pairs;
#  - positive covers scalar/double/long long/float conversions, brace
#    initializers, class-valued conversion constructors and conversion
#    operators, multiple-inheritance derived-to-base slicing, reference and
#    conversion mixes, repeated reparse nesting, brace/functional/global/
#    member/base initializers and new; native x86-64 too.  Negatives cover
#    !C0029 for missing/explicit/two-user conversion paths and !C0058 for
#    private converting constructors/operators and private base slicing.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ctorargs.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ctorargs: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ctorargs_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ctorargs.expected || {
  echo "ncc_cpp_ctorargs: FAIL"; diff -u src/tests/ncc_cpp_ctorargs.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ctorargs: PASS positive (selected-parameter constructor argument conversions)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ctorargs_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ctorargs: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ctorargs: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0029" "n2 !C0029" "n3 !C0058" "n4 !C0058"
run_neg_batch "n5 !C0058" "n6 !C0029" "n7 !C0029"
for n in n1 n2 n3 n4 n5 n6 n7; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ctorargs: PASS negatives (missing/explicit/two-user/private conversion diagnostics)"
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
    -v GUEST="$T/a.nan" -v CARTS=/dev/null -v OUTB="$T/b" -v OUTG="$T/g" \
    > "$T/mk.log" 2>&1 || { cat "$T/mk.log"; exit 1; }
  cat "$T/b" "$T/g" > "$T/full.img"
  sz=$(wc -c < "$T/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$T/full.img" >/dev/null 2>&1
  truncate -s 1474560 "$T/floppy.img"
  dd if="$T/full.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  timeout 120 qemu-system-x86_64 -m 512 \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$T/full.img" \
    -boot a -display none -serial file:"$T/x.ser" -no-reboot >/dev/null 2>&1 || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_ctorargs.expected ||
    { echo "ncc_cpp_ctorargs: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ctorargs: native x64 PASS"
fi
echo "ncc_cpp_ctorargs: PASS (direct constructor argument conversions)"
