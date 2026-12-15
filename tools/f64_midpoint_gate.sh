#!/bin/sh
# Exact decimal midpoint gate: 18 inputs that are exactly halfway between
# adjacent binary64 values.  Round-to-nearest-even must pick the even
# significand; the 19-digit prefix approximation fails these.
set -eu; cd "$(dirname "$0")/.."; export LC_ALL=C
CLI=aarch64/android/nan_cli
[ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
T="${TMPDIR:-/tmp}/f64mid.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
sh tools/nasm0_nan.sh -v CMD=emit src/tests/f64_midpoint_test.nas > "$T/t.nan" 2> "$T/emit.err" || {
  echo "f64_midpoint: FAIL (assemble)"; cat "$T/emit.err"; exit 1; }
timeout 120 "$CLI" --img "$T/t.nan" --mem 16 --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
if grep -qx 'PASS' "$T/out"; then
  echo "f64_midpoint: PASS (18 exact midpoint ties, round-half-even)"
else
  echo "f64_midpoint: FAIL"; tail -2 "$T/out"; tail -2 "$T/err"; exit 1
fi
