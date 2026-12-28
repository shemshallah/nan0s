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
.str "extern \"C\" int printf(const char*,...);\nstruct A1 { protected: int x; };\nstruct A2 { protected: int x; };\nstruct B : A1, A2 { };\nstruct D : B { public: using B::x; };\nint main(){ return 0; }\n"
