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
.str "struct A { int get() const { return 1; } private: int secret() const { return 2; } };\nint main(){ A a; return a.secret(); }\n"
