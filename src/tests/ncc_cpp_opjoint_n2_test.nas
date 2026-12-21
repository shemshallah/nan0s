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
.str "struct U { int v; U():v(0){} int operator-(){ return v; } };\nint operator-(U& u){ return u.v; }\nint main(){ U u; int z = -u; return z; }\n"
