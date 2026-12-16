#!/bin/sh
# ncc_cpp_static_gate.sh - C++ static data members:
#  inline/out-of-line declarations and initializers, qualified Class::x,
#  bare access in methods, obj.x / ptr->x, for-init qualified expressions,
#  access enforcement on private static members.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_static.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_static: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_static_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_static.expected || {
  echo "ncc_cpp_static: FAIL positive"; diff -u src/tests/ncc_cpp_static.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_static: PASS positive (static data members, inline/out-of-line, access paths)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_static_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 200000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0058' "$T/n1.out" || { echo "ncc_cpp_static: FAIL negative access"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_static: PASS negative private static access (!C0058)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_smethod_test.nas > "$T/m.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble static methods"; }
"$CLI" --img "$T/m.nan" --mem 128 --steps 400000000 --serial > "$T/m.out" 2> "$T/m.err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/m.out" > "$T/m.got"
cmp -s "$T/m.got" src/tests/ncc_cpp_smethod.expected || {
  echo "ncc_cpp_static: FAIL static methods"; diff -u src/tests/ncc_cpp_smethod.expected "$T/m.got" | head -20
  tail -2 "$T/m.err"; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_smethod_n1_test.nas > "$T/mn.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble smethod neg"; }
"$CLI" --img "$T/mn.nan" --mem 128 --steps 200000000 --serial > "$T/mn.out" 2> "$T/mn.err" || true
grep -q '!C0058' "$T/mn.out" || { echo "ncc_cpp_static: FAIL negative static method access"; cat -v "$T/mn.out" | head -3; exit 1; }
echo "ncc_cpp_static: PASS static member functions (inline/out-of-line/overloads/access)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_static.expected ||
    { echo "ncc_cpp_static: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_static: native x64 PASS"
fi
echo "ncc_cpp_static: PASS (static data members and member functions)"
