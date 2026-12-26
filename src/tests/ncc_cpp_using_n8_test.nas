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
.str "extern \"C\" int printf(const char*,...);\nstruct C { using CIP = int* const; };\nint main(){ int x = 1, y = 2; C::CIP p = &x; p = &y; return 0; }\n"
