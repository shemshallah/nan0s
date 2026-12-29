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
.str "#line 1 \"ncc_input.c\"\nextern \"C\" int printf(const char*,...);\nstruct S { int x; };\nint main(){ S s; s = __FILE__; return 0; }\n"
