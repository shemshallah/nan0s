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
.str "struct M { int f(int x){return 1;} int f(long long x){return 2;} };\nint main(){ M m; return m.f(3.5); }\n"
