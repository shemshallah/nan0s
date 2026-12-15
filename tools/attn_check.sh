#!/bin/sh
# Build and run the dev-only host check of the fused attention kernel.
set -e
cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/attncheck.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
clang -target aarch64-linux-gnu -march=armv8.2-a+dotprod -c -o "$T/attn.o" src/translate/a64_attn.s
llvm-objcopy -O binary --only-section=.text "$T/attn.o" "$T/attn.bin"
python3 - "$T" <<'PY'
import struct,sys
T=sys.argv[1]
b=open(T+'/attn.bin','rb').read(); ws=list(struct.unpack('<%dI'%(len(b)//4),b))
with open(T+'/attn.h','w') as f:
    f.write('#include <stdint.h>\nstatic const uint32_t attn_code[]={\n')
    for i in range(0,len(ws),8): f.write(' '+','.join('0x%08X'%x for x in ws[i:i+8])+',\n')
    f.write('};\n')
PY
cc -O2 -o "$T/attncheck" tools/attn_check.c tools/bench_call.S -I"$T" -lm
"$T/attncheck"
