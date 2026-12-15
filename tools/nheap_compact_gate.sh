#!/bin/sh
# nheap_compact_gate.sh - nheap coalescing and 4K->2M->1G promotion.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/nheap_compact.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
sh tools/nasm0_nan.sh -v CMD=emit src/tests/nheap_compact_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "nheap_compact: FAIL (assemble)"; cat "$T/e"; exit 1; }
timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 2000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || { echo "nheap_compact: FAIL ('$got')"; tail -3 "$T/err"; exit 1; }
echo "nheap_compact: PASS (fragmented 4K -> 2M, 2M -> 1G, no cross-node merge, counters preserved)"
