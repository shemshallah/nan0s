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
.str "#include <stdarg.h>\nextern \"C\" int printf(const char*,...);\n\nint vsum(int a, ...) { return a + 5; }\nint twice(int a) { return a * 2; }\ndouble pickd(int n, ...) {\n  va_list ap;\n  va_start(ap, n);\n  double d = va_arg(ap, double);\n  va_end(ap);\n  return d;\n}\n\ntypedef int (*VFP)(int, ...);\nVFP gtf = &vsum;\n\nint apply_v(VFP p) { return p(10, 20, 30); }\nint take_var(int (*p)(int, ...)) { return p(3, 4); }\nint pick_vf(int (*p)(int, ...)) { return 10; }\nint pick_vf(int (*p)(int)) { return 20; }\n\nstruct C {\n  int v;\n  C():v(5) {}\n  int m(int a, ...) { return v + a; }\n  int om(int a, ...);\n  static int sm(int a, ...) { return a + 7; }\n};\nint C::om(int a, ...) { return v + a + 1; }\n\nstruct Holder { int (*fp)(int, ...); };\n\nint main() {\n  VFP tf = &vsum;\n  printf(\"a %d %d\\n\", tf(4, 9), apply_v(&vsum));\n  int (*p)(int, ...) = &vsum;\n  printf(\"b %d %d\\n\", p(7, 8), take_var(&vsum));\n  printf(\"c %d %d\\n\", pick_vf(&vsum), pick_vf(&twice));\n  int (*sp)(int, ...) = static_cast<int (*)(int, ...)>(&vsum);\n  printf(\"d %d\\n\", sp(9));\n  int (*graw)(int, ...);\n  graw = &vsum;\n  printf(\"e %d %d\\n\", gtf(3), graw(1));\n  double (*pd)(int, ...) = &pickd;\n  float fv = 2.5f;\n  printf(\"f %d %d\\n\", (int)pd(1, 2.5f), (int)(pd(1, fv) * 2));\n  C c;\n  int (C::*mp)(int, ...) = &C::m;\n  printf(\"g %d\\n\", (c.*mp)(6, 1));\n  int (*smp)(int, ...) = &C::sm;\n  printf(\"h %d\\n\", smp(3));\n  int (*tfm)(int, ...) = static_cast<int (*)(int, ...)>(&vsum);\n  printf(\"i %d\\n\", tfm(2));\n  int (*cp)(int) = (int (*)(int))&vsum;\n  printf(\"j %d\\n\", cp(4));\n  int (C::*omp)(int, ...) = &C::om;\n  printf(\"k %d\\n\", (c.*omp)(6, 1));\n  return 0;\n}\n"
