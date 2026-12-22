#!/bin/sh
# ncc_cpp_expfb_gate.sh - implicit conversion operator fallback past
# explicit exact operators:
#  - try_user_conv_op remembers an explicit exact cv<target> operator as a
#    fallback in an implicit context and continues scanning NCC_CVRES for
#    implicit conversion operators, so an implicit operator requiring a
#    standard conversion to the target wins (int target via double/long long,
#    bool target via int, etc.); explicit cast contexts still select the
#    explicit exact operator immediately;
#  - if no implicit conversion exists, the remembered explicit exact operator
#    is restored and the existing !C005D implicit-explicit diagnostic fires;
#  - positive covers copy-initialization, assignment, function arguments,
#    return conversions, bool/int targets, explicit bool+implicit int,
#    explicit int&+implicit double and explicit casts still succeeding;
#    negatives explicit-only int/bool copy-init reject !C005D; native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_expfb.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_expfb: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_expfb_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_expfb.expected || {
  echo "ncc_cpp_expfb: FAIL"; diff -u src/tests/ncc_cpp_expfb.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_expfb: PASS positive (implicit conversion fallback past explicit)"
for n in n1 n2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_expfb_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C005D' "$T/$n.out" || {
    echo "ncc_cpp_expfb: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_expfb: PASS negatives (explicit-only implicit copies !C005D)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_expfb.expected ||
    { echo "ncc_cpp_expfb: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_expfb: native x64 PASS"
fi
echo "ncc_cpp_expfb: PASS (implicit conversion fallback past explicit)"
