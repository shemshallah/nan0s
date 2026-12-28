#!/bin/sh
# ncc_cpp_fntypequal_gate.sh - qualified non-pointer function types and
# ref-qualified member-function pointers:
#  - p_func_type_from_params parses trailing const / &|&& / noexcept function-
#    type qualifiers in grammar order (W_FT_CONST/W_FT_NOEXC/W_FT_RQ) and
#    applies them via ty_func_set_const/ty_func_set_noexcept/ty_func_set_rq;
#    ty_func_rq/ty_func_set_rq encode ref-qualification in TY_FUNC TY_SIGN
#    bits 8/16 and ty_func_same compares ref-qualifiers;
#  - ty_func_from_method propagates SY_RQ onto the method function type and
#    method_sig_match requires the expected function type's ref-qualifier to
#    match the method, so & / && / const / noexcept overloads resolve by
#    expected type; p_funcptr_decl and p_funcptr_type parse trailing member-
#    pointer ref-qualifiers (W_FP_RQ/W_FPT_RQ) in declarators and cast
#    type-ids;
#  - p_ptr_suffix's "T C::*name" path builds TY_MFUNC when T is a function
#    type (including function typedef/using aliases) instead of data
#    TY_MEMPTR; W_PTR_BASE scratch saves the base type across symbol lookups
#    so sym_name_eq cannot clobber it;
#  - check_func_refq_wrap rejects pointer/reference wrapping of a TY_FUNC
#    carrying const or a ref-qualifier (abominable function types, !C0017);
#  - ptr_const_check requires exact ref-qualifier match on member-function-
#    pointer conversions while retaining directional noexcept removal, and
#    mfunc_receiver_check (receiver rvalue flag saved in W_MP_OBJRVAL for
#    .* and cleared for ->*) rejects && member pointers on lvalues and &
#    member pointers on rvalues with !C005E;
#  - new scratch W_FP_RQ..W_MP_OBJRVAL live at 0xF0940..0xF0946.
# Positive covers noexcept typedef/using function pointers, noexcept removal
# and overload selection, variadic noexcept alias, direct and alias member-
# function pointers with const/&/&&/noexcept qualifiers, expected-type
# overload selection, lvalue/xvalue receiver calls, const receivers, return
# and parameter member pointers, class-scoped aliases, same-qualifier /
# noexcept-removal static_cast type-ids, clang++/g++ parity and native x86-64.
# Negatives cover !C0017 pointer/reference to const-/ref-qualified function
# aliases, !C0048 adding noexcept through aliased function pointers and
# mismatched member-pointer initialization, !C000B mismatched member-pointer
# const/ref/noexcept assignments and static_casts, and !C005E receiver value-
# category mismatches through direct/alias member pointers (.* and ->*).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fntypequal.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fntypequal: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fntypequal_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fntypequal.expected || {
  echo "ncc_cpp_fntypequal: FAIL"; diff -u src/tests/ncc_cpp_fntypequal.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fntypequal: PASS positive (qualified function types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fntypequal_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_fntypequal: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_fntypequal: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0017" "n2 !C0017" "n3 !C0017" "n4 !C0017" "n5 !C0048"
run_neg_batch "n6 !C0048" "n7 !C0048" "n8 !C000B" "n9 !C000B" "n10 !C0048"
run_neg_batch "n11 !C0048" "n12 !C000B" "n13 !C005E" "n14 !C005E" "n15 !C005E"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_fntypequal: PASS negatives (function qualifier diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fntypequal.expected ||
    { echo "ncc_cpp_fntypequal: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fntypequal: native x64 PASS"
fi
echo "ncc_cpp_fntypequal: PASS (qualified function types and ref-qualified member pointers)"
