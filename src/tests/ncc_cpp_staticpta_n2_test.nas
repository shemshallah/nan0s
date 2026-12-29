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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nstruct S { static int (* const kp)[3]; };\nint (* const S::kp)[3] = gm;\nint main(){ S::kp = &gm[1]; return 0; }\n"
