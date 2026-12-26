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
.str "extern \"C\" int printf(const char*,...);\nstruct C { typedef const int CI; CI x; C(int v):x(v){} };\nint main(){ C c(4); c.x = 5; return 0; }\n"
