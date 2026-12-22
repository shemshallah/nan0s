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
.str "extern \"C\" int printf(const char*,...);\nstruct A { explicit operator int(){ return 5; } operator double(){ return 2.5; } };\nstruct B { explicit operator bool(){ return true; } operator int(){ return 0; } };\nstruct C { explicit operator int(){ return 5; } operator long long(){ return 7; } };\nstruct R { int v; R():v(3){} explicit operator int&(){ return v; } operator double(){ return 2.5; } };\nint take(int x){ return x + 10; }\nint f(bool b){ return b ? 1 : 2; }\nint g(int x){ return x + 5; }\nint ret(){ A a; return a; }\nint main(){\n  A a; C c; B b; R r;\n  int ai = a;\n  int aj = take(a);\n  double ad = a;\n  int ax = 9; ax = a;\n  int ci = c;\n  int cj = take(c);\n  bool bb = b;\n  int bi = b;\n  int ri = r;\n  double rd = r;\n  int fs = f(b);\n  int gs = g(b);\n  printf(\"a %d %d %d %d %d\\n\", ai, aj, (int)ad, ax, ret());\n  printf(\"b %d %d %d %d\\n\", ci, cj, bb, bi);\n  printf(\"c %d %d %d %d %d %d\\n\", ri, (int)rd, (int)a, static_cast<int>(a), fs, gs);\n  return 0;\n}\n"
