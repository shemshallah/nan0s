#!/bin/sh
# ncc_cpp_refbind_gate.sh - const-aware reference binding and temporary rules:
#  - TY_REF sign flags now encode rvalue reference (bit 0) and const referent
#    (bit 1); ty_ref/ty_rref/ty_cref/ty_crref share a cached maker, and
#    p_ptr_suffix propagates top-level const through &/&& while clearing base
#    const at pointer declarators and tracking post-star const;
#  - helpers ty_is_cref / ty_is_nonconst_lref / ty_ref_temp_ok /
#    ref_lvalue_bind_ok enforce: non-const T& rejects rvalue temporaries,
#    converted temporaries, const lvalues and xvalues; const T& accepts
#    rvalues/conversions; T&&/const T&& accept rvalues/xvalues/converted
#    lvalues but reject same-type lvalues; identity/derived lvalues bind;
#  - p_set_call_result propagates constness from const reference return types;
#    pp_var_ok clears stale rvalue state on variable loads; expr_update_argcat
#    refreshes W_ARG_RVAL at expression ends and uses ty_is_rref for
#    ref-qualified value categories;
#  - ty_match_score rejects non-const lvalue-ref params for rvalues and const
#    lvalues, rejects conversion temporaries for non-const lrefs, and keeps
#    non-const vs const lvalue-ref overload ties resolved by a secondary
#    W_TMS_REFQ preference accumulated in free-call, method and constructor
#    typed lookups without changing primary scores or operator partial order;
#  - recorded argument arrays carry bit 30 present, bit 31 rvalue and bit 29
#    const-lvalue markers (ty_arg_encode); conv_ctor_lookup encodes source args;
#    try_user_conv_op skips value conversion operators for non-const T&
#    targets and conv_path_guard excludes converting constructors there;
#    ref_arg_materialize/ref_arg_lvalue_convert reject non-const T& temps;
#  - free-call deferred ref-binding failures during tentative overload parses
#    use NCC_REFERR per call depth (cleared per attempt and reported at
#    pp_args_no_resolve if the selected overload still fails) so const/
#    non-const/rref overloads resolve and reparse cleanly; constructor mixed
#    reference overloads keep W_CTA_DIFF sticky after the first mismatch;
#  - positive covers const refs to rvalues/conversions, lvalue mutation via
#    non-const refs, rvalue/const-rvalue refs, free/method/constructor overload
#    selection across T&/const T&/T&&, converted lvalue to rvalue ref, const
#    lvalue args, class reference overloads and constructor reference args;
#    native x86-64 too.  Negatives cover !C0055 for non-const T& function/
#    method/constructor arguments receiving rvalues/conversions/class temps/
#    conversion-operator temps/const params and rvalue-ref lvalue rejection,
#    plus !C0054 for non-const reference local initialization from rvalues,
#    temporaries, const variables and const-rvalue-reference lvalue binding.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_refbind.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_refbind: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refbind_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_refbind.expected || {
  echo "ncc_cpp_refbind: FAIL"; diff -u src/tests/ncc_cpp_refbind.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_refbind: PASS positive (const-aware reference binding and overloads)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_refbind_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_refbind: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_refbind: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0055" "n2 !C0055" "n3 !C0054" "n4 !C0054"
run_neg_batch "n5 !C0055" "n6 !C0055" "n7 !C0055" "n8 !C0055"
run_neg_batch "n9 !C0054" "n10 !C0054" "n11 !C0055" "n12 !C0055"
run_neg_batch "n13 !C0055" "n14 !C0054" "n15 !C0055"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_refbind: PASS negatives (non-const reference binding restrictions)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_refbind.expected ||
    { echo "ncc_cpp_refbind: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_refbind: native x64 PASS"
fi
echo "ncc_cpp_refbind: PASS (const-aware reference binding)"
