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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int v; C(int x):v(x){}}; C makeC(int x){return C(x);} int f(){ static C& r = makeC(5); return r.v; } int main(){return f();}"
