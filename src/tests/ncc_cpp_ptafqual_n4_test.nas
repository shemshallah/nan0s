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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*gp)[3] = gm;\nstruct S { int (** const qq)[3] = &gp; };\nint main(){ S s; s.qq = &gp; return 0; }\n"
