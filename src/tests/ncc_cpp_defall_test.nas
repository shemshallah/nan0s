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
.str "extern \"C\" int printf(const char*,...);\nint gi = 9;\nint pf(){ return 3; }\nstruct A { int v; A(int x){ v = x; } };\nstruct F {\n  int s = 5;\n  int *p = &gi;\n  int &r = gi;\n  int (*fp)() = &pf;\n  A a = A(7);\n};\nint main(){ F f; printf(\"%d %d %d %d %d\\n\", f.s, *f.p, f.r, f.fp(), f.a.v); return 0; }\n"
