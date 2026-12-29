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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint inc(int x){return x+1;}\nint dec(int x){return x-1;}\nstruct S { static int (* const ca[2])[3]; };\nint (* const S::ca[2])[3] = { gm, &gm[2] };\nint main(){ S::ca[0] = &gm[1]; return 0; }\n"
