#!/bin/sh
# ncc_cpp_bracecast_gate.sh - function-style brace casts T{...}:
#  - pp_ident recognizes a type name followed by '{' (pp_call_brace) and sets
#    W_FCT_BRACE so pp_call dispatches class/scalar functional casts; p_unary
#    sets the same flag for keyword scalar types after p_typespec (typedef
#    scalar names use the pp_ident path);
#  - pp_fcast support direct-list class brace casts: classes with
#    constructors use existing constructor reparse emission with
#    W_CTOR_BRACE=1 and W_CTOR_NOEXP=0 (explicit constructors allowed);
#    constructor-less aggregates initialize through p_init_braced while
#    preserving temp bookkeeping, eval stack pointer and parser type scratch
#    (W_TY_ID/W_TY_TMP/W_ITYPE) across nested initializers;
#  - p_scalar_fcast_body accepts brace operands (single expression cast or
#    empty braces value-initialized to zero words), and p_tok_agg_match
#    recognizes a matching functional brace cast as a whole-object aggregate
#    initializer so nested T{S{...}, x} copies with the correct size/state;
#  - positive covers class/scalar/aggregate brace casts, multi-argument
#    conversions, explicit/default constructors, empty value-init, nested
#    braces/casts, member assignment, global init, temporary destructors,
#    typedefs, calls/member access and native x86-64; negatives cover
#    !C0023 malformed braces/extra scalar element, !C0029 bad constructor
#    arity, !C0058 private constructor, !C0009 non-type identifier brace and
#    !C005A abstract class construction.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_bracecast.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_bracecast: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_bracecast_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_bracecast.expected || {
  echo "ncc_cpp_bracecast: FAIL"; diff -u src/tests/ncc_cpp_bracecast.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_bracecast: PASS positive (function-style brace casts)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_bracecast_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_bracecast: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_bracecast: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0023" "n2 !C0023" "n3 !C0023" "n4 !C0029"
run_neg_batch "n5 !C0058" "n6 !C0009" "n7 !C005A"
for n in n1 n2 n3 n4 n5 n6 n7; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_bracecast: PASS negatives (malformed/arity/private/abstract brace-cast diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_bracecast.expected ||
    { echo "ncc_cpp_bracecast: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_bracecast: native x64 PASS"
fi
echo "ncc_cpp_bracecast: PASS (function-style brace casts)"
