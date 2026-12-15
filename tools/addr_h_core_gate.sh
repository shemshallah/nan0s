#!/bin/sh
# addr_h_core_gate.sh - ADDRH banks on the portable nan_cli C core.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
T="${TMPDIR:-/tmp}/addrhcore.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/addr_h_core_test.nas > "$T/t.nan" 2> "$T/e" ||
  { echo "addr_h_core: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/t.nan" --mem 128 --steps 20000000 --serial > "$T/out" 2> "$T/err" || true
grep -qx 'H' "$T/out" || { echo "addr_h_core: FAIL (missing H)"; tail -3 "$T/out"; tail -2 "$T/err"; exit 1; }
grep -q '!A' "$T/out" "$T/err" || { echo "addr_h_core: FAIL (missing !A trap)"; tail -2 "$T/err"; exit 1; }
if grep -q '!G\|!O' "$T/out" "$T/err"; then
  echo "addr_h_core: FAIL (unexpected trap)"; tail -3 "$T/out"; tail -2 "$T/err"; exit 1
fi
echo "addr_h_core: PASS (banks 1..4, bank isolation, !A bank>=5)"
