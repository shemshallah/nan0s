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
.str "extern \"C\" int printf(const char*,...);\nstruct C { int v; C(int x):v(x){ printf(\"c %d\\n\", v); } ~C(){ printf(\"d %d\\n\", v); } };\nvoid take(const C& c){ printf(\"t %d\\n\", c.v); }\nvoid mix(int a, const C& c, int b){ printf(\"m %d %d %d\\n\", a, c.v, b); }\nvoid two(const C& a, const C& b){ printf(\"w %d %d\\n\", a.v, b.v); }\nvoid takei(const int& x){ printf(\"i %d\\n\", x); }\nstruct H {\n  void take(const C& c){ printf(\"h %d\\n\", c.v); }\n  void takei(const int& x){ printf(\"j %d\\n\", x); }\n};\nstruct K { K(const C& c){ printf(\"k %d\\n\", c.v); } };\nvoid f(int x){ printf(\"f %d\\n\", x); }\nvoid f(const C& c){ printf(\"g %d\\n\", c.v); }\nint main(){\n  take(7);\n  mix(1, 9, 2);\n  two(10, 11);\n  takei(5);\n  H h;\n  h.take(12);\n  h.takei(6);\n  void (*p)(const C&) = take;\n  p(13);\n  K k(14);\n  f(3);\n  C c(15);\n  f(c);\n  printf(\"end\\n\");\n  return 0;\n}\n"
