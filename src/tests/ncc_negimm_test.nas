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
.str "#include <stdio.h>\n#include <stdlib.h>\n#include <typeinfo>\nstruct B { virtual ~B(){} };\nstruct D : B { int x; D():x(7){} };\nint main(){\n  char buf[8];\n  buf[0]='o'; buf[1]='k'; buf[2]=0;\n  printf(\"p %d %s\\n\", 42, buf);\n  puts(\"puts-line\");\n  putchar(65); putchar(10);\n  fputs(\"fputs-line\\n\", stdout);\n  fwrite(\"fwrite-line\\n\", 1, 12, stdout);\n  fprintf(stdout, \"fprintf %d\\n\", 9);\n  D d; B* b=&d;\n  printf(\"t %d %d %d %d\\n\", typeid(*b)==typeid(D), typeid(int)==typeid(int), typeid(int).name()[0]=='i', typeid(D).name()[0]!=0);\n  FILE* f=fopen(\"negimm_tmp.txt\",\"w\");\n  if (f) { fputs(\"file\",f); fputc('!',f); fclose(f); }\n  f=fopen(\"negimm_tmp.txt\",\"r\");\n  char rb[8]={0};\n  if (f) { fgets(rb,8,f); fclose(f); }\n  printf(\"f %d %s\\n\", f!=0, rb);\n  remove(\"negimm_tmp.txt\");\n  void* p=malloc(64);\n  int ok = p!=0;\n  if (p) ((char*)p)[0]=77;\n  printf(\"m %d %d\\n\", ok, p ? ((char*)p)[0] : 0);\n  free(p);\n  return 0;\n}\n"
