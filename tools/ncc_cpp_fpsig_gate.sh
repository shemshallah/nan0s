#!/bin/sh
# ncc_cpp_fpsig_gate.sh - regular function-pointer signature compatibility:
#  - ty_func_from_sym builds a TY_FUNC with return type and explicit SY_ARG
#    parameter types for free/builtin function designators (previously the
#    function pointer type carried an empty parameter table);
#  - funcptr_conv_check compares pointer-to-function signatures through
#    ty_func_same (return type, parameter count/types, const flag);
#  - ty_match_score ranks matching function-pointer parameters exact (100)
#    and rejects mismatched signatures, so overloaded functions taking
#    distinct function-pointer signatures select the matching overload in
#    either declaration order;
#  - px_cast_stack enforces matching function-pointer signatures for implicit
#    conversions and static_cast (!C0048) with deferred tentative-call codes
#    stored in NCC_PTRERR and emitted by pp_args_no_resolve; C-style and
#    reinterpret_cast may retype function pointers, and null pointer
#    initialization remains allowed.
# Positive covers overloaded function-pointer selection both orders,
# multi-argument overloads, local/global pointer copying, call arguments,
# return values, typedef parameters, reinterpret/C-style retyping, null
# initialization, reinterpret_cast to integer, clang++ parity and native
# x86-64.  Negatives cover !C0048 mismatched function-pointer init,
# assignment, call argument, return, static_cast, return type, arity,
# parameter type, variable-argument pass, and void-arity mismatches.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fpsig.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fpsig: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fpsig_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fpsig.expected || {
  echo "ncc_cpp_fpsig: FAIL"; diff -u src/tests/ncc_cpp_fpsig.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fpsig: PASS positive (function-pointer signature matching)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fpsig_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fpsig: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fpsig: FAIL negative $n ($code)" >&2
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
run_neg_batch "n9 !C0048" "n10 !C0048" "n11 !C0048" "n12 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fpsig: PASS negatives (function-pointer mismatch diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fpsig.expected ||
    { echo "ncc_cpp_fpsig: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fpsig: native x64 PASS"
fi
echo "ncc_cpp_fpsig: PASS (function-pointer signature compatibility)"
