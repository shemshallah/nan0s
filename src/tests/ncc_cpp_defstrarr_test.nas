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
.str "extern \"C\" int printf(const char*,...);\nstruct F {\n  char s[4] = \"abc\";\n  char t[4] = {'x','y','z',0};\n  char u[5] = \"hi\";\n};\nint main(){ F f; printf(\"%d %d %d %d %d %d %d\\n\", f.s[0], f.s[2], f.s[3], f.t[0], f.t[2], f.u[0], f.u[1]); return 0; }\n"
