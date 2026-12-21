#!/bin/sh
# ncc_cpp_opjoint_gate.sh - joint member/free overload ranking for C++
# overloaded operators:
#  - try_overload_binop scores a viable member operator (implicit object
#    conversion + selected parameter conversion) together with the best free
#    operator candidate (sym_call_lookup_typed total score) instead of
#    preferring any member unconditionally; higher score wins, prototype
#    duplicates collapse, and equal member/free scores report !C0061;
#  - try_overload_unop applies the same joint ranking to unary member/free
#    operators using the implicit object conversion score;
#  - class compound assignment (p_assign) and class postfix ++/-- (pxf_go)
#    defer the selected member candidate while probing matching free
#    operators, compare overload scores, and restore member lookup state
#    (W_MT_LOOKUP/W_MT_SCAN/W_MT_SYM/W_MT_RET and member parameter metadata)
#    before emitting the winning call;
#  - lower-scoring member or free lookup ties are deferred under W_OVL_CTX
#    (sym_method_lookup_typed/sym_call_lookup_typed) so a strictly better
#    opposing candidate supersedes them without a spurious !C0061;
#  - positive case covers derived-to-base member vs exact free operand,
#    scalar standard conversions in either direction, conversion-operator
#    operands, tied lower candidates ignored, and unary/compound/postfix
#    forms; negative cases check member/free ties for all four forms and the
#    positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opjoint.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opjoint: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opjoint_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opjoint.expected || {
  echo "ncc_cpp_opjoint: FAIL"; diff -u src/tests/ncc_cpp_opjoint.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opjoint: PASS positive (joint member/free operator ranking)"
for n in n1 n2 n3 n4; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_opjoint_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C0061' "$T/$n.out" || {
    echo "ncc_cpp_opjoint: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_opjoint: PASS negatives (member/free tie !C0061 for binary/unary/compound/postfix)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opjoint.expected ||
    { echo "ncc_cpp_opjoint: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opjoint: native x64 PASS"
fi
echo "ncc_cpp_opjoint: PASS (joint member/free operator ranking)"
