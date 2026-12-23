#!/bin/sh
# ncc_cpp_rrefctor_gate.sh - rvalue-reference conversion-constructor params:
#  - p_assign records the completed expression value category in W_ARG_RVAL
#    (lvalue address pair/class rvalue/ref rvalue aware);
#  - ty_match_score accepts rvalue-reference parameters for rvalue operands,
#    exact class/scalar base matches and scalar/pointer standard conversions
#    (including lvalue sources whose differing type converts to a prvalue),
#    rejects same-type lvalues and class lvalues, and adds a one-point
#    rvalue-ref preference over lvalue-ref bindings (W_CTL_RBON) so rvalue
#    overloads win while by-value/lvalue ambiguity behavior is preserved;
#  - try_conv_ctor accepts rvalue-reference class source types (std::move /
#    static_cast xvalues), normalizing the referent type for the class-source
#    address-pair path; scalar ref casts (static_cast<int&&>(x) and C-style
#    (int&&)x) keep the operand lvalue address instead of emitting a load;
#  - constructor direct-call argument handling resolves mixed reference
#    parameter overloads via the effective selected parameter type (W_PCA_RTYP)
#    and materializes a temporary of the selected reference base;
#  - p_decl_init rejects a class target left with a scalar or unrelated class
#    source after conversion with !C0054, catching lvalue-to-rvalue-ref rejects;
#  - positive covers scalar double/int/long long conversions, direct/mixed
#    overload selection, xvalue casts, class A&& from A temp/std::move and
#    derived sources, std::move, reference lifetime extension, call arguments
#    and destructor timing; negatives !C0054/!C005D/!C0061/!C0058; native x64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_rrefctor.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_rrefctor: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_rrefctor.expected || {
  echo "ncc_cpp_rrefctor: FAIL"; diff -u src/tests/ncc_cpp_rrefctor.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_rrefctor: PASS positive (rvalue-reference conversion constructors)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0054' "$T/n1.out" || {
  echo "ncc_cpp_rrefctor: FAIL negative lvalue scalar"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_rrefctor: PASS negative (lvalue scalar rejected !C0054)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_n2_test.nas > "$T/n2.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n2"; }
"$CLI" --img "$T/n2.nan" --mem 128 --steps 500000000 --serial > "$T/n2.out" 2> "$T/n2.err" || true
grep -q '!C0054' "$T/n2.out" || {
  echo "ncc_cpp_rrefctor: FAIL negative lvalue class"; cat -v "$T/n2.out" | head -3; exit 1; }
echo "ncc_cpp_rrefctor: PASS negative (lvalue class rejected !C0054)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_n3_test.nas > "$T/n3.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n3"; }
"$CLI" --img "$T/n3.nan" --mem 128 --steps 500000000 --serial > "$T/n3.out" 2> "$T/n3.err" || true
grep -q '!C005D' "$T/n3.out" || {
  echo "ncc_cpp_rrefctor: FAIL negative explicit ctor"; cat -v "$T/n3.out" | head -3; exit 1; }
echo "ncc_cpp_rrefctor: PASS negative (explicit rvalue-ref ctor !C005D)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_n4_test.nas > "$T/n4.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n4"; }
"$CLI" --img "$T/n4.nan" --mem 128 --steps 500000000 --serial > "$T/n4.out" 2> "$T/n4.err" || true
grep -q '!C0061' "$T/n4.out" || {
  echo "ncc_cpp_rrefctor: FAIL negative ambiguous rref ctors"; cat -v "$T/n4.out" | head -3; exit 1; }
echo "ncc_cpp_rrefctor: PASS negative (ambiguous rvalue-ref ctors !C0061)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_rrefctor_n5_test.nas > "$T/n5.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n5"; }
"$CLI" --img "$T/n5.nan" --mem 128 --steps 500000000 --serial > "$T/n5.out" 2> "$T/n5.err" || true
grep -q '!C0058' "$T/n5.out" || {
  echo "ncc_cpp_rrefctor: FAIL negative private rref ctor"; cat -v "$T/n5.out" | head -3; exit 1; }
echo "ncc_cpp_rrefctor: PASS negative (private rvalue-ref ctor !C0058)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_rrefctor.expected ||
    { echo "ncc_cpp_rrefctor: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_rrefctor: native x64 PASS"
fi
echo "ncc_cpp_rrefctor: PASS (rvalue-reference conversion constructors)"
