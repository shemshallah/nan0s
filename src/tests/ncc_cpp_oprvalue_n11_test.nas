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
.str "extern \"C\" int printf(const char*,...);\nstruct B{int y; B(int b):y(b){}};\nstruct M{int x; M(int a):x(a){} int operator+=(B& b){x=x+b.y; return x;}};\nint main(){M m(1); int r=(m+=B(2)); return r;}\n"
