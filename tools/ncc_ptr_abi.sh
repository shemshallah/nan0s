#!/bin/sh
# 64-bit pointer ABI gate: sizeof/_Alignof/layout, arrays, structs, pointer
# arithmetic, casts, function parameters/returns and pointer arrays.
set -eu; cd "$(dirname "$0")/.."; export LC_ALL=C
CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
T="${TMPDIR:-/tmp}/nccptr.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_ptr_abi_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
  echo "ncc_ptr_abi: FAIL (assemble)"; cat "$T/emit.err"; exit 1; }
timeout 120 "$CLI" --img "$T/t.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "ncc_ptr_abi: PASS (64-bit pointer layout, arithmetic, calls)"
else
  echo "ncc_ptr_abi: FAIL"; tail -2 "$T/out"; tail -2 "$T/err"; exit 1
fi
