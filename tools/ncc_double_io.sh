#!/bin/sh
# tools/ncc_double_io.sh - ABI64 phase 4 double I/O gate.
# scanf %lf writes an 8-byte pair; wcstod/wcstold return T_DOUBLE;
# plain %f keeps storing a 4-byte float.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccdoubleio.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_double_io_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_double_io: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_double_io.expected; then
  echo "ncc_double_io: PASS (%lf pair store, wcstod/wcstold T_DOUBLE, %f float)"
else
  echo "ncc_double_io: FAIL"; diff -u src/tests/ncc_double_io.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
