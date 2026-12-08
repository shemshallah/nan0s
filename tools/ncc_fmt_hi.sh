#!/bin/sh
# tools/ncc_fmt_hi.sh - exact binary64 %e/%g above 18 significant digits.
# Reuses the exact %f decimal expansion; checks up to 1074 digits, DBL_MAX/MIN
# and the minimum subnormal against Python's correctly rounded output.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccfmthi.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_fmt_hi_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_fmt_hi: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 64 --steps 600000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_fmt_hi.expected; then
  echo "ncc_fmt_hi: PASS (exact %e/%g, 20/40/400/1074 digits, extremes)"
else
  echo "ncc_fmt_hi: FAIL"; diff -u src/tests/ncc_fmt_hi.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
