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
.str "extern \"C\" int printf(const char*,...);\nint h(int **a){return 0;}\nstruct S { int (*fp)(int a[4]); };\nint main(){ S s; s.fp = &h; return 0; }\n"
