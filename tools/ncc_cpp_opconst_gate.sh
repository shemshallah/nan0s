#!/bin/sh
# ncc_cpp_opconst_gate.sh - implicit operator-expression receiver constness:
#  - operator dispatch now propagates receiver constness into
#    W_MT_RCCONST/W_MT_RVCUR instead of resetting it in op_lookup_method;
#    binary operators save left-operand constness across RHS parsing
#    (W_PB_LCONST), unary/subscript/postfix/logical paths save receiver
#    constness and lvalue state (W_OPJ_LCONST/W_OPJ_LLVAL), and compound/
#    simple assignment force a non-const receiver;
#  - typed method lookup then filters non-const operator overloads on const
#    receivers and prefers non-const overloads on non-const receivers, so
#    binary/unary/subscript/call/logical/postfix operators select the const
#    or non-const overload matching the receiver (objects, references and
#    dereferenced const pointers);
#  - unary/binary member operator emission handles far (low,high) receiver
#    pairs for const/non-const references and pointer dereferences, and
#    unary +/-/~ report !C0045 when no operator or conversion is available
#    after a const-receiver lookup.
# Positive covers const/nonconst binary, unary, subscript, call, logical and
# postfix selection on objects/references/pointers, explicit member operator
# calls, prefix increment, operator-> const selection, clang++ parity and
# native x86-64.  Negatives cover !C0045/!C0048 non-const operator rejection
# on const objects/references/pointers and !C000B mutation through a const
# operator-> result.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opconst: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opconst.expected || {
  echo "ncc_cpp_opconst: FAIL"; diff -u src/tests/ncc_cpp_opconst.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opconst: PASS positive (operator receiver constness)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_opconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_opconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_opconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0045" "n2 !C0045" "n3 !C0045" "n4 !C0045"
run_neg_batch "n5 !C0048" "n6 !C0045" "n7 !C0045" "n8 !C0045"
run_neg_batch "n9 !C0045" "n10 !C0045" "n11 !C0045" "n12 !C0045"
run_neg_batch "n13 !C0045" "n14 !C000B" "n15 !C0045" "n16 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15 n16; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_opconst: PASS negatives (operator receiver const diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opconst.expected ||
    { echo "ncc_cpp_opconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opconst: native x64 PASS"
fi
echo "ncc_cpp_opconst: PASS (operator receiver constness)"
