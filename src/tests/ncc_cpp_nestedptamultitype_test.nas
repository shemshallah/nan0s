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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3]{return &g[i];}\nusing U2 = int (*(* const *)(int))[3];\nusing U2b = int (*(* const * const)(int))[3];\nusing U3 = int (*(* const * const *)(int))[3];\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  int (*(* const cp)(int))[3] = pick;\n  int (*(*fp)(int))[3] = pick;\n  U2 u = &cp;\n  U2 v = &fp;\n  U2b ub = &cp;\n  U3 u3 = &ub;\n  U2 sc = static_cast<int (*(* const *)(int))[3]>(&cp);\n  int (*(* const *cpp)(int))[3] = static_cast<int (*(* const *)(int))[3]>(&cp);\n  printf(\"a %d %d %d %d\\n\", (*u)(1)[0][2], (*v)(2)[0][1], (**u3)(3)[0][0], (*sc)(0)[0][2]);\n  printf(\"b %d %d\\n\", (int)sizeof(U2), (int)sizeof(*u));\n  return 0;\n}\n"
