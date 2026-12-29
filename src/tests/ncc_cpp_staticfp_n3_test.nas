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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){return x+1;}\nint dec(int x){return x-1;}\nint add(int a,int b){return a+b;}\nstruct In { inline static int (* const cfp)(int) = dec; };\nint main(){ In::cfp = inc; return 0; }\n"
