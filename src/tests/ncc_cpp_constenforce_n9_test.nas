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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int v; A():v(1){}}; int main(){A a; A* p=&a; A** pp=&p; const A** q=pp; return q?0:1;}"
