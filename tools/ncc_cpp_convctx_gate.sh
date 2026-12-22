#!/bin/sh
# ncc_cpp_convctx_gate.sh - built-in scalar conversion-operator selection:
#  - px_op_convert_class scans value and reference conversion operators for
#    builtin scalar result types (skipping explicit operators); exactly one
#    implicit scalar conversion operator is emitted for built-in operators,
#    while multiple distinct operators report !C0061;
#  - positive covers mixed int/double operand expressions with single
#    conversion operators on either side; negatives check the promotion tie
#    !C0061 (two distinct conversion operators) and explicit-only !C0045;
#    also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_convctx.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_convctx: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convctx_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_convctx.expected || {
  echo "ncc_cpp_convctx: FAIL"; diff -u src/tests/ncc_cpp_convctx.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_convctx: PASS positive (single scalar conversion operators)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convctx_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0061' "$T/n1.out" || {
  echo "ncc_cpp_convctx: FAIL negative conversion tie"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_convctx: PASS negative (multi conversion operator ambiguity !C0061)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convctx_n2_test.nas > "$T/n2.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n2"; }
"$CLI" --img "$T/n2.nan" --mem 128 --steps 500000000 --serial > "$T/n2.out" 2> "$T/n2.err" || true
grep -q '!C0045' "$T/n2.out" || {
  echo "ncc_cpp_convctx: FAIL negative explicit-only conversion"; cat -v "$T/n2.out" | head -3; exit 1; }
echo "ncc_cpp_convctx: PASS negative (explicit-only conversion !C0045)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_convctx.expected ||
    { echo "ncc_cpp_convctx: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_convctx: native x64 PASS"
fi
echo "ncc_cpp_convctx: PASS (built-in scalar conversion operator selection)"
