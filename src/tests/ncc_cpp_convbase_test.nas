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
.str "extern \"C\" int printf(const char*,...);\nstruct B { int v; B(int a):v(a){} };\nstruct D : B { D(int a):B(a+10){} };\nstruct A { int a; D d; A(int x):a(x),d(x){} operator D&(){ return d; } };\nstruct AV { int a; AV(int x):a(x){} operator D(){ return D(a); } };\nstruct V { int x; V(int a):x(a){} };\nstruct M { int m; M(int x):m(x){} int operator+(const B& b){ return 3000 + m*100 + b.v; } };\nint take(const B& b){ return 1000 + b.v; }\nint operator+(const V& v, const B& b){ return 2000 + v.x*100 + b.v; }\nint operator*(const V& v, B b){ return 4000 + v.x*100 + b.v; }\nint main(){\n  A a(3); AV av(3); V v(5); M m(4);\n  printf(\"a %d\\n\", take(a));\n  printf(\"b %d\\n\", take(av));\n  B& r = a;\n  printf(\"c %d\\n\", r.v);\n  r.v = 20;\n  printf(\"d %d\\n\", a.d.v);\n  const B& cr = av;\n  printf(\"e %d\\n\", cr.v);\n  printf(\"f %d\\n\", v + a);\n  printf(\"g %d\\n\", v + av);\n  printf(\"h %d\\n\", m + a);\n  printf(\"i %d\\n\", v * a);\n  printf(\"j %d\\n\", v * av);\n  return 0;\n}\n"
