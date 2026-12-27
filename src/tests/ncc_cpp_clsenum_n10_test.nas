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
.str "extern \"C\" int printf(const char*,...);\nstruct B1 { enum E { A = 1 }; };\nstruct B2 { enum E { A = 2 }; };\nstruct D : B1, B2 { int f(){ return A; } };\nint main(){ D d; return d.f(); }\n"
