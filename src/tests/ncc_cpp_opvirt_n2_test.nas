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
.str "struct B { virtual int operator[](int i){ return i; } };\nstruct D : B { private: int operator[](int i){ return 20+i; } };\nint main(){ D d; return d[1]; }\n"
