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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int x; A(int a):x(a){}};\nint getr(A& a){return a.x;}\nint main(){A a(1); A& r=a; int (*fp)(A&)=&getr; const A& cr=a; int q=fp(cr); return q;}\n"
