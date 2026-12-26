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
.str "extern \"C\" int printf(const char*,...);\nusing Fn = double(int);\nint take(int x){ return x; }\nint main(){ Fn* p = &take; return 0; }\n"
