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
.str "extern \"C\" int printf(const char*,...);\nclass Outer { enum E { A=1 }; };\nint main(){ enum Outer::E e = (enum Outer::E)1; return (int)e; }"
