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
.str "extern \"C\" int printf(const char*,...);\nclass O { enum E : short; };\nenum O::E : short { A=1 };\nint main(){ enum O::E e=A; return 0; }"
