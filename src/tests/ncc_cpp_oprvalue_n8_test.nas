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
.str "extern \"C\" int printf(const char*,...);\nstruct Q{int x; Q(int a):x(a){} int operator+(int b) && {return 100+x+b;}};\nint main(){Q q(1); int r=q+2; return r;}\n"
