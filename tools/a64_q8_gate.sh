#!/bin/sh
# a64_q8_gate.sh - native A64 Q8 activation quantizer (18 blocks).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_q8: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_q8.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_q8: FAIL ($*)" >&2; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_q8_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
grep -q '^words ' "$T/e" || fail "no word count"
A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 90 \
  sh tools/a64_run.sh "$T/t.nan" 60 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "Q8 act/scale mismatch"; }
printf 'O\n'
echo "a64_q8: PASS (576 f32 -> 18 Q8 blocks, 5 chunks, scales d=1.0)"
