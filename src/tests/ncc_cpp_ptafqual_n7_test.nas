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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){return x+1;} int dec(int x){return x-1;}\nstruct S { int (* const f)(int) = inc; };\nint main(){ S s; s.f = dec; return 0; }\n"
