#!/bin/sh
# ncc_cpp_fpcv_gate.sh - inner pointer-layer cv qualifiers in
# function-pointer declarators:
#  - p_fp_ptr_quals consumes optional const/volatile/restrict after each
#    pointer star and reports whether const was present;
#  - p_funcptr_decl records per-layer const bits in W_FP_DECMASK/W_FP_DECBIT
#    (0xF0A39/0xF0A3A), wraps outer layers using the previous inner pointer's
#    constness (ty_ptr_const vs ty_ptr) and keeps the outermost qualifier in
#    W_FP_OBJ_CONST for symbol const marking;
#  - p_funcptr_type does the same with W_FP_TCMASK/W_FP_TCBIT (0xF0A3B/3C),
#    saving/restoring those globals across recursive nested parameter parsing;
#  - inner const pointer types integrate with pointer-const conversion checks,
#    so dropping inner const or mutating *pp rejects with !C000B while
#    (**pp) calls and non-const inner pointer updates stay valid.
# Positive covers pointer-to-const-pointer function pointer reads/calls,
# top-level const double pointers, multi-layer const, typedef/cast/parameter
# forms, non-const inner pointer retargeting with call updates, host
# clang++/g++ parity and native x86-64.  Negatives cover !C000B mutation of
# inner const pointer, top-level const double pointer, deeper inner const,
# typedef inner const, implicit inner-const drop and parameter inner-const
# mutation.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fpcv.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fpcv: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fpcv_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fpcv.expected || {
  echo "ncc_cpp_fpcv: FAIL"; diff -u src/tests/ncc_cpp_fpcv.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fpcv: PASS positive (inner function-pointer cv layers)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fpcv_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fpcv: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fpcv: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C000B" "n2 !C000B" "n3 !C000B"
run_neg_batch "n4 !C000B" "n5 !C000B" "n6 !C000B"
for n in n1 n2 n3 n4 n5 n6; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fpcv: PASS negatives (inner cv diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fpcv.expected ||
    { echo "ncc_cpp_fpcv: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fpcv: native x64 PASS"
fi
echo "ncc_cpp_fpcv: PASS (inner pointer-layer cv qualifiers in function pointers)"
