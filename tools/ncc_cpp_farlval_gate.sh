#!/bin/sh
# ncc_cpp_farlval_gate.sh - far-lvalue class/union arguments and operands:
#  - op_drop_far_value reduces a far lvalue class/union address pair on the
#    eval stack to a one-word object address by dropping its high word;
#  - normal free/indirect function argument conversion (pp_arg_normrv) drops
#    far pairs after px_arg_cast for by-value class/union parameters;
#  - member method calls record far-class first-pass arguments in
#    NCC_MARGFAR (2073740) per call depth, force argument reparse in
#    mt_args_emit, and collapse far pairs in mcr_cast_skip while preserving
#    reference parameters;
#  - free binary/unary operator emission (tob_free_emit/tou_free_emit),
#    member operator RHS emission (tob_member_found), compound-assignment
#    RHS stash (p_assign), and operator[] index stash (pxf_index_class,
#    including fallback pointer subscript) collapse far class pairs while
#    preserving far-pair receiver hidden-this pairs.
# Positive covers free functions with by-value and reference class
# parameters across reference variables, dereferenced pointers and array
# elements, overload ranking, constructor by-value args, free binary/unary
# operators with by-value/reference/conversion operators, member method
# value/reference/conversion args, member operator RHS and subscript
# arguments, member/free compound-assignment RHS, indirect function-pointer
# calls, clang++/g++ parity and native x86-64.  Negatives cover !C0055
# const far-lvalue to non-const reference binding in free/member/function-
# pointer calls and rvalue temporary arguments, plus !C0045 const far-lvalue
# rejection for free unary/binary and member RHS/subscript non-const
# reference operator overloads.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_farlval.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_farlval: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_farlval_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_farlval.expected || {
  echo "ncc_cpp_farlval: FAIL"; diff -u src/tests/ncc_cpp_farlval.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_farlval: PASS positive (far-lvalue class arguments)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_farlval_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_farlval: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_farlval: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0055" "n2 !C0055" "n3 !C0045"
run_neg_batch "n4 !C0045" "n5 !C0055" "n6 !C0045"
run_neg_batch "n7 !C0045" "n8 !C0055" "n9 !C0055"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_farlval: PASS negatives (far-lvalue reference diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_farlval.expected ||
    { echo "ncc_cpp_farlval: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_farlval: native x64 PASS"
fi
echo "ncc_cpp_farlval: PASS (far-lvalue class arguments)"
