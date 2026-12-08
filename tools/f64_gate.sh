#!/bin/sh
# tools/f64_gate.sh - ABI64 phase 6a: binary64 bit layout and f32<->f64.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "f64: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --steps 20000000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64: PASS (binary64 encode/decode, f32<->f64, inf/NaN classification)"
else
  echo "f64: FAIL"; tail -5 "$T/out"; tail -2 "$T/err"; exit 1
fi
