#!/bin/sh
# ncc_cpp_enumalias_gate.sh - enum-name qualification through typedef/using aliases:
#  - p_typespec resets W_ALIAS_ETAG and records an SK_TYPE/SK_MEMBER symbol
#    carrying SY_USED_CENUM (enum tag or enum alias) via etag_record_sym for
#    unqualified and qualified enum type names; p_enum_spec publishes its
#    resolved tag symbol into W_ALIAS_ETAG at pes_done (including qualified
#    enum references);
#  - alias_mark_enum is called by p_using_alias_parse, pss_typedef_one,
#    pd_typedef and pde_typedef: when the alias SY_TYPE equals the recorded
#    enum source SY_TYPE (simple enum type, including const-qualified aliases;
#    pointers/arrays/functions/refs differ), it stores the source tag index+1
#    in SY_OFF and ORs SY_USED_CENUM (0x00200000) onto the alias symbol;
#  - p_array_suffix and p_func_type_from_params save/restore W_ALIAS_ETAG
#    (W_ALIAS_FSAVE) around nested declarators so comma typedef declarations
#    keep the base enum origin across pointer/array/function declarators;
#  - enum_tag_resolve follows SY_OFF alias chains to the actual enum tag and
#    enum_member_lookup resolves alias qualifiers; pp_qualified and
#    p_cenum_qualified_const already dispatch on SY_USED_CENUM and now work
#    for alias chains in runtime and constant expressions;
#  - new scratch W_ALIAS_ETAG/W_ALIAS_FSAVE live at 0xF093E/0xF093F.
# Positive covers global/class/local typedef and using aliases for unscoped
# and scoped enums, alias chains, mixed comma typedefs with pointer aliases,
# const-qualified aliases, underlying sizes, alias constant expressions
# (array bounds/switch cases), alias type variables/parameters and alias to
# out-of-line nested enum definitions, clang++/g++ parity and native x86-64.
# Negatives cover missing/wrong alias members in expression/constant
# contexts, pointer/array/function aliases used as enum qualifiers,
# unqualified scoped enumerator leaks through aliases, const-alias missing
# member and class-scoped alias wrong/missing member/leak cases.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_enumalias.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_enumalias: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_enumalias_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_enumalias.expected || {
  echo "ncc_cpp_enumalias: FAIL"; diff -u src/tests/ncc_cpp_enumalias.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_enumalias: PASS positive (enum alias qualification)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_enumalias_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_enumalias: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_enumalias: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C001F" "n3 !C0048"
run_neg_batch "n4 !C001F" "n5 !C0048" "n6 !C0048"
run_neg_batch "n7 !C0048" "n8 !C0006" "n9 !C0048"
run_neg_batch "n10 !C0048" "n11 !C0048" "n12 !C0006"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_enumalias: PASS negatives (enum alias diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_enumalias.expected ||
    { echo "ncc_cpp_enumalias: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_enumalias: native x64 PASS"
fi
echo "ncc_cpp_enumalias: PASS (enum alias qualification)"
