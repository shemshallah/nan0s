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
.str "extern \"C\" int printf(const char*,...);\nstruct P { int x; int y; };\nunion U { int i; char c; };\nstruct Q { int v; };\nstruct P gp;\nint take(struct P p){ return p.x + p.y; }\nint main(){\n  struct P p; p.x=3; p.y=4;\n  struct P q = { .x=5, .y=6 };\n  struct P *r = &q;\n  struct P c = (struct P){ .x=7, .y=8 };\n  gp.x=1; gp.y=2;\n  union U u; u.i=9;\n  struct Q qq; qq.v=10; struct Q *qp=&qq;\n  printf(\"a %d %d %d %d %d %d\\n\", p.x, p.y, q.x, r->y, c.x, c.y);\n  printf(\"b %d %d %d %d\\n\", gp.x+gp.y, take(q), u.i, qp->v);\n  {\n    struct P { char c; };\n    struct P lp; lp.c=65;\n    printf(\"c %d %d\\n\", lp.c, (int)sizeof(lp));\n  }\n  struct P after; after.x=11; after.y=12;\n  printf(\"d %d\\n\", after.x + after.y);\n  {\n    struct R { int k; };\n    struct R lr; lr.k=13; printf(\"e %d\\n\", lr.k);\n  }\n  return 0;\n}\n"
