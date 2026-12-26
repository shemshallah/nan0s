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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int x; A(int a):x(a){}};\nstruct M{int z; M(int v):z(v){} int operator[](A& a){return z+a.x;}};\nint main(){A a(1); const A& cr=a; M m(2); int q=m[cr]; return q;}\n"
