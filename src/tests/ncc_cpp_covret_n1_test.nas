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
.str "class B { public: virtual B* f(int x){ return this; } };\nclass D : public B { public: D* f(double x) override { return this; } };\nint main(){ return 0; }\n"
