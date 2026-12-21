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
.str "struct B { int v; B():v(0){} B& operator+=(int y){ v = v + 100; return *this; } };\nstruct D : B { D():v(0){} };\nD& operator+=(D& d, long long y){ d.v = d.v + 200; return d; }\nint main(){ D d; d.v = 5; d += 1; return d.v; }\n"
