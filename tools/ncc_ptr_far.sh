#!/bin/sh
# ncc_ptr_far.sh - far pointer dereference through the ADDRH banks.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
T="${TMPDIR:-/tmp}/nccptrfar.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_ptr_far_test.nas > "$T/t.nan" 2> "$T/e" || {
  echo "ncc_ptr_far: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/t.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "ncc_ptr_far: PASS (bank 1/2 ints, struct, array, compound/inc)"
else
  echo "ncc_ptr_far: FAIL"; tail -3 "$T/out"; tail -2 "$T/err"; exit 1
fi
