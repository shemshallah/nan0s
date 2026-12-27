#!/bin/sh
# ncc_cpp_nestool_gate.sh - out-of-line nested constructors, destructors and
# conversion operators:
#  - class_tag_match_rhs now takes (r1=class type, r2=token word address) and
#    matches both global/lexical SK_TYPE tag symbols and nested-class
#    SK_MEMBER aliases marked SY_USED_CLSTAG (0x00800000) with SY_TYPE equal
#    to the class type; tokptr_is_str compares an arbitrary token pointer's
#    text against a string;
#  - pts_qual_alias_try, after resolving a qualified class-scoped type
#    segment and seeing another '::', peeks the following token (p_peek) and
#    stops at the qualified class-type prefix when the remaining suffix starts
#    an out-of-line nested destructor ('~'), conversion operator ('operator')
#    or constructor (identifier matching the current class tag), leaving '::'
#    for p_ctor_outofline;
#  - p_ctor_outofline constructor/destructor tag checks use
#    class_tag_match_rhs on W_DECLBASE instead of lexical/global SK_TYPE
#    lookup, so nested and top-level out-of-line constructors/destructors/
#    conversion operators (and nested base constructor initializers) resolve
#    the correct class type.
# Positive covers two-level and three-level out-of-line nested constructors
# (overloads, mem-initializers and bodies), destructors with side effects,
# conversion operators (const and non-const), out-of-line nested operator=,
# nested base/derived constructor initializers, out-of-line top-level special
# members, clang++/g++ parity and native x86-64.  Negatives cover !C0058
# private nested constructor call, !C0048 missing outer/intermediate/final
# nested tags for out-of-line constructors/destructors, !C0017 wrong nested
# destructor tag name, !C001E unqualified nested constructor definition and
# !C0029 constructor argument-count mismatch.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_nestool.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_nestool: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_nestool_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1500000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_nestool.expected || {
  echo "ncc_cpp_nestool: FAIL"; diff -u src/tests/ncc_cpp_nestool.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_nestool: PASS positive (out-of-line nested special members)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_nestool_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_nestool: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_nestool: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0048" "n3 !C0048"
run_neg_batch "n4 !C0017" "n5 !C001E" "n6 !C0029"
run_neg_batch "n7 !C0048" "n8 !C0048" "n9 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_nestool: PASS negatives (out-of-line nested diagnostic checks)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_nestool.expected ||
    { echo "ncc_cpp_nestool: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_nestool: native x64 PASS"
fi
echo "ncc_cpp_nestool: PASS (out-of-line nested special members)"
