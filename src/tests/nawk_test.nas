; nawk_test.nas - NaN-native pattern/action engine fixtures.
; sum $2 over three records        -> 120
; /error/ count over three records -> 2
; a[$1] += $2, print a[10]         -> 4
.org 0
JMP @main
.org 0x10000
.include "../lib/nawk.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  LA r1,@prog_sum
  MOVI r2,9
  LA r3,@recs_sum
  LA r4,@lits_sum
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_err
  MOVI r2,11
  LA r3,@recs_err
  LA r4,@lits_err
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_map
  MOVI r2,13
  LA r3,@recs_map
  LA r4,@lits_map
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,79
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  HALT
.org 0x20000
prog_sum:
 .word 0x04000000,0x080C1C00,0x0C000C00,0x10080C02,0x1C040800,0x2C040000,0x28000000,0x24040000
 .word 0x30000000
prog_err:
 .word 0x04000000,0x20140001,0x080C2400,0x0C001401,0x2C080000,0x1C101400,0x2C080000,0x28000000
 .word 0x28000000,0x24100000,0x30000000
prog_map:
 .word 0x04000000,0x2014000A,0x080C2800,0x10080C01,0x10180C02,0x141C0800,0x1C1C1800,0x18081C00
 .word 0x2C080000,0x28000000,0x141C1400,0x241C0000,0x30000000
recs_sum:
 .word 0x00000002,0x0000000A,0x00000014,0x00000002,0x0000001E,0x00000028,0x00000002,0x00000032
 .word 0x0000003C,0x00000000
recs_err:
 .word 0x0000000B,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000020,0x00000068
 .word 0x00000065,0x00000072,0x00000065,0x00000005,0x00000068,0x00000065,0x0000006C,0x0000006C
 .word 0x0000006F,0x00000005,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000000
recs_map:
 .word 0x00000002,0x0000000A,0x00000001,0x00000002,0x00000014,0x00000002,0x00000002,0x0000000A
 .word 0x00000003,0x00000000
lits_sum:
 .word @lit_none,0
lits_err:
 .word @lit_error,5
lits_map:
 .word @lit_none,0
lit_none:
 .word 0
lit_error:
 .word 101,114,114,111,114
