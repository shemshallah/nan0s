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
.str "extern \"C\" int printf(const char*,...);\nstruct P{int *p; double *d; P(int *q,double *r):p(q),d(r){} operator int*(){return p;} operator double*(){return d;}}; int main(){int a[2]={1,2}; double b[2]={1.0,2.0}; P p(a,b); int *q=p+1; return *q; }"
