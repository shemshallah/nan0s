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
.str "extern \"C\" int printf(const char*,...);\nvoid f(int& x){} void g(const int& c){ f(c); } int main(){ int x=5; g(x); return 0; }\n"
