#!/usr/bin/env python3
"""mk_smol_stage.py GGUF OUT - build a QEMU preload image of the GGUF staging.

The A64 core stores one 32-bit guest payload at bits 16..47 of each 8-byte
word.  This dev-harness tool interleaves the GGUF's 4-byte groups into that
payload slot so QEMU can preload the exact guest byte view at
x19 + word*8.  The product ATA path is unchanged; this is a test transport.
"""
import os, sys
PAD = 91893248
src, out = sys.argv[1], sys.argv[2]
with open(src, 'rb') as f, open(out, 'wb') as o:
    left = PAD
    while left:
        n = min(4 * 1024 * 1024, left)
        n -= n % 4
        c = f.read(n)
        if len(c) < n:
            c += b'\0' * (n - len(c))
        b = bytearray(n * 2)
        b[2::8] = c[0::4]
        b[3::8] = c[1::4]
        b[4::8] = c[2::4]
        b[5::8] = c[3::4]
        o.write(b)
        left -= n
print("stage", out, os.path.getsize(out))
