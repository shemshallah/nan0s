#!/bin/sh
# ncc_cpp_constenforce_gate.sh - const pointer conversion and member mutation
# enforcement:
#  - ptr_const_check walks target/source pointer layers: dropping const at
#    any layer is rejected; adding const is allowed at the outermost pointer
#    layer and at deeper layers only when every outer target pointer layer is
#    itself const (so A** -> const A** and const A** -> A** are rejected,
#    while A* -> const A* and A** -> const A* const* / A* const* work);
#  - px_cast_stack runs ptr_const_check for implicit conversions
#    (W_CONV_EXPLICIT=0) and reports !C000B on a const-dropping conversion;
#    explicit casts (C-style/static_cast/reinterpret_cast/const_cast) set
#    W_CONV_EXPLICIT=1 and remain allowed.  During a tentative free-call
#    argument parse the diagnostic is deferred per call depth in NCC_PTRERR
#    so overload resolution can reparse with a const-qualified overload;
#    pp_args_no_resolve reports !C000B if no switch resolves it;
#  - arrow data-member access propagates W_MT_RCCONST into W_LCONST (static
#    members clear it), dot access keeps receiver constness, and scalar
#    prefix/postfix ++/-- reject W_LCONST lvalues; assignment and compound
#    assignment already enforce W_LCONST via !C000B.
# Positive covers const-pointer arrow/deref/nested member reads, non-const
# pointer writes, implicit adding of const (A* to const A*, A** to
# const A* const* / A* const*), const pointer-to-pointer reads, static member
# writes through a const pointer, C-style/const_cast const removal writes,
# host clang++ parity and native x86-64.  Negatives cover !C000B const field
# mutation via arrow/deref/nested/postfix increment, const-dropping pointer
# init/assign/argument/return/pointer-to-pointer, illegal deeper const
# addition on pointer-to-pointer, and method/constructor argument const drops.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_constenforce.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_constenforce: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_constenforce_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_constenforce.expected || {
  echo "ncc_cpp_constenforce: FAIL"; diff -u src/tests/ncc_cpp_constenforce.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_constenforce: PASS positive (const conversion/member enforcement)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_constenforce_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_constenforce: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_constenforce: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C000B" "n2 !C000B" "n3 !C000B" "n4 !C000B"
run_neg_batch "n5 !C000B" "n6 !C000B" "n7 !C000B" "n8 !C000B"
run_neg_batch "n9 !C000B" "n10 !C000B" "n11 !C000B" "n12 !C000B"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_constenforce: PASS negatives (const conversion/mutation diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_constenforce.expected ||
    { echo "ncc_cpp_constenforce: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_constenforce: native x64 PASS"
fi
echo "ncc_cpp_constenforce: PASS (const conversion/member enforcement)"
