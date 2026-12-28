; ncc_shared_driver.nas - single shared compiler driver for standard tests.
;
; Standard C/C++ test .nas files run the same compiler image and differ only
; in the C source string (and whether to run it).  tools/nasm0_nan.sh detects
; that layout, reuses a cached build of this driver, injects a mode word at
; word 95999 (0=compile+run, 1=compile-only) and the source at word 96000
; (C byte address 384000), emitting a combined guest image.
.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,0x17700
CALL @ncc_compile
LA r2,0x176FF
LD r1,r2,0
CMP r1,r0
JMP[NE] @main_halt
CALL @ncc_run
main_halt:
HALT
