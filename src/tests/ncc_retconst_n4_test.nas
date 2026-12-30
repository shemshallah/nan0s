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
.str "extern \"C\" int printf(const char*,...);\nconst int cf(int x){ return x; }\nstruct S { static int (*fp)(int); };\nconst int (*S::fp)(int)=cf;\nint main(){ return 0; }\n"
