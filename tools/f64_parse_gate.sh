#!/bin/sh
# tools/f64_parse_gate.sh - ABI64 phase 6g: binary64 decimal parsing.
# The stress table checks 387 exact binary64 bit patterns (random 17/19-digit
# mantissas, subnormals, DBL_MIN/MAX); the basic table keeps the original
# boundary set, and the end-pointer table checks strtod consumption.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/f64parse.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
for t in f64_parse_stress f64_parse_test f64_parse_end_test; do
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/$t.nas" > "$T/$t.nan" 2>"$T/$t.err" || {
    echo "f64_parse: FAIL (assemble $t)"; cat "$T/$t.err"; exit 1; }
  "$CLI" --img "$T/$t.nan" --steps 200000000 --serial > "$T/$t.out" 2>"$T/$t.err" || true
  if ! grep -qx 'PASS' "$T/$t.out"; then
    echo "f64_parse: FAIL ($t)"; tail -3 "$T/$t.out"; tail -2 "$T/$t.err"; exit 1
  fi
done
echo "f64_parse: PASS (387 exact vectors + boundary set + end pointers)"
