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
.str "#include <stdio.h>\n#include <string.h>\n#include <stdlib.h>\n#include <errno.h>\n#include <setjmp.h>\n#include <signal.h>\n#include <locale.h>\nstruct BF { unsigned a:3; int b:5; unsigned c:1; };\nunion U { int i; char c[4]; };\nstruct P { int x, y; };\nstatic int cmp(const void *a, const void *b) { return *(const int*)a - *(const int*)b; }\nstatic int sum(int n, ...) { va_list ap; int s = 0; va_start(ap, n); while (n--) s += va_arg(ap, int); va_end(ap); return s; }\nstatic jmp_buf jb;\nstatic void onalrm(int s) { (void)s; longjmp(jb, 7); }\nint main(void) {\n  int out[40]; int k = 0;\n  out[k++] = strpbrk(\"hello\", \"lo\") != 0;\n  { char t[] = \"a,b,c\"; out[k++] = (int)strlen(strtok(t, \",\")) + (int)(strtok(NULL, \",\") != 0); }\n  out[k++] = memchr(\"xyz\", 'y', 3) != 0;\n  { char o[32]; int n = snprintf(o, sizeof o, \"%d-%d\", 7, 9); int a = 0, c = 0;\n    sscanf(o, \"%d-%d\", &a, &c); out[k++] = n*1000 + a*10 + c; }\n  { int r = setjmp(jb); if (r == 0) longjmp(jb, 7); out[k++] = r; }\n  out[k++] = (signal(SIGTERM, onalrm) != SIG_ERR);\n  { struct lconv *lc = localeconv(); out[k++] = lc && lc->decimal_point && lc->decimal_point[0] == '.'; }\n  out[k++] = abs(-5) + (int)llabs(-7LL);\n  { int n = 0; out[k++] = (int)(sizeof(n++) == 4 && n == 0); }\n  { int i; for (i = 0; i < k; i++) printf(\"%d \", out[i]); printf(\"\\n\"); }\n  return 0;\n}\n"
