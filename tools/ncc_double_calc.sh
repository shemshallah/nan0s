#!/bin/sh
# tools/ncc_double_calc.sh - ABI64 phase 3 double-float arithmetic gate.
# Exercises the (hi,lo) correction through add/sub/mul/div and pair compare.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccdoublecalc.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_double_calc_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_double_calc: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_double_calc.expected; then
  echo "ncc_double_calc: PASS (double-float add/sub/mul/div, pair compare)"
else
  echo "ncc_double_calc: FAIL"; diff -u src/tests/ncc_double_calc.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
