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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int x; C(int a):x(a){} operator int(){return 100+x;}}; int main(){const C c(3); switch(c){case 1:return 1;default:return 2;}}"
