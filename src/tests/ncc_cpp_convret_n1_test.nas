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
.str "class E {\npublic:\n  int x;\n  explicit E(int v): x(v) {}\n};\nE makeE(){ return 3; }\nint main(){ return 0; }\n"
