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
.str "extern \"C\" int printf(const char*,...);\nclass B { virtual int secret(){ return 1; } public: B(){} };\nint main(){ B b; return b.secret(); }\n"
