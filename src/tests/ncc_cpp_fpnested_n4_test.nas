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
.str "extern \"C\" int printf(const char*,...);\nint h(int (*cb)(int),int x){return cb(x);} int (*fp)(int (*)(int),int)=&h; int main(){int (*d)(double)=0; return fp(d,2);}"
