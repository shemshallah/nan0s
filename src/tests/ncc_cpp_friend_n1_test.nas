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
.str "extern \"C\" int printf(const char*,...);\nclass A { int secret; public: A(){ secret = 1; } };\nint steal(A* a){ return a->secret; }\nint main(){ A a; return steal(&a); }\n"
