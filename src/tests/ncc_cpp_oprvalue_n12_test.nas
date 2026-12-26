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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int y; B(int b):y(b){}};\nstruct F{int x; F(int a):x(a){}};\nint operator+=(F& a,B& b){a.x=a.x+b.y; return a.x;}\nint main(){F f(1); int r=(f+=B(2)); return r;}\n"
