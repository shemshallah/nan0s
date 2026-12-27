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
.str "extern \"C\" int printf(const char*,...);\nint main(){ { struct L { int get(){ typedef int Secret; return 1; } }; L l; l.get(); Secret x=3; return x; } return 0; }"
