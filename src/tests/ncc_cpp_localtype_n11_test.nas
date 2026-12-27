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
.str "extern \"C\" int printf(const char*,...);\nint main(){ struct L { int get(){ typedef int Z; Z x=5; return x; } int get2(){ Z y=7; return y; } }; L l; return l.get(); }"
