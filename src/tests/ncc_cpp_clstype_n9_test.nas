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
.str "extern \"C\" int printf(const char*,...);\nstruct C { typedef const int* CPI; };\nint main(){ int x = 1; C::CPI p = &x; *p = 3; return 0; }\n"
