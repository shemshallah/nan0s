#!/bin/sh
# nheap_counter_gate.sh - per-node 64-bit free/used/high-water counters.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/nheap_counter.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nheap_counter_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "nheap_counter: FAIL (assemble)"; cat "$T/e"; exit 1; }
timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 2000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || { echo "nheap_counter: FAIL ('$got')"; tail -3 "$T/err"; exit 1; }
echo "nheap_counter: PASS (16 MiB/2 GiB nodes, exact free/used/high-water, disable path)"
