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
.str "struct G { int gm(){ return 1; } };\nstruct F { int (G::**p)(); };\nint main(){ F f; G g; int (G::*mp)() = &G::gm; f.p = &mp; return (g.*f.p)(); }\n"
