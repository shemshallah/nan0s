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
.str "extern \"C\" int printf(const char*,...);\nclass Buf {\npublic:\n  int v;\n  Buf(int x): v(x) {}\n  Buf(const Buf& o): v(o.v + 100) {}\n  Buf(Buf&& o): v(o.v + 200) {}\n  Buf& operator=(const Buf& o){ v = o.v + 300; return *this; }\n  Buf& operator=(Buf&& o){ v = o.v + 400; return *this; }\n};\nclass Plain {\npublic:\n  int v;\n  Plain(int x): v(x) {}\n  Plain(const Plain& o): v(o.v + 10) {}\n  Plain(Plain&& o): v(o.v + 20) {}\n  int get(){ return v; }\n};\nint main(){\n  Buf a(5);\n  Buf b = a;\n  Buf c = static_cast<Buf&&>(a);\n  Buf d(static_cast<Buf&&>(b));\n  printf(\"%d %d %d %d\\n\", a.v, b.v, c.v, d.v);\n  a = b;\n  printf(\"%d\\n\", a.v);\n  a = static_cast<Buf&&>(c);\n  printf(\"%d\\n\", a.v);\n  Buf&& rr = static_cast<Buf&&>(b);\n  Buf f = rr;\n  printf(\"%d %d\\n\", f.v, b.v);\n  Buf x(1), y(2), z(3);\n  x = y = static_cast<Buf&&>(z);\n  printf(\"%d %d %d\\n\", x.v, y.v, z.v);\n  Plain p(4);\n  Plain q = (Plain&&)p;\n  printf(\"%d %d\\n\", p.get(), q.get());\n  return 0;\n}\n"
