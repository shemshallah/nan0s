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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nstruct C { int x; int (*m(int i))[3]{return &g[i];} int (*cm(int i) const)[3]{return &g[i];} };\nstruct D { int x; int (*m(int i))[3]{return &g[i];} };\nstruct S {\n  static int (*(C::*pm)(int))[3];\n  static int (*(C::* const cpm)(int))[3];\n  static int (*(C::*ccm)(int) const)[3];\n};\nint (*(C::*S::pm)(int))[3] = &C::m;\nint (*(C::* const S::cpm)(int))[3] = &C::m;\nint (*(C::*S::ccm)(int) const)[3] = &C::cm;\nstruct O { struct I { static int (*(C::*mp)(int))[3]; }; };\nint (*(C::*O::I::mp)(int))[3] = &C::m;\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  C c;\n  printf(\"a %d %d %d %d\\n\", (c.*S::pm)(1)[0][2], (c.*S::cpm)(2)[0][1], (c.*S::ccm)(3)[0][0], (c.*O::I::mp)(0)[0][1]);\n  return 0;\n}\n"
