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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int v; B():v(0){} int operator+(int y){ return 1000 + v + y; } };\nstruct D : B { D():v(0){} };\nint operator+(D& d, int y){ return 2000 + d.v + y; }\nstruct M { int v; M():v(0){} int operator+(int y){ return 3000 + v + y; } };\nint operator+(const M& m, long long y){ return 4000 + m.v + (int)y; }\nint main(){ D d; d.v=5; M m; m.v=7; printf(\"%d %d\\n\", d+1, m+1); return 0; }\n"
