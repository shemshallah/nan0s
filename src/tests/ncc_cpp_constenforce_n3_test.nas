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
.str "extern \"C\" int printf(const char*,...);\nstruct I{int x;}; struct A{I in; A(){in.x=1;}}; int main(){A a; const A* p=&a; p->in.x=5; return 0;}"
