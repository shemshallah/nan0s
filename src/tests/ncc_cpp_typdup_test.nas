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
.str "extern \"C\" int printf(const char*,...);\nstruct C {\n  typedef int T;\n  using U = int;\n  struct N;\n  struct N;\n  struct N { int x; };\n  struct N *p;\n  enum E { A };\n  enum E *ep;\n  int field;\n  int f();\n};\nint C::f(){ return field; }\nint main(){\n  C::T t = 1;\n  C::U u = 2;\n  C::N n;\n  n.x = 3;\n  C c;\n  c.field = 4;\n  printf(\"%d %d %d %d %d\\n\", t + u, n.x, (int)C::A, c.field, c.f());\n  return 0;\n}\n"
