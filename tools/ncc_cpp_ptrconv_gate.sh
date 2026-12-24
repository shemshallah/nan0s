#!/bin/sh
# ncc_cpp_ptrconv_gate.sh - pointer conversion operators in built-in operators:
#  - px_op_convert_class keeps its scalar conversion-operator scan, then
#    probes declared pointer result types from NCC_CVRES (value operator<T*>
#    and reference operator<T*&>); scalar results keep precedence when both
#    categories are declared, explicit operators are skipped, and distinct
#    implicit pointer results report !C0061;
#  - px_op_convert_class_ptr is a pointer-only entry for contexts requiring a
#    built-in pointer operand; p_binop requests it when the other operand is
#    already a pointer and falls back to the generic helper when no pointer
#    conversion applies (so scalar index conversions still work);
#  - unary * falls back from member operator* to a pointer conversion; class
#    subscripting with no viable member operator[] restores the token, saves
#    the index category/temp, converts the receiver to a pointer, reloads the
#    index and reuses the pair-aware BIN_ADD binary path to produce a far
#    lvalue of the pointee type;
#  - supports pointer arithmetic on either side, dereference, subscript read/
#    write, difference, comparisons, reference-returning pointer conversions,
#    inherited/multiple-inheritance conversion operators, temporaries, globals
#    and class index conversions; native x86-64 too.  Negatives cover !C0045
#    for explicit-only/missing pointer conversions and scalar-only classes,
#    !C0058 for private pointer operators, !C0061 for ambiguous pointer result
#    operators, and !C0044 for explicit-only dereference.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ptrconv.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ptrconv: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ptrconv_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ptrconv.expected || {
  echo "ncc_cpp_ptrconv: FAIL"; diff -u src/tests/ncc_cpp_ptrconv.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ptrconv: PASS positive (pointer conversion operators in built-in operators)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ptrconv_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ptrconv: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ptrconv: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0045" "n2 !C0058" "n3 !C0061" "n4 !C0061"
run_neg_batch "n5 !C0045" "n6 !C0044" "n7 !C0058" "n8 !C0045"
for n in n1 n2 n3 n4 n5 n6 n7 n8; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ptrconv: PASS negatives (explicit/private/ambiguous/missing pointer conversion diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_ptrconv.expected ||
    { echo "ncc_cpp_ptrconv: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ptrconv: native x64 PASS"
fi
echo "ncc_cpp_ptrconv: PASS (pointer conversion operators in built-in operators)"
