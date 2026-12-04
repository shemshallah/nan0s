map:
.word 0x4E554D41, 1, 8, 5, 2, 0, 0, 0
; range 0: RAM node 0, 0 .. 512 MiB
.word 0,0, 0x20000000,0, 0,0, 0,0
; range 1: reserved node 0, 512 MiB .. 768 MiB
.word 0x20000000,0, 0x10000000,0, 1,0, 0,0
; range 2: hole node 0, 768 MiB .. 1 GiB
.word 0x30000000,0, 0x10000000,0, 5,0, 0,0
; range 3: RAM node 0, 1 GiB .. 2 GiB
.word 0x40000000,0, 0x40000000,0, 0,0, 0,0
; range 4: MMIO node 2, 3.75 GiB .. 3.765625 GiB
.word 0xF0000000,0, 0x01000000,0, 4,2, 0,0
; range 5: ACPI reclaim node 2, 1 MiB
.word 0xF1000000,0, 0x00100000,0, 2,2, 0,0
; range 6: ACPI NVS node 2, 1 MiB
.word 0xF1100000,0, 0x00100000,0, 3,2, 0,0
; range 7: RAM node 2, base 5 GiB, size 8 GiB + 3 MiB
.word 0x40000000,1, 0x00300000,2, 0,2, 0,0
; CPU entries: apic, cpu, node, flags
.word 0,0,0,1
.word 2,1,0,1
.word 16,2,2,1
.word 18,3,2,0
.word 256,4,2,1
; Node entries: node, RAM bytes, CPU count
.word 0,0x60000000,0,2
.word 2,0x00300000,2,3
