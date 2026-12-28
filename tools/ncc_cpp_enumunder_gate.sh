#!/bin/sh
# ncc_cpp_enumunder_gate.sh - fixed enum underlying types and ': type'
# forward/definition declarations:
#  - p_enum_spec parses optional `: type` after the enum tag (or for anonymous
#    enums) via p_typespec, validates TY_INT/TY_LL/TY_BOOL integral kinds
#    (!C0017 otherwise), stores the underlying type/size on the enum tag
#    (SY_TYPE/SY_SIZE) and returns it through W_ENUM_RET;
#  - existing enum tags preserve their underlying type across elaborated
#    references; redeclarations/definitions/forwards (explicit `: type` or
#    implicit default int) must match the existing tag underlying type;
#  - exact-scope/global tag lookup and outer-scope enum-tag lookup keep
#    SY_TYPE in W_ENUM_RET, and qualified elaborated `enum Outer::E` loads
#    the tag's underlying type; enum variables/arrays/sizeof/class members
#    and anonymous fixed-underlying enums use that type;
#  - new scratch W_ENUM_RET/W_ENUM_UNDER/W_ENUM_OLD/W_ENUM_HASUNDER live in
#    the kdata window at 0xF0939..0xF093C.
# Positive covers scoped/unscoped/long long/bool/unsigned/signed underlying
# types, negative values, forward scoped/unscoped fixed-underlying
# declarations and definitions, anonymous fixed-underlying enums, class and
# local enums with underlying types, member layout/sizeof, qualified
# elaborated references, typedef-named underlying types, enum constants in
# dependent initializers, global variables/arrays, clang++/g++ parity and
# native x86-64.  Negatives cover !C0017 float/double/pointer/struct/void
# underlying types, mismatched scoped/unscoped forward and definition
# redeclarations (explicit and implicit default underlying), local and
# class-member enum redeclaration mismatches.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_enumunder.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_enumunder: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_enumunder_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_enumunder.expected || {
  echo "ncc_cpp_enumunder: FAIL"; diff -u src/tests/ncc_cpp_enumunder.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_enumunder: PASS positive (enum underlying types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_enumunder_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_enumunder: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_enumunder: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0017" "n2 !C0017" "n3 !C0017"
run_neg_batch "n4 !C0017" "n5 !C0017" "n6 !C0017"
run_neg_batch "n7 !C0017" "n8 !C0017" "n9 !C0017"
run_neg_batch "n10 !C0017" "n11 !C0017" "n12 !C0017"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_enumunder: PASS negatives (enum underlying diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_enumunder.expected ||
    { echo "ncc_cpp_enumunder: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_enumunder: native x64 PASS"
fi
echo "ncc_cpp_enumunder: PASS (enum underlying types)"
