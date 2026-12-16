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
.str "extern \"C\" int printf(const char*,...);\nint g = 10;\nint& getg(){ return g; }\nclass Holder { public: int v; Holder():v(5){} };\nHolder h;\nclass R { public: int& r; R(): r(getg()) {} };\nclass M { public: int& r; M(): r(g) {} int get(){ return r; } void set(int v){ r=v; } };\nclass Q { public: int& r = g; };\nclass D { public: int& r = g; D(){} };\nclass E { public: int& r; E(): r(h.v) {} };\nclass Self { public: int v; int& r; Self(): v(3), r(v) {} };\nclass CR { public: int& r; CR(int& x): r(x) {} int get(){ return r; } };\nQ gq;\nQ garr[2];\nint take(int& x){ x = x + 1; return x; }\nint main(){\n  printf(\"%d %d\\n\", gq.r, garr[1].r);\n  R o; o.r = 9; printf(\"%d %d\\n\", g, o.r);\n  M m; m.set(20); printf(\"%d %d\\n\", m.get(), g);\n  Q q; q.r = 7; printf(\"%d\\n\", g);\n  D d; d.r = 17; printf(\"%d %d\\n\", g, d.r);\n  E e; e.r = 33; printf(\"%d\\n\", h.v);\n  R* p = &o; p->r = 44; printf(\"%d\\n\", g);\n  Self s; s.r = 8; printf(\"%d %d\\n\", s.v, s.r);\n  int& al = o.r; al = 55; printf(\"%d %d\\n\", g, take(o.r));\n  int x = 5; CR cr(x); cr.r = 9; printf(\"%d %d\\n\", x, cr.get());\n  CR* cp = &cr; cp->r = 12; printf(\"%d\\n\", x);\n  return 0;\n}\n"
