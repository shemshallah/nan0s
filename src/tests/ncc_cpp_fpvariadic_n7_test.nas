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
.str "extern \"C\" int printf(const char*,...);\nint vf(int a,...){return a+5;} typedef int (*VF)(int,...); typedef int (*PF)(int);\nint main(){VF a=&vf; PF b=a; return 0;}\n"
