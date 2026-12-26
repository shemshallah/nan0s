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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int f() const {return 5;}}; int main(){int (C::*p)() const noexcept; int (C::*q)() const=&C::f; p=q; return 0;}"
