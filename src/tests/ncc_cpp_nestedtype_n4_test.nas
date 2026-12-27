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
.str "extern \"C\" int printf(const char*,...);\nstruct H1 { struct T { int a; }; };\nstruct H2 { struct T { int b; }; };\nstruct D : H1, H2 { };\nD::T x;\nint main(){ return 0; }\n"
