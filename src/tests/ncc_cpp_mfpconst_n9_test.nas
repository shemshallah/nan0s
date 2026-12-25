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
.str "extern \"C\" int printf(const char*,...);\nclass C{public:int x; C():x(3){} int get() const {return x+10;} int get(){return x+20;}}; int call(const C& c, int (C::*p)() const){return (c.*p)();} int main(){C c; int (C::*p)()=&C::get; return call(c,p);}"
