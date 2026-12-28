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
.str "extern \"C\" int printf(const char*,...);\ntypedef int Fn(int);\nint h(Fn **p){return 0;}\nstruct S { int (*fp)(Fn); };\nint main(){ S s; s.fp = &h; return 0; }\n"
