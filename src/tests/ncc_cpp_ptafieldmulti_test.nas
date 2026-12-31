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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3]; int g2[4][2];\nint (*pick(int i))[3]{return &g[i];}\nint (*pick2(int i))[2]{return &g2[i];}\nint (*(* const gcp)(int))[3]=pick;\nint (*(*gfp)(int))[3]=pick;\nstruct S {\n  int (*(* const *pp)(int))[3] = &gcp;\n  int (*(* const * const cpp)(int))[3] = &gcp;\n  int (*(**p2)(int))[3] = &gfp;\n};\nstruct D : S {};\nstruct Ctor {\n  int (*(* const *pp)(int))[3];\n  Ctor(): pp(&gcp) {}\n};\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  S s; S t = s; D d; Ctor c;\n  s.pp = &gfp;\n  printf(\"a %d %d %d %d\\n\", (*s.pp)(1)[0][2], (*s.cpp)(2)[0][1], (**s.p2)(3)[0][0], (*t.pp)(0)[0][2]);\n  printf(\"b %d %d %d %d\\n\", (*d.pp)(1)[0][1], (*c.pp)(2)[0][2], (int)sizeof(S), (int)sizeof(s.pp));\n  return 0;\n}\n"
