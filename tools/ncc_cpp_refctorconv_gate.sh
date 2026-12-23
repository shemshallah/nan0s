#!/bin/sh
# ncc_cpp_refctorconv_gate.sh - standard conversions for reference-parameter
# conversion constructors and lvalue reference arguments:
#  - ty_match_score ranks scalar/pointer standard conversions of a reference
#    parameter's base type (same score ladder as by-value parameters), so
#    C(const int&) accepts double and C(const double&) accepts int;
#  - try_conv_ctor normalizes a reference parameter to its base type, applies
#    px_cast_stack before saving into the source-word scratch area (swapping a
#    double pair so scratch memory is low-word-first), and try_conv_ctor_ref_lvalue
#    only binds the original lvalue when no conversion is needed;
#  - ref_arg_lvalue_convert materializes converted temporaries for scalar/
#    pointer lvalues bound to mismatched reference parameters across free
#    calls, constructor calls, method reparses, assignments and reference
#    initialization; missing/private/explicit/ambiguous reference conversion
#    constructors retain !C0054/!C0058/!C005D/!C0061 diagnostics;
#  - positive covers double<->int, double->long long, char narrowing, direct
#    constructor calls, lvalue/rvalue copy-init, reference lifetime extension,
#    call arguments, member initializers, non-const reference mutation,
#    overload ranking and destructor timing; negatives !C0054/!C005D/!C0061;
#    new scratch W_RLV_TGT uses the last free word before f64 scratch.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_refctorconv.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_refctorconv: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refctorconv_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_refctorconv.expected || {
  echo "ncc_cpp_refctorconv: FAIL"; diff -u src/tests/ncc_cpp_refctorconv.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_refctorconv: PASS positive (reference constructor conversions)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refctorconv_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0054' "$T/n1.out" || {
  echo "ncc_cpp_refctorconv: FAIL negative missing conversion ctor"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_refctorconv: PASS negative (lvalue missing conversion ctor !C0054)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refctorconv_n2_test.nas > "$T/n2.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n2"; }
"$CLI" --img "$T/n2.nan" --mem 128 --steps 500000000 --serial > "$T/n2.out" 2> "$T/n2.err" || true
grep -q '!C005D' "$T/n2.out" || {
  echo "ncc_cpp_refctorconv: FAIL negative explicit ref ctor"; cat -v "$T/n2.out" | head -3; exit 1; }
echo "ncc_cpp_refctorconv: PASS negative (explicit reference ctor !C005D)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refctorconv_n3_test.nas > "$T/n3.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n3"; }
"$CLI" --img "$T/n3.nan" --mem 128 --steps 500000000 --serial > "$T/n3.out" 2> "$T/n3.err" || true
grep -q '!C0061' "$T/n3.out" || {
  echo "ncc_cpp_refctorconv: FAIL negative ambiguous ref ctors"; cat -v "$T/n3.out" | head -3; exit 1; }
echo "ncc_cpp_refctorconv: PASS negative (ambiguous reference ctors !C0061)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_refctorconv.expected ||
    { echo "ncc_cpp_refctorconv: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_refctorconv: native x64 PASS"
fi
echo "ncc_cpp_refctorconv: PASS (reference constructor conversions)"
