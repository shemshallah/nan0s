#!/bin/sh
# ncc_cpp_outenum_gate.sh - out-of-line nested enum definitions:
#  - p_enum_spec routes `enum class/struct` through the qualified-name check;
#    qualified enum names resolve via pts_qual_alias_try and, when followed
#    by ':' or '{' (or scoped syntax), enter the normal enum-body path as an
#    out-of-line definition; non-definition `enum Outer::E e` references keep
#    returning the tag's underlying type;
#  - qual_name_def_ahead + W_CT_NOACC bypass namespace access checks only
#    during definition header resolution so private nested enums can be
#    defined out of line while ordinary references still report !C0058;
#  - the inherited tag must carry CENUM and its scoped flag (SY_USED_ESCP)
#    must match the enum/enum-class syntax (!C0017), and the existing tag's
#    underlying type must match the optional ': type' (or implicit default
#    int) via W_ENUM_OLD;
#  - the definition adopts the tag owner (SY_NP) into the p_enum_spec owner
#    slot, tag access (SY_CLS) into W_ACCESS (saved/restored through
#    W_ENUM_SAVEACC), tag SY_TYPE into W_ENUM_RET, tag index+1 into
#    W_ENUM_TAG and W_ENUM_OLD=1, then parses enumerators as class-owned
#    scoped/unscoped constants; new scratch W_ENUM_SAVEACC lives at 0xF093D.
# Positive covers unscoped/scoped/enum-struct/private/friend/two-level/
# default-int-forward/dependent-initializer out-of-line nested enum
# definitions, class-owned constant lookup, underlying widths and sizes,
# access checks inside class/friend, global arrays, clang++/g++ parity and
# native x86-64.  Negatives cover !C0048 missing/inaccessible/wrong-level
# tags, !C0017 scopedness mismatch, underlying-type mismatch, omitted
# repeated underlying type, invalid out-of-line underlying type and !C0058
# private enum type/constants accessed outside.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_outenum.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_outenum: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_outenum_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_outenum.expected || {
  echo "ncc_cpp_outenum: FAIL"; diff -u src/tests/ncc_cpp_outenum.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_outenum: PASS positive (out-of-line nested enums)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_outenum_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_outenum: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_outenum: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0017"
run_neg_batch "n4 !C0017" "n5 !C0017" "n6 !C0017"
run_neg_batch "n7 !C0058" "n8 !C0058" "n9 !C0058"
run_neg_batch "n10 !C0048" "n11 !C0048" "n12 !C0017"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_outenum: PASS negatives (out-of-line nested enum diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_outenum.expected ||
    { echo "ncc_cpp_outenum: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_outenum: native x64 PASS"
fi
echo "ncc_cpp_outenum: PASS (out-of-line nested enums)"
