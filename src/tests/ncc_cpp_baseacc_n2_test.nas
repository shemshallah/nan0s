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
.str "extern \"C\" int printf(const char*,...);\nstruct B { public: int a; protected: int p; B():a(1),p(2){} };\nclass D : protected B { public: D(){} };\nint main(){ D d; return d.a; }\n"
