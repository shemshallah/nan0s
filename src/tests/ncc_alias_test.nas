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
.str "#include <stdio.h>\n#include <string.h>\n#include <stdlib.h>\nunion U { int i; float f; unsigned char b[4]; };\nstruct S { int x; int y; };\nint main(void){\n  union U u; u.i=0x41424344;\n  printf(\"%c %c %d\\n\", u.b[0], u.b[3], (int)sizeof u);\n  unsigned int v=0x11223344u; unsigned char *p=(unsigned char*)&v;\n  printf(\"%x %x %x %x\\n\", p[0],p[1],p[2],p[3]);\n  p[1]=0xAA; printf(\"%x\\n\", v);\n  float f=1.0f; unsigned int bits; memcpy(&bits,&f,sizeof bits); printf(\"%x\\n\",bits);\n  int *ip=malloc(sizeof *ip); *ip=7; printf(\"%d\\n\",*ip); free(ip);\n  struct S s={1,2}; struct S *sp=&s; int *q=(int*)sp; printf(\"%d %d\\n\",q[0],q[1]);\n  return 0;\n}\n"
