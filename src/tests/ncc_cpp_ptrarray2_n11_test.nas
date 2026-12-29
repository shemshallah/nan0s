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
.str "const int cm[2][3] = {{1,2,3},{4,5,6}};\nint (*f())[3] { return cm; }\nint main(){ return 0; }\n"
