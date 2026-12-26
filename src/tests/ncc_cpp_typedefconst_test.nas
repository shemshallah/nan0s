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
.str "extern \"C\" int printf(const char*,...);\ntypedef const int CI;\ntypedef int* const CIP;\ntypedef const int* CPI;\ntypedef int (*const CFP)(int);\nstruct C {\n  int x;\n  C():x(7){}\n  int f() const { return x + 1; }\n  int g() const { return x + 2; }\n};\ntypedef int (C::*const MFP)() const;\nint g(int x){ return x + 1; }\nint gv = 31;\nCIP gp = &gv;\nint call(CFP q){ return q(3) + 10; }\nint main(){\n  CI x = 5;\n  int y = 6;\n  CIP p = &y;\n  *p = 8;\n  printf(\"a %d %d %d\\n\", x, y, *p);\n  CIP* pp = &p;\n  printf(\"b %d\\n\", **pp);\n  CPI cp = &x;\n  cp = &y;\n  printf(\"c %d\\n\", *cp);\n  CFP q = &g;\n  printf(\"d %d %d\\n\", q(2), call(q));\n  C c;\n  MFP mf = &C::f;\n  printf(\"e %d\\n\", (c.*mf)());\n  printf(\"f %d\\n\", *gp);\n  return 0;\n}\n"
