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
.str "extern \"C\" int printf(const char*,...);\nint g = 7;\nstruct A { int v; A(){ v = 5; } operator int(){ return v; } };\nstruct F {\n  int x = 1 + 2;\n  double d = 1.5;\n  bool b = \"abc\";\n  int m = x;\n  int y = g;\n  int c = (long long)\"abc\" != 0 ? 1 : 0;\n  int z = sizeof(int);\n  int q = A();\n};\nint main(){ F f; printf(\"%d %d %d %d %d %d %d %d\\n\", f.x, (int)f.d, (int)f.b, f.m, f.y, f.c, f.z, f.q); return 0; }\n"
