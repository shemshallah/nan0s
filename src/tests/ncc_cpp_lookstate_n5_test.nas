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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int b; B(int v):b(v){}}; struct C{int c; explicit C(B b):c(b.b){} C(int x):c(x){}}; int main(){B b(3); C c = b; return c.c;}"
