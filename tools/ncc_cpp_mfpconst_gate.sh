#!/bin/sh
# ncc_cpp_mfpconst_gate.sh - member-function-pointer const qualification:
#  - trailing `const` on member-function-pointer declarators and type-ids is
#    parsed by p_funcptr_decl/p_cast_type and stored in TY_FUNC TY_SIGN bit 1
#    via ty_func_is_const/ty_func_set_const;
#  - ty_func_from_method preserves the method's SY_USED const bit on the
#    resulting function type, method_sig_match compares expected constness
#    against the candidate method, and ty_func_same/ty_mfunc_same give
#    structural exact matching for mfunc arguments in ty_match_score, so
#    `&C::overloaded` and mfp parameters select the matching const overload;
#  - ptr_const_check rejects implicit mfp conversions whose const
#    qualification differs in either direction (!C000B), with the same
#    tentative free-call deferral as pointer const conversions;
#  - mfunc_receiver_check rejects binding a non-const member-function pointer
#    to a const object/reference/pointer receiver via .* or ->* (!C0048);
#    const member-function pointers bind to both const and non-const receivers.
# Positive covers const/nonconst overload selection, local/global/typedef/
# parameter/return mfp declarations, static_cast and C-style type-ids, const
# receivers via object/ref/pointer/deref, overloaded mfp parameter selection,
# virtual const/nonconst mfp dispatch, clang++ parity and native x86-64.
# Negatives cover !C0048 non-const mfp on const receivers and mismatched
# const overload addresses, plus !C000B implicit mfp const-qualification
# mismatches (drop/add const in init/assignment/argument/return and const
# target from a non-const cast result).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_mfpconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_mfpconst: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_mfpconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_mfpconst.expected || {
  echo "ncc_cpp_mfpconst: FAIL"; diff -u src/tests/ncc_cpp_mfpconst.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_mfpconst: PASS positive (member-function-pointer const qualification)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_mfpconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_mfpconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_mfpconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048"
run_neg_batch "n5 !C000B" "n6 !C000B" "n7 !C0048" "n8 !C0048"
run_neg_batch "n9 !C000B" "n10 !C0048" "n11 !C000B" "n12 !C000B"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_mfpconst: PASS negatives (member-function-pointer const diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_mfpconst.expected ||
    { echo "ncc_cpp_mfpconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_mfpconst: native x64 PASS"
fi
echo "ncc_cpp_mfpconst: PASS (member-function-pointer const qualification)"
