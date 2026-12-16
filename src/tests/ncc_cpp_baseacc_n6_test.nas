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
.str "extern \"C\" int printf(const char*,...);\nstruct B { public: int a; B():a(1){} };\nclass D : B { public: D(){} int inside(){ return a; } };\nint main(){ D d; return d.a; }\n"
