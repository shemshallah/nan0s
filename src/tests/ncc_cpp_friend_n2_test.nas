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
.str "extern \"C\" int printf(const char*,...);\nclass A { int hidden(){ return 3; } public: A(){} };\nclass B { public: int peek(A* a){ return a->hidden(); } };\nint main(){ A a; B b; return b.peek(&a); }\n"
