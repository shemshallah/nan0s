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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nstruct S { int (* const a[2])[3]; };\nint main(){ S s; s.a[0] = gm; return 0; }\n"
