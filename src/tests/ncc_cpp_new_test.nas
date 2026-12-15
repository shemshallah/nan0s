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
.str "extern \"C\" int printf(const char*,...);\nstruct P { int x; int y; };\nint main(){\n  int *a = new int; *a = 11;\n  int *b = new int[4]; b[0]=1; b[3]=4;\n  char *s = new char[6]; s[0]='n'; s[5]=0;\n  struct P *p = new struct P; p->x=3; p->y=4;\n  printf(\"%d %d %d %c %d %d\\n\", *a, b[0], b[3], s[0], p->x, p->y);\n  printf(\"%d %d %d\\n\", (char*)a!=(char*)b, (char*)b!=(char*)s, (char*)s!=(char*)p);\n  delete a; delete[] b; delete[] s; delete p;\n  int *c = new int[8]; int i; for(i=0;i<8;i++) c[i]=i*i; int sum=0; for(i=0;i<8;i++) sum+=c[i];\n  printf(\"%d %d\\n\", sum, c!=0); delete[] c;\n  int *d = new int(0); *d = 99; printf(\"%d\\n\", *d); delete d;\n  return 0;\n}\n"
