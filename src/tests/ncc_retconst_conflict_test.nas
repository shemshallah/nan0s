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
.str "extern \"C\" int printf(const char*,...);\nconst int f(int x);\nconst int f(int x){ return x + 1; }\nconst int g(int x);\nconst int g(int x){ return x + 2; }\nconst int twice(int x);\nconst int twice(int x);\nconst int twice(int x){ return x + 3; }\nconst int ov(int x){ return x + 4; }\nint ov(double x){ return (int)x + 5; }\nint gv = 9;\nint *const cfp();\nint *const cfp(){ return &gv; }\nstruct C {\n  const int m() const;\n  int m();\n  operator const int();\n};\nconst int C::m() const { return 6; }\nint C::m(){ return 7; }\nC::operator const int(){ return 8; }\nint main(){\n  C c; const C &cc = c;\n  int a = c;\n  printf(\"a %d %d %d %d %d\\n\", f(1), g(1), twice(1), ov(1), (int)ov(1.5));\n  printf(\"b %d %d %d %d\\n\", *cfp(), cc.m(), c.m(), a);\n  return 0;\n}\n"
