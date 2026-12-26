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
.str "extern \"C\" int printf(const char*,...);\nstruct T{int v; T(int x):v(x){}};\nstruct B{int y; B(int b):y(b){} operator T(){return T(20+y);}};\nstruct A{int x; A(int a):x(a){}};\nint operator+=(A& a,T t){a.x=a.x+t.v; return a.x;}\nint main(){A a(1); const B cb(2); int r=(a+=cb); return r;}\n"
