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
.str "extern \"C\" int putchar(int);\nconstexpr int N=3;\nstatic_assert(N==3, \"N\");\nalignas(4) int a=1;\nint main(){bool ok=true;int *p=nullptr;if(!ok||p!=nullptr||a!=1)return 1;for(int i=0;i<N;i++)putchar(65+i);putchar(10);return 0;}\n"
