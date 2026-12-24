#!/bin/sh
# ncc_cpp_valslice_gate.sh - derived-to-base by-value class slicing:
#  - class_value_slice (shared with constructor-argument emission) validates
#    the target/source class relation and base accessibility via pointer
#    base_conv_check, computes the base subobject offset with
#    base_conv_offset, adjusts one-word object addresses directly and far
#    address pairs via emit_pair_add_offset then drops the high word,
#    normalizes W_LVAL=1 and updates W_ETYPE/W_LTYPE to the target class;
#  - px_cast_stack now runs this slice after user-defined conversion paths
#    fail, covering free/funcptr/method call arguments, method argument
#    reparse, class assignment, return conversions and subscript indices;
#  - op_class_conv_to accepts derived-to-base class operand/target pairs for
#    by-value operator parameters, returning kind 3 so existing operator
#    emission routes through op_cast_arg/px_cast_stack slicing for free and
#    member binary/unary/compound operators and subscript indices;
#  - positive covers multiple-inheritance non-zero base offsets (free call,
#    method, free/member operators, subscript), single-inheritance multi-field
#    copies (declaration, assignment, return, mixed args, function pointer,
#    dereferenced/ref/rvalue/global sources, unary/member/free/compound
#    operators), protected base conversion inside a derived method and native
#    x86-64; 7 negatives cover !C0058 private/protected base slicing in free/
#    method/operator/assignment/return contexts.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_valslice.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_valslice: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_valslice_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_valslice.expected || {
  echo "ncc_cpp_valslice: FAIL"; diff -u src/tests/ncc_cpp_valslice.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_valslice: PASS positive (derived-to-base by-value class slicing)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_valslice_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_valslice: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_valslice: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058" "n4 !C0058"
run_neg_batch "n5 !C0058" "n6 !C0058" "n7 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_valslice: PASS negatives (inaccessible base slicing diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_valslice.expected ||
    { echo "ncc_cpp_valslice: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_valslice: native x64 PASS"
fi
echo "ncc_cpp_valslice: PASS (derived-to-base by-value class slicing)"
