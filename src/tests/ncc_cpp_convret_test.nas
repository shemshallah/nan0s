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
.str "extern \"C\" int printf(const char*,...);\nclass C {\npublic:\n  int x;\n  C(int v): x(v+10) {}\n  int get(){ return x; }\n};\nclass U {\npublic:\n  int x;\n  U(int v): x(v+20) {}\n  U(const U& o): x(o.x+100) {}\n  int get(){ return x; }\n};\nclass H {\npublic:\n  U u = 4;\n  U v = 5;\n  H(){}\n};\nclass H2 {\npublic:\n  U u = 6;\n};\nclass Maker {\npublic:\n  int base;\n  Maker(int b): base(b) {}\n  C make(int v){ return v + base; }\n};\nC g(3);\nH2 gh;\nC makeC(int v){ return v; }\nC makeLocal(int v){ C c(v+1); return c; }\nC addC(int a, int b){ return a + b; }\nint main(){\n  C a = makeC(5);\n  C b = makeLocal(7);\n  printf(\"%d %d %d\\n\", a.get(), b.get(), g.x);\n  Maker m(5);\n  C c = m.make(3);\n  printf(\"%d\\n\", c.get());\n  H h; H2 h2;\n  printf(\"%d %d %d %d %d\\n\", h.u.x, h.v.x, h2.u.x, gh.u.x, addC(2,3).get());\n  return 0;\n}\n"
