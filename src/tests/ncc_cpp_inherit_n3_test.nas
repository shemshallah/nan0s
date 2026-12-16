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
.str "extern \"C\" int printf(const char*,...);\nclass B { int hidden(){ return 1; } public: B(){} };\nclass D : public B { public: int call(){ return hidden(); } };\nint main(){ D d; return d.call(); }\n"
