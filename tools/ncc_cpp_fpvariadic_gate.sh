#!/bin/sh
# ncc_cpp_fpvariadic_gate.sh - variadic function and member-function pointer
# type distinction:
#  - TY_FUNC TY_SIGN bit 4 marks variadic; ty_func_is_variadic/
#    ty_func_set_variadic access it and ty_func_same compares it;
#  - p_funcptr_param_list accepts `...` (three P_DOT tokens), records an
#    ellipsis marker in its parameter stack, skips it during arena copy, and
#    returns r2=variadic; p_funcptr_type/p_funcptr_decl save W_FP_VAR
#    (0xF0A09) and set the variadic flag; the struct member function-pointer
#    parser accepts ellipses via W_FP_MEMVAR (0xF0A0A);
#  - ty_func_from_sym/ty_func_from_method propagate SY_OFF variadic flags
#    from function/method symbols; method_sig_match checks expected
#    variadicness; ptr_const_check compares variadic flags on
#    member-function-pointer conversions; ty_fp_chain_cmp/funcptr_conv_check
#    reject free-function-pointer variadic mismatches via ty_func_same;
#  - px_arg_cast promotes extra float arguments to double for indirect
#    variadic function-pointer calls.
# Positive covers variadic free function pointers (local/global/typedef/
# parameter/return-call), overload selection by variadic pointer type,
# static_cast type-ids, static/member function pointers, inline/out-of-line
# methods, stdarg double promotion through an indirect pointer call, C-style
# pointer retyping, host clang++/g++ parity and native x86-64.  Negatives
# cover !C0048 variadic/non-variadic pointer mismatches in init, assignment,
# static_cast, call argument, return, typedef, method/static-method address
# and member-pointer cast contexts, plus !C000B mismatched
# member-function-pointer variable assignments in both directions.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fpvariadic.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fpvariadic: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fpvariadic_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fpvariadic.expected || {
  echo "ncc_cpp_fpvariadic: FAIL"; diff -u src/tests/ncc_cpp_fpvariadic.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fpvariadic: PASS positive (variadic function pointer types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fpvariadic_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fpvariadic: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fpvariadic: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048"
run_neg_batch "n5 !C0048" "n6 !C0048" "n7 !C0048" "n8 !C0048"
run_neg_batch "n9 !C000B" "n10 !C000B" "n11 !C0048" "n12 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fpvariadic: PASS negatives (variadic pointer diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fpvariadic.expected ||
    { echo "ncc_cpp_fpvariadic: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fpvariadic: native x64 PASS"
fi
echo "ncc_cpp_fpvariadic: PASS (variadic function pointer types)"
