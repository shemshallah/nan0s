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
.str "extern \"C\" int printf(const char*,...);\nvolatile int gv = 3;\nvolatile int fv(){ return gv; }\nvolatile int fv2();\nvolatile int fv2(){ return 4; }\nstruct C { volatile int m(); volatile int cm() const; };\nvolatile int C::m(){ return 5; }\nvolatile int C::cm() const { return 6; }\nint main(){ C c; const C cc = c; printf(\"%d %d %d %d\\n\", fv(), fv2(), c.m(), cc.cm()); return 0; }\n"
