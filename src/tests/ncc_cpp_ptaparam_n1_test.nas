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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nconst int (*cpick(int i))[3] { return &gm[i]; }\nint (*apply(double (*(*cb)(int))[3]))[3] { return 0; }\nint main(){ apply(pick); return 0; }\n"
