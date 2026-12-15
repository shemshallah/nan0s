#!/bin/sh
# tools/ncc_far.sh - ncc above the 64K cart slot.
# The desktop cart calls the compiler with far CALLs; this checks the far
# relocation, the ncc_out callback and a compiled C program end to end.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccfar.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_far_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_far: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 16 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
if grep -qx 'far ncc ok 42' "$T/out"; then
  echo "ncc_far: PASS (ncc at word 0x80000, far CALL, C compile+run)"
else
  echo "ncc_far: FAIL"; tail -3 "$T/out"; tail -2 "$T/err"; exit 1
fi
