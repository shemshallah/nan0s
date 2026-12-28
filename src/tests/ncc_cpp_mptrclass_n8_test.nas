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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int x; }; struct P : private B { int w; };\nint main(){ int B::*pb = &B::x; int P::*pp = static_cast<int P::*>(pb); return 0; }\n"
