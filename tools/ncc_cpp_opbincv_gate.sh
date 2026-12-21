#!/bin/sh
# ncc_cpp_opbincv_gate.sh - class operands with conversion operators in
# built-in binary operators:
#  - binary parser levels no longer eagerly convert class operands before
#    overload resolution: they preserve operand types/lvalue flags and p_binop
#    tries try_overload_binop first, so class-valued member/free candidates win
#    over conversion-operator fallbacks (both operand positions);
#  - p_binop's deferred fallback then converts right and left class operands
#    via px_op_convert_class for built-in operators, stashing/reloading the
#    right operand through op_stash_value/op_reload_value (one/two-word order)
#    and updating operand type slots; class operands with no usable implicit
#    conversion are rejected with !C0045;
#  - nested user-defined conversions are rejected: W_CCQ_DEPTH guards
#    tms_ref_conv/tms_try_user and ty_convop_score refuses nested conversion
#    operator scoring, so e.g. B::operator int + Q(int) cannot chain into a
#    free operator&&(Q,Q) or operator||(V,V);
#  - built-in preference: ty_builtin_scalar_ok + param_arg_class_anchor gate
#    free-operator candidates in sym_call_lookup_typed (W_OVL_CTX set by
#    try_overload_binop) and in op_free_exists2; when a built-in binary
#    operator is viable for both operands, free candidates need an
#    exact/derived class anchor, preventing mixed user conversions from
#    hijacking built-in operators (e.g. B&&1, 0||B, 2&&(v.x>1));
#  - p_land/p_lor trial-parse the RHS for class LHS as well as scalar LHS and
#    use anchor-aware op_free_exists2 before taking the free-operator path, so
#    built-in short-circuit logical evaluation wins when applicable while
#    member operators and class-valued free operators still win;
#  - built-in scalar compound assignment sets W_PB_NOOVL so it skips unrelated
#    binary-operator overload lookup and only performs the RHS conversion;
#  - positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opbincv.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opbincv: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opbincv_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opbincv.expected || {
  echo "ncc_cpp_opbincv: FAIL"; diff -u src/tests/ncc_cpp_opbincv.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opbincv: PASS positive (deferred class conversion binary operands)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opbincv_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0045' "$T/n1.out" || {
  echo "ncc_cpp_opbincv: FAIL negative explicit-only binary conversion"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_opbincv: PASS negative (explicit-only class binary conversion !C0045)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opbincv.expected ||
    { echo "ncc_cpp_opbincv: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opbincv: native x64 PASS"
fi
echo "ncc_cpp_opbincv: PASS (deferred class conversion binary operands)"
