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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int x; A(int a):x(a){}};\nint operator+(A&& a,int b){return 100+a.x+b;}\nint main(){A a(1); int r=a+2; return r;}\n"
