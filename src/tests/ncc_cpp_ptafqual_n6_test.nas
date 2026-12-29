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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){return x+1;}\nint (* const gfp)(int) = inc;\nstruct S { int (* const *fp)(int) = &gfp; };\nint main(){ S s; *s.fp = inc; return 0; }\n"
