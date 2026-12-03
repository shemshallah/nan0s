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
.str "#include <stdio.h>\n#include <string.h>\n#include <stdlib.h>\n_Static_assert(sizeof(int) == 4, \"int size\");\n_Static_assert(sizeof(void*) == 8, \"pointer size\");\nint cmp(const void *a, const void *b){ return *(const int*)a - *(const int*)b; }\nint main(void){\n  size_t a = 4000000000u;\n  a += 3000000000u;\n  printf(\"add=%zu mul=%zu\\n\", a, a * 3);\n  printf(\"cmp=%d %d\\n\", a > 5000000000ULL, (size_t)5 < 10);\n  printf(\"sz=%d %d %d %d %d\\n\", (int)sizeof(size_t), (int)sizeof(ptrdiff_t), (int)sizeof(intptr_t), (int)sizeof(uintptr_t), (int)sizeof(void*));\n  char buf[8]; ptrdiff_t d = &buf[5] - &buf[0];\n  printf(\"pd=%lld\\n\", (long long)d);\n  intptr_t ip = (intptr_t)&buf[0]; intptr_t ip2 = (intptr_t)&buf[1];\n  printf(\"ip=%d\\n\", (int)(ip2 - ip));\n  char *p = malloc(16); memset(p, 65, 16);\n  printf(\"m=%c%c\\n\", p[0], p[15]);\n  char *q = calloc(4, 4);\n  printf(\"c=%d\\n\", q[15]);\n  memcpy(p, \"xyz\", 3); printf(\"cp=%.3s\\n\", p);\n  printf(\"nc=%d\\n\", strncmp(\"abc\", \"abd\", (size_t)3) < 0);\n  char *r = strndup(\"abcdef\", (size_t)3); printf(\"nd=%s\\n\", r);\n  char b[32]; int n = snprintf(b, 16, \"%zu-%d\", a, 7); printf(\"sn=%d [%s]\\n\", n, b);\n  int arr[5] = {4, 2, 5, 1, 3};\n  qsort(arr, 5, sizeof(int), cmp);\n  printf(\"qs=%d%d%d%d%d\\n\", arr[0], arr[1], arr[2], arr[3], arr[4]);\n  int key = 5; int *f = bsearch(&key, arr, 5, sizeof(int), cmp);\n  printf(\"bs=%d\\n\", (int)(f - arr));\n  const char *sp = \"ABCDE\"; size_t off = 2; sp += off; printf(\"pa=%c\\n\", *sp);\n  size_t asn; if ((asn = 7) != 7) printf(\"asn=bad\\n\"); else printf(\"asn=ok\\n\");\n  printf(\"szexpr=%zu %zu\\n\", sizeof(int), sizeof(char*));\n  free(p); free(q); free(r);\n  return 0;\n}\n"
