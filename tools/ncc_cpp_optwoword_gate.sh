#!/bin/sh
# ncc_cpp_optwoword_gate.sh - two-word scalar operands (double/long long)
# in C++ member and free binary operators:
#  - binary operator dispatch accepts arithmetic source operands with either
#    one or two stack words; op_stash_value/op_reload_value preserve the
#    source stack word order for LL (lo,hi) and double (hi,lo) operands;
#  - member and free operators may convert two-word sources to scalar
#    parameters (double<->long long/int/float, long long->double/int) and
#    one-word sources to two-word parameters using px_cast_stack and mt_words;
#  - free operators rebuild both left and right argument ABI forms from temp
#    pairs, including class by-value/reference params mixed with two-word
#    scalar params in either operand position;
#  - typed overload resolution defers !C0061 ambiguity until the scan ends, so
#    a later exact candidate supersedes a lower-scoring conversion tie (member
#    and free overload sets with 3+ candidates);
#  - negative case verifies a true three-way conversion tie still reports
#    !C0061; positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_optwoword.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_optwoword: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_optwoword_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_optwoword.expected || {
  echo "ncc_cpp_optwoword: FAIL"; diff -u src/tests/ncc_cpp_optwoword.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_optwoword: PASS positive (two-word scalar operator operands)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_optwoword_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0061' "$T/n1.out" || {
  echo "ncc_cpp_optwoword: FAIL negative ambiguous operator overload"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_optwoword: PASS negative (ambiguous operator overload !C0061)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_optwoword.expected ||
    { echo "ncc_cpp_optwoword: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_optwoword: native x64 PASS"
fi
echo "ncc_cpp_optwoword: PASS (two-word scalar operator operands)"
