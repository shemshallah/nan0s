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
.str "extern \"C\" int printf(const char*,...);\nclass B { int priv; public: B():priv(1){} };\nclass D : public B { public: D(){} int peek(){ return priv; } };\nint main(){ D d; return d.peek(); }\n"
