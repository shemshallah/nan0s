#!/bin/sh
# arch_parity_gate.sh I386.img X64.img - the guest code stream must be identical
# across native cores except for the per-image core-policy word (760).
# x86_64 is gold: the i386 image may differ only in the policy payload bits.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 2 ] || { echo "usage: arch_parity_gate.sh I386.img X64.img" >&2; exit 2; }
A=$1; B=$2
for f in "$A" "$B"; do [ -f "$f" ] || { echo "arch_parity: missing $f" >&2; exit 1; }; done
python3 - "$A" "$B" <<'PY'
import sys, struct
a, b = [open(p, 'rb').read() for p in sys.argv[1:3]]
def guest(d):
    n = struct.unpack('<I', d[504:508])[0]
    return n, d[66048:66048 + n * 8]
na, ga = guest(a); nb, gb = guest(b)
if na != nb:
    raise SystemExit('arch_parity: FAIL (guest lengths %d vs %d)' % (na, nb))
diffs = [i for i in range(na) if ga[i*8:(i+1)*8] != gb[i*8:(i+1)*8]]
if diffs != [760]:
    raise SystemExit('arch_parity: FAIL (guest differs at words %r)' % diffs[:8])
wa = int.from_bytes(ga[760*8:760*8+8], 'little')
wb = int.from_bytes(gb[760*8:760*8+8], 'little')
pa = (wa >> 16) & 0xffffffff; pb = (wb >> 16) & 0xffffffff
if (pa ^ pb) & ~0x3 or (pa | pb) & ~0x3:
    raise SystemExit('arch_parity: FAIL (policy payload %#x vs %#x)' % (pa, pb))
print('arch_parity: guest %d words identical except policy %#x/%#x (gold x64)' % (na, pa, pb))
PY
