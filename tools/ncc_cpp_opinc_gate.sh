#!/bin/sh
# ncc_cpp_opinc_gate.sh - C++ increment/decrement and unary operator* overloads:
#  - inline/out-of-line member prefix operator++()/--() and postfix
#    operator++(int)/--(int) overloads share OP_INC/OP_DEC ids and resolve by
#    arity through typed lookup;
#  - unary member operator*() coexists with binary operator*(int) via typed
#    arity selection and returns an lvalue reference;
#  - inherited operators adjust this, unused postfix parameter receives the int
#    dummy argument, class-by-value postfix temporaries clean up, and built-in
#    scalar ++/-- remains unchanged;
#  - private operator++ access is rejected (!C0058);
#  - positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opinc.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opinc: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opinc_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 700000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opinc.expected || {
  echo "ncc_cpp_opinc: FAIL"; diff -u src/tests/ncc_cpp_opinc.expected "$T/got" | head -50
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opinc: PASS positive (increment/decrement and unary * operators)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opinc_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 700000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0058' "$T/n1.out" || {
  echo "ncc_cpp_opinc: FAIL negative private operator"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_opinc: PASS negative private operator access (!C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opinc.expected ||
    { echo "ncc_cpp_opinc: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opinc: native x64 PASS"
fi
echo "ncc_cpp_opinc: PASS (increment/decrement and unary * operators)"
