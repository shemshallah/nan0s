# riscv

Bring-up core landed (`src/native/kan16_rv.S`, clang-assembled RISC-V64
M-mode interpreter).  It boots at 0x80000000 under
`qemu-system-riscv64 -M virt -bios none -kernel`, copies the guest word
image from blob offset 0x20000, and passes the portable core self-test
(`src/tests/a64_test.nas`, checks 1-23) via `tools/rv64_core_gate.sh`.

Implemented surface so far: dispatch/predication skeleton plus
BOOL/MOVI/MOVHI/ADD/SUB/SHL/SHR/SAR/CMP/CMPS/MUL/MULH/MULHU/DIV/MOD/
DIVU/MODU/ADDI/LD/ST/LDN/STW/BSWAPM/LDB/STB/LDS/STS/BCOPY/BFILL/JMP/
CALL/RET/JMPR/CALLR/JMPF/CALLF/NOP/PUTC/HALT, with gold ST/STB/STS
class-10 store semantics and `!O`/`!G` traps for the rest.  On top
of bring-up the core now implements CPUID (MEMQ), the S1 port file
(INL/OUTL/INB/INW/OUTB/OUTW/OUTSW + KABI CAS/FADD/FENCE), DP4B,
KEY/KEYQ, DISPQ/DISPSET/FBINFO/VSYNC/FBCOPY/FBFILL (RAM framebuffer
at 0x80800000), RDTSC, the FP arithmetic family (FADD/FSUB/FMUL/
FDIV/FSQRT/FCMP/CVTIF/CVTFI) and FEXP/FTANH/FLOG (polynomial ports
of the A64 core, bit-identical output on `fmath_parity_test`), the
SVC/SVCRET trap machinery with an instruction-count timer, and
NANMAN1 manifest verification (SHA-256 over the copied guest;
verify runs after the guest copy because the core scratch overlaps
the blob image).  The product guest (`gui_sched_boot`) boots
through the kernel banner, spawns, N64/SMP probes and the desktop
stages to `GUI READY` on `-bios none -kernel`, with tampered guests
rejected (`!MAN`).
`tools/uefi_gate.sh` also boots it via UEFI: `src/boot/bootrv.S`
links the core at 0x80100000 (0x80000000 is OpenSBI/PEI-reserved in
S-mode), disables paging (`satp=0`) after ExitBootServices, and the
PE is hand-wrapped (no RISC-V COFF in this toolchain).
The vector family (VZERO/VBCAST/VLOAD/VSTORE/VADD8/VSUB8/VADD32/
VSUB32/VMUL32/VDP4B/VDP4B4/VGET/VSET over a 1 KiB vector file at
0x80080400) is also implemented and bit-identical to the A64 core
on `a64_vec_test` (Q4xQ8 dot = 128.0).  Still missing: ATA legs
(guest disk access traps/fails over to RAMFS, as on A64 virt).

Plan and boot contract (qemu `-M virt -bios none`, M-mode, load at 0x80000000): `spec/ARCH_ADAPTERS.md`.
The product image contract is in `spec/MULTIARCH.md`: same guest, policy word,
manifest/anchor offsets and 16 MiB NPAF storage as i386/x64; only the native
core and boot shim may differ.

`tools/build_arch.sh rv64` emits the bring-up blob
(`build/arch/rv64/nan0s-rv64-blob.bin`, core + a64_test guest); it is not
yet the product image.  The smoke blob in `draft/rv64_smoke.hex` predates
the core and is kept only as a historical artifact.
