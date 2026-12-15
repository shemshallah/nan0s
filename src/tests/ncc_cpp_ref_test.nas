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
.str "extern \"C\" int putchar(int);\nint inc(int &r){r=r+1;return r;}\nint addref(int &a,int &b){return a+b;}\nint g=40;\nint &gr=g;\nint main(){int x=1;int &r=x;r=41;int y=inc(x);int s=addref(r,g);int *p=&x;int *&rp=p;*rp=7;int sz=sizeof(r);putchar(48+(x==7));putchar(48+(y==42));putchar(48+(s==82));putchar(48+(sz==4));putchar(48+(gr==40));gr=9;putchar(48+(g==9));putchar(10);return 0;}\n"
