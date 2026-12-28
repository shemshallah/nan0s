#!/bin/sh
# ncc_gate_driver.sh - build/reuse the shared ncc gate driver image.
# Cache key covers the driver source, its recursive .include closure, the
# assembler image and nasm0 front end.  Prints the cached driver .nan path.
set -eu
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
MODE=${1:-run}
case "$MODE" in
  run) DRIVER_SRC=src/tests/ncc_shared_driver.nas ;;
  compile) DRIVER_SRC=src/tests/ncc_shared_driver_compile.nas ;;
  *) echo "usage: ncc_gate_driver.sh [run|compile]" >&2; exit 2 ;;
esac
CACHE=${NCC_GATE_DRIVER_CACHE:-$ROOT/.gate-cache/ncc_driver}
mkdir -p "$CACHE"
KEY=$(python3 tools/ncc_gate_tool.py driver-key "$MODE")
OUT="$CACHE/$KEY.nan"
if [ "${NCC_GATE_DRIVER_FORCE:-0}" != 1 ] && [ -s "$OUT" ]; then
  printf '%s\n' "$OUT"
  exit 0
fi
LOCK="$CACHE/$KEY.lock"
waited=0
while ! mkdir "$LOCK" 2>/dev/null; do
  if [ "${NCC_GATE_DRIVER_FORCE:-0}" != 1 ] && [ -s "$OUT" ]; then
    printf '%s\n' "$OUT"
    exit 0
  fi
  sleep 1
  waited=$((waited + 1))
  if [ "$waited" -ge 3600 ]; then
    echo "ncc_gate_driver: timed out waiting for cache lock $LOCK" >&2
    exit 1
  fi
done
cleanup_lock() { rmdir "$LOCK" 2>/dev/null || true; }
trap cleanup_lock EXIT INT TERM
if [ ! -s "$OUT" ] || [ "${NCC_GATE_DRIVER_FORCE:-0}" = 1 ]; then
  TMP="$CACHE/build.$$.nan"
  ERR="$CACHE/build.$$.err"
  if ! sh tools/nasm0_nan.sh -v CMD=emit "$DRIVER_SRC" > "$TMP" 2> "$ERR"; then
    cat "$ERR" >&2
    rm -f "$TMP" "$ERR"
    exit 1
  fi
  rm -f "$ERR"
  mv "$TMP" "$OUT"
fi
cleanup_lock
trap - EXIT INT TERM
printf '%s\n' "$OUT"
