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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nstruct C {\n  int v;\n  C(int x): v(x) {}\n  int (*get(int k))[3];\n  int (*inl(int k))[3] { return &gm[k]; }\n  int (*cget(int k) const)[3] { return &gm[k]; }\n  static int (*sget(int k))[3] { return &gm[k]; }\n};\nint (*C::get(int k))[3] { return &gm[k]; }\nstruct D { int (*dget(int k))[3]; };\nint (*D::dget(int k))[3] { return &gm[k]; }\nstruct Outer {\n  struct Inner {\n    int (*m(int k))[3];\n    static int (*sm())[3] { return &gm[1]; }\n  };\n};\nint (*Outer::Inner::m(int k))[3] { return &gm[k]; }\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  C c(5);\n  const C& cc = c;\n  D d;\n  Outer::Inner in;\n  int (*p)[3] = c.get(1);\n  printf(\"a %d %d %d %d\\n\", c.get(1)[0][2], c.inl(2)[0][1], c.cget(3)[0][0], cc.cget(0)[0][1]);\n  printf(\"b %d %d %d %d\\n\", d.dget(2)[0][2], (int)sizeof(*c.get(0)), c.inl(3)[0][1], p[0][1]);\n  printf(\"c %d %d %d %d\\n\", C::sget(3)[0][1], Outer::Inner::sm()[0][2], in.m(2)[0][0], c.get(0)[0][2]);\n  return 0;\n}\n"
