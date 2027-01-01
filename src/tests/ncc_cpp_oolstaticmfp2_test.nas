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
.str "extern \"C\" int printf(const char*,...);\nint g[2][3];\nstruct C { int (*m(int i))[3] { return &g[i]; } };\nint (*(C::*mp)(int))[3] = &C::m;\nint (*(C::* const cmp)(int))[3] = &C::m;\nstruct S {\n  static int (*(C::**pm)(int))[3];\n  static int (*(C::* const *pc)(int))[3];\n  static int (*(C::** const pt)(int))[3];\n};\nint (*(C::**S::pm)(int))[3] = &mp;\nint (*(C::* const *S::pc)(int))[3] = &cmp;\nint (*(C::** const S::pt)(int))[3] = &mp;\nint main(){\n  C c; g[1][2]=6;\n  printf(\"%d %d\\n\",(c.**S::pm)(1)[0][2],(c.**S::pt)(1)[0][2]);\n  return 0;\n}\n"
