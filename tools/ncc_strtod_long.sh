#!/bin/sh
# tools/ncc_strtod_long.sh - correctly rounded strtod for 20..40 digit inputs.
# Random decimal mantissas and exponents, including negative values and values
# near the normal/subnormal range; expected bits come from Python's strtod.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccstrtodlong.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_strtod_long_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_strtod_long: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 64 --steps 600000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_strtod_long.expected; then
  echo "ncc_strtod_long: PASS (120 decimal vectors, 20..40 digits)"
else
  echo "ncc_strtod_long: FAIL"; diff -u src/tests/ncc_strtod_long.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
