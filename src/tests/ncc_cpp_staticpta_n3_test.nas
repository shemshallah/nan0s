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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nstruct S { static const int (*cp)[3]; };\nconst int (*S::cp)[3] = gm;\nint main(){ S::cp[0][0] = 5; return 0; }\n"
