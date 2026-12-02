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
.str "#include <stdio.h>\n#include <stdlib.h>\nint main(void){\n const char *v[] = {\"0.1\",\"0.3\",\"0.7\",\"1.5\",\"2.5\",\"1234.5\",\"0.0001\",\"1e-5\",\"1e10\",\"0\",\"-0.0\",\"-2.5\",\"100\",\"1e6\",\"999999.5\"};\n const char *x[] = {\"1.7976931348623157e308\",\"5e-324\",\"2.2250738585072014e-308\",\"1e-300\",\"inf\",\"-inf\",\"nan\"};\n int i;\n for (i=0;i<15;i++){ double d = strtod(v[i],0); printf(\"[%.6f][%.17f][%g][%.17g][%.3g][%#g][%#.0g][%G]\\n\", d,d,d,d,d,d,d,d); }\n for (i=0;i<7;i++){ double d = strtod(x[i],0); printf(\"[%g][%.17g][%.17e][%G][%E][%e]\\n\", d,d,d,d,d,d); }\n { double d = strtod(\"999999.4\",0); printf(\"[%g][%.17g][%.3g][%#.0g]\\n\", d,d,d,d); }\n return 0;\n}\n"
