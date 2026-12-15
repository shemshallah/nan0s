#!/bin/sh
# nsafetensors_bf16_gate.sh - safetensors BF16 record + exact f32 widening.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"; T="$TMPDIR/stbf.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT

sh tools/nasm0_nan.sh -v CMD=emit src/tests/nsafetensors_bf16_test.nas > "$T/t.nan" 2> "$T/e" || {
  cat "$T/e" >&2; exit 1; }
timeout 60 aarch64/android/nan_cli --img "$T/t.nan" --mem 16 --steps 5000000 \
  --serial > "$T/out" 2> "$T/err" || true
got=$(cat "$T/out")
[ "$got" = "O" ] || {
  echo "nsafetensors_bf16: FAIL ('$got')" >&2
  tail -3 "$T/err" >&2
  exit 1
}
echo "nsafetensors_bf16: PASS (BF16 record dtype 3, raw u8 view, 2-byte widening 1.0/-1.0/0.0/+inf)"
