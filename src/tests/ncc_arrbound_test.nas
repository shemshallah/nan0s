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
.str "int printf(const char*,...);\nint sum3(int a[static 3]) { return a[0] + a[1] + a[2]; }\nint sumc(const int a[const 4]) { return a[0] + a[3]; }\nint sumv(int a[volatile 3]) { return a[1]; }\nint sumsc(int a[static const 5]) { return a[4]; }\nint sumcs(int a[const static 5]) { return a[4]; }\nint proto(int a[static 3]);\nint proto(int a[static 3]) { return a[2]; }\nint main(){ int x[5] = {1,2,3,4,5}; printf(\"%d %d %d %d %d %d\\n\", sum3(x), sumc(x), sumv(x), sumsc(x), sumcs(x), proto(x)); return 0; }\n"
