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
.str "extern \"C\" int printf(const char*,...);\nstruct CM {\n  int x;\n  CM(int a):x(a){}\n  CM& operator+=(double y){ x = x + (int)(y * 2); return *this; }\n  CM& operator*=(long long y){ x = x + (int)y; return *this; }\n  CM& operator-=(int y){ x = x - y; return *this; }\n};\nstruct CF { int x; CF(int a):x(a){} };\nCF& operator+=(CF& a, double y){ a.x = a.x + (int)(y * 2); return a; }\nCF& operator*=(CF& a, long long y){ a.x = a.x + (int)y; return a; }\nCF& operator-=(CF& a, int y){ a.x = a.x - y; return a; }\nstruct CO { int x; CO(int a):x(a){} };\nint operator+=(CO& a, int y){ a.x = a.x + 100 + y; return a.x; }\nint operator+=(CO& a, double y){ a.x = a.x + 200 + (int)y; return a.x; }\nint operator+=(CO& a, long long y){ a.x = a.x + 300 + (int)y; return a.x; }\nint main(){\n  CM cm(5);\n  cm += 2.5; printf(\"a %d\\n\", cm.x);\n  cm += 3; printf(\"b %d\\n\", cm.x);\n  cm *= 4LL; printf(\"c %d\\n\", cm.x);\n  cm *= 2; printf(\"d %d\\n\", cm.x);\n  cm *= 3.75; printf(\"e %d\\n\", cm.x);\n  cm -= 7.5; printf(\"f %d\\n\", cm.x);\n  cm -= 4LL; printf(\"g %d\\n\", cm.x);\n  cm -= 2; printf(\"h %d\\n\", cm.x);\n  int cq = (cm += 1.5).x; printf(\"i %d %d\\n\", cm.x, cq);\n  CF cf(10);\n  cf += 2.5; printf(\"j %d\\n\", cf.x);\n  cf += 3; printf(\"k %d\\n\", cf.x);\n  cf *= 4LL; printf(\"l %d\\n\", cf.x);\n  cf *= 2; printf(\"m %d\\n\", cf.x);\n  cf *= 3.75; printf(\"n %d\\n\", cf.x);\n  cf -= 7.5; printf(\"o %d\\n\", cf.x);\n  cf -= 4LL; printf(\"p %d\\n\", cf.x);\n  int fq = (cf *= 3LL).x; printf(\"q %d %d\\n\", cf.x, fq);\n  CO co(1);\n  co += 2.5; printf(\"r %d\\n\", co.x);\n  co += 4LL; printf(\"s %d\\n\", co.x);\n  co += 3; printf(\"t %d\\n\", co.x);\n  return 0;\n}\n"
