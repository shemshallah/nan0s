#!/bin/sh
# ncc_cpp_tmplife_gate.sh - local reference temporary lifetime extension:
#  - p_block/p_stmt propagate a direct-block statement marker
#    (W_STMT_DIRECT/W_DECL_DIRECT), cleared in p_for and p_func, so only
#    direct compound-block local reference declarations extend temporaries;
#  - p_ref_init_value saves W_TMPN before the initializer and, for an auto
#    local reference in a direct block declaration, pops the last pending
#    temporary record, copies its 6-word NCC_TEMPS entry into NCC_XTEMPS
#    (max 128), and appends a count-0 cleanup sentinel [xtemp index, 0, 0]
#    to NCC_CLEAN so destruction is ordered with local object cleanups;
#  - emit_cleanups recognizes count-0 sentinels, copies the referenced
#    XTEMPS record into NCC_TEMPS[0], sets W_TMPN=1 and calls temp_flush so
#    all guarded explicit/implicit destructor paths are reused at block exit
#    and early return;
#  - positive covers functional-cast temporaries, class-returning calls
#    (pointer-slot mode 2), value conversion-operator class results,
#    implicit member destructor traversal, rvalue-reference extension,
#    multiple refs/local ordering, nested blocks, loop iteration guard reuse,
#    early-return cleanup, lvalue references and non-extended function
#    argument temporaries; negative checks uninitialized reference still
#    rejects !C0057; also runs on native x86-64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_tmplife.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_tmplife: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_tmplife_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_tmplife.expected || {
  echo "ncc_cpp_tmplife: FAIL"; diff -u src/tests/ncc_cpp_tmplife.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_tmplife: PASS positive (reference temporary lifetime extension)"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_tmplife_n1_test.nas > "$T/n1.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble n1"; }
"$CLI" --img "$T/n1.nan" --mem 128 --steps 500000000 --serial > "$T/n1.out" 2> "$T/n1.err" || true
grep -q '!C0057' "$T/n1.out" || {
  echo "ncc_cpp_tmplife: FAIL negative uninitialized reference"; cat -v "$T/n1.out" | head -3; exit 1; }
echo "ncc_cpp_tmplife: PASS negative (uninitialized reference !C0057)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_tmplife.expected ||
    { echo "ncc_cpp_tmplife: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_tmplife: native x64 PASS"
fi
echo "ncc_cpp_tmplife: PASS (reference temporary lifetime extension)"
