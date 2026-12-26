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
.str "extern \"C\" int printf(const char*,...);\nint vf(int a,...){return a+5;} int pf(int a){return a;}\nint main(){int (*p)(int,...)=&vf; p=&pf; return 0;}\n"
