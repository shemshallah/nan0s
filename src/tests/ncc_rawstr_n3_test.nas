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
.str "int main(){ const char *s = R\"aaaaaaaaaaaaaaaaa(hi)aaaaaaaaaaaaaaaaa\"; return 0; }\n"
