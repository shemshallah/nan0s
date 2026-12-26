#!/bin/sh
# ncc_cpp_clstype_gate.sh - class-scoped typedef aliases:
#  - class/struct/union bodies accept typedef declarations (scalar, pointer,
#    const-qualified, array, comma-list and class-type aliases) and create
#    fresh SK_MEMBER alias symbols marked in SY_USED (SY_USED_CTYPE
#    0x00400000) with owner class in SY_NP, access in SY_CLS and top-level
#    const in the const bit;
#  - class_type_lookup/ctype_search_rec search direct class aliases then the
#    base graph, direct aliases hide base aliases, ambiguous inherited aliases
#    report !C005B and inaccessible aliases report !C0058 via
#    effective_member_access/effective owner checks and friend/derived rules;
#  - p_typespec resolves block-scope typedefs, class-scoped aliases (using
#    W_CURTHIS/W_STRUCTID) and file-scope types in that order; p_is_type /
#    p_type_start_probe recognize qualified aliases and class-scope aliases
#    without consuming input; p_method_define exposes the class context while
#    parsing parameter types, out-of-line conversion operators parse their
#    return type in class scope, and qualified/unqualified functional casts,
#    C-style/static casts, sizeof and typeid probes resolve aliases.
# Positive covers local/global qualified aliases, class-body data/return/
# parameter/array/pointer aliases, inline and out-of-line methods,
# constructors, static data members, conversion operators, class-type aliases,
# casts/functional casts/sizeof, inherited aliases, alias hiding, global/local
# shadowing, private/protected/friend access, const propagation, clang++/g++
# parity and native x86-64.  Negatives cover !C0058 private/protected aliases
# outside and in derived/unrelated/private-inheritance contexts, !C0048
# missing aliases, !C005B ambiguous inherited aliases and !C000B const alias/
# pointer/pointee/member/qualified-const mutation.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_clstype.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_clstype: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_clstype_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_clstype.expected || {
  echo "ncc_cpp_clstype: FAIL"; diff -u src/tests/ncc_cpp_clstype.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_clstype: PASS positive (class-scoped typedef aliases)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_clstype_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_clstype: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_clstype: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058" "n4 !C0058"
run_neg_batch "n5 !C0048" "n6 !C005B" "n7 !C000B" "n8 !C000B"
run_neg_batch "n9 !C000B" "n10 !C000B" "n11 !C000B" "n12 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_clstype: PASS negatives (class-scoped typedef diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_clstype.expected ||
    { echo "ncc_cpp_clstype: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_clstype: native x64 PASS"
fi
echo "ncc_cpp_clstype: PASS (class-scoped typedef aliases)"
