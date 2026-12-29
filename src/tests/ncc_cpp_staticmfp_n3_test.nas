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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int v; C():v(7){} int f(int x){return v+x;} int g() const {return v+2;} };\nstruct D { int v; D():v(3){} int f(int x){return v+x;} };\nstruct S { inline static int (C::* const mp[2])(int) = { &C::f, &C::f }; };\nint main(){ S::mp[0] = &C::f; return 0; }\n"
