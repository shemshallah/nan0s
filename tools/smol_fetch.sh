#!/bin/sh
# smol_fetch.sh - download the pinned SmolLM2-135M-Instruct Q4_0 fixture.
#
# Test/development helper only; the runtime path never uses curl or a host
# parser.  Downloads to tmp/smol/ and verifies size + sha256.
set -eu
cd "$(dirname "$0")/.."
out=${1:-tmp/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
url=https://huggingface.co/bartowski/SmolLM2-135M-Instruct-GGUF/resolve/main/SmolLM2-135M-Instruct-Q4_0.gguf
mkdir -p "$(dirname "$out")"
if [ ! -f "$out" ]; then
  curl -L --retry 3 -o "$out" "$url"
fi
size=$(wc -c < "$out" | tr -d ' ')
[ "$size" = 91893088 ] || { echo "smol_fetch: bad size $size" >&2; exit 1; }
sum=$(sha256sum "$out" | cut -d' ' -f1)
[ "$sum" = bcc3af2849ad6095af57e9b5cd43775256efdc66e306acb529172f92d0c04b03 ] || {
  echo "smol_fetch: bad sha256 $sum" >&2; exit 1; }
echo "smol_fetch: $out ($size bytes)"
