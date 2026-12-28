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
.str "extern \"C\" int printf(const char*,...);\nstruct B { protected: const int x; public: B():x(3){} };\nstruct D : B { public: using B::x; D():B(){} };\nint main(){ D d; d.x = 4; return d.x; }\n"
