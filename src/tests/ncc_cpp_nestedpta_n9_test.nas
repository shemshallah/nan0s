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
.str "extern \"C\" int printf(const char*,...);\nint gm[2][3];\nint (*pick(int a, int b))[3];\nint (*(*pf)(int))[3] = pick;\nint main(){return 0;}\n"
