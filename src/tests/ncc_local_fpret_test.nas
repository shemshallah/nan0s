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
.str "extern \"C\" int printf(const char*,...);\nint gv = 3;\nconst int civ = 4;\nint arr2[2] = {7,8};\nint *gptr[2];\nint *f(int x){ return &gv; }\nconst int *cf(int x){ return &civ; }\nint *const cfp(){ return &gv; }\nint main(){\n  int *(*p)(int) = f;\n  const int *(*q)(int) = cf;\n  int *const (*r)() = cfp;\n  int (*pa)[2] = &arr2;\n  gptr[0] = &gv; gptr[1] = &gv;\n  int *(*pb)[2] = &gptr;\n  const int *a = &civ, *b = &civ;\n  typedef int *(*FP)(int);\n  FP fp = f;\n  printf(\"a %d %d %d\\n\", *p(1), *q(2), *r());\n  printf(\"b %d %d %d\\n\", (*pa)[1], *(*pb)[0], *a + *b);\n  printf(\"c %d\\n\", *fp(0));\n  return 0;\n}\n"
