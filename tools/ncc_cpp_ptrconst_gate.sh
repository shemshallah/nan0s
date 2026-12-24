#!/bin/sh
# ncc_cpp_ptrconst_gate.sh - pointer-to-const receiver tracking for const
# member overload selection:
#  - ty_ptr is refactored through ty_ptr_q with a cached sign bit (2 =
#    pointed-to type is const); ty_ptr_const creates/caches pointer-to-const
#    types and ty_ptr_is_const tests the sign bit;
#  - p_ptr_suffix captures W_TCONST before consuming each '*' into
#    W_PTR_CONST and wraps the base type with ty_ptr_const, preserving
#    const across multi-level pointers (const A**, const A* const*, ...);
#  - address-of wraps const lvalues as pointer-to-const, unary dereference
#    propagates pointer pointee constness into W_LCONST, and arrow dispatch
#    sets W_MT_RCCONST from the pointer type so pxf_meth_ptr/typed method
#    lookup select const overloads (and reject non-const methods);
#  - new scratch words W_PTR_CONST/W_PTR_SIGN use 0xF0AF4-0xF0AF5.
# Positive covers const pointers via arrow/dereference, const and non-const
# pointer variables, const pointer-to-pointer, A* const, const objects,
# arrays, function parameters, overloaded pointer functions, casts,
# pointer-returning functions and virtual const/non-const overloads,
# matching clang++ and native x86-64.  Negatives cover !C0048 non-const
# methods reached through const pointer arrow/dereference/parameter/
# pointer-to-pointer/explicit member operator call, and !C0058 private const
# methods through a const pointer.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ptrconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ptrconst: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ptrconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ptrconst.expected || {
  echo "ncc_cpp_ptrconst: FAIL"; diff -u src/tests/ncc_cpp_ptrconst.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ptrconst: PASS positive (pointer-to-const receiver tracking)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ptrconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ptrconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ptrconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048" "n5 !C0048" "n6 !C0058"
for n in n1 n2 n3 n4 n5 n6; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ptrconst: PASS negatives (const pointer receiver diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_ptrconst.expected ||
    { echo "ncc_cpp_ptrconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ptrconst: native x64 PASS"
fi
echo "ncc_cpp_ptrconst: PASS (pointer-to-const receiver tracking)"
