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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int v; A(int x):v(x){} private: operator int(){ return v; } };\nint main(){ A a(4); return a.operator int(); }\n"
