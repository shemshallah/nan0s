#!/bin/sh
# ncc_cpp_refslot_gate.sh - runtime pointer-slot temporary lifetime extension:
#  - temp_register_runtime now also chooses the global pointer-slot path
#    (mode 3) while parsing static-local reference initializers
#    (W_REF_STATIC), so struct-returning call results and class-valued
#    conversion-operator results survive function return;
#  - ref_ext_global_temp now handles mode-3 records as well as mode-1 global
#    objects: it pops the record and registers a global teardown entry with
#    gdst_register, using mode 1 for explicit destructors (slot + dtor symbol)
#    or mode 2 for implicit member/base destruction (slot + class type), with
#    guard 0 for file-scope refs and the static guard for static-local refs;
#  - NCC_GDST entries grow to 7 words (mode and class type added) and
#    gdst_register accepts r6=mode/r7=type; gdst_emit_teardown dispatches
#    mode 0 fixed-base arrays, mode 1 pointer-slot explicit destructors
#    (loads the object pointer from the global slot), and mode 2 implicit
#    destructors through DI mode 5 + emit_dtors_at_this;
#  - new scratch words W_GDST_MODE/TYPE/R6/R7/DIA/DIM/DID occupy
#    0xF0AE7-0xF0AED.
# Positive covers global/static references to struct-returning calls and
# conversion-operator class results (explicit and implicit destructors,
# lvalue and rvalue references), mixed direct and pointer-slot destructor
# ordering, multiple pointer-slot references, conditional static
# initialization, host clang++ parity and native x86-64.  Negatives cover
# !C0054 non-const lvalue references to returned/converted temporaries,
# !C005D explicit conversion operators and !C0058 private conversion
# operators in global/static contexts.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_refslot.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_refslot: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_refslot_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_refslot.expected || {
  echo "ncc_cpp_refslot: FAIL"; diff -u src/tests/ncc_cpp_refslot.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_refslot: PASS positive (runtime pointer-slot reference lifetime)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_refslot_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_refslot: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_refslot: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0054" "n2 !C0054" "n3 !C0054" "n4 !C0054"
run_neg_batch "n5 !C005D" "n6 !C005D" "n7 !C0058" "n8 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_refslot: PASS negatives (returned/converted reference diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_refslot.expected ||
    { echo "ncc_cpp_refslot: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_refslot: native x64 PASS"
fi
echo "ncc_cpp_refslot: PASS (runtime pointer-slot reference lifetime)"
