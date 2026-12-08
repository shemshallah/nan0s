#!/bin/sh
# tools/f64_add_gate.sh - ABI64 phase 6c: binary64 add/sub vectors.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64add.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_add_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "f64_add: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --steps 300000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64_add: PASS (binary64 add/sub, guard-bit rounding, inf/NaN/zero)"
else
  echo "f64_add: FAIL"; tail -5 "$T/out"; tail -2 "$T/err"; exit 1
fi
