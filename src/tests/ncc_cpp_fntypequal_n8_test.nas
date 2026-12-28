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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int f() & { return 1; } };\nint main(){ int (C::*p)() & = &C::f; int (C::*q)() && = p; return 0; }"
