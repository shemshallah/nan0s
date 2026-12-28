#!/bin/sh
# ncc_cpp_mfpfield_gate.sh - struct member-function-pointer and qualified /
# noexcept function-pointer fields:
#  - pssfp member-field parsing recognizes both RET (*name)(params) and
#    RET (Class::*name)(params) declarators via p_memptr_pending, resolves the
#    class type, and builds TY_MFUNC (size 4) instead of pointer-to-function
#    for member fields;
#  - trailing member function qualifiers const, &, && and noexcept /
#    noexcept(constant-expression) are parsed after the parameter list and
#    applied to the function type (ty_func_set_const/rq/noexcept); plain
#    function-pointer fields also parse trailing noexcept specs while invalid
#    const/ref qualifiers remain rejected;
#  - pssfp keeps using the existing parameter-adjustment path for field
#    parameters (array/function decay, aliases, variadic flags, function-
#    pointer parameter signatures) and the corrected ty_func_set_params /
#    advancing parameter arena from the previous slice;
#  - new kdata scratch W_FPM_MF..W_FPM_NOEXC at 0xF0950..0xF0954.
# Positive covers plain noexcept fields (true/false/expression), member
# pointer fields with const/&/&&/noexcept/noexcept(false)/noexcept(expr),
# method targets (non-const/const/ref/noexcept/array/alias/multi-arg/
# variadic), reading/copying fields into locals, calls through .* / ->* and
# helper functions, derived-object base member-pointer fields, clang++/g++
# parity and native x86-64.  Negatives cover !C0048 const/ref/noexcept/array/
# alias/return/plain-noexcept mismatches, !C000B noexcept addition,
# !C0017 missing class type, !C0029 const-receiver call, !C005E receiver
# ref-qualifier call mismatch and !C001F nonconstant noexcept field specs.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_mfpfield.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_mfpfield: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_mfpfield_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_mfpfield.expected || {
  echo "ncc_cpp_mfpfield: FAIL"; diff -u src/tests/ncc_cpp_mfpfield.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_mfpfield: PASS positive (member-function-pointer/qualified fields)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_mfpfield_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_mfpfield: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_mfpfield: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C000B" "n4 !C0017"
run_neg_batch "n5 !C0048" "n6 !C0029" "n7 !C005E" "n8 !C0048"
run_neg_batch "n9 !C0048" "n10 !C0048" "n11 !C001F" "n12 !C001F"
run_neg_batch "n13 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_mfpfield: PASS negatives (qualified/member field diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_mfpfield.expected ||
    { echo "ncc_cpp_mfpfield: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_mfpfield: native x64 PASS"
fi
echo "ncc_cpp_mfpfield: PASS (member-function-pointer and qualified fields)"
