#!/bin/sh
# a64_ntok_map_gate.sh - exhaustive GPT-2 byte-map detokenizer test.
set -e
cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/ntokmap.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
set -a; . tools/a64_smol_env.sh; set +a
SMOL_TOKTAB=0x00030000 sh tools/nasm0_nan.sh -v CMD=emit src/tests/a64_ntok_map_test.nas > "$T/map.nan" 2>"$T/emit.err" || { cat "$T/emit.err"; exit 1; }
A64_CPU=max A64_MEM=512M TMPDIR="$T" timeout 60 sh tools/a64_run.sh "$T/map.nan" 45 > "$T/out" 2>/dev/null || true
python3 - "$T/out" <<'PY'
import sys
b=open(sys.argv[1],'rb').read()
exp=bytes(range(256))
if b[:256]!=exp:
    for i,(x,y) in enumerate(zip(b[:256],exp)):
        if x!=y:
            print(f"ntok_map: FAIL at byte {i}: got {x:02x} want {y:02x}")
            sys.exit(1)
    print(f"ntok_map: FAIL short output {len(b)} bytes")
    sys.exit(1)
print("ntok_map: PASS (256/256 GPT-2 byte mappings)")
PY
