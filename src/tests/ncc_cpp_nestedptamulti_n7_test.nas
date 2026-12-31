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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3] { return &g[i]; }\nint main(){ int (*(* const cp)(int))[3]=pick; int (*(* const * const cpp)(int))[3]=&cp; int (*(* const * const *ppc)(int))[3]=&cpp; **ppc=pick; return 0; }\n"
