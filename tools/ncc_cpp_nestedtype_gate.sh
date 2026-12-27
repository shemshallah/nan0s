#!/bin/sh
# ncc_cpp_nestedtype_gate.sh - nested class declarations and enclosing-scope lookup:
#  - nested struct/class tags are registered as class-scoped type aliases owned
#    by the enclosing class type (SY_USED_CTYPE|SY_USED_CLSTAG, SY_NP owner,
#    SY_CLS access) instead of leaking to lexical/global SK_TYPE scope or being
#    added as anonymous members; forward declarations and later definitions
#    share the same nested type entry;
#  - struct/union TY_COUNT stores the enclosing class link; unqualified type
#    lookup (p_typespec, p_is_type, functional casts) and first-name qualifier
#    resolution walk class/enclosing scopes (class_type_lookup_chain /
#    class_type_find_raw_chain / qual_first_sym_*);
#  - qualified type parsing (class_qual_type_probe, pts_qual_alias_try) and
#    qualified expressions (pp_qualified) follow chained A::B::C names and
#    chained static member/method/functional-cast uses;
#  - nested classes have enclosing-class access rights (class_is_enclosed_by
#    in ctype_access_check), inherited nested-type lookup/ambiguity, and
#    unqualified/qualified nested base classes and explicit base
#    mem-initializers (pss_base_plain, ctor_base_init_head,
#    ctor_item_base_index, ctor_base_name_skip);
#  - inline nested methods/ctors/dtors/operator=/conversion operators defer to
#    their own class completion via per-depth deferred-method buffers
#    (NCC_DEFER/NCC_DEFER1.., NCC_DEFSAVE, W_DEFER_BASEP/W_DEFER_STK), so
#    nested members/methods declared later are visible; out-of-line nested
#    method/static-member definitions resolve chained qualifiers (pde_name);
#  - zero-member nested tables avoid mem_rev underflow; nested down-arena
#    member tables publish incrementally while the class is open;
#  - new class/nested/defer scratch words live in the 0xF0000..0xF0FFF kdata
#    window (0xF0920..0xF0930) so direct #W_* references do not alias low
#    image words.
# Positive covers nested class definitions/forward declarations, outer private
# aliases used from nested classes, members declared later, cross-method
# calls, inline ctor/dtor/operator=/conversion, nested base classes with
# explicit base mem-initializers, nested-member objects, chained qualified
# types/expressions/static calls, out-of-line nested methods/static data,
# access/shadowing, two outer classes with same nested name, derived outer
# unqualified nested lookup, sizeof/parameters, clang++/g++ parity and native
# x86-64.  Negatives cover !C0058 private/protected nested types
# outside/derived/unrelated/as-base/private-inherited, !C005B ambiguous
# inherited nested types, !C0048 missing nested type/out-of-line nested
# class/static member, !C001E/!C0006 leaked unqualified nested type names,
# !C0017 nested tag conflicting with a non-class alias.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_nestedtype.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_nestedtype: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_nestedtype_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_nestedtype.expected || {
  echo "ncc_cpp_nestedtype: FAIL"; diff -u src/tests/ncc_cpp_nestedtype.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_nestedtype: PASS positive (nested class types/enclosing lookup)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_nestedtype_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_nestedtype: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_nestedtype: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058"
run_neg_batch "n4 !C005B" "n5 !C0048" "n6 !C001E"
run_neg_batch "n7 !C0048" "n8 !C0048" "n9 !C0058"
run_neg_batch "n10 !C0017" "n11 !C0006" "n12 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_nestedtype: PASS negatives (nested class diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_nestedtype.expected ||
    { echo "ncc_cpp_nestedtype: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_nestedtype: native x64 PASS"
fi
echo "ncc_cpp_nestedtype: PASS (nested class types/enclosing lookup)"
