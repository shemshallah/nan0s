#!/bin/sh
# a64_kabi_gate.sh - KABI port window, ADDRH banks and CPU/AP reads on A64.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_kabi: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_kabi.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
fail() { echo "a64_kabi: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_kabi_test.nas > "$T/t.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "P" ] || { echo "got: $got" >&2; cat -v "$T/out" >&2; fail "KABI/ADDRH checks"; }
printf '%s\n' "$got"
echo "a64_kabi: PASS (config round-trip, CPU id, AP bitmap/count, ADDRH read-back, bank isolation)"
