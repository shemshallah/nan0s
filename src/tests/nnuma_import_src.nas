nnuma_import_src:
; nnuma_import_src.nas - decoded QEMU/SeaBIOS E820 + SRAT/MADT fixture.
.word 8,3,5,5
; E820: base_lo base_hi len_lo len_hi type 0
.word 0,0, 0x20000000,0, 1,0
.word 0x20000000,0, 0x10000000,0, 2,0
.word 0x30000000,0, 0x10000000,0, 5,0
.word 0x40000000,0, 0x40000000,0, 1,0
.word 0xF0000000,0, 0x01000000,0, 6,0
.word 0xF1000000,0, 0x00100000,0, 3,0
.word 0xF1100000,0, 0x00100000,0, 4,0
.word 0x40000000,1, 0x00300000,2, 1,0
; SRAT memory: base_lo base_hi len_lo len_hi node flags
.word 0,0, 0x80000000,0, 0,1
.word 0xF0000000,0, 0x01200000,0, 2,1
.word 0x40000000,1, 0x00300000,2, 2,1
; SRAT CPUs: apic node flags
.word 0,0,1
.word 2,0,1
.word 16,2,1
.word 18,2,0
.word 256,2,1
; MADT APIC ids
.word 0
.word 2
.word 16
.word 18
.word 256
