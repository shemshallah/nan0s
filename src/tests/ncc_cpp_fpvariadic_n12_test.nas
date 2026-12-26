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
.str "extern \"C\" int printf(const char*,...);\nint vf(int a,...){return a+5;}\nint main(){int (*p)(int,...)=&vf; int (*q)(int)=static_cast<int (*)(int)>(p); return 0;}\n"
