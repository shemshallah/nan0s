#!/bin/sh
# ncc_cpp_localtype_gate.sh - block-scope local classes, unions and enums:
#  - p_decl accepts type-only block declarations (local class/union/enum
#    definition or forward declaration followed by ';');
#  - block-scope class/union tags create/reuse an exact current-scope
#    SK_TYPE via sym_find_type_local_exact, shadow outer/global tags and
#    never reuse the file-scope SK_TYPE slot;
#  - block-scope enum tags register an exact-scope SK_TYPE alias (T_INT,
#    size 4), local enumerators are fresh scoped SK_ENUM symbols (so inner
#    blocks shadow outer/global enumerators without overwriting values),
#    and sym_find_tok scope-checks SK_ENUM lexical lookup;
#  - local class method replay preserves the enclosing function emission
#    context (W_FUNCSYM/W_FUNCRET/W_FUNCARG/W_FSKIP/W_FENTRY/W_LOCALB/...)
#    and isolates parser/control state per active replay depth: saved
#    break/continue/switch/case/goto scalars and prefixed W_SCOPEPAR,
#    W_LOOPS, W_BRK_TAB, W_CNT_TAB, NCC_GOTOB and NCC_CASEB arrays in
#    depth frames at NCC_RSAVE, with per-depth snapshot/save buffers;
#  - replayed method scopes allocate fresh high scope ids (W_SCOPEHI) whose
#    function scope links to the class's enclosing block (W_RSV_ENSCOPE),
#    so enclosing-block typedefs/enums/static locals resolve at any nesting
#    depth while method-local typedefs/enums stay out of outer scopes;
#    sym_find_tok/sym_find_tok_cv allow static locals (SY_CLS=1) of the
#    immediate enclosing function (W_RSV_ENFUNC) but reject automatic locals;
#    injected class-name fallback in p_typespec/p_is_type resolves own class
#    spellings in local class method signatures/parameters/bodies.
# Positive covers local struct/class/union/enum definitions, methods,
# ctors/dtors, copy ctor, operator=/conversion operator, static/nested
# classes, nested typedef/using/enums, local inheritance, local class arrays,
# injected class-name parameters, method-local type/enum isolation, enclosing
# enum/typedef/static-local lookup, enum shadowing/scoping/array bounds/casts/
# switches, outer loop/switch/goto state preserved across method loops/switches/
# gotos, nested local class replay, two functions with same local names,
# clang++/g++ parity and native x86-64.  Negatives cover !C0006 leaked local
# class/enum tags and enum constants, !C0006 automatic-parameter/local capture,
# !C0058 private data/method/ctor access, !C0048 missing local method and
# !C0006 method-local typedef/enum leakage to outer or sibling scopes.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_localtype.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_localtype: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_localtype_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2500000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_localtype.expected || {
  echo "ncc_cpp_localtype: FAIL"; diff -u src/tests/ncc_cpp_localtype.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_localtype: PASS positive (block-scope local types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_localtype_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_localtype: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_localtype: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0006" "n2 !C0006" "n3 !C0006"
run_neg_batch "n4 !C0006" "n5 !C0006" "n6 !C0058"
run_neg_batch "n7 !C0058" "n8 !C0048" "n9 !C0006"
run_neg_batch "n10 !C0006" "n11 !C0006" "n12 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_localtype: PASS negatives (local type diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_localtype.expected ||
    { echo "ncc_cpp_localtype: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_localtype: native x64 PASS"
fi
echo "ncc_cpp_localtype: PASS (block-scope local types)"
