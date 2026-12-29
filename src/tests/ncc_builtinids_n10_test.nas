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
.str "#include <stdio.h>\n#include <stdlib.h>\n#include <math.h>\n#ifdef __ANDROID__\n#include <malloc.h>\n#define TALIGN memalign\n#else\n#define TALIGN aligned_alloc\n#endif\nstruct S{int x;}; int main(void){ struct S s; return signbit(s); }\n"
