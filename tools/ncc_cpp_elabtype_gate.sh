#!/bin/sh
# ncc_cpp_elabtype_gate.sh - qualified elaborated-type-specifiers and
# out-of-line nested class/union definitions:
#  - p_struct_spec detects class-key + qualified name (`struct/class/union
#    Outer[::...]::Inner`), resolves it with pts_qual_alias_try (access !C0058,
#    ambiguity !C005B, missing !C0048) and validates the final alias carries
#    SY_USED_CLSTAG plus a class/union kind matching the class-key (!C0017);
#  - a reference returns the existing type id without flagging
#    W_STRUCT_DECL, restoring the caller's W_STRUCTID/W_CLS_MEMB;
#  - a following ':' or '{' is an out-of-line nested definition: the resolved
#    type id, nested alias symbol (for tag size publication) and owner class
#    (W_CLS_PARENT) are fed through the normal base/member/defer parse so the
#    forward-declared nested type becomes complete; qual_name_def_ahead uses
#    a dedicated NCC_QC_SAVE snapshot and W_CT_NOACC suppresses class type
#    access checks only during the definition header lookup so private/
#    protected nested classes can be defined out-of-line like clang++/g++;
#  - p_enum_spec detects `enum Outer::E`, resolves the qualified class alias
#    and requires the new SY_USED_CENUM bit (0x00200000, set alongside
#    SY_USED_CTYPE on class enum tags), returning T_INT; non-enum aliases are
#    rejected !C0017;
#  - pss_friend_decl accepts qualified `friend class/struct/union Outer::X;`
#    declarations, validating the qualified class tag and registering the
#    final name for friend lookup;
#  - ctype_access_check honors W_CT_NOACC during definition header lookup;
#    new scratch W_CT_NOACC lives in the kdata window at 0xF0936.
# Positive covers qualified struct/class/union/enum elaborated uses in
# variables/pointers/parameters/returns/casts/sizeof/new/delete/arrays/
# typedef/const-ref, local qualified nested types, private outer nested type
# in nested class member declarations, inherited nested/enum qualification,
# public/private/class-key/union/base-clause/two-level/out-of-line nested
# definitions, forward pointer before definition, out-of-line methods,
# nested deferred inline methods and loops, qualified friend declaration
# parsing, clang++/g++ parity and native x86-64.  Negatives cover !C0048
# missing outer/final/enum qualifiers, !C0058 private nested class/enum and
# private intermediate qualifier, !C005B ambiguous inherited nested type,
# !C0017 class-key/union/enum/typedef kind mismatches and out-of-line
# definition kind mismatch.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_elabtype.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_elabtype: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_elabtype_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_elabtype.expected || {
  echo "ncc_cpp_elabtype: FAIL"; diff -u src/tests/ncc_cpp_elabtype.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_elabtype: PASS positive (qualified elaborated types)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_elabtype_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_elabtype: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_elabtype: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048"
run_neg_batch "n4 !C0058" "n5 !C0058" "n6 !C0058"
run_neg_batch "n7 !C005B" "n8 !C0017" "n9 !C0017"
run_neg_batch "n10 !C0017" "n11 !C0017" "n12 !C0017"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_elabtype: PASS negatives (qualified elaborated diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_elabtype.expected ||
    { echo "ncc_cpp_elabtype: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_elabtype: native x64 PASS"
fi
echo "ncc_cpp_elabtype: PASS (qualified elaborated types)"
