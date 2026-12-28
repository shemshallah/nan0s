#!/bin/sh
# ncc_cpp_paramdecay_gate.sh - function parameter type adjustment by value:
#  - ty_param_adj/param_suffix implement C++ [dcl.fct] parameter adjustment:
#    arrays adjust to pointers to their element type (const element arrays to
#    pointer-to-const) and function types adjust to pointers to function;
#    direct function declarator suffixes `(...)` are parsed via
#    p_func_type_from_params; abominable const/ref-qualified function types
#    rejected via check_func_refq_wrap (!C0017);
#  - pfu parameter parsing, p_funcptr_param_list (function/member-function
#    pointer declarators, typedef/using aliases, cast type-ids, nested
#    function pointer params), and struct function-pointer field parameter
#    lists all parse optional array/function suffixes after optional names
#    and adjust the parameter types;
#  - ty_array canonicalizes structurally identical array types by base/count
#    so decayed pointer-to-array parameter types (multi-dimensional arrays)
#    compare/convert consistently; link_proto_entry and method_sig_match
#    accept structurally identical function-pointer parameter chains via
#    ty_fp_chain_cmp;
#  - struct function-pointer fields (pssfp) now call ty_func_set_params with
#    the function type/start/count, keep appended parameter-arena entries so
#    multiple fields do not overwrite earlier field parameter types, and
#    populate W_FPNP correctly.
# Positive covers array parameters (named/unnamed/const/multi-dimensional),
# function-type and direct-function parameters, typedef/using function types,
# function/member-function pointers, struct function-pointer fields, aliases,
# constructors, member pointers, static_cast, clang++/g++ parity and native
# x86-64.  Negatives cover !C0048 pointer/array/function/const/field/member-
# pointer mismatches and !C0017 abominable const/ref-qualified function
# parameter types.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_paramdecay.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_paramdecay: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
python3 - <<'SCRATCH' || fail "scratch words outside kdata window"
import re, sys
s = open('src/lib/ncc.nas').read()
for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
        sys.exit(f'{name}={hex(v)} outside kdata W window')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_paramdecay_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_paramdecay.expected || {
  echo "ncc_cpp_paramdecay: FAIL"; diff -u src/tests/ncc_cpp_paramdecay.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_paramdecay: PASS positive (parameter type adjustment)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_paramdecay_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_paramdecay: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_paramdecay: FAIL negative $n ($code)" >&2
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
run_neg_batch "n9 !C0048" "n10 !C0017" "n11 !C0017" "n12 !C0017"
run_neg_batch "n13 !C0017" "n14 !C0048" "n15 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_paramdecay: PASS negatives (parameter adjustment diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_paramdecay.expected ||
    { echo "ncc_cpp_paramdecay: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_paramdecay: native x64 PASS"
fi
echo "ncc_cpp_paramdecay: PASS (function parameter type adjustment)"
