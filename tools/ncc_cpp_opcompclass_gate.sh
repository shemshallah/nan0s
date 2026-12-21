#!/bin/sh
# ncc_cpp_opcompclass_gate.sh - class-valued RHS operands for C++ compound
# assignment operators:
#  - class member/free compound assignment accepts arithmetic scalar or
#    class/struct RHS operands; RHS is stashed preserving stack order while
#    hidden-this/LHS pair stays on stack;
#  - member selected scalar params use op_scalar_conv_ok, class params use
#    op_free_arg_conv (by-value class one word, reference class pair widened
#    with base_conv_offset + emit_pair_add_offset, including derived-to-base
#    and multiple-inheritance offsets); call words from mt_words;
#  - free compound param1 accepts scalar/by-value/class-reference kinds
#    (stored in FOPARG[14]/offset [15]); reference class RHS widens to a pair
#    and adjusts base offset; reference-returning results remain lvalues;
#  - private inheritance rejects !C0058 in both member and free paths;
#    positive case also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opcompclass.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opcompclass: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opcompclass_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opcompclass.expected || {
  echo "ncc_cpp_opcompclass: FAIL"; diff -u src/tests/ncc_cpp_opcompclass.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opcompclass: PASS positive (class-valued compound-assignment RHS)"
for n in 1 2; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_opcompclass_n${n}_test.nas" > "$T/n${n}.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble n${n}"; }
  "$CLI" --img "$T/n${n}.nan" --mem 128 --steps 500000000 --serial > "$T/n${n}.out" 2> "$T/n${n}.err" || true
  grep -q '!C0058' "$T/n${n}.out" || {
    echo "ncc_cpp_opcompclass: FAIL negative private base n${n}"; cat -v "$T/n${n}.out" | head -3; exit 1; }
done
echo "ncc_cpp_opcompclass: PASS negative (private inheritance !C0058 in member/free)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_opcompclass.expected ||
    { echo "ncc_cpp_opcompclass: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opcompclass: native x64 PASS"
fi
echo "ncc_cpp_opcompclass: PASS (class-valued compound-assignment RHS)"
