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
.str "struct P { int v; P(int x):v(x){} };\nstruct Q { int v; Q(int x):v(x){} };\nint a(P p){return 1;}\nint a(Q q){return 2;}\nint main(){ return a(1); }\n"
