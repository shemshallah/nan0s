#!/bin/sh
# tools/ncc_double_parse.sh - ABI64 phase 6g: strtod through ncc.
# Compiles a C program that parses 14 decimal strings and prints the exact
# binary64 bits through a union; compares them with Python's strtod.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccdoubleparse.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_double_parse_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_double_parse: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_double_parse.expected; then
  echo "ncc_double_parse: PASS (strtod bits: subnormals, DBL_MIN/MAX, 17 digits)"
else
  echo "ncc_double_parse: FAIL"; diff -u src/tests/ncc_double_parse.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
