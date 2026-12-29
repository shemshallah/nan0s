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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nstruct S { int (* const p)[3] = gm; };\nint main(){ S s; s.p = gm; return 0; }\n"
