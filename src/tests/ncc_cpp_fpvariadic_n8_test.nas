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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int v; C():v(5){} int m(int a,...){return v+a;}};\nint main(){int (C::*mp)(int)=&C::m; return 0;}\n"
