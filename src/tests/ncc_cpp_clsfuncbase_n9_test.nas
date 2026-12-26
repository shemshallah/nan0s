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
.str "extern \"C\" int printf(const char*,...);\nstruct C { typedef int (*Fn)(int); };\nint take(double x){ return (int)x; }\nint main(){ C::Fn f = &take; return 0; }\n"
