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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nconst int (*cpick(int i))[3] { return &gm[i]; }\nusing U4 = int (*(*)(int))[4];\nU4 u = pick;\nint main(){return 0;}\n"
