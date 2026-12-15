#!/bin/sh
# bench_native_gemv.sh - host-native timing of the emitted Q4/Q8 GEMV kernels.
# Dev-only; uses C and the host CPU, never the product path.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
MODEL=${NAN0S_SMOL:-$PWD/tmp/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
ARENA=${1:-$PWD/tmp/a64smol_run/full_arena.bin}
MAN=${2:-$PWD/tmp/a64smol_run/full_manifest.json}
[ -f "$ARENA" ] || { echo "missing $ARENA (run mk_native_arena.py --all)" >&2; exit 1; }
[ -f "$MAN" ] || { echo "missing $MAN" >&2; exit 1; }
T="${NAN0S_TMP:-$PWD/tmp}/bench_gemv.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
python3 - "$MAN" "$T/kernels.h" <<'PY'
import re, sys, json
def tmpl(path, label, n):
    s = open(path).read()
    seg = s.split(label + ':')[1]
    ws = [int(x, 16) for x in re.findall(r'0x([0-9A-Fa-f]{8})', seg)][:n]
    assert len(ws) == n, (path, len(ws))
    return ws
q4 = tmpl('src/translate/a64_mv.nas', 'q4g_tmpl', 78)
q8 = tmpl('src/translate/a64_q8.nas', 'q8g_tmpl', 69)
q41 = tmpl('src/translate/a64_q41.nas', 'q41g_tmpl', 114)
m = json.load(open(sys.argv[1]))
te = next(e for e in m['tensors'] if e['name'] == 'token_embd.weight')
ents = []
for e in m['tensors']:
    if e.get('native_off') is None: continue
    if e['name'] == 'token_embd.weight': continue
    kind = 2 if e['dtype'] == 'Q4_1' else (1 if e['dtype'] == 'Q8_0' else 0)
    ents.append((e['native_off'], e['rows'], e['chunks'], kind))
ents.append((te['native_off'], te['rows'], te['chunks'], 1))
with open(sys.argv[2], 'w') as f:
    f.write('#include <stdint.h>\n')
    for nm, arr in (('q4_code', q4), ('q8_code', q8), ('q41_code', q41)):
        f.write('static const uint32_t %s[] = {\n' % nm)
        for i in range(0, len(arr), 8):
            f.write('  ' + ','.join('0x%08X' % v for v in arr[i:i+8]) + ',\n')
        f.write('};\n')
    f.write('struct ent { uint32_t off, rows, chunks, kind; };\n')
    f.write('static const struct ent ents[] = {\n')
    for off, rows, chunks, kind in ents:
        f.write('  {0x%X,%d,%d,%d},\n' % (off, rows, chunks, kind))
    f.write('};\n#define NENTS %d\n' % len(ents))
print('entries', len(ents), 'q4 words', len(q4), 'q8 words', len(q8), 'q41 words', len(q41))
PY
cc -O2 -o "$T/bench" tools/bench_native_gemv.c tools/bench_call.S -I"$T"
"$T/bench" "$ARENA"
