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
.str "#include <stdio.h>\n#include <stdlib.h>\n#include <math.h>\n#ifdef __ANDROID__\n#include <malloc.h>\n#define TALIGN memalign\n#else\n#define TALIGN aligned_alloc\n#endif\nint main(void){\n  unsigned char *a=TALIGN(64,128);\n  unsigned char *b=TALIGN(16,32);\n  printf(\"a %d %d %d\\n\", ((unsigned long)a)&63, ((unsigned long)b)&15, a!=0&&b!=0);\n  if(!a||!b) return 1;\n  a[0]=1; a[127]=2; b[0]=3;\n  printf(\"b %d %d %d\\n\", a[0],a[127],b[0]);\n  free(a); free(b);\n  void *c=malloc(100);\n  printf(\"c %d\\n\", c!=0);\n  free(c);\n  char *d=TALIGN(32,64); d[0]=7; d=realloc(d,16);\n  printf(\"d %d\\n\", d!=0&&d[0]==7);\n  free(d);\n  double zero=0.0, neg=-3.5, pos=2.0;\n  printf(\"m %d %d %d %d %d %d\\n\", isnan(zero), isinf(zero), isfinite(pos), signbit(neg), signbit(pos), fpclassify(zero)==FP_ZERO);\n  return 0;\n}\n"
