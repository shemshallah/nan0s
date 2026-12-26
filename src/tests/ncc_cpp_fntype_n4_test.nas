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
.str "extern \"C\" int printf(const char*,...);\nstruct H1 { typedef int Fn(int); };\nstruct H2 { typedef double Fn(int); };\nstruct H : H1, H2 { };\nH::Fn* p;\nint main(){ return 0; }\n"
