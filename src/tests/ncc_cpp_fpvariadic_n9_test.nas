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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int m(int a){return a;}};\nint main(){int (C::*a)(int,...); int (C::*b)(int)=a; return 0;}\n"
