#!/bin/sh
# ncc_cpp_oppart_gate.sh - C++ joint member/free operator partial-order
# ranking:
#  - sym_call_lookup_typed records per-argument component scores for the
#    selected free candidate (W_FNC_S0/S1) and try_overload_binop, class
#    compound assignment (p_assign) and class postfix (pxf_go) record member
#    per-argument components (W_OPJ_M0/M1) plus free components;
#  - op_partial_pick applies per-argument dominance: member wins when no
#    argument conversion is worse and at least one is better, free wins
#    symmetrically, and mixed trade-offs or component ties report !C0061;
#    this replaces additive total-score comparison for two-operand joint
#    member/free candidates;
#  - positive case checks member-exact dominance and free-exact dominance;
#    negatives check mixed binary (inherited base member vs derived exact
#    free with scalar trade-off) and mixed compound-assignment candidates
#    reporting !C0061; positive also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_oppart.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_oppart: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_oppart_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_oppart.expected || {
  echo "ncc_cpp_oppart: FAIL"; diff -u src/tests/ncc_cpp_oppart.expected "$T/got" | head -40
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_oppart: PASS positive (member/free partial-order dominance)"
for n in n1 n2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_oppart_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q '!C0061' "$T/$n.out" || {
    echo "ncc_cpp_oppart: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_oppart: PASS negatives (mixed member/free partial order !C0061)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_oppart.expected ||
    { echo "ncc_cpp_oppart: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_oppart: native x64 PASS"
fi
echo "ncc_cpp_oppart: PASS (member/free partial-order ranking)"
