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
.str "extern \"C\" int printf(const char*,...);\nint f(int x){return x;}\nconst int x=5;\nint (*a)(int)=f, *p=&x;\nint main(){return 0;}\n"
