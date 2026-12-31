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
.str "extern \"C\" int printf(const char*,...);\nint g[4][3];\nint (*pick(int i))[3]{return &g[i];}\nint g2[4][2];\nint (*pick2(int i))[2]{return &g2[i];}\nint (*(* const gcp)(int))[3]=pick;\nint (*(*gfp)(int))[3]=pick;\nstruct S { static const int (*(* const *spp)(int))[3]; };\nconst int (*(* const *S::spp)(int))[3]=&gcp;\nint main(){return 0;}\n"
