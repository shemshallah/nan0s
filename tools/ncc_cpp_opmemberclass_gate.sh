#!/bin/sh
# ncc_cpp_opmemberclass_gate.sh - member binary operators with class RHS:
#  - member operators accept class-valued right operands via op_free_arg_conv:
#    same-class const reference, derived-to-base reference (with access check
#    and base subobject offset adjustment) and by-value class parameters;
#  - member call emission rebuilds the right argument ABI: 2-word reference
#    pair with high zero + base offset, or 1-word by-value object address,
#    while retaining scalar RHS conversion support;
#  - private inheritance derived-to-base conversion rejects (!C0058);
#  - positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opmemberclass.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opmemberclass: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opmemberclass_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opmemberclass.expected || {
  echo "ncc_cpp_opmemberclass: FAIL"; diff -u src/tests/ncc_cpp_opmemberclass.expected "$T/got" | head -50
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opmemberclass: PASS positive (member operators with class RHS)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opmemberclass_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 800000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0058' "$T/n1.out" || {
  echo "ncc_cpp_opmemberclass: FAIL negative private inheritance"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_opmemberclass: PASS negative private inheritance (!C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opmemberclass.expected ||
    { echo "ncc_cpp_opmemberclass: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opmemberclass: native x64 PASS"
fi
echo "ncc_cpp_opmemberclass: PASS (member operators with class RHS)"
