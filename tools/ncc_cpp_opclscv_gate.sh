#!/bin/sh
# ncc_cpp_opclscv_gate.sh - class-to-class conversion operands in C++
# overloaded operators:
#  - ty_match_score reference parameters fall back to conversion-operator
#    (class argument) or conversion-constructor (scalar argument) probing via
#    ty_convop_score/ty_convctor_score (explicit conversions skipped);
#  - op_class_conv_to validates conversion to a target class/union preserving
#    W_MT_* lookup state; op_free_arg_conv returns kind 3 for by-value
#    converted class arguments and kind 4 for converted temporaries bound to
#    class reference parameters (alongside exact/by-value 1 and direct class
#    reference 2);
#  - member/free binary, unary and compound emission handles kinds 3/4:
#    kind 3 converts via op_cast_arg to the target class value address; kind 4
#    converts to the target base class temporary then widens with a high zero
#    word; direct class ref/exact behavior unchanged;
#  - explicit-only conversion operators reject with !C0045;
#    positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opclscv.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opclscv: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opclscv_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opclscv.expected || {
  echo "ncc_cpp_opclscv: FAIL"; diff -u src/tests/ncc_cpp_opclscv.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opclscv: PASS positive (class-to-class conversion operands)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opclscv_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0045' "$T/n1.out" || {
  echo "ncc_cpp_opclscv: FAIL negative explicit class conversion"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_opclscv: PASS negative (explicit-only class conversion !C0045)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opclscv.expected ||
    { echo "ncc_cpp_opclscv: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opclscv: native x64 PASS"
fi
echo "ncc_cpp_opclscv: PASS (class-to-class conversion operands)"
