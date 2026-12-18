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
.str "extern \"C\" int printf(const char*,...);\nclass Buf {\npublic:\n  int v;\n  Buf(int x): v(x) {}\n  Buf(const Buf& o): v(o.v + 100) {}\n  Buf(Buf&& o): v(o.v + 200) {}\n  int get(){ return v; }\n};\nBuf&& fwdR(Buf&& x){ return std::forward<Buf>(x); }\nBuf& fwdL(Buf& x){ return std::forward<Buf&>(x); }\nint readR(Buf&& x){ return x.v; }\nint readL(Buf& x){ return x.v; }\nint main(){\n  Buf a(5);\n  Buf b = fwdR(std::move(a));\n  printf(\"%d %d\\n\", a.v, b.v);\n  Buf c = fwdL(b);\n  printf(\"%d %d\\n\", c.v, b.v);\n  Buf d = std::forward<Buf>(a);\n  printf(\"%d %d\\n\", d.v, a.v);\n  Buf& lr = std::forward<Buf&>(b);\n  lr.v = 7;\n  printf(\"%d\\n\", b.v);\n  Buf e = std::forward<Buf&>(b);\n  printf(\"%d %d\\n\", e.v, b.v);\n  printf(\"%d %d\\n\", readR(std::forward<Buf>(a)), readL(std::forward<Buf&>(b)));\n  return 0;\n}\n"
