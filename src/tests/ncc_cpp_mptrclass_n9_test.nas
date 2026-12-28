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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; }; struct P : private B { int w; };\nint main(){ int P::*pp = &P::w; int B::*bp = static_cast<int B::*>(pp); return 0; }\n"
