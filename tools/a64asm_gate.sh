#!/bin/sh
# a64asm_gate.sh - NaN a64asm vs aarch64/tools/a64.awk on the hand-written core.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/a64asm.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail(){ echo "a64asm: FAIL ($*)" >&2; exit 1; }
[ -x ./aarch64/android/nan_cli ] || fail "missing nan_cli"
command -v xxd >/dev/null || fail "missing xxd"
awk -f aarch64/tools/a64.awk src/native/kan16_a64.xa64 | xxd -r -p > "$T/ref.bin"
timeout 120 ./aarch64/android/nan_cli --img src/nan/a64asm.nan --mem 64 \
  --load-bytes 0x80000:src/native/kan16_a64.xa64 --steps 50000000 \
  --serial > "$T/out" 2> "$T/err" || true
head -c 2 "$T/out" | grep -q 'Y' || { tail -2 "$T/err" >&2; fail "assembler error"; }
tail -n +2 "$T/out" > "$T/got.bin"
[ "$(sha256sum < "$T/ref.bin" | cut -d' ' -f1)" = "$(sha256sum < "$T/got.bin" | cut -d' ' -f1)" ] \
  || fail "byte mismatch"
steps=$(grep -o '[0-9]* steps' "$T/err" | head -1 || true)
echo "a64asm: PASS (kan16_a64.xa64 $(wc -c < "$T/ref.bin") bytes; ${steps:-})"
