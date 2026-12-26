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
.str "extern \"C\" int printf(const char*,...);\nstruct C { typedef int (* const CF)(int); };\nint add1(int x){ return x+1; }\nint twice(int x){ return x*2; }\nint main(){ C::CF f = &add1; f = &twice; return 0; }\n"
