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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  int x;\n  C(int a):x(a){}\n  operator int() const { return 10 + x; }\n  operator double(){ return 20.5 + x; }\n};\nstruct D {\n  int x;\n  D(int a):x(a){}\n  operator double() const { return 30.5 + x; }\n  operator int(){ return 40 + x; }\n};\nstruct E {\n  int x;\n  E(int a):x(a){}\n  operator int() const { return 50 + x; }\n  operator double() const { return 60.5 + x; }\n};\nint f(int a){ return a + 100; }\nint f(double a){ return (int)a + 200; }\nint main(){\n  const C cc(1);\n  C cn(1);\n  const C& cr = cn;\n  C& nr = cn;\n  const C* cp = &cn;\n  printf(\"a %d %d %d %d %d\\n\", f(cc), f(cn), f(cr), f(nr), f(*cp));\n  const D dc(2);\n  D dn(2);\n  printf(\"b %d %d\\n\", f(dc), f(dn));\n  const E ec(3);\n  E en(3);\n  int ei = ec;\n  double ed = ec;\n  int ni = en;\n  double nd = en;\n  printf(\"c %d %d %d %d\\n\", ei, (int)ed, ni, (int)nd);\n  return 0;\n}\n"
