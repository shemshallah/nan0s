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
.str "extern \"C\" int printf(const char*,...);\nstruct Outer { struct Inner { int get(); }; };\nint Outer::Nope::get(){ return 1; }\nint main(){ return 0; }\n"
