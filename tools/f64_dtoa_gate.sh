#!/bin/sh
# tools/f64_dtoa_gate.sh - binary64 -> 18 significant decimal digits.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64dtoa.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_dtoa_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "f64_dtoa: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --steps 20000000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64_dtoa: PASS (90 exact 18-digit prefixes, subnormals and extremes)"
else
  echo "f64_dtoa: FAIL"; tail -3 "$T/out"; tail -2 "$T/err"; exit 1
fi
