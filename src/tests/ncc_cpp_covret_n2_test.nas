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
.str "class B { public: virtual B* f(){ return this; } };\nclass U { public: int u; };\nclass D : public B { public: U* f() override { return 0; } };\nint main(){ return 0; }\n"
