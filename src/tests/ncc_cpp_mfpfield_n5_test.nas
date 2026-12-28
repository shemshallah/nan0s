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
.str "extern \"C\" int printf(const char*,...);\nint h(int x){return x;}\nstruct S { int (*fp)(int) noexcept; };\nint main(){ S s; s.fp = &h; return 0; }\n"
