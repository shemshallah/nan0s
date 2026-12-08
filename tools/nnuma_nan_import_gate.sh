#!/bin/sh
# nnuma_nan_import_gate.sh - pure-NaN E820/SRAT/MADT table builder gate.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/nnuma_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nnuma_import_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e"; exit 1; }
timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 5000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nnuma_nan_import: FAIL ('$got')"; tail -3 "$T/err"; exit 1; }
echo "nnuma_nan_import: PASS (pure-NaN E820/SRAT/MADT builder -> word-identical nnuma table)"
