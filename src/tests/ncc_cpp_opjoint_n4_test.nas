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
.str "struct PT { int v; PT():v(0){} PT& operator++(int d){ v = v + 1; return *this; } };\nPT& operator++(PT& p, int d){ p.v = p.v + 1; return p; }\nint main(){ PT t; t++; return 0; }\n"
