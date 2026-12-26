#!/bin/sh
# ncc_cpp_noexcept_gate.sh - noexcept-qualified function and member-function
# pointer types and conversions:
#  - TY_FUNC TY_SIGN bit 2 records noexcept; ty_func_is_noexcept/
#    ty_func_set_noexcept access it and ty_func_same compares it;
#  - p_func sets W_M_NOEXC (0xF0A3E) for trailing noexcept, stamps function/
#    method symbols with SY_USED 0x00800000, and ty_func_from_sym/
#    ty_func_from_method propagate it into function types;
#  - p_funcptr_decl/p_funcptr_type parse trailing noexcept (W_FP_NOEXC
#    0xF0A3D) on function/member-function pointer declarators, typedefs,
#    params and cast type-ids;
#  - ty_fp_chain_conv/ty_mfunc_conv plus ty_func_noexc_rel allow directional
#    noexcept removal (source noexcept -> non-noexcept target) as a lower-
#    ranked function pointer conversion (score 50 vs exact 100) while
#    rejecting noexcept addition; ptr_const_check member-pointer path adds
#    noexcept conversion checks.
# Positive covers noexcept free function prototypes/definitions, inline and
# out-of-line noexcept methods, function pointer/member pointer declarations,
# typedefs and params, noexcept removal assignment and static_cast, overload
# selection between throwing/noexcept function and member pointers, host
# clang++/g++ parity and native x86-64.  Negatives cover !C0048 adding
# noexcept in function pointer init/assignment/static_cast/call argument/
# typedef and !C000B adding noexcept to member function pointers in init and
# assignment.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_noexcept.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_noexcept: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_noexcept_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_noexcept.expected || {
  echo "ncc_cpp_noexcept: FAIL"; diff -u src/tests/ncc_cpp_noexcept.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_noexcept: PASS positive (noexcept function pointer types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_noexcept_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_noexcept: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_noexcept: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C000B"
run_neg_batch "n5 !C000B" "n6 !C0048" "n7 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_noexcept: PASS negatives (noexcept conversion diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_noexcept.expected ||
    { echo "ncc_cpp_noexcept: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_noexcept: native x64 PASS"
fi
echo "ncc_cpp_noexcept: PASS (noexcept function pointer types)"
