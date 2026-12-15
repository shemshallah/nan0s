#!/bin/sh
# Taskbar regression: after a middle window closes, a visible dock index must
# map to the matching live slot.  The old code passed the visible index
# straight to the stable-slot path, so tab 1 hit dead slot 1 and did nothing.
set -eu; cd "$(dirname "$0")/.."; export LC_ALL=C
CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
T="${TMPDIR:-/tmp}/wm_taskbar.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/wm_taskbar_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
  echo "wm_taskbar: FAIL (assemble)"; cat "$T/emit.err"; exit 1; }
timeout 60 "$CLI" --img "$T/t.nan" --mem 16 --steps 50000000 --serial > "$T/out" 2> "$T/err" || true
if grep -q '^PASS$' "$T/out"; then
  echo "wm_taskbar: PASS (visible dock index tracks live slots)"
else
  echo "wm_taskbar: FAIL"; tail -2 "$T/err"; tail -c 200 "$T/out"; echo; exit 1
fi
