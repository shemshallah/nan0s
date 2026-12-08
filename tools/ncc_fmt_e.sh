#!/bin/sh
# tools/ncc_fmt_e.sh - ABI64 phase 6: true binary64 %e/%E through ncc.
# Parses with strtod (unsuffixed literals are still float) and compares
# 17-digit, default, zero-precision and uppercase forms with Python.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccfmte.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_fmt_e_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_fmt_e: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 16 --steps 600000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_fmt_e.expected; then
  echo "ncc_fmt_e: PASS (binary64 %e/%E: 17 digits, DBL_MAX/MIN, subnormal, inf/nan)"
else
  echo "ncc_fmt_e: FAIL"; diff -u src/tests/ncc_fmt_e.expected "$T/got" | head -30
  tail -2 "$T/err"; exit 1
fi
