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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int x; C(int a):x(a){} operator int(){return 10+x;}}; int f(int a){return a+100;} int f(double a){return (int)a+200;} int main(){const C c(1); return f(c);}"
