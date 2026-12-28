; ncc_shared_driver.nas - shared compiler driver for standard ncc tests.
;
; Standard C/C++ test .nas files all run the same compiler image and differ
; only in the C source string.  tools/nasm0_nan.sh detects that layout,
; reuses a cached build of this driver, injects the test source at C byte
; address 384000 (word 96000) and emits a combined guest image.  Keeping
; the compiler build shared turns each test/gate into source injection
; instead of a full raw-NaN16 compiler reassembly.
.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,0x17700
CALL @ncc_compile
CALL @ncc_run
HALT
