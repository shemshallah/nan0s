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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int v; C(int x):v(x){}}; struct R{int r; R():r(1){}}; int f(){ static const C& r = R(); return 0; } int main(){return f();}"
