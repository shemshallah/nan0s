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
.str "#include <stdio.h>\n#include <stdlib.h>\nunion U { double d; unsigned long long u; };\nint main(void){\n  const char *v[] = {\"0.1\",\"3.141592653589793\",\"1e308\",\"5e-324\",\"2.2250738585072014e-308\",\"2.2250738585072011e-308\",\"1.2345678901234567e-100\",\"6.02214076e23\",\"4.9406564584124654e-324\",\"1e-45\",\"1.7976931348623157e308\",\"9007199254740993\",\"0.30000000000000004\",\"38162588712046639e109\"};\n  int i;\n  for (i=0;i<14;i++){ union U x; x.d = strtod(v[i],0); printf(\"%016llx\\n\", x.u); }\n  return 0;\n}\n"
