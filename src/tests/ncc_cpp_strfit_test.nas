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
.str "extern \"C\" int printf(const char*,...);\nstruct F { char s[3] = \"ab\"; char t[4] = \"abc\"; char u[5] = \"abc\"; };\nint main(){ F f; printf(\"%d %d %d\\n\",f.s[1],f.t[2],f.u[2]); return 0;}\n"
