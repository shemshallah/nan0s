#!/bin/sh
# ncc_cpp_convbase_gate.sh - C++ conversion-operator class results chaining to
# a base class target:
#  - ty_match_score accepts derived class objects for base class value
#    parameters (slicing rank 50) so class conversion-operator results can
#    score against base parameters;
#  - ty_convop_score scans conversion operators over the current type table
#    (W_TYPEN snapshot), including class/union result types, while skipping
#    reference result types in its reference pass;
#  - try_user_conv_op scans class/union results with a one-user-conversion
#    depth guard, allows reference-to-class and class targets to chain
#    operators returning the target base, a derived class, or a derived
#    reference; emission checks base access (!C0058), adjusts address pairs
#    with base_conv_offset/emit_pair_add_offset, registers derived value
#    temporaries, and reduces pair results to one-word class addresses for
#    by-value parameters;
#  - op_free_arg_conv probes class operands against the reference target type
#    so operator candidates accept derived-class conversion-operator results;
#    ties between derived conversion operators report !C0061;
#  - positive case covers local/const reference initialization, mutation
#    through a bound base reference, free/member/by-value operator arguments,
#    value- and reference-returning conversion operators, and runs on native
#    x86-64; negatives cover private base inheritance (!C0058) and ambiguous
#    derived conversion-operator results (!C0061).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_convbase.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_convbase: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convbase_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_convbase.expected || {
  echo "ncc_cpp_convbase: FAIL"; diff -u src/tests/ncc_cpp_convbase.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_convbase: PASS positive (conversion-operator class result chaining)"
for n in n1 n2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_convbase_${n}_test.nas" > "$T/$n.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  if [ "$n" = n1 ]; then pat='!C0058'; else pat='!C0061'; fi
  grep -q "$pat" "$T/$n.out" || {
    echo "ncc_cpp_convbase: FAIL negative $n"; cat -v "$T/$n.out" | head -3; exit 1; }
done
echo "ncc_cpp_convbase: PASS negatives (private base !C0058, ambiguous derived results !C0061)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_convbase.expected ||
    { echo "ncc_cpp_convbase: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_convbase: native x64 PASS"
fi
echo "ncc_cpp_convbase: PASS (conversion-operator class result chaining)"
