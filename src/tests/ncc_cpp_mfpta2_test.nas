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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nstruct C { int (*m(int i))[3] { return &g[i]; } };\nstruct S {\n  int (*(C::**p)(int))[3];\n  int (*(C::* const *cp)(int))[3];\n};\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(C::* const cmp)(int))[3] = &C::m;\nint (*(C::**gp)(int))[3] = &mp;\nusing U = int (*(C::**)(int))[3];\nusing UC = int (*(C::* const *)(int))[3];\nint main(){\n  g[0][0]=1; g[0][1]=2; g[0][2]=3;\n  g[1][0]=4; g[1][1]=5; g[1][2]=6;\n  g[2][0]=7; g[2][1]=8; g[2][2]=9;\n  g[3][0]=10; g[3][1]=11; g[3][2]=12;\n  C c;\n  S s;\n  s.p = &mp;\n  s.cp = &cmp;\n  int (*(C::**lp)(int))[3] = &mp;\n  int (*(C::* const *lcp)(int))[3] = &cmp;\n  int (*(C::** const top)(int))[3] = &mp;\n  U u = &mp;\n  UC uc = &cmp;\n  int (*(C::**cp)(int))[3] = static_cast<int (*(C::**)(int))[3]>(&mp);\n  int (*(C::* const *ccp)(int))[3] = static_cast<int (*(C::* const *)(int))[3]>(&cmp);\n  printf(\"%d %d %d %d %d %d %d %d\\n\",\n    (c.**gp)(1)[0][2], (c.**s.p)(2)[0][1], (c.**s.cp)(3)[0][0],\n    (c.**lp)(0)[0][2], (c.**lcp)(1)[0][1], (c.**top)(2)[0][0],\n    (c.**u)(3)[0][2], (c.**uc)(0)[0][2]);\n  return 0;\n}\n"
