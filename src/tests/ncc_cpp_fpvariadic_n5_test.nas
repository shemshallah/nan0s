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
.str "extern \"C\" int printf(const char*,...);\nint vf(int a,...){return a+5;} int take(int (*p)(int)){return p(1);}\nint main(){return take(&vf);}\n"
