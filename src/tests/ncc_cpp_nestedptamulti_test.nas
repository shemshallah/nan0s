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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3] { return &g[i]; }\nint (*(* const gcp)(int))[3] = pick;\nint (*(* const *gp)(int))[3] = &gcp;\ntypedef int (*(* const *P2)(int))[3];\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  int (*(* const cp)(int))[3] = pick;\n  int (*(*fp)(int))[3] = pick;\n  int (*(* const *pp)(int))[3] = &cp;\n  int (*(* const *pp2)(int))[3] = &fp;\n  int (*(* const * const cpp)(int))[3] = &cp;\n  int (*(* const * const *ppc)(int))[3] = &cpp;\n  int (*(**p2)(int))[3] = 0;\n  p2 = &fp;\n  P2 tp = &gcp;\n  static int (*(* const *sp)(int))[3] = &gcp;\n  pp = &cp;\n  printf(\"a %d %d %d %d\\n\", (*gp)(1)[0][2], (*pp)(2)[0][1], (*pp2)(3)[0][0], (**ppc)(0)[0][1]);\n  printf(\"b %d %d %d %d\\n\", (*tp)(1)[0][0], (*sp)(2)[0][2], (**p2)(3)[0][1], (int)sizeof(pp));\n  printf(\"c %d %d\\n\", (int)sizeof(*pp), (int)sizeof(cpp));\n  return 0;\n}\n"
