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
.str "extern \"C\" int printf(const char*,...);\ntypedef int R() noexcept;\nstruct C { int g(){ return 1; } };\nint main(){ R C::*p = &C::g; return 0; }"
