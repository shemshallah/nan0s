#!/bin/sh
# tools/ncc_fmt_fg.sh - ABI64 phase 6: true binary64 %f/%g through ncc.
# All inputs come from strtod because unsuffixed C literals are still float.
# Expected text is Python's binary64 formatting: %.6f/%.17f for values whose
# exact expansion stays inside the 18-digit dtoa window, plus %.17g/%g style
# changes, '#' alternate form and inf/nan.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccfmtfg.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_fmt_fg_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_fmt_fg: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 16 --steps 600000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_fmt_fg.expected; then
  echo "ncc_fmt_fg: PASS (binary64 %f/%g: precision, style switch, '#', inf/nan)"
else
  echo "ncc_fmt_fg: FAIL"; diff -u src/tests/ncc_fmt_fg.expected "$T/got" | head -30
  tail -2 "$T/err"; exit 1
fi
