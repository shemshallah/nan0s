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
.str "#include <stdio.h>\n#include <wchar.h>\nint main(void){\n  double d = 0.0;\n  int n = sscanf(\" -12.5xyz\", \"%lf\", &d);\n  printf(\"%d %.2f\\n\", n, d);\n  wchar_t ws[] = L\"3.25tail\";\n  wchar_t *end = 0;\n  double e = wcstod(ws, &end);\n  printf(\"%.2f %d\\n\", e, (int)(end - ws));\n  double f = 0.0;\n  n = sscanf(\"7.5\", \"%lf\", &f);\n  printf(\"%d %.2f\\n\", n, f);\n  float g = 0.0f;\n  n = sscanf(\"1.25\", \"%f\", &g);\n  printf(\"%d %.2f\\n\", n, g);\n  return 0;\n}\n"
