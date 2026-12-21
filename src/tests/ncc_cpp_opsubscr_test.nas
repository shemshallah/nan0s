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
.str "extern \"C\" int printf(const char*,...);\nstruct Arr {\n  int a[4];\n  Arr(){ a[0]=10; a[1]=20; a[2]=30; a[3]=40; }\n  int& operator[](int i){ return a[i]; }\n};\nstruct Idx { int i; Idx(int x):i(x){} operator int(){ return i; } };\nstruct Map {\n  int v[3];\n  Map(){ v[0]=1; v[1]=2; v[2]=3; }\n  int operator[](long long i){ return 100 + v[(int)i]; }\n};\nstruct O { int a[2]; O(); int& operator[](int i); };\nO::O(){ a[0]=6; a[1]=9; }\nint& O::operator[](int i){ return a[i]; }\nint main(){\n  Arr x;\n  printf(\"a %d\\n\", x[1]);\n  x[2] = 77;\n  printf(\"b %d\\n\", x[2]);\n  long long k = 2;\n  printf(\"c %d\\n\", x[k]);\n  Idx idx(3);\n  printf(\"d %d\\n\", x[idx]);\n  Map m;\n  printf(\"e %d\\n\", m[1]);\n  printf(\"f %d\\n\", x[x[1] - 19]);\n  O o;\n  printf(\"g %d %d\\n\", o[0], o[1]);\n  return 0;\n}\n"
