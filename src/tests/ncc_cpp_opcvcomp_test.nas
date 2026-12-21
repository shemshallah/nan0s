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
.str "extern \"C\" int printf(const char*,...);\nstruct A { int v; A(int a):v(a){} operator int(){ return v; } };\nstruct AD { double d; AD(double a):d(a){} operator double(){ return d; } };\nstruct CM {\n  int x;\n  CM(int a):x(a){}\n  CM& operator+=(double y){ x = x + (int)(y * 2); return *this; }\n  CM& operator*=(int y){ x = x + y; return *this; }\n  CM& operator-=(long long y){ x = x - (int)y; return *this; }\n};\nstruct CF { int x; CF(int a):x(a){} };\nCF& operator+=(CF& a, double y){ a.x = a.x + (int)(y * 2); return a; }\nCF& operator*=(CF& a, int y){ a.x = a.x + y; return a; }\nCF& operator-=(CF& a, long long y){ a.x = a.x - (int)y; return a; }\nint main(){\n  CM cm(5);\n  A a(3);\n  AD ad(2.5);\n  cm += a; printf(\"a %d\\n\", cm.x);\n  cm *= a; printf(\"b %d\\n\", cm.x);\n  cm += ad; printf(\"c %d\\n\", cm.x);\n  cm *= ad; printf(\"d %d\\n\", cm.x);\n  cm -= ad; printf(\"e %d\\n\", cm.x);\n  int q = (cm += a).x; printf(\"f %d %d\\n\", cm.x, q);\n  CF cf(10);\n  cf += a; printf(\"g %d\\n\", cf.x);\n  cf *= a; printf(\"h %d\\n\", cf.x);\n  cf += ad; printf(\"i %d\\n\", cf.x);\n  cf *= ad; printf(\"j %d\\n\", cf.x);\n  cf -= ad; printf(\"k %d\\n\", cf.x);\n  int fq = (cf += a).x; printf(\"l %d %d\\n\", cf.x, fq);\n  return 0;\n}\n"
