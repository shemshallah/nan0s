; ncc_ptr_far_test.nas - ADDRH-selected pointer dereferences.
; Bank 1 and bank 2 hold ints/structs addressed by 64-bit pointers; normal
; bank-0 locals must be unaffected.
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
.str "struct S { int a; int b; };\nint main(void){\n  int *p = (int *)0x100000000ULL;\n  *p = 42;\n  if (*p != 42) return 1;\n  p[1] = 43;\n  if (p[1] != 43) return 2;\n  int *q = (int *)0x100000004ULL;\n  if (*q != 43) return 3;\n  int *r = (int *)0x200000000ULL;\n  *r = 7;\n  if (*r != 7) return 4;\n  if (*p != 42) return 5;\n  struct S *s = (struct S *)0x100000008ULL;\n  s->a = 11;\n  s->b = 22;\n  if (s->a != 11 || s->b != 22) return 6;\n  int x = 5;\n  if (x != 5) return 7;\n  *p += 8;\n  if (*p != 50) return 8;\n  (*p)++;\n  if (*p != 51) return 9;\n  return 0;\n}\n"
