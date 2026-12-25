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
.str "extern \"C\" int printf(const char*,...);\ntypedef int (*FN)(int); int gd(double x){return (int)x;} int h(FN cb){return cb(2);} int main(){int (*fp)(FN)=&h; return fp(&gd);}"
