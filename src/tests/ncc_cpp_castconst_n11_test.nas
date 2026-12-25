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
.str "extern \"C\" int printf(const char*,...);\nstruct A{int v; A():v(1){}}; struct B{int v; B():v(1){}}; struct P{virtual ~P(){}}; struct D:P{int d; D():d(2){}}; struct C{int get() const {return 1;} int get(){return 2;}}; int main(){C c; int (C::*p)() const=&C::get; int (C::*q)()=static_cast<int (C::*)()>(p); return (c.*q)();}"
