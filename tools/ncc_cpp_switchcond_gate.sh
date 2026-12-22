#!/bin/sh
# ncc_cpp_switchcond_gate.sh - switch condition integral conversion for
# class operands:
#  - px_switch_cond_class is called by p_switch after p_expr/p_emit_rv and
#    scans declared conversion operators in NCC_CVRES (value and reference
#    per base type) for non-explicit integral/enum result kinds, ignoring
#    floating/pointer/class result operators;
#  - exactly one integral/enum conversion operator is emitted through
#    try_user_conv_op + p_emit_rv; multiple integral/enum operators reject
#    !C0061 and none reject !C0045; two-word long long results are truncated
#    to int via px_cast_stack for the 32-bit switch condition temporary;
#  - positive covers operator int, char, long long, bool, int+double ignored,
#    int+pointer ignored, reference operator int&, rvalue temporary and
#    default fallthrough; negatives multiple integral operators !C0061 and
#    explicit-only/double-only !C0045; also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_switchcond.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_switchcond: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_switchcond_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_switchcond.expected || {
  echo "ncc_cpp_switchcond: FAIL"; diff -u src/tests/ncc_cpp_switchcond.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_switchcond: PASS positive (class switch condition conversions)"
for n in n1 n2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_switchcond_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C0061' "$T/$n.out" || {
    echo "ncc_cpp_switchcond: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_switchcond: PASS negatives (multiple integral conversions !C0061)"
for n in n3 n4; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_switchcond_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C0045' "$T/$n.out" || {
    echo "ncc_cpp_switchcond: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_switchcond: PASS negatives (explicit-only/double-only !C0045)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_switchcond.expected ||
    { echo "ncc_cpp_switchcond: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_switchcond: native x64 PASS"
fi
echo "ncc_cpp_switchcond: PASS (class switch condition conversions)"
