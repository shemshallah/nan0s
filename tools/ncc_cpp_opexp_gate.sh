#!/bin/sh
# ncc_cpp_opexp_gate.sh - explicit member operator call syntax:
#  - pxf_dot and pxf_arrow now call p_opname on the token following '.'/'->'
#    before .*/->* or method dispatch, so explicit operator-function-ids
#    (obj.operator()(args), obj.operator[](i), obj.operator+(x),
#    obj.operator-(), obj.operator+=, obj.operator++, obj.operator=,
#    p->operator()(...), this->operator()(...)) are canonicalized to
#    synthetic method tokens and dispatched through the normal typed member
#    lookup/mt_args_emit path, including overload selection, out-of-line
#    definitions, reference returns, inheritance and virtual dispatch;
#  - member-pointer .* and ->* syntax is unaffected because punct tokens
#    return 0 from p_opname;
#  - negatives check explicit member call to a free-only operator rejects
#    !C0048 and a private explicit member operator rejects !C0058; positive
#    covers overloaded (), [] lvalue mutation, binary/unary/compound/postfix
#    operator names, normal member coexistence, reference/pointer/deref/
#    temporary receivers, out-of-line and virtual dispatch, also on native
#    x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opexp.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opexp: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opexp_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opexp.expected || {
  echo "ncc_cpp_opexp: FAIL"; diff -u src/tests/ncc_cpp_opexp.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opexp: PASS positive (explicit member operator calls)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opexp_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0048' "$T/n1.out" || {
  echo "ncc_cpp_opexp: FAIL negative free-only operator"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_opexp: PASS negative (free-only operator !C0048)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opexp_n2_test.nas > "$T/n2.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n2"; }
"$CLI" --img "$T/n2.nan" --mem 128 --steps 500000000 --serial > "$T/n2.out" 2> "$T/n2.err" || true
grep -q '!C0058' "$T/n2.out" || {
  echo "ncc_cpp_opexp: FAIL negative private explicit operator"; cat -v "$T/n2.out" | head -3; exit 1; }
echo "ncc_cpp_opexp: PASS negative (private explicit operator !C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opexp.expected ||
    { echo "ncc_cpp_opexp: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opexp: native x64 PASS"
fi
echo "ncc_cpp_opexp: PASS (explicit member operator calls)"
