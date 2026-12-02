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
.str "#include <stdio.h>\n#include <stdlib.h>\nint main(void){\nprintf(\"[%.20e]\\n\", strtod(\"0.1\",0));\nprintf(\"[%.1074e]\\n\", strtod(\"0.1\",0));\nprintf(\"[%.40e]\\n\", strtod(\"1.5\",0));\nprintf(\"[%.20e]\\n\", strtod(\"1234.5\",0));\nprintf(\"[%.20e]\\n\", strtod(\"1.7976931348623157e308\",0));\nprintf(\"[%.1074e]\\n\", strtod(\"1.7976931348623157e308\",0));\nprintf(\"[%.20e]\\n\", strtod(\"2.2250738585072014e-308\",0));\nprintf(\"[%.400e]\\n\", strtod(\"2.2250738585072014e-308\",0));\nprintf(\"[%.324e]\\n\", strtod(\"5e-324\",0));\nprintf(\"[%.1074e]\\n\", strtod(\"5e-324\",0));\nprintf(\"[%.100e]\\n\", strtod(\"-0.45\",0));\nprintf(\"[%.1074e]\\n\", strtod(\"1\",0));\nprintf(\"[%.20g]\\n\", strtod(\"0.1\",0));\nprintf(\"[%.100g]\\n\", strtod(\"0.1\",0));\nprintf(\"[%.20g]\\n\", strtod(\"1.5\",0));\nprintf(\"[%.20g]\\n\", strtod(\"1234.5\",0));\nprintf(\"[%.20g]\\n\", strtod(\"1.7976931348623157e308\",0));\nprintf(\"[%.1074g]\\n\", strtod(\"1.7976931348623157e308\",0));\nprintf(\"[%.20g]\\n\", strtod(\"5e-324\",0));\nprintf(\"[%.1074g]\\n\", strtod(\"5e-324\",0));\nprintf(\"[%.40g]\\n\", strtod(\"2.2250738585072014e-308\",0));\nprintf(\"[%.100g]\\n\", strtod(\"-0.45\",0));\nprintf(\"[%.1074g]\\n\", strtod(\"1\",0));\n return 0;\n}\n"
