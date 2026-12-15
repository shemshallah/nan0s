#!/bin/sh
# nsafetensors_diff_gate.sh - BF16 widening and GGUF/safetensors differential.
#
# Two pure-NaN tests:
#   nsafetensors_bf16_test       BF16 record dtype 3, raw u8 view, exact widening
#   nsafetensors_gguf_diff_test  same BF16 [4,32] and F32 [4,4] tensors parsed
#                                from GGUF and safetensors; names, dtype mapping,
#                                rank/dims, count and size must agree
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/stdiff.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

run_one() {
  name=$1
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/$name.nas" > "$T/$name.nan" 2> "$T/$name.e" || {
    cat "$T/$name.e" >&2; exit 1; }
  timeout 60 aarch64/android/nan_cli --img "$T/$name.nan" --mem 16 \
    --steps 5000000 --serial > "$T/$name.out" 2> "$T/$name.err" || true
  got=$(cat "$T/$name.out")
  [ "$got" = "O" ] || {
    echo "nsafetensors_diff: FAIL in $name ('$got')" >&2
    tail -3 "$T/$name.err" >&2
    exit 1
  }
}

run_one nsafetensors_bf16_test
run_one nsafetensors_gguf_diff_test
echo "nsafetensors_diff: PASS (BF16 cast + GGUF/safetensors BF16/F32 metadata agreement)"
