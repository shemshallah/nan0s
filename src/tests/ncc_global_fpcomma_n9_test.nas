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
.str "extern \"C\" int printf(const char*,...);\nint f(int x){return x;}\nint h(double x){return (int)x;}\nint (*a)(int), (*b)(int);\nint main(){ a=f; b=h; return 0; }\n"
