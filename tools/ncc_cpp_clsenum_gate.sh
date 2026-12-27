#!/bin/sh
# ncc_cpp_clsenum_gate.sh - unscoped class-scoped enumerations:
#  - p_enum_spec detects direct class member context (W_CLS_MEMB and
#    W_STRUCTID), registers the enum tag as a class-scoped SK_MEMBER type
#    alias (SY_USED_CTYPE, owner SY_NP, access SY_CLS, type T_INT, size 4,
#    reusing an existing direct class alias) and creates fresh class-owned
#    SK_ENUM enumerator symbols (SY_NP=owner, SY_CLS=access, SY_AUX=value,
#    type T_INT, size 4); anonymous enums register only enumerators;
#    pss_mem_go skips the member semicolon when W_STRUCT_DECL marks the
#    enum declaration as type-only;
#  - sym_find_tok excludes class-owned SK_ENUM symbols (SY_NP != 0) from
#    lexical/global enum lookup so enum constants do not leak;
#  - cenum_find_direct/cenum_search_rec/class_enum_lookup/
#    class_enum_lookup_chain mirror class type alias lookup over the base
#    graph (direct hides base, ambiguity !C005B, effective access/friend/
#    nested/derived checks !C0058 through ctype_access_check) and walk
#    enclosing classes via TY_COUNT;
#  - pp_ident_var in class context resolves locals first, then class/enclosing
#    enum constants before namespace enum constants/class members/globals;
#    pp_qualified resolves Class[::Nested]::Enumerator before static method/
#    data lookup and emits an immediate int rvalue; p_cunary resolves
#    unqualified class enum constants in integral constant expressions and
#    p_cenum_qualified_const parses qualified Class[::Nested]::Enumerator
#    chains for array bounds, switch cases and global array bounds.
# Positive covers named/anonymous class enums, enum types as member/param/
# return types, dependent enumerator values, class member array bounds,
# static_assert, derived/protected/private access, three-level nested class
# qualification, qualified switch cases, global arrays bounded by class enum
# constants, class member default initializers, class enum shadowing global
# enum constants, global enum regression, clang++/g++ parity and native
# x86-64.  Negatives cover !C0058 private/protected class enum constants/types
# outside/derived/private-inherited, !C005B ambiguous inherited class enum
# constants/types, !C0048 missing class enum constants/types, !C0006 leaked
# unqualified class enum constant and !C0016 assignment to an enumerator.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_clsenum.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_clsenum: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_clsenum_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1500000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_clsenum.expected || {
  echo "ncc_cpp_clsenum: FAIL"; diff -u src/tests/ncc_cpp_clsenum.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_clsenum: PASS positive (class-scoped enumerations)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_clsenum_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_clsenum: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_clsenum: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058"
run_neg_batch "n4 !C005B" "n5 !C005B" "n6 !C0048"
run_neg_batch "n7 !C0048" "n8 !C0058" "n9 !C0006"
run_neg_batch "n10 !C005B" "n11 !C0058" "n12 !C0016"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_clsenum: PASS negatives (class enum diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_clsenum.expected ||
    { echo "ncc_cpp_clsenum: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_clsenum: native x64 PASS"
fi
echo "ncc_cpp_clsenum: PASS (class-scoped enumerations)"
