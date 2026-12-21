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
.str "struct CT { int v; CT():v(0){} CT& operator+=(int y){ v = v + y; return *this; } };\nCT& operator+=(CT& t, int y){ t.v = t.v + y; return t; }\nint main(){ CT t; t += 1; return 0; }\n"
