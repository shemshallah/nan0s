#!/bin/sh
# tools/ncc_literal.sh - unsuffixed C floating literals are binary64.
# f/F stays binary32; static and automatic initializers both keep 17 digits.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccliteral.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_literal_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_literal: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 32 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_literal.expected; then
  echo "ncc_literal: PASS (unsuffixed double vs f-suffixed float)"
else
  echo "ncc_literal: FAIL"; diff -u src/tests/ncc_literal.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
