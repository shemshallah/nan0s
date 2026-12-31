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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3]{return &g[i];}\nint g2[4][2];\nint (*pick2(int i))[2]{return &g2[i];}\nint (*(* const gcp)(int))[3]=pick;\nint (*(*gfp)(int))[3]=pick;\nstruct S {\n  static int (*(* const *spp)(int))[3];\n  static int (*(**sp2)(int))[3];\n  static int (*(* const * const sppc)(int))[3];\n};\nint (*(* const *S::spp)(int))[3] = &gcp;\nint (*(**S::sp2)(int))[3] = &gfp;\nint (*(* const * const S::sppc)(int))[3] = &gcp;\nstruct O { struct I { static int (*(* const *m)(int))[3]; }; };\nint (*(* const *O::I::m)(int))[3] = &gcp;\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  printf(\"a %d %d %d %d\\n\", (*S::spp)(1)[0][2], (**S::sp2)(2)[0][1], (*S::sppc)(3)[0][0], (*O::I::m)(0)[0][1]);\n  printf(\"b %d %d\\n\", (int)sizeof(S::spp), (int)sizeof(*S::spp));\n  return 0;\n}\n"
