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
.str "extern \"C\" int printf(const char*,...);\nstruct B { private: enum E { A = 1 }; };\nstruct D : B { public: using B::A; };\nint main(){ return 0; }\n"
