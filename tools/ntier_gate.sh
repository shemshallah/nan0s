#!/bin/sh
# ntier_gate.sh - DRAM/CXL/PMEM/ACPI-reclaim tiers and demotion.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/ntier.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ntier_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "ntier: FAIL (assemble)"; cat "$T/e"; exit 1; }
timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 2000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || { echo "ntier: FAIL ('$got')"; tail -3 "$T/err"; exit 1; }
echo "ntier: PASS (tier map, opt-in ACPI reclaim, DRAM->CXL->PMEM->reclaim demotion, pattern intact)"
