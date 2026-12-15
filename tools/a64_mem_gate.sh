#!/bin/sh
# a64_mem_gate.sh - A64 guest window above 4 Mi words and preload transport.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_mem: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_mem.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_mem: FAIL ($*)" >&2; exit 1; }
python3 - "$T/pre.bin" <<'PY'
import sys
b=b'GGUF'+b'\0'*4
open(sys.argv[1],'wb').write(b'\0\0'+b[:4]+b'\0\0')
PY
sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_mem_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "nmk emit"; }
A64_CPU=${A64_CPU:-max} A64_MEM=512M A64_LOAD="$T/pre.bin,0x4C000000" \
  TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/t.nan" 20 > "$T/out" 2> "$T/err" || true
got=$(head -1 "$T/out" | tr -d '\r')
[ "$got" = "O" ] || {
  echo "--- a64 serial ---" >&2; cat -v "$T/out" >&2
  tail -4 "$T/err" >&2; fail "window/preload mismatch"; }
printf 'O\n'
echo "a64_mem: PASS (guest word 0x02000000 round-trip, preload magic)"
