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
.str "#include <stdio.h>\n#include <stdarg.h>\nstruct D { char c; double d; };\nunion DU { double d; unsigned u[2]; };\ndouble gd = 2.5;\ndouble addd(double a, double b){ return a + b; }\ndouble pick(int n, ...){ va_list ap; va_start(ap, n); double d = va_arg(ap, double); va_end(ap); return d; }\nint main(void){\n  struct D s; s.c = 7; s.d = 1.5;\n  double a[3]; a[0] = 1.5; a[1] = 2.5; a[2] = 3.5;\n  union DU u; u.d = 1.5;\n  printf(\"%d %d %d\\n\", (int)sizeof(struct D), (int)((char *)&s.d - (char *)&s), (int)_Alignof(struct D));\n  printf(\"%.2f %.2f\\n\", addd(5.5, 2.25), pick(1, 2.5));\n  printf(\"%d %d %d\\n\", (int)sizeof(a), (int)_Alignof(double), (int)((char *)&a[1] - (char *)&a[0]));\n  printf(\"%.2f %.2f\\n\", gd, a[0] + a[2]);\n  printf(\"%08x %08x\\n\", u.u[0], u.u[1]);\n  double x = 1.25; x += 2.0; x *= 2.0; printf(\"%.2f\\n\", x);\n  if(x > 6.0 && !(x < 0.0)) printf(\"yes\\n\");\n  printf(\"%d %d\\n\", (int)(double)7, (int)(float)8.5);\n  double y = 1.5; printf(\"%.2f \", y++); printf(\"%.2f \", ++y); printf(\"%.2f\\n\", y);\n  return 0;\n}\n"
