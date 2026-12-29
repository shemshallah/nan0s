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
.str "extern \"C\" int printf(const char*,...);\nstruct M { int v; M():v(7){} int get() const { return v; } };\nstruct MF { int (M::* const mp)() const; MF(): mp(&M::get) {} };\nint main(){ MF f; f.mp = &M::get; return 0; }\n"
