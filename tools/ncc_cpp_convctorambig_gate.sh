#!/bin/sh
# ncc_cpp_convctorambig_gate.sh - conversion-operator vs converting-constructor
# ambiguity resolution:
#  - conv_path_guard probes implicit conversion-operator results (read-only
#    try_user_conv_op probe mode skips explicit operators, records scan
#    fallbacks and ranks value results as prvalues for rvalue references) and
#    implicit converting constructors (sym_ctor_lookup_typed probe mode skips
#    explicit constructors) without emitting IR or diagnostics;
#  - both implicit paths viable report !C0061 before access checks (private
#    operator/constructor still participate), explicit operator + implicit
#    constructor selects the constructor, implicit operator + explicit
#    constructor selects the operator, both explicit report !C005D;
#  - guard integrated at copy/ref initialization, assignment, call arguments,
#    converting-constructor reference arguments and reference returns;
#  - direct-initialization casts to class type prefer constructors (including
#    explicit ones) over conversion operators; forward-declared tags reuse
#    their type id when completed and out-of-line definitions inherit the
#    prototype explicit marker;
#  - probe flags suppress access/ambiguity diagnostics only during read-only
#    probing; scalar conversion operators keep their normal path;
#  - positive cases include out-of-line explicit marker inheritance, inline
#    conversion ops (via scalar), copy/ref/rvalue-ref init, assignment, call
#    and constructor reference arguments, return conversion, direct and
#    static casts, plus native x86-64; negatives cover !C0061 in copy/ref/
#    assignment/call/constructor-reference/rvalue-ref and private-operator/
#    private-ctor ambiguity, !C005D for both-explicit implicit contexts, and
#    !C0058 for a lone private conversion operator.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_convctorambig.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_convctorambig: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_convctorambig_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_convctorambig.expected || {
  echo "ncc_cpp_convctorambig: FAIL"; diff -u src/tests/ncc_cpp_convctorambig.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_convctorambig: PASS positive (conversion-operator/converting-constructor selection)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_convctorambig_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_convctorambig: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_convctorambig: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0061" "n2 !C0061" "n3 !C0061" "n4 !C0061"
run_neg_batch "n5 !C0061" "n6 !C0061" "n7 !C005D" "n8 !C005D"
run_neg_batch "n9 !C0061" "n10 !C0061" "n11 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_convctorambig: PASS negatives (ambiguous/explicit/private diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_convctorambig.expected ||
    { echo "ncc_cpp_convctorambig: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_convctorambig: native x64 PASS"
fi
echo "ncc_cpp_convctorambig: PASS (conversion-operator/converting-constructor ambiguity)"
