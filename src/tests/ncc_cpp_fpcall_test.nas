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
.str "extern \"C\" int printf(const char*,...);\nint inc(int x){ return x + 1; }\nint dec(int x){ return x - 1; }\nint add(int a, int b){ return a + b; }\nint helper(int x){ return x * 10; }\nstruct S {\n  static int (*sfp)(int);\n  static int (* const csfp)(int);\n  int (*ifp)(int);\n  int (*i2fp)(int,int);\n  S(): ifp(inc), i2fp(add) {}\n  int bare(int x){ return ifp(x) + sfp(x); }\n  int bare2(int a, int b){ return i2fp(a,b); }\n  int stat(int x){ return sfp(x); }\n  friend int fr(S&, int);\n};\nint (*S::sfp)(int) = inc;\nint (* const S::csfp)(int) = dec;\nint fr(S& s, int x){ return s.ifp(x); }\nstruct Shadow {\n  int (*helper)(int);\n  Shadow(): helper(inc) {}\n  int go(int x){ return helper(x); }\n};\nstruct Inner {\n  struct Ops {\n    static int (*sfp)(int);\n    int (*ifp)(int);\n    Ops(): ifp(dec) {}\n    int run(int x){ return sfp(x) + ifp(x); }\n  };\n};\nint (*Inner::Ops::sfp)(int) = inc;\nstruct Fun { int operator()(int x) const { return x + 20; } };\nstruct Holder {\n  Fun f;\n  int go(int x){ return f(x); }\n};\nint main(){\n  S s; S *sp = &s;\n  Shadow sh;\n  Inner::Ops op;\n  Holder h;\n  printf(\"a %d %d %d %d\\n\", S::sfp(4), S::csfp(4), s.ifp(5), s.sfp(5));\n  printf(\"b %d %d %d %d\\n\", sp->ifp(6), sp->sfp(6), s.bare(7), s.bare2(3,4));\n  printf(\"c %d %d %d %d\\n\", s.stat(10), fr(s,3), sh.go(4), op.run(9));\n  printf(\"d %d %d %d %d\\n\", Inner::Ops::sfp(8), h.go(5), (*S::sfp)(2), (S::sfp)(3));\n  S::sfp = dec;\n  s.ifp = dec;\n  op.ifp = inc;\n  printf(\"e %d %d %d %d\\n\", S::sfp(4), s.ifp(4), s.bare(5), s.bare2(2,3));\n  return 0;\n}\n"
