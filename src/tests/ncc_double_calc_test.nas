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
.str "#include <stdio.h>\nint main(void){\n  double a = 1.0, b = 0.00000001, c = a + b;\n  printf(\"%d %d %d %d\\n\", c > a, c >= a, c == a, c != a);\n  double d = c - a;\n  printf(\"%d %d\\n\", d > 0.0, d == b);\n  double q = 1.0 / 4.0;\n  printf(\"%d\\n\", q == 0.25);\n  double m = 5.0 * 4.0 / 2.0;\n  printf(\"%d\\n\", m == 10.0);\n  double n = 1.0 / 3.0;\n  printf(\"%d\\n\", n * 3.0 > 0.999999 && n * 3.0 < 1.000001);\n  return 0;\n}\n"
