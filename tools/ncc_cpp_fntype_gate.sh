#!/bin/sh
# ncc_cpp_fntype_gate.sh - non-pointer function typedef/using aliases:
#  - p_func_type_from_params builds TY_FUNC types from a parameter list
#    parsed by p_funcptr_param_list via ty_func/ty_func_set_params (preserving
#    variadic markers) using the parameter-type arena;
#  - local (pd_typedef), global (pde_typedef), class (pss_typedef_one) and
#    using (p_using_alias_parse) typedef paths detect a following '(' after
#    the alias name and create function type aliases instead of array suffix;
#  - pd_ident routes typedef declarations before block-scope function
#    prototype detection so local function typedefs are created as aliases;
#  - composed use through pointer declarators (Fn*, Fn**), qualified/
#    inherited class aliases, method parameters/out-of-line definitions,
#    function-returning pointer aliases and variadic parameter lists reuses
#    the existing function-pointer signature/access diagnostics.
# Positive covers global/local/class/using function typedefs, named params,
# variadic function typedefs, Fn*/Fn** calls, functions returning Fn*,
# out-of-line methods with qualified alias params, inherited aliases, nested
# function typedef parameter lists (ApplyFn(Fn*, int)), clang++/g++ parity and
# native x86-64.  Negatives cover !C0058 private function typedef aliases
# outside/derived/unrelated, !C005B ambiguous inherited function typedefs and
# !C0048 missing/parameter-mismatched/return-mismatched/variadic-mismatched/
# using-alias-mismatched function pointer initializations.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fntype.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fntype: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fntype_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fntype.expected || {
  echo "ncc_cpp_fntype: FAIL"; diff -u src/tests/ncc_cpp_fntype.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fntype: PASS positive (function type typedef aliases)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fntype_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fntype: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fntype: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058"
run_neg_batch "n4 !C005B" "n5 !C0048" "n6 !C0048"
run_neg_batch "n7 !C0048" "n8 !C0048" "n9 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fntype: PASS negatives (function typedef diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fntype.expected ||
    { echo "ncc_cpp_fntype: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fntype: native x64 PASS"
fi
echo "ncc_cpp_fntype: PASS (function type typedef aliases)"
