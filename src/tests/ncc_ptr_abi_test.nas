; ncc_ptr_abi_test.nas - 64-bit pointer layout and low-address operations.
.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,@c_src
CALL @ncc_compile
CALL @ncc_run
LD r1,r0,#W_EXITCODE
CMP r1,r0
JMP[NE] @fail
MOVI r1,80
PUTC r1
MOVI r1,65
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,83
PUTC r1
MOVI r1,10
PUTC r1
HALT
fail:
MOVI r1,70
PUTC r1
MOVI r1,58
PUTC r1
LD r1,r0,#W_EXITCODE
MOVI r2,10
DIVU r3,r1,r2
MODU r4,r1,r2
MOVI r5,48
ADD r3,r3,r5
PUTC r3
ADD r4,r4,r5
PUTC r4
MOVI r1,10
PUTC r1
HALT
c_src:
.str "struct S { char c; void *p; };\nint inc(int *p){ return (*p)+1; }\nint *id(int *p){ return p; }\nvoid *idv(void *p){ return p; }\nint main(void){\n  int a[3] = {4,5,6};\n  int *p = a;\n  if (sizeof(void*) != 8) return 1;\n  if (sizeof(int*) != 8) return 2;\n  if (_Alignof(void*) != 8) return 3;\n  if (sizeof(struct S) != 16) return 4;\n  if (p[1] != 5) return 5;\n  p++;\n  if (*p != 5) return 6;\n  if (inc(&a[2]) != 7) return 7;\n  if (*id(&a[0]) != 4) return 8;\n  struct S s; int x=9; s.p=&x;\n  if (*(int*)s.p != 9) return 9;\n  if ((int)((char*)p - (char*)a) != 4) return 10;\n  if (p != &a[1]) return 11;\n  int *q[2] = {&a[0], &a[2]};\n  if (*q[1] != 6) return 12;\n  unsigned long long uv = 0x123456789ULL;\n  void *vp = (void *)uv;\n  if ((unsigned long long)(uintptr_t)vp != uv) return 13;\n  void *va[2]; va[0] = (void *)uv;\n  if ((unsigned long long)(uintptr_t)va[0] != uv) return 14;\n  if ((unsigned long long)(uintptr_t)idv((void *)uv) != uv) return 15;\n  return 0;\n}\n"
