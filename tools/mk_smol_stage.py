#!/usr/bin/env python3
"""mk_smol_stage.py - convert a GGUF image to the NaN guest byte-space staging.

The guest byte space packs four bytes into the payload (bits 16..47) of each
64-bit word.  smol_load's ATA path produces this format with STB; this dev
tool produces the same layout for A64_LOAD.
"""
import struct, sys

src, dst = sys.argv[1], sys.argv[2]
limit = int(sys.argv[3], 0) if len(sys.argv) > 3 else None
b = open(src, 'rb').read()
if limit is not None:
    b = b[:limit]
with open(dst, 'wb') as f:
    for i in range(0, len(b), 4):
        c = b[i:i+4]
        w = 0
        for j, x in enumerate(c):
            w |= x << (16 + 8 * j)
        f.write(struct.pack('<Q', w))
print('staged', len(b), 'bytes ->', (len(b) + 3) // 4 * 8, 'bytes')
