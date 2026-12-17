#!/bin/sh
# ncc_cpp_multi_gate.sh - C++ multiple non-virtual inheritance:
#  multiple direct bases laid out in declaration order, member/method lookup
#  with accumulated offsets and this adjustment, base construction/destruction
#  order, base initializer lists in any order, derived-to-base pointer/
#  reference conversion adjustments, ambiguity diagnostics (!C005B), and
#  rejection of polymorphic multiple inheritance (!C005C).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_multi.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_multi: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_multi_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 500000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_multi.expected || {
  echo "ncc_cpp_multi: FAIL"; diff -u src/tests/ncc_cpp_multi.expected "$T/got" | head -30
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_multi: PASS positive (multiple non-virtual inheritance)"
check_neg() {
  i="$1"; want="$2"; label="$3"
  src="src/tests/ncc_cpp_multi_n${i}_test.nas"
  sh tools/nasm0_nan.sh -v CMD=emit "$src" > "$T/n$i.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble n$i"; }
  "$CLI" --img "$T/n$i.nan" --mem 128 --steps 500000000 --serial > "$T/n$i.out" 2> "$T/n$i.err" || true
  grep -q "$want" "$T/n$i.out" || {
    echo "ncc_cpp_multi: FAIL $label (missing $want)"; cat -v "$T/n$i.out" | head -3; exit 1; }
}
check_neg 1 '!C005B' "ambiguous inherited data member"
check_neg 2 '!C005B' "ambiguous inherited method"
check_neg 3 '!C005C' "polymorphic multiple inheritance rejection"
check_neg 4 '!C0058' "private base access control"
echo "ncc_cpp_multi: PASS 4 negative diagnostics (!C005B, !C005C, !C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_multi.expected ||
    { echo "ncc_cpp_multi: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_multi: native x64 PASS"
fi
echo "ncc_cpp_multi: PASS (multiple non-virtual inheritance)"
