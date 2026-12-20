#!/bin/sh
# ncc_cpp_opconvarg_gate.sh - scalar standard conversions for operator arguments:
#  - member binary operator parameters accept one-word scalar RHS operands via
#    standard conversions (int -> double, long long, float; float -> int) with
#    px_cast_stack and target word count from mt_words;
#  - free operator parameters rebuild both call arguments from frame temps,
#    casting by-value scalar operands to the selected parameter types,
#    widening class reference params for both scalar+class/class+scalar orders
#    and supporting long long/double two-word argument ABI, class by-value
#    operands and int/float overload selection;
#  - compound-assignment member/free operators also cast scalar RHS operands to
#    double/long long parameters and derive their call word counts;
#  - moved operator token/free-operator scratch buffers avoid overlap with
#    conversion-ctor scoring token saves;
#  - positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opconvarg.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opconvarg: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opconvarg_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opconvarg.expected || {
  echo "ncc_cpp_opconvarg: FAIL"; diff -u src/tests/ncc_cpp_opconvarg.expected "$T/got" | head -50
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opconvarg: PASS positive (scalar standard conversions for operator arguments)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opconvarg.expected ||
    { echo "ncc_cpp_opconvarg: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opconvarg: native x64 PASS"
fi
echo "ncc_cpp_opconvarg: PASS (scalar standard conversions for operator arguments)"
