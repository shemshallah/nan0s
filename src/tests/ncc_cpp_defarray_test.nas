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
.str "extern \"C\" int printf(const char*,...);\nint gi = 9;\nstruct A { int v; A(int x){ v = x; } };\nstruct F {\n  int a[3] = {1,2,3};\n  int m[2][2] = {{4,5},{6,7}};\n  int *pa[2] = {&gi, 0};\n  A arr[2] = {A(8), A(9)};\n};\nint main(){ F f; printf(\"%d %d %d %d %d %d %d\\n\", f.a[0], f.a[2], f.m[0][1], f.m[1][0], *f.pa[0], f.arr[0].v, f.arr[1].v); return 0; }\n"
