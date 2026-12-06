#!/bin/sh
# native_arena_gate.sh - full SmolLM2 native arena pack and manifest checks.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
MODEL=${NAN0S_SMOL:-$TMPBASE/smol/SmolLM2-135M-Instruct-Q4_0.gguf}
[ -f "$MODEL" ] || { echo "native_arena: FAIL (missing $MODEL)" >&2; exit 1; }
T="$TMPBASE/native_arena.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "native_arena: FAIL ($*)" >&2; exit 1; }
python3 tools/mk_native_arena.py "$MODEL" --all "$T/arena.bin" \
  --manifest "$T/manifest.json" --fallback "$T/fallback.bin" > "$T/pack.json" || fail "pack"
python3 - "$T/manifest.json" "$T/arena.bin" "$T/fallback.bin" <<'PY' || exit 1
import json,sys,os
m=json.load(open(sys.argv[1])); arena=open(sys.argv[2],'rb').read()
fb=open(sys.argv[3],'rb').read()
ts=m['tensors']; packed=[e for e in ts if e['native_off'] is not None]
assert len(ts)==272 and len(packed)==208, (len(ts),len(packed))
assert m['bytes']==105615360, m['bytes']
packed.sort(key=lambda e:e['native_off'])
off=0
for e in packed:
    assert e['native_off']==off, (e['name'],e['native_off'],off)
    assert e['native_off']%16==0
    off+=e['native_bytes']
assert off==m['bytes'], (off,m['bytes'])
assert len(fb)==4262400==m['fallback_bytes'], (len(fb),m['fallback_bytes'])
# fallback guest words: 8 bytes, zero head/tail, 4-byte payload
for i in range(0,len(fb),8):
    assert fb[i]==0 and fb[i+1]==0 and fb[i+6]==0 and fb[i+7]==0
# fallback entries are sequential in the manifest
cur=0
for e in ts:
    if e.get('guest_word') is not None:
        assert e['guest_word']==cur, (e['name'],e['guest_word'],cur)
        if e['dtype']=='F32':
            n=1
            for d in e['dims']: n*=d
            cur+=n
        else:
            cur+=e['rows']*e['blocks']*6
assert cur*8==len(fb), (cur,len(fb))
by={}
for e in packed: by[e['dtype']]=by.get(e['dtype'],0)+e['native_bytes']
print('native_arena: tensors=272 packed=208 bytes=%d q4=%d q8=%d'%(
      m['bytes'],by.get('Q4_0',0),by.get('Q8_0',0)))
PY
printf 'O\n'
echo "native_arena: PASS (272 records, 208 packed Q4_0/Q8_0, 105,615,360 bytes)"
