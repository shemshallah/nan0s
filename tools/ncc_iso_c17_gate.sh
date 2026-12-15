#!/bin/sh
# ncc_iso_c17_gate.sh - ISO C17 conformance slice beyond the C11 gate:
#  part A: lexical/language (hex floats, literal bases/suffixes, adjacent
#          string literals, bitfields, unions, nested designated inits,
#          compound literals, goto/switch/do/comma/ternary, function
#          pointers, qsort/bsearch, varargs, div/ldiv/lldiv, sizeof
#          non-evaluation, string/array sizeof, strto* + ERANGE)
#  part B: library breadth (strerror, memmove/memchr/strtok/strcspn/
#          strspn/strpbrk, snprintf/sscanf, setjmp/longjmp, signal,
#          localeconv, abs/labs/llabs, sizeof side-effect freedom)
# Each part is one C program compiled by ncc and run; expected output is
# generated from the same source with the host C compiler (integer-only
# output, so the oracle is portable).  Native x86-64 runs the same guest.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_iso_c17.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_iso_c17: FAIL ($*)" >&2; exit 1; }

for part in a b; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_iso_c17${part}_test.nas" \
    > "$T/$part.nan" 2> "$T/e" || { cat "$T/e" >&2; fail "assemble $part"; }
  "$CLI" --img "$T/$part.nan" --mem 128 --steps 900000000 --serial \
    > "$T/$part.out" 2> "$T/$part.err" || true
  sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/$part.out" > "$T/$part.got"
  cmp -s "$T/$part.got" "src/tests/ncc_iso_c17${part}.expected" || {
    echo "ncc_iso_c17: FAIL $part"; diff -u "src/tests/ncc_iso_c17${part}.expected" "$T/$part.got" | head -20
    tail -2 "$T/$part.err"; exit 1; }
  echo "ncc_iso_c17: PASS $part ($(wc -l < "$T/$part.got") line, exact)"
done

if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  for part in a b; do
    sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
      -v GUEST="$T/$part.nan" -v CARTS=/dev/null -v OUTB="$T/b" -v OUTG="$T/g" \
      > "$T/mk.log" 2>&1 || { cat "$T/mk.log"; fail "mkimg $part"; }
    cat "$T/b" "$T/g" > "$T/full.img"
    sz=$(wc -c < "$T/full.img"); rem=$((sz % 512))
    [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/full.img" 2>/dev/null
    sh tools/manifest_build.sh "$T/full.img" >/dev/null 2>&1
    truncate -s 1474560 "$T/floppy.img"
    dd if="$T/full.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
    timeout 120 qemu-system-x86_64 -m 512 \
      -drive format=raw,if=floppy,file="$T/floppy.img" \
      -drive format=raw,if=ide,file="$T/full.img" \
      -boot a -display none -serial file:"$T/$part.ser" -no-reboot >/dev/null 2>&1 || true
    sed 's/^SPEL//' "$T/$part.ser" | tr -d '\r' | sed '/^$/d' > "$T/$part.xgot"
    cmp -s "$T/$part.xgot" "src/tests/ncc_iso_c17${part}.expected" ||
      { echo "ncc_iso_c17: FAIL native $part"; cat -v "$T/$part.ser" | head -5; exit 1; }
    echo "ncc_iso_c17: native x64 PASS $part"
  done
fi
echo "ncc_iso_c17: PASS (C17 lexical/language/library, sizeof no-eval, strto* ERANGE)"
