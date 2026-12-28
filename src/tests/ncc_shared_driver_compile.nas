; ncc_shared_driver_compile.nas - shared driver for compile-only tests.
; Same as ncc_shared_driver.nas but stops after ncc_compile so compile-only
; diagnostic tests do not invoke ncc_run when compilation unexpectedly
; succeeds.  Source loads at C byte address 384000 (word 96000).
.org 0
JMP @main
.include "../lib/ncc.nas"
main:
MOVI r13,1
LA r1,0x17700
CALL @ncc_compile
HALT
