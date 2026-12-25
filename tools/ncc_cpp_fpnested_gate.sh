#!/bin/sh
# ncc_cpp_fpnested_gate.sh - multi-level and nested function-pointer
# declarators and signatures:
#  - p_funcptr_type/p_funcptr_param_list parse multi-star/reference
#    function/member-function-pointer declarators and nested function-pointer
#    parameter types; parameter arrays are copied contiguously to NCC_FPTYPES
#    after nested arrays;
#  - p_cast_type reuses the abstract parser and p_funcptr_decl wraps pointer
#    layers/reference modes for local/global/typedef declarations and
#    initializes reference-to-function-pointer declarations via
#    p_ref_init_value;
#  - ty_fp_chain_depth/ty_fp_chain_func/ty_fp_chain_cmp and ty_func_same
#    compare nested function-pointer chains structurally by depth/signature;
#    funcptr_conv_check, ty_match_score, reference binding and
#    ref_arg_lvalue_convert accept structurally matching chains and reject
#    mismatched depth/signature.
# Positive covers multi-level pointer-to-function declarations/calls, nested
# function-pointer parameters in declarations/params/casts/typedefs, overload
# selection, reference-to-function-pointer init/mutation/argument binding and
# const_cast function-pointer reference, host clang++/g++ parity and native
# x86-64.  Negatives cover !C0048 nested pointer init/assignment/param/arg/
# static_cast/depth/return mismatches and !C0054 non-const reference binding to
# a function-pointer temporary.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fpnested.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fpnested: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fpnested_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fpnested.expected || {
  echo "ncc_cpp_fpnested: FAIL"; diff -u src/tests/ncc_cpp_fpnested.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fpnested: PASS positive (multi-level and nested function pointers)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fpnested_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fpnested: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fpnested: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048"
run_neg_batch "n5 !C0048" "n6 !C0048" "n7 !C0048" "n8 !C0054"
for n in n1 n2 n3 n4 n5 n6 n7 n8; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fpnested: PASS negatives (nested function-pointer diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fpnested.expected ||
    { echo "ncc_cpp_fpnested: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fpnested: native x64 PASS"
fi
echo "ncc_cpp_fpnested: PASS (multi-level and nested function-pointer declarators)"
