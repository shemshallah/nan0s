#!/bin/sh
# Build and run the dev-only host check of the native element kernels.
set -e
cd "$(dirname "$0")/.."
T="${TMPDIR:-/tmp}/elemcheck.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
for k in rms swiglu add; do
  clang -target aarch64-linux-gnu -march=armv8.2-a+dotprod -c -o "$T/$k.o" "src/translate/a64_$k.s"
  llvm-objcopy -O binary --only-section=.text "$T/$k.o" "$T/$k.bin"
  python3 - "$T" "$k" <<'PY'
import struct,sys
T,k=sys.argv[1],sys.argv[2]
b=open(f'{T}/{k}.bin','rb').read(); ws=list(struct.unpack('<%dI'%(len(b)//4),b))
with open(f'{T}/{k}.h','w') as f:
    f.write('#include <stdint.h>\nstatic const uint32_t %s_code[]={\n'%k)
    for i in range(0,len(ws),8): f.write(' '+','.join('0x%08X'%x for x in ws[i:i+8])+',\n')
    f.write('};\n')
PY
done
cc -O2 -o "$T/elemcheck" tools/elem_check.c tools/bench_call.S -I"$T" -lm
"$T/elemcheck"
