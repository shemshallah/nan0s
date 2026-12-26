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
.str "extern \"C\" int printf(const char*,...);\nstruct C{static int sm(int a,...){return a+7;}};\nint main(){int (*p)(int)=&C::sm; return 0;}\n"
