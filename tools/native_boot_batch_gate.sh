#!/bin/sh
# Experiment only: regenerate the shared sector via the native NaN assembler.
# Never publish production binaries from this branch.
set -eu
cd "$(dirname "$0")/.."
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
node tools/test_boot_batch_model.cjs
sh tools/blockcache_run.sh x86/boot/kboot0.xa "$T/boot.bin"
test "$(wc -c < "$T/boot.bin")" = 512
test "$(od -An -tx1 -j510 -N2 "$T/boot.bin" | tr -d ' \n')" = 55aa
python3 - "$T/boot.bin" <<'PY'
from pathlib import Path
import sys
boot = Path(sys.argv[1]).read_bytes()
for path in ('src/native/nan16_x86.nan','src/native/nan16_x64.nan','x86/native/nan16_x86.nan'):
    p = Path(path)
    lines = p.read_text().splitlines(keepends=True)
    assert sum('; boot+' in s for s in lines) == 32, path
    kernel_before = ''.join(s for s in lines if '; kernel+' in s)
    out = []
    for line in lines:
        if '; boot+' in line:
            i = int(line.split('; boot+')[1].strip(),16)
            out.append(boot[i:i+16].hex(' ') + '   ; boot+%04X\n' % i)
        else:
            out.append(line)
    assert ''.join(s for s in out if '; kernel+' in s) == kernel_before
    p.write_text(''.join(out))
print('PASS native NaN-generated boot sector installed; kernel bytes unchanged')
PY
sh tools/build_wasm64.sh
NATIVE64_IMAGE_DIR="$PWD/docs/native64" sh tools/nan0s_gui64_native_gate.sh
WASM64_GUI_W=640 WASM64_GUI_H=480 WASM64_RAMFS=1 WASM64_COMPACT=1 sh tools/build_wasm64.sh
WASM64_GUI_W=640 WASM64_GUI_H=480 WASM64_RAMFS=1 sh tools/build_wasm32.sh
