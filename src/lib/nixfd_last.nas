; nixfd_last.nas - bind the real NANIX fd layer over stdio's fallbacks.
;
; stdio.nas carries default nfd_read/nfd_write backends for GUI carts that
; link no fd layer.  In an image that also links nixfd.nas, these late
; definitions win (the assembler keeps the last definition) and dispatch to
; the real descriptor table, so redirected stdout reaches the opened file.
nfd_read:
  JMP @nfd_read_real
nfd_write:
  JMP @nfd_write_real
