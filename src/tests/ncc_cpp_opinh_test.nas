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
.str "extern \"C\" int printf(const char*,...);\nstruct B1 { int v; B1():v(10){} int operator+(int y){ return 100 + v + y; } };\nstruct B2 { int w; B2():w(20){} int operator+(double y){ return 200 + w + (int)y; } };\nstruct D : B1, B2 { int d; D():d(3){} };\nint main(){ D x; printf(\"%d %d\\n\", x + 3, x + 3.5); return 0; }\n"
