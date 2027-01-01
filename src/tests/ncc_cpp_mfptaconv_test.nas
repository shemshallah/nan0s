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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3];\nstruct C { int (*m(int i))[3] { return &g[i]; } };\nstruct D { int (*m(int i))[3] { return &g[i]; } };\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(D::*dmp)(int))[3] = &D::m;\nint (*(C::* const *gcp)(int))[3] = &mp;\nint (*(C::**gnull)(int))[3] = 0;\nint (*(D::**gd)(int))[3] = &dmp;\nstruct S { int (*(C::**p)(int))[3]; };\nint main(){\n  C c; D d; S s; s.p = &mp;\n  int (*(C::* const *lcp)(int))[3] = &mp;\n  int (*(C::**lnull)(int))[3] = 0;\n  int (*(C::**lp)(int))[3];\n  lp = &mp;\n  int (*(C::**cp)(int))[3] = static_cast<int (*(C::**)(int))[3]>(&mp);\n  g[1][2] = 6;\n  printf(\"%d %d %d %d %d\\n\",\n    (c.**gcp)(1)[0][2], (c.**s.p)(1)[0][2], (c.**lcp)(1)[0][2],\n    (c.**lp)(1)[0][2], (c.**cp)(1)[0][2]);\n  return 0;\n}\n"
