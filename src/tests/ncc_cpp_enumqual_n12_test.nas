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
.str "extern \"C\" int printf(const char*,...);\nstruct H1 { enum class E { A=1 }; }; struct H2 { enum class E { B=2 }; }; struct D : H1, H2 {};\nint main(){ return D::E::A; }"
