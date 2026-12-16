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
.str "extern \"C\" int printf(const char*,...);\nclass P { int hid(int a){ return a; } public: int hid(int a,int b){ return a+b; } };\nint main(){ int (P::*p)(int) = static_cast<int (P::*)(int)>(&P::hid); return 0; }\n"
