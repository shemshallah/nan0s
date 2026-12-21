#!/bin/sh
# ncc_cpp_oplogicrhs_gate.sh - right-class && / || operator overloads
# (scalar LHS, class RHS):
#  - non-class arithmetic LHS logical expressions trial-parse the RHS with a
#    bounded lexer/IR/frame/string/temp snapshot (NCC_LANDSAVE, W_LAND_DEPTH),
#    restore state, and probe two-parameter free operators matching both
#    operand types via op_free_exists2;
#  - when a matching free operator exists, RHS is reparsed and dispatched via
#    try_overload_binop (both operands evaluated, no short-circuit), covering
#    one/two-word scalar LHS, derived-to-base RHS refs, overload selection by
#    typed lookup, chained and nested logical expressions;
#  - otherwise restores left type state and falls back to built-in
#    short-circuit logic (conversion-only classes and scalar &&/|| unchanged);
#  - private inheritance conversion to base ref rejects with !C0058;
#  - positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_oplogicrhs.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_oplogicrhs: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_oplogicrhs_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_oplogicrhs.expected || {
  echo "ncc_cpp_oplogicrhs: FAIL"; diff -u src/tests/ncc_cpp_oplogicrhs.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_oplogicrhs: PASS positive (right-class logical operator overloads)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_oplogicrhs_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0058' "$T/n1.out" || {
  echo "ncc_cpp_oplogicrhs: FAIL negative private base ref"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_oplogicrhs: PASS negative (private inheritance !C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_oplogicrhs.expected ||
    { echo "ncc_cpp_oplogicrhs: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_oplogicrhs: native x64 PASS"
fi
echo "ncc_cpp_oplogicrhs: PASS (right-class logical operator overloads)"
