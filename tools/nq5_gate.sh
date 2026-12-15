#!/bin/sh
# nq5_gate.sh - packed Q5_0/Q5_1 dequant, dot and GEMV, exact f32, pure NaN.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/nq5.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nq5_test.nas > "$T/t.nan" 2>"$T/e" || {
  cat "$T/e"; exit 1; }
timeout 30 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 5000000 \
  --serial > "$T/out" 2>"$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nq5: FAIL ('$got')"; tail -3 "$T/err"; exit 1; }
echo "nq5: PASS (Q5_0/Q5_1 32-weight blocks, 0.5/-0.5/7.5/5.25/4.75/8.75 exact dequant, 29.5/49.75 dots, 2-row GEMV)"
