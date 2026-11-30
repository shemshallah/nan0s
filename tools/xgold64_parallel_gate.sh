#!/bin/sh
# xgold64_parallel_gate.sh - two concurrent native x86-64 GOLD reconstructions.
# Each producer stages its own src/prog source, uses its own T/serial files and
# writes to a distinct output path; the two streams must be byte-identical.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/xgold64_par.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
command -v qemu-system-i386 >/dev/null 2>&1 ||
  { echo "xgold64_parallel: SKIP (no qemu-system-i386)"; exit 0; }

pids=""
for side in a b; do
  (
    XGOLD64_OUT="$T/$side.nan" XGOLD64_FAST=0 \
      sh tools/xgold64.sh > "$T/$side.log" 2> "$T/$side.err"
  ) &
  pids="$pids $!"
done
for p in $pids; do
  wait "$p" || { echo "xgold64_parallel: FAIL (producer $p)"; tail -5 "$T"/*.err >&2; exit 1; }
done
[ -s "$T/a.nan" ] && [ -s "$T/b.nan" ] ||
  { echo "xgold64_parallel: FAIL (missing output)"; exit 1; }
cmp -s "$T/a.nan" "$T/b.nan" ||
  { echo "xgold64_parallel: FAIL (streams differ)"; cmp "$T/a.nan" "$T/b.nan" || true; exit 1; }
left=$(ls src/prog/_xgold64_h.*.nas 2>/dev/null | wc -l)
[ "$left" -eq 0 ] || { echo "xgold64_parallel: FAIL ($left stage files left)"; exit 1; }
sha=$(sha256sum "$T/a.nan" | awk '{print $1}')
echo "xgold64_parallel: PASS (two native producers, byte-identical $sha)"
