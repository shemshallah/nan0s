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
.str "struct E { explicit operator int(){ return 5; } };\nstruct CM { int x; CM(int a):x(a){} CM& operator*=(int y){ x = x + y; return *this; } };\nint main(){ CM c(1); E e; c *= e; return 0; }\n"
