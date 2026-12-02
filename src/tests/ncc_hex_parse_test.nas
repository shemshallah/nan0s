.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
HALT
c_src:
.str "#include <stdio.h>\n#include <stdlib.h>\nint main(void){\n const char *v[] = {\"0x1p0\",\"0x1.8p1\",\"-0x1.8p1\",\"0x1.fffffffffffffp1023\",\"0x1p-1074\",\"0x1.fffffffffffffp-1022\",\"0x1.0000000000001p0\",\"0x1.23456789abcdefp+10\",\"0x0.0000000000001p-1022\",\"0x1.921fb54442d18p+1\",\"0x1p+1024\",\"0x1p-1075\",\"0x1.8p-1074\",\"0x1.00000000000008p0\",\"0x1.00000000000018p0\",\"0xffffffffffffffffp0\",\"0x123456789abcdef0p0\",\"0x1.fffffffffffff8p0\",\"0x1p-1022\",\"0X1.Ap+3\",\"0x1.8P-1\",\"0x1.0000000000000800000000000001p0\",\"0x1.00000000000007ffffffffffffp0\",\"0x1.fffffffffffff800000000000001p0\"};\n union { double d; unsigned u[2]; } a;\n int i;\n for(i=0;i<24;i++){ a.d=strtod(v[i],0); printf(\"%08x %08x\\n\", a.u[0], a.u[1]); }\n return 0;\n}\n"
