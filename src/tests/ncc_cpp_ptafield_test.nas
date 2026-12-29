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
.str "extern \"C\" int printf(const char*,...);\nint gm[4][3];\nint (*pick(int i))[3] { return &gm[i]; }\nconst int (*cpick(int i))[3] { return &gm[i]; }\nstruct Fields {\n  int (*p)[3];\n  const int (*cp)[3];\n  int (*a[2])[3];\n  int (*(*f)(int))[3];\n  const int (*(*cf)(int))[3];\n  int (*(*fa[2])(int))[3];\n};\nstruct Outer {\n  struct Inner { int (*nested)[3]; } in;\n};\nstruct Defaults {\n  int (*p)[3] = gm;\n  const int (*cp)[3] = gm;\n  int (*(*f)(int))[3] = pick;\n};\nclass Holder {\n public:\n  int (*p)[3];\n  int (*(*f)(int))[3];\n};\nint main(){\n  gm[0][0]=1; gm[0][1]=2; gm[0][2]=3;\n  gm[1][0]=4; gm[1][1]=5; gm[1][2]=6;\n  gm[2][0]=7; gm[2][1]=8; gm[2][2]=9;\n  gm[3][0]=10; gm[3][1]=11; gm[3][2]=12;\n  Fields s;\n  s.p = gm;\n  s.cp = gm;\n  s.a[0] = &gm[0]; s.a[1] = &gm[2];\n  s.f = pick; s.cf = cpick;\n  s.fa[0] = pick; s.fa[1] = &pick;\n  Outer o; o.in.nested = &gm[1];\n  Fields t = s;\n  Defaults d;\n  Holder h; h.p = gm; h.f = pick;\n  int (*r)[3] = s.f(1);\n  printf(\"a %d %d %d %d\\n\", s.p[1][2], s.cp[2][1], s.a[1][0][2], o.in.nested[0][2]);\n  printf(\"b %d %d %d %d\\n\", s.f(1)[0][2], s.cf(2)[0][1], s.fa[1](3)[0][0], r[0][1]);\n  printf(\"c %d %d %d %d\\n\", (int)sizeof(s.p), (int)sizeof(*s.p), (int)sizeof(s.fa), (int)sizeof(s.fa[0]));\n  printf(\"d %d %d %d %d\\n\", t.f(2)[0][2], d.p[2][0], d.cp[1][1], d.f(1)[0][0]);\n  printf(\"e %d %d %d %d\\n\", h.f(3)[0][2], h.p[0][1], (int)sizeof(d), (int)sizeof(h));\n  return 0;\n}\n"
