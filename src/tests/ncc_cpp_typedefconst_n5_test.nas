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
.str "extern \"C\" int printf(const char*,...);\ntypedef int (*const CFP)(int); int g(int x){return x+1;} int h(int x){return x+2;} int main(){CFP q=&g; q=&h; return 0;}"
