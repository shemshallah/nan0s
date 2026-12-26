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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int f() const{return 1;} int g() const{return 2;}}; typedef int (C::*const MFP)() const; int main(){MFP p=&C::f; p=&C::g; return 0;}"
