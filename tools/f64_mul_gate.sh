#!/bin/sh
# tools/f64_mul_gate.sh - ABI64 phase 6d/6e: binary64 multiply, subnormal/rounding.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64mul.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_mul_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "f64_mul: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --steps 5000000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64_mul: PASS (binary64 multiply, subnormal/rounding)"
else
  echo "f64_mul: FAIL"; tail -5 "$T/out"; tail -2 "$T/err"; exit 1
fi
