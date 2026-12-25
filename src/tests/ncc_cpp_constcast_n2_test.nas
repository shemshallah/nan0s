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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int f() const {return 1;}}; int main(){int (C::*p)() const=&C::f; int (C::*q)() const=const_cast<int (C::*)() const>(p); return 0;}"
