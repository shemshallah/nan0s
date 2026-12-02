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
.str "#include <stdio.h>\ndouble g = 3.141592653589793;\nfloat h = 3.141592653589793f;\nint main(void){\n double d = 3.141592653589793;\n float f = 3.141592653589793f;\n printf(\"%.17g %.17g %.17g %.17g\\n\", g, (double)h, d, (double)f);\n printf(\"%.17g %.17g %.17g\\n\", 0.1, (double)0.1f, 1e-300);\n printf(\"%.17g %.17g %.17g %.17g\\n\", 0x1.8p1, (double)0x1.8p1f, 0x1.fffffffffffffp1023, 0x1p-1074);\n return 0;\n}\n"
