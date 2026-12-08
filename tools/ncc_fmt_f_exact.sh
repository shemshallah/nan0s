#!/bin/sh
# tools/ncc_fmt_f_exact.sh - exact binary64 %f beyond the 18-digit window.
# DBL_MAX, DBL_MIN and the minimum subnormal are expanded exactly, including
# 1074 fraction digits and round-half-even at the requested cutoff.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccfmtexact.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_fmt_f_exact_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_fmt_f_exact: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 64 --steps 600000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_fmt_f_exact.expected; then
  echo "ncc_fmt_f_exact: PASS (DBL_MAX/MIN, min subnormal, 1074-digit %f)"
else
  echo "ncc_fmt_f_exact: FAIL"; diff -u src/tests/ncc_fmt_f_exact.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
