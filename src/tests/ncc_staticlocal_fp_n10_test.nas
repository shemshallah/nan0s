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
.str "extern \"C\" int printf(const char*,...);\nint f(int x){return x+1;} int g(int x){return x*2;} double h(double x){return x;} int arrA[2]={7,8}; int arrB[2]={9,10}; int arr3[3]={1,2,3}; const int ca[2]={4,5};\nstruct C { int m(){return 5;} int n(){return 6;} }; struct D { int m(){return 7;} };\nint main(){ static int (C::* const mp)()=&C::m; mp=&C::n; return 0; }\n"
