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
.str "extern \"C\" int printf(const char*,...);\nclass D{public:int get() const {return 1;}}; int main(){D d; int (D::*p)()=&D::get; return (d.*p)();}"
