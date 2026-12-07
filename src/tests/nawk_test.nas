; nawk_test.nas - NaN-native pattern/action engine fixtures.
; sum $2 over three records          -> 120
; /error/ literal count              -> 2
; a[$1] += $2; print a[10]           -> 4
; /error[0-9]+/ Thompson NFA count   -> 2
; /(error)([0-9]+)/ captures         -> error / 123
; text ingest "1 10\n2 20\n3 30\n" -> 60
; AWK_EMIT32 1+2 to a byte buffer    -> 3
; AWK_ARG 7,5 + AWK_EMIT8            -> 12
; 0x11223344 LE then BE              -> 287454020 / 1144201745
.org 0
JMP @main
.org 0x10000
.include "../lib/nawk.nas"
main:
  MOVI r13,1
  MOVI r0,0
  MOVI r14,0x7000
  MOVI r5,0
  MOVI r6,0
  LA r1,@prog_sum
  MOVI r2,9
  LA r3,@recs_sum
  LA r4,@lits_sum
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r5,0
  MOVI r6,0
  LA r1,@prog_err
  MOVI r2,11
  LA r3,@recs_err
  LA r4,@lits_err
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r5,0
  MOVI r6,0
  LA r1,@prog_map
  MOVI r2,13
  LA r3,@recs_map
  LA r4,@lits_map
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_rx
  MOVI r2,11
  LA r3,@recs_rx
  LA r4,@lits_sum
  LA r5,@rxtab
  LA r6,@clstab
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_cap
  MOVI r2,6
  LA r3,@recs_rx
  LA r4,@lits_sum
  LA r5,@rxtab_cap
  LA r6,@clstab
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@text_src
  MOVI r2,0x6200
  CALL @nawk_encode_text
  CMP r1,r0
  JMP[LE] @fail
  LA r1,@prog_sum
  MOVI r2,9
  MOVI r3,0x6200
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_emit
  MOVI r2,6
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  LA r7,0x18C00
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x6300
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  LA r1,@prog_arg
  MOVI r2,6
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  LA r7,0x19000
  LA r8,@args
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x6400
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  LA r1,@prog_endian
  MOVI r2,6
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  LA r7,0x1A000
  LA r8,@args32
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x6800
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  MOVI r1,0x6801
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  LA r1,@prog_math
  MOVI r2,20
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  MOVI r7,0
  LA r8,@args
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  LA r1,@prog_blk
  MOVI r2,5
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  LA r7,0x1B000
  LA r8,@argsblk
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x6C00
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  MOVI r1,0x6C01
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  MOVI r1,0x6C02
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  LA r1,@prog_mem
  MOVI r2,9
  LA r3,@recs_sum
  LA r4,@lits_sum
  MOVI r5,0
  MOVI r6,0
  LA r7,0x1BC00
  LA r8,@args_mem
  CALL @nawk_run
  CMP r1,r0
  JMP[NE] @fail
  MOVI r1,0x6F00
  LD r1,r1,0
  CALL @nawk_putdec
  MOVI r1,10
  PUTC r1
  LA r1,@text_err
  MOVI r2,0x7400
  CALL @nawk_encode_lines
  CMP r1,r0
  JMP[LE] @fail
  LA r1,@prog_err
  MOVI r2,11
  MOVI r3,0x7400
  LA r4,@lits_err
  MOVI r5,0
  MOVI r6,0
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
prog_rx:
 .word 0x04000000,0x20140001,0x080C2400,0x34001400,0x2C080000,0x1C101400,0x2C080000,0x28000000
 .word 0x28000000,0x24100000,0x30000000
prog_cap:
 .word 0x04000000,0x080C1400,0x34000C00,0x38000000,0x38040000,0x30000000
prog_emit:
 .word 0x04000000,0x20040001,0x20080002,0x1C040800,0x3C040000,0x30000000
prog_arg:
 .word 0x04000000,0x40040000,0x40080001,0x1C040800,0x44040000,0x30000000
prog_endian:
 .word 0x04000000,0x40040000,0x3C040000,0x40040000,0x4C040000,0x30000000
prog_math:
 .word 0x04000000,0x40040000,0x40080001,0x500C0402,0x540C0C02,0x58040402,0x1C0C0400,0x240C0000,0x20040000,0x20080000,0x200C0005,0x20140001,0x5C080C0F,0x2C480000,0x28000000,0x1C040800,0x1C081400,0x2C300000,0x24040000,0x30000000
prog_blk:
 .word 0x04000000,0x40040000,0x40080001,0x6C040800,0x30000000
prog_mem:
 .word 0x04000000,0x40040000,0x40080001,0x74040800,0x700C0400,0x240C0000,0x40040002,0x78040000,0x30000000
rx_err:
 .word 0xC0040065,0xC0080072,0xC00C0072,0xC010006F,0xC0140072,0xC8180000,0xCC141C00,0xD8000000
rx_cap:
 .word 0xD4000400,0xC0080065,0xC00C0072,0xC0100072,0xC014006F,0xC0180072,0xD4041C00,0xD4082000
 .word 0xC8240000,0xCC202800,0xD40C2C00,0xD8000000
recs_sum:
 .word 0x00000002,0x0000000A,0x00000014,0x00000002,0x0000001E,0x00000028,0x00000002,0x00000032
 .word 0x0000003C,0x00000000
recs_err:
 .word 0x0000000A,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000020,0x00000068
 .word 0x00000065,0x00000072,0x00000065,0x00000005,0x00000068,0x00000065,0x0000006C,0x0000006C
 .word 0x0000006F,0x00000005,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000000
recs_map:
 .word 0x00000002,0x0000000A,0x00000001,0x00000002,0x00000014,0x00000002,0x00000002,0x0000000A
 .word 0x00000003,0x00000000
recs_rx:
 .word 0x0000000A,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000031,0x00000032
 .word 0x00000033,0x00000078,0x00000079,0x00000005,0x00000065,0x00000072,0x00000072,0x00000030
 .word 0x00000072,0x0000000A,0x00000078,0x00000078,0x00000065,0x00000072,0x00000072,0x0000006F
 .word 0x00000072,0x00000034,0x00000032,0x0000003F,0x00000000
text_src:
 .word 0x00000031,0x00000020,0x00000031,0x00000030,0x0000000A,0x00000032,0x00000020,0x00000032
 .word 0x00000030,0x0000000A,0x00000033,0x00000020,0x00000033,0x00000030,0x0000000A,0x00000000
text_err:
 .word 0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000020,0x00000068,0x00000065,0x00000072,0x00000065,0x0000000A,0x00000068,0x00000065,0x0000006C,0x0000006C,0x0000006F,0x0000000A,0x00000065,0x00000072,0x00000072,0x0000006F,0x00000072,0x00000020,0x00000034,0x00000032,0x0000000A,0x00000000
args:
 .word 7,5
args32:
 .word 0x11223344
blk:
 .word 1,2,3
argsblk:
 .word @blk,3
args_mem:
 .word 0x6E00,0x1234,4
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
rxtab:
 .word @rx_err,8
rxtab_cap:
 .word @rx_cap,12
clstab:
 .word @cls_digit,1
cls_digit:
 .word 48,57
