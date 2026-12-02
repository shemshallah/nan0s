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
.str "#include <stdio.h>\n#include <stdlib.h>\nint main(void){\n const char *v[] = {\"0.1\",\"3.141592653589793\",\"1.7976931348623157e308\",\"5e-324\",\"2.2250738585072014e-308\",\"9.999999999999999e22\",\"1.2345678901234567e-100\",\"0\",\"1234.5\",\"1e-300\",\"inf\",\"-inf\",\"nan\"};\n int i;\n for (i=0;i<13;i++){ double d = strtod(v[i],0); printf(\"%.17e|%.6e|%.0e|%e|%.2E\\n\", d,d,d,d,d); }\n return 0;\n}\n"
