#!/bin/sh
# ncc_cpp_opargconst_gate.sh - operator-argument conversion constness:
#  - p_binop saves right operand constness in W_PB_RCONST (0xF0A3F) and
#    p_assign saves compound-assignment RHS constness in W_PCS_RCONST
#    (0xF0A07); unary/postfix/index/free-arg emission preserves the saved
#    left/right constness (W_OPJ_LCONST, W_OPJ_ICONST, W_OCA_CONST 0xF0A4D);
#  - op_arg_enc (NCC_OPARGQ scratch) encodes operator operands with the
#    ty_match_score const-lvalue bit (0x20000000) for typed free/member
#    operator candidate lookup, so const/non-const reference parameters and
#    conversion-operator results rank correctly;
#  - op_free_arg_conv receives the operand constness in r3/W_OFA_CONST
#    (0xF0A4C), passes it to op_class_conv_to/ty_convop_score and
#    op_free_arg_kind rejects const lvalues binding non-const/rvalue
#    references; conversion probes for existence checks pass unknown (2);
#  - op_cast_arg sets W_LCONST from W_OCA_CONST around px_cast_stack so
#    conversion-operator emission picks the same const/non-const overload;
#  - p_binop built-in conversion fallback restores W_PB_LCONST/W_PB_RCONST
#    before px_op_convert_class.
# Positive covers free binary/unary operator arguments (conversion-operator
# const/non-const selection with intervening scalar variables), member
# operator RHS and operator[]/compound-assignment conversion constness,
# member/free operator reference overload ranking, built-in conversion
# operators, host clang++/g++ parity and native x86-64.  Negatives cover
# !C0045 rejecting const objects with only non-const conversion operators
# in free binary/RHS/member/subscript/compound contexts, non-const
# reference overloads on const operands, and non-const member operators on
# const receivers.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opargconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opargconst: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opargconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opargconst.expected || {
  echo "ncc_cpp_opargconst: FAIL"; diff -u src/tests/ncc_cpp_opargconst.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opargconst: PASS positive (operator argument constness)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_opargconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_opargconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_opargconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0045" "n2 !C0045" "n3 !C0045" "n4 !C0045"
run_neg_batch "n5 !C0045" "n6 !C0045" "n7 !C0045" "n8 !C0045"
for n in n1 n2 n3 n4 n5 n6 n7 n8; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_opargconst: PASS negatives (const operator conversion diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opargconst.expected ||
    { echo "ncc_cpp_opargconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opargconst: native x64 PASS"
fi
echo "ncc_cpp_opargconst: PASS (operator argument conversion constness)"
