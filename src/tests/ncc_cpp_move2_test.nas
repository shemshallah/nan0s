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
.str "extern \"C\" int printf(const char*,...);\nclass Buf {\npublic:\n  int v;\n  Buf(int x): v(x) {}\n  Buf(const Buf& o): v(o.v + 100) {}\n  Buf(Buf&& o): v(o.v + 200) {}\n  Buf& operator=(const Buf& o){ v = o.v + 300; return *this; }\n  Buf& operator=(Buf&& o){ v = o.v + 400; return *this; }\n};\nBuf&& ident(Buf&& x){ return static_cast<Buf&&>(x); }\nint peek(Buf&& x){ return x.v; }\nint main(){\n  Buf a(5);\n  Buf b = std::move(a);\n  printf(\"%d %d\\n\", a.v, b.v);\n  Buf c(7);\n  c = std::move(b);\n  printf(\"%d %d\\n\", c.v, b.v);\n  Buf d = ident(std::move(b));\n  printf(\"%d %d\\n\", d.v, b.v);\n  Buf e(1);\n  e = ident(std::move(d));\n  printf(\"%d %d\\n\", e.v, d.v);\n  printf(\"%d\\n\", peek(std::move(e)));\n  Buf f(std::move(e));\n  printf(\"%d\\n\", f.v);\n  return 0;\n}\n"
