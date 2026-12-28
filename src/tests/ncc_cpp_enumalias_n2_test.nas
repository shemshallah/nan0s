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
.str "extern \"C\" int printf(const char*,...);\nenum class E { A=1 };\nusing EA = E;\nint arr[EA::Nope];\nint main(){ return 0; }"
