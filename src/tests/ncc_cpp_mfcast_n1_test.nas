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
.str "extern \"C\" int printf(const char*,...);\nclass C { public: int add(int a){ return a; } int add(int a,int b){ return a+b; } };\nint main(){ int (C::*p)(double) = static_cast<int (C::*)(double)>(&C::add); return 0; }\n"
