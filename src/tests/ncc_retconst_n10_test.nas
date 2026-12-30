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
.str "extern \"C\" int printf(const char*,...);\nconst int cf(int x){ return x; }\nint ig(int x){ return x; }\nint main(){ const int (*p)(int)=cf; int (*q)(int)=ig; p=q; return 0; }\n"
