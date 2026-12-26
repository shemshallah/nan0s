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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; };\nstruct H1 { typedef B T; };\nstruct H2 { typedef B T; };\nstruct H : H1, H2 { };\nstruct D : H::T { };\nint main(){ return 0; }\n"
