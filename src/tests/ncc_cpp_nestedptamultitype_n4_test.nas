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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3]{return &g[i];}\nusing U2 = int (*(* const *)(int))[3];\nint main(){ using V = int (*(*)(int))[3]; int (*(*fp)(int))[3]=pick; V x=&fp; U2 u=&x; return 0; }\n"
