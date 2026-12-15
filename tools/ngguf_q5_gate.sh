#!/bin/sh
# ngguf_q5_gate.sh - Q5_0/Q5_1 block conversion and BF16 widening.
#
# Two pure-NaN tests:
#   ngguf_q5_test        direct record/view conversion for Q5_0/Q5_1/BF16
#   ngguf_q5_parse_test  minimal GGUF v3 image: parse, size/blocks/view rules,
#                        then the same conversion from parsed records
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/gguf_q5.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

run_one() {
  name=$1
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/$name.nas" > "$T/$name.nan" 2> "$T/$name.e" || {
    cat "$T/$name.e" >&2; exit 1; }
  timeout 60 aarch64/android/nan_cli --img "$T/$name.nan" --mem 16 \
    --steps 5000000 --serial > "$T/$name.out" 2> "$T/$name.err" || true
  got=$(cat "$T/$name.out")
  [ "$got" = "O" ] || {
    echo "ngguf_q5: FAIL in $name ('$got')" >&2
    tail -3 "$T/$name.err" >&2
    exit 1
  }
}

run_one ngguf_q5_test
run_one ngguf_q5_parse_test
echo "ngguf_q5: PASS (Q5_0/Q5_1 22/24-byte blocks -> nq5 F6, BF16 2-byte widening, parser sizes/views)"
