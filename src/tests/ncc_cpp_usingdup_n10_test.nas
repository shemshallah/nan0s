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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int x;}; struct C{typedef int x;}; struct D:B,C{ using B::x; using C::x; }; int main(){return 0;}\n"
