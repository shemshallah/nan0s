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
.str "extern \"C\" int printf(const char*,...);\nstruct Q{int x; Q(int a):x(a){} int operator-() & {return 100+x;}};\nint main(){int r=-Q(1); return r;}\n"
