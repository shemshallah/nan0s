#!/bin/sh
# tools/f64_int_gate.sh - ABI64 phase 6b: binary64 integer conversions.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64int.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_int_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "f64_int: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --steps 200000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64_int: PASS (i32/u32/i64->binary64 and binary64->i64, exact vectors)"
else
  echo "f64_int: FAIL"; tail -5 "$T/out"; tail -2 "$T/err"; exit 1
fi
