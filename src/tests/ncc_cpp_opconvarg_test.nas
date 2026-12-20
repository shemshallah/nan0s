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
.str "extern \"C\" int printf(const char*,...);\nstruct M {\n  int x;\n  M(int a):x(a){}\n  int operator+(double y){ return 100 + x + (int)(y * 2); }\n  int operator*(long long y){ return 200 + x + (int)y; }\n  int operator-(float y){ return 300 + x + (int)y; }\n  int operator/(int y){ return 500 + x + y; }\n};\nstruct F {\n  int x;\n  F(int a):x(a){}\n};\nint operator+(const F& a, double y){ return 400 + a.x + (int)y; }\nint operator+(double y, const F& a){ return 500 + (int)y + a.x; }\nint operator*(const F& a, long long y){ return 600 + a.x + (int)y; }\nint operator-(const F& a, float y){ return 700 + a.x + (int)y; }\nint operator/(const F& a, int y){ return 800 + a.x + y; }\nstruct B { int x; B(int a):x(a){} };\nint operator+(B b, double y){ return 900 + b.x + (int)y; }\nstruct CM {\n  int x;\n  CM(int a):x(a){}\n  CM& operator+=(double y){ x = x + (int)(y * 2); return *this; }\n  CM& operator*=(long long y){ x = x + (int)y; return *this; }\n};\nstruct CF { int x; CF(int a):x(a){} };\nCF& operator+=(CF& a, double y){ a.x = a.x + (int)(y * 2); return a; }\nCF& operator*=(CF& a, long long y){ a.x = a.x + (int)y; return a; }\nint main(){\n  M m(5);\n  float f2 = 2.0f;\n  printf(\"m %d %d %d %d\\n\", m + 3, m * 4, m - 2, m / f2);\n  F f(6);\n  int z = 3;\n  printf(\"f %d %d\\n\", f + z, z + f);\n  printf(\"g %d %d %d\\n\", f * 4, f - 2, f / f2);\n  B b(7);\n  printf(\"b %d\\n\", b + 2);\n  CM cm(5);\n  cm += 3;\n  printf(\"h %d\\n\", cm.x);\n  cm *= 4;\n  printf(\"i %d\\n\", cm.x);\n  CF cf(10);\n  cf += 2;\n  printf(\"j %d\\n\", cf.x);\n  int q = (cf *= 7).x;\n  printf(\"k %d %d\\n\", cf.x, q);\n  return 0;\n}\n"
