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
.str "extern \"C\" int printf(const char*,...);\ntypedef int A(int a[2][3]);\nint f(int a[2][5]){return a[0][0];}\nint main(){ A* p = &f; return 0; }\n"
