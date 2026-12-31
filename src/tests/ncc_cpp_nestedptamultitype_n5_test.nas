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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3]{return &g[i];}\nusing U3 = int (*(* const * const *)(int))[3];\nint main(){ int (*(* const cp)(int))[3]=pick; U3 u=static_cast<int (*(* const *)(int))[3]>(&cp); return 0; }\n"
