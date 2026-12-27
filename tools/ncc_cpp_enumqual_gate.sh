#!/bin/sh
# ncc_cpp_enumqual_gate.sh - scoped enumerations and enum-name qualification:
#  - p_enum_spec parses `enum class` / `enum struct` (W_ENUM_SCOPED), requires
#    a tag identifier, and registers enum tags with SY_USED_CENUM (0x00200000)
#    plus SY_USED_ESCP (0x00100000) for scoped enums; class-scoped tags stay
#    SK_MEMBER aliases (CTYPE|CENUM|ESCP, owner/access), while block and file
#    enum tags use exact-scope SK_TYPE aliases (global enum tags are now
#    registered and scoped/global enum elaborated references resolve outer/
#    global tags without creating local shadows);
#  - every enumerator stores its enum tag backlink (tag symbol index + 1) in
#    SY_OFF and the scoped marker in SY_USED; scoped enumerators are fresh
#    symbols, while file-scope unscoped enumerators keep sym_get_cur reuse;
#    sym_find_tok and cenum_find_direct skip scoped enumerators so they never
#    appear unqualified or through the enclosing class;
#  - enum_member_lookup resolves a member name against one enum tag via the
#    SY_OFF backlink; p_cenum_qualified_const parses both
#    Class[::Nested]::Enumerator and Enum::Enumerator (including intermediate
#    enum tag qualifiers) for constant expressions, and pp_qualified/
#    ppq_enum_member emit immediate values for runtime Enum::Member
#    expressions while preserving class functional-cast and static-member
#    paths;
#  - p_cunary falls back to the current enum tag (W_ENUM_TAG) so earlier
#    enumerators of a scoped enum are visible unqualified in later enumerator
#    initializers (`enum class E { A=1, B=A+2 }`), with W_ENUM_TAG reset at
#    enum completion so nothing leaks;
#  - new scratch W_ENUM_TAG/W_ENUM_SCOPED live in the kdata window at
#    0xF0937/0xF0938.
# Positive covers unscoped global/local/class enum-name qualification,
# scoped enum class/struct, forward scoped enum declaration and definition,
# dependent enumerator initializers, same enumerator names across enums,
# class-scoped/public/private scoped enums, inherited/nested/three-level
# qualified constants, enum qualification in runtime expressions/constant
# expressions/array bounds/switch cases/static_cast/global variables,
# unscoped class constants and legacy Outer::A lookup, clang++/g++ parity and
# native x86-64.  Negatives cover !C0006 unqualified scoped enumerator leaks,
# !C0048 missing or wrong-enum members and scoped class constant via Outer::A,
# !C0058 private and protected inherited scoped enums, !C001F missing/wrong
# members in constant expressions, !C0017 anonymous scoped enum and !C005B
# ambiguous inherited scoped enums.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_enumqual.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_enumqual: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_enumqual_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_enumqual.expected || {
  echo "ncc_cpp_enumqual: FAIL"; diff -u src/tests/ncc_cpp_enumqual.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_enumqual: PASS positive (scoped enums and enum qualification)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_enumqual_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_enumqual: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_enumqual: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0006" "n2 !C0006" "n3 !C0048"
run_neg_batch "n4 !C0058" "n5 !C0048" "n6 !C001F"
run_neg_batch "n7 !C0048" "n8 !C0048" "n9 !C001F"
run_neg_batch "n10 !C0017" "n11 !C0058" "n12 !C005B"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_enumqual: PASS negatives (scoped enum and qualification diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_enumqual.expected ||
    { echo "ncc_cpp_enumqual: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_enumqual: native x64 PASS"
fi
echo "ncc_cpp_enumqual: PASS (scoped enums and enum qualification)"
