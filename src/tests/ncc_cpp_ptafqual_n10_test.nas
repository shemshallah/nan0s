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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (* const gcp)[3] = gm;\nstruct S { int (* const * const both)[3] = &gcp; };\nint main(){ S s; *s.both = gm; return 0; }\n"
