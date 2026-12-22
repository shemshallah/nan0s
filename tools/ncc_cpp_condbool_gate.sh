#!/bin/sh
# ncc_cpp_condbool_gate.sh - contextual boolean conversion for class
# operands in conditions, ! and built-in logical operators:
#  - px_conv_bool_class scans declared conversion operators in NCC_CVRES
#    (value then reference per base type), allows explicit operator bool in
#    contextual-bool positions, ranks result categories bool > arithmetic >
#    pointer, skips unsuitable categories and reports !C0061 on multiple
#    candidates in the winning category;
#  - px_cond_bool invokes it for class operands so if/while/for/do/?: and
#    built-in &&/|| conditions convert class objects properly (previously
#    evaluated as address truthiness); pu_lnot uses it for !; p_land/p_lor
#    builtins now rely on px_cond_bool instead of generic scalar conversion;
#  - positive covers operator bool/int/double/long long/pointer/bool&
#    conversions, explicit operator bool, bool-over-int preference, explicit
#    operator bool with implicit int, if/?:/operator bool with implicit int, array of if/?:/&&/||/while/do/for casesoperator bool with implicit int, array of if/?:/&&/||/while/do/for cases/||/while/do/for cases
#    and rvalue temporaries; negatives: two arithmetic operators !C0061,
#    value+reference same-base !C0061, explicit operator int only !C0045;
#    also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_condbool.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_condbool: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_condbool_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_condbool.expected || {
  echo "ncc_cpp_condbool: FAIL"; diff -u src/tests/ncc_cpp_condbool.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_condbool: PASS positive (contextual bool class conversions)"
for n in n1 n2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_condbool_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C0061' "$T/$n.out" || {
    echo "ncc_cpp_condbool: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_condbool: PASS negatives (ambiguous contextual bool conversions !C0061)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_condbool_n3_test.nas > "$T/n3.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n3"; }
"$CLI" --img "$T/n3.nan" --mem 128 --steps 500000000 --serial > "$T/n3.out" 2> "$T/n3.err" || true
grep -q '!C0045' "$T/n3.out" || {
  echo "ncc_cpp_condbool: FAIL negative explicit-int condition"; cat -v "$T/n3.out" | head -3; exit 1; }
echo "ncc_cpp_condbool: PASS negative (explicit operator int not contextual bool !C0045)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_condbool.expected ||
    { echo "ncc_cpp_condbool: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_condbool: native x64 PASS"
fi
echo "ncc_cpp_condbool: PASS (contextual bool class conversions)"
