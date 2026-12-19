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
.str "extern \"C\" int printf(const char*,...);\nstruct P { int v; P(int x):v(x){} };\nstruct Q { int v; Q(P p):v(1){} };\nint h(long long x){ return 20 + (int)x; }\nint h(P p){ return p.v; }\nint k(Q q){ return 1; }\nint k(P p){ return 2; }\nint z(int x){ return 30 + x; }\nint z(P p){ return p.v; }\nint proto(int);\nint proto(int x){ return x + 1; }\nint main(){\n  P p(5);\n  printf(\"%d %d %d %d\\n\", h(7), k(p), z(4), proto(9));\n  return 0;\n}\n"
