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
.str "extern \"C\" int printf(const char*,...);\nstruct Inner { int a; int b; };\nstruct Outer { struct Inner in; int tail; };\nunion U { int i; char c[4]; unsigned short s[2]; int d; };\nstruct S { union U u; int tail; };\nstruct Nested { struct Outer o; int n; };\nint main(){\n  struct Outer out; out.in.a = 1; out.in.b = 2; out.tail = 3;\n  printf(\"a %d %d %d %d\\n\", out.in.a, out.in.b, out.tail, (int)sizeof(struct Inner));\n  union U u; u.i = 0x01020304;\n  printf(\"b %d %d %d %d\\n\", (unsigned char)u.c[0], (unsigned char)u.c[1], (unsigned char)u.c[2], (unsigned char)u.c[3]);\n  u.c[1] = 0x22;\n  printf(\"c %d %x\\n\", (unsigned char)u.c[1], (unsigned int)u.i);\n  union U arr[2]; arr[0].i = 5; arr[1].c[0] = 7;\n  printf(\"d %d %d %d\\n\", arr[0].i, (unsigned char)arr[1].c[0], arr[1].i);\n  struct S st; st.u.i = 0x11223344; st.tail = 9;\n  printf(\"e %d %d %d %d\\n\", (unsigned char)st.u.c[0], (unsigned char)st.u.c[3], st.u.s[0], st.tail);\n  union U *p = &u; p->c[3] = 0x55;\n  printf(\"f %d %x\\n\", (unsigned char)p->c[3], (unsigned int)u.i);\n  struct Nested ns; ns.o.in.a = 7; ns.o.in.b = 8; ns.o.tail = 9; ns.n = 10;\n  printf(\"g %d %d %d %d\\n\", ns.o.in.a, ns.o.in.b, ns.o.tail, ns.n);\n  printf(\"h %d %d %d\\n\", (int)sizeof(union U), (int)sizeof(struct Inner), (int)sizeof(struct Outer));\n  return 0;\n}\n"
