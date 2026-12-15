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
.str "extern \"C\" int printf(const char*,...);\nclass Point {\npublic:\n  int x;\n  int y;\nprivate:\nprotected:\npublic:\n  int z;\n  int w;\n};\nclass Box { public: Point p; int n; };\nint main(){\n  Point a; a.x=1; a.y=2; a.z=3; a.w=4;\n  Point *q=&a;\n  Box b; b.p.x=5; b.p.y=6; b.n=7;\n  Box *bp=&b;\n  printf(\"%d %d %d %d\\n\", a.x, q->y, q->z, q->w);\n  printf(\"%d %d %d %d\\n\", b.p.x, bp->p.y, bp->n, (int)sizeof(Point));\n  Point *h=new Point; h->x=8; h->y=9; printf(\"%d %d\\n\", h->x, h->y); delete h;\n  Box *hb=new Box; hb->p.x=10; hb->n=11; printf(\"%d %d\\n\", hb->p.x, hb->n); delete hb;\n  return 0;\n}\n"
