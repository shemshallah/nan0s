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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int* const p; B(int*q):p(q){}}; struct D:B{D(int*q):B(q){}}; int main(){int y=2,z=3; D d(&y); d.p=&z; return 0;}"
