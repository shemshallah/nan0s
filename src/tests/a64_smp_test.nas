; a64_smp_test.nas - A64 multi-AP startup ports: CPU id (0x4E08) must
; read 0 on the BSP, count (0x4E0F) and bitmap (0x4E0E) must reflect the
; PSCI-released secondary CPUs.  Prints "<count-digit><bitmap-hex>\n"
; (11 on 1 CPU, 23 on 2, 4F on 4) or 'F' if the CPU id is not 0.
.org 0
JMP @main
.org 0x1000
main:
  MOVI r13,1
  MOVI r1,0x4E08
  INL r2,r1
  CMP r2,r0
  JMP[NE] @fail
  MOVI r1,0x4E0F
  INL r2,r1
  ADDI r2,r2,48
  PUTC r2
  MOVI r1,0x4E0E
  INL r2,r1
  MOVI r3,10
  CMP r2,r3
  JMP[LT] @bmp_d
  ADDI r2,r2,7
bmp_d:
  ADDI r2,r2,48
  PUTC r2
  MOVI r1,10
  PUTC r1
  HALT
fail:
  MOVI r1,70
  PUTC r1
  MOVI r1,10
  PUTC r1
  HALT
