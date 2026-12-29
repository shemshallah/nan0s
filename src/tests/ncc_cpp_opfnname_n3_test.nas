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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int v; };\nstruct C { operator int(); };\nint A::operator int(){ return 0; }\nint main(){return 0;}\n"
