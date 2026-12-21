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
.str "extern \"C\" int printf(const char*,...);\nint p(int x){ return 1; }\nint p(double x){ return 2; }\nstruct C {\n  int x;\n  C(int a):x(a){}\n  int operator+(int y){ return 300 + x + y; }\n  int operator+(double y){ return 400 + x + (int)y; }\n  int operator+(long long y){ return 500 + x + (int)y; }\n};\nstruct G { int x; G(int a):x(a){} };\nint operator*(const G& a, int y){ return 10; }\nint operator*(const G& a, double y){ return 20; }\nstruct CF { operator float(){ return 2.5f; } };\nint k(double x){ return 700; }\nint k(long long x){ return 800; }\nint main(){\n  bool b = true;\n  float fl = 2.5f;\n  long long ll = 3;\n  C c(1);\n  G g(4);\n  CF cf;\n  printf(\"a %d\\n\", p(b));\n  printf(\"b %d\\n\", c + fl);\n  printf(\"c %d\\n\", g * ll);\n  printf(\"d %d\\n\", k(cf));\n  return 0;\n}\n"
