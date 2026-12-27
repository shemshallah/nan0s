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
.str "extern \"C\" int printf(const char*,...);\nclass C { protected: struct Inner { int v; }; };\nstruct D : private C { };\nint main(){ D::Inner x; return 0; }\n"
