#!/bin/sh
# ncc_cpp_convclsarg_gate.sh - class-valued conversion-constructor arguments:
#  - try_conv_ctor accepts struct/union class source expressions (lvalue or
#    temporary): it normalizes the source object address to a pair, adjusts
#    derived-to-base subobject offsets with base_conv_check/offset, saves the
#    pair in the scratch area and reloads it for both by-value and reference
#    class parameters, while blocking nested user-defined conversions with a
#    conversion-depth guard around constructor lookup;
#  - try_conv_ctor_ref_lvalue applies the same single-user-conversion guard;
#    ref_arg_lvalue_convert handles class lvalue/rvalue sources to class
#    reference targets by materializing a conversion-constructor temporary
#    (after conversion-operator probing) across calls, method reparses and
#    reference initialization; p_ref_init_value reports !C0054 on failed
#    conversion; pas_struct recomputes copy size and preserves W_TY_TMP across
#    p_emit_rv so converted assignments do not overwrite neighboring locals;
#  - positive covers const A&, by-value A, derived D->B, lvalue/rvalue
#    sources, copy-init, brace/direct init, arrays, return/global init,
#    implicit and user operator= assignment, free/method/by-value call
#    arguments, reference lifetime extension and destructor timing;
#  - negatives check explicit !C005D, private !C0058, missing reference
#    conversion constructor !C0054 and rejected two-user conversion chain
#    !C0055; native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_convclsarg.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_convclsarg: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convclsarg_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_convclsarg.expected || {
  echo "ncc_cpp_convclsarg: FAIL"; diff -u src/tests/ncc_cpp_convclsarg.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_convclsarg: PASS positive (class-source conversion constructors)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convclsarg_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C005D' "$T/n1.out" || {
  echo "ncc_cpp_convclsarg: FAIL negative explicit class ctor"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_convclsarg: PASS negative (explicit class-source ctor !C005D)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convclsarg_n2_test.nas > "$T/n2.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n2"; }
"$CLI" --img "$T/n2.nan" --mem 128 --steps 500000000 --serial > "$T/n2.out" 2> "$T/n2.err" || true
grep -q '!C0058' "$T/n2.out" || {
  echo "ncc_cpp_convclsarg: FAIL negative private class ctor"; cat -v "$T/n2.out" | head -3; exit 1; }
echo "ncc_cpp_convclsarg: PASS negative (private class-source ctor !C0058)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convclsarg_n3_test.nas > "$T/n3.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n3"; }
"$CLI" --img "$T/n3.nan" --mem 128 --steps 500000000 --serial > "$T/n3.out" 2> "$T/n3.err" || true
grep -q '!C0054' "$T/n3.out" || {
  echo "ncc_cpp_convclsarg: FAIL negative missing ref conversion ctor"; cat -v "$T/n3.out" | head -3; exit 1; }
echo "ncc_cpp_convclsarg: PASS negative (missing reference conversion ctor !C0054)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convclsarg_n4_test.nas > "$T/n4.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n4"; }
"$CLI" --img "$T/n4.nan" --mem 128 --steps 500000000 --serial > "$T/n4.out" 2> "$T/n4.err" || true
grep -q '!C0055' "$T/n4.out" || {
  echo "ncc_cpp_convclsarg: FAIL negative two-user conversion chain"; cat -v "$T/n4.out" | head -3; exit 1; }
echo "ncc_cpp_convclsarg: PASS negative (two-user conversion chain rejected !C0055)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_convclsarg.expected ||
    { echo "ncc_cpp_convclsarg: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_convclsarg: native x64 PASS"
fi
echo "ncc_cpp_convclsarg: PASS (class-source conversion constructors)"
