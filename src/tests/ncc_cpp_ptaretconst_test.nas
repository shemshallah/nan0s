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
.str "extern \"C\" int printf(const char*,...);\nconst int gc[2][3] = {{1,2,3},{4,5,6}};\nint gm[2][3] = {{7,8,9},{10,11,12}};\nconst int (*getc())[3] { return gc; }\nint (*getm())[3] { return gm; }\nconst int (*conv())[3] { return gm; }\nint choose(const int (*p)[3]) { return 100 + p[0][0]; }\nint choose(int (*p)[3]) { return 200 + p[0][0]; }\nstruct C {\n  const int (*inl())[3] { return gc; }\n  const int (*out())[3];\n  const int (*cm() const)[3];\n  static const int (*sm())[3];\n  int (*nm())[3] { return gm; }\n  const int (*ov(int k))[3] { return &gc[k]; }\n  int (*ov(int k, int j))[3] { return &gm[k]; }\n};\nconst int (*C::out())[3] { return gc; }\nconst int (*C::cm() const)[3] { return gc; }\nconst int (*C::sm())[3] { return gc; }\nstruct Outer { struct Inner { const int (*m())[3]; }; };\nconst int (*Outer::Inner::m())[3] { return gc; }\nint main(){\n  C c;\n  const C &cc = c;\n  Outer::Inner in;\n  const int (*p)[3] = c.out();\n  const int (*q)[3] = getm();\n  const int (*r)[3] = conv();\n  int (*nc)[3] = c.nm();\n  nc[0][2] = 99;\n  printf(\"a %d %d %d %d\\n\", getc()[1][2], c.inl()[0][1], c.out()[1][0], cc.cm()[0][2]);\n  printf(\"b %d %d %d %d\\n\", C::sm()[1][1], p[0][1], q[1][2], r[0][0]);\n  printf(\"c %d %d %d %d\\n\", c.nm()[0][2], (*c.nm())[1], in.m()[1][2], choose(c.out()));\n  printf(\"d %d %d %d %d\\n\", choose(getm()), c.ov(1)[0][2], c.ov(0,1)[1][1], (int)sizeof(*c.out()));\n  return 0;\n}\n"
