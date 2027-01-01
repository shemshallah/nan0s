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
.str "extern \"C\" int printf(const char*,...);\nstruct B{typedef int T;}; struct C{typedef double T;}; struct D:B,C{ using B::T; using C::T; }; int main(){return 0;}\n"
