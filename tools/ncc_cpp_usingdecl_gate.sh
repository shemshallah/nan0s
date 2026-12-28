#!/bin/sh
# ncc_cpp_usingdecl_gate.sh - class-scope using-declarations:
#  - pss_mem_l recognizes `using Base::member;` (simple or qualified base
#    path, including nested-class components); pss_using_decl checks that the
#    named class is a distinct base of the current class and installs a
#    fresh SK_USING symbol record (kind 9) carrying owner SY_NP, using access
#    SY_CLS, and raw member name;
#  - target resolution probes nested types/typedefs/using aliases/enum tags
#    (class_type_lookup), class-owned unscoped enumerators
#    (class_enum_lookup), data/static members (member_search) and member
#    functions (mt_search), checking accessibility in the derived class
#    context; nested type aliases are materialized as fresh SK_MEMBER aliases
#    owned by the derived class (enum tags chain SY_OFF backlinks) and
#    unscoped enumerators as fresh SK_ENUM symbols with the same value;
#  - data-member using records store target type/offset/flags (adding the
#    derived-to-base subobject offset for non-static fields), const bit and
#    target symbol; using_member_in_class resolves them inside member_search
#    with using-declaration access, and direct/using members hide base
#    members; static/bitfield/const flags are preserved;
#  - method using records store the target declaring class; mt_search
#    redirects the mangled overload search token to that class, applies using
#    access, records W_MT_SCAN for this adjustment, and lets
#    sym_method_lookup_typed select overloads; mf_find_addr redirects
#    &Class::member address lookups using target class and using access;
#  - access_check_level centralizes effective-access checks (including
#    CV_PROBE/CTL_PROBE bypasses); class field/static/function-pointer member
#    symbols are allocated freshly with sym_new_cur so same-named members in
#    different classes keep independent metadata;
#  - new scratch W_MS_SYM 0xF0947 and W_USE_OWNER..W_MFT_UCLS 0xF0948..0xF094F.
# Positive covers public/protected/private access re-export and restriction,
# private-inheritance re-export, qualified/nested base paths, typedef base
# aliases, multiple-base field/method disambiguation and non-primary offsets,
# inherited using chains, static fields/methods, overloaded/const/ref/virtual
# methods, member-pointer address through using, nested types/aliases/enum
# tags/enumerators, constant expressions, clang++/g++ parity and native
# x86-64.  Negatives cover !C0058 private target members/types/enumerators,
# private/protected using-section and member-pointer access failures,
# !C0048 missing/non-base/self targets, wrong enum members and const-receiver
# method calls, !C005B ambiguous target base members, and !C000B const field
# mutation through using.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_usingdecl.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_usingdecl: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_usingdecl_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_usingdecl.expected || {
  echo "ncc_cpp_usingdecl: FAIL"; diff -u src/tests/ncc_cpp_usingdecl.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_usingdecl: PASS positive (class-scope using-declarations)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_usingdecl_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_usingdecl: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_usingdecl: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C0058" "n3 !C0058" "n4 !C0058"
run_neg_batch "n5 !C0048" "n6 !C0048" "n7 !C0048" "n8 !C0058"
run_neg_batch "n9 !C0058" "n10 !C0058" "n11 !C0058" "n12 !C000B"
run_neg_batch "n13 !C0048" "n14 !C005B" "n15 !C0058" "n16 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13 n14 n15 n16; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_usingdecl: PASS negatives (using-declaration diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_usingdecl.expected ||
    { echo "ncc_cpp_usingdecl: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_usingdecl: native x64 PASS"
fi
echo "ncc_cpp_usingdecl: PASS (class-scope using-declarations)"
