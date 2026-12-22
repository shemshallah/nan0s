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
.str "struct C { int x; private: C(int v):x(v){} };\nvoid take(const C& c){}\nint main(){ take(5); return 0; }\n"
