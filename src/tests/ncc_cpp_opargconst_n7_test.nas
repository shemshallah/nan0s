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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int x; A(int a):x(a){} int operator-(int b){return x-b;}};\nint main(){const A ca(1); int r=ca-2; return r;}\n"
