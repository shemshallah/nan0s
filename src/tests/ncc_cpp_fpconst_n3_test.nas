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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int f() const{return 3;} int g() const{return 4;}}; int main(){int (C::*const mp)() const=&C::f; mp=&C::g; return 0;}"
