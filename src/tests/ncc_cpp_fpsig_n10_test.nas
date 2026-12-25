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
.str "extern \"C\" int printf(const char*,...);\nint g1(int x){return x+1;} int g2(double x){return (int)x;} int g3(int x,int y){return x+y;} long g4(int x){return x;} int call(int (*p)(int)){return p(1);} int main(){int (*p)(double)=&g2; return call(p);}"
