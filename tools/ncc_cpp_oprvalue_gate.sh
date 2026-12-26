#!/bin/sh
# ncc_cpp_oprvalue_gate.sh - operator-argument rvalue-category ranking:
#  - binary parser levels capture left W_ARG_RVAL before RHS parsing and pass
#    it in r6 to p_binop; p_binop saves left/right rvalue categories in
#    W_PB_LCAT/W_PB_RCAT (0xF0A0B/0xF0A0C), ignores stale W_LCONST on rvalue
#    class temporaries, and parser loops update W_ARG_RVAL after each
#    p_binop; unary/postfix/index/compound paths recompute and save operand
#    categories (W_OPJ_LRV 0xF0A0D, W_PCS_RVAL 0xF0A0E, W_OPJ_IRVAL 0xF0A0F);
#  - op_arg_enc encodes rvalue arguments with bit31 (+bit30) and const lvalue
#    arguments with bit29 (+bit30), so ty_match_score reference-parameter
#    ranking rejects rvalues for non-const lvalues, allows const lvalues and
#    rvalue references, and ranks reference overloads by value category;
#  - op_free_arg_conv receives operand category in r4/W_OFA_RVAL (0xF0A16);
#    op_free_arg_kind rejects rvalue-to-non-const-lvalue-reference and
#    lvalue-to-rvalue-reference bindings, with unknown probes using 2;
#  - op_lookup_method consumes W_OPJ_RVCAT (0xF0A17) for method
#    ref-qualifier filtering; callers supply receiver category for binary,
#    unary and operator[] member dispatch.
# Positive covers free binary/unary operators with non-const lvalue,
# const-lvalue and rvalue-reference overloads; free/member RHS class
# references with lvalues, temporaries, function returns and a nested binary
# result; member receiver &/&& ref-qualified binary, unary and subscript
# operators; conversion-operator const/rvalue selection; member/free
# compound-assignment RHS reference overloads; clang++/g++ parity and native
# x86-64.  Negatives cover !C0045 rejecting rvalue-to-A& and lvalue-to-A&&
# bindings in free binary/unary, member RHS, member receiver ref-qualified,
# subscript and compound-assignment paths.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_oprvalue.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_oprvalue: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_oprvalue_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1000000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_oprvalue.expected || {
  echo "ncc_cpp_oprvalue: FAIL"; diff -u src/tests/ncc_cpp_oprvalue.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_oprvalue: PASS positive (operator rvalue-category ranking)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_oprvalue_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_oprvalue: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_oprvalue: FAIL negative $n ($code)" >&2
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
run_neg_batch "n9 !C0045" "n10 !C0045" "n11 !C0045" "n12 !C0045"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_oprvalue: PASS negatives (rvalue operand reference diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_oprvalue.expected ||
    { echo "ncc_cpp_oprvalue: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_oprvalue: native x64 PASS"
fi
echo "ncc_cpp_oprvalue: PASS (operator rvalue-category ranking)"
