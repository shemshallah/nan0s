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
.str "extern \"C\" int printf(const char*,...);\nstruct C{int x; C(int a):x(a){} int operator+(int a){return 100+x+a;} int operator[](int i){return 300+x+i;} int operator()(int i){return 500+x+i;} int operator-(){return 800+x;} int operator+(){return 900+x;} int operator!(){return 500+x;} int operator~(){return 600+x;} int operator++(){x=x+1;return 900+x;} int operator++(int d){x=x+2;return 950+x;} int operator&&(int a){return 100+x+a;} int operator||(int a){return 200+x+a;}}; int main(){C c(3); const C* p=&c; return (*p)(1);}"
