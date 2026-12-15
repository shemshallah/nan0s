/* kan16_rv.S - NaN16 native core for RISC-V64 (QEMU -M virt, -bios none,
 * M-mode at 0x80000000), assembled by clang --target=riscv64.
 *
 * Product-boot subset: the bring-up ops (BOOL/MOVI/MOVHI/ADD/SUB/
 * SHL/SHR/SAR/CMP/CMPS/MUL/MULH/MULHU/DIV/MOD/DIVU/MODU/ADDI/LD/ST/
 * LDN/STW/BSWAPM/LDB/STB/BCOPY/BFILL/JMP/CALL/RET/JMPR/CALLR/JMPF/
 * CALLF/PUTC/NOP/HALT) plus CPUID (MEMQ window-sized), the S1 port
 * file (INL/OUTL/INB/INW/OUTB/OUTW, KABI CAS/FADD/FENCE), DP4B, the
 * display/FB ops (DISPQ/DISPSET/FBINFO/VSYNC/FBCOPY/FBFILL over a RAM
 * framebuffer at 0x80800000), and the SVC/SVCRET trap machinery with
 * an instruction-count timer (cause 1).  The product guest boots
 * through the kernel banner, spawns and scheduler probes to the
 * desktop stages; remaining ops (FP, vector, KEY/KEYQ, OUTSW) trap
 * !O.  ST/STB/STS-class stores write full class-10 words, matching
 * the gold cores.  Core scratch at 0x80080000 overlaps the loaded
 * blob image, so it is zeroed at _start.
 *
 * Blob layout: core linked at 0x80000000, padded to file offset
 * 0x20000, then the guest word image (same words the other cores carry).
 * Guest memory is at 0x81000000 (32M words, mask 0x1FFFFFF); the guest
 * register file lives at 0x80080000, clear of the guest copy source.
 *
 * Registers: s0 guest mem base, s1 pc, s2 guest regs, s3 flags
 * (k = 2Z+L), s4 mem mask, s5 UART base, s6 pc mask, s7 optab.
 */
	.section .text
	.globl _start
_start:
	li sp, 0x80081000
	li s5, 0x10000000		/* NS16550A UART */
	li t0, 0x6000			/* mstatus.FS = 01 (Initial): FP usable */
	csrs sstatus, t0
	li t0, 0x80
	sb t0, 3(s5)			/* LCR: DLAB */
	li t0, 1
	sb t0, 0(s5)			/* DLL = 1 */
	sb zero, 1(s5)			/* DLM = 0 */
	li t0, 3
	sb t0, 3(s5)			/* LCR 8n1 */
	sb zero, 1(s5)			/* IER off */
	li t0, 0x0B
	sb t0, 4(s5)			/* MCR: DTR+RTS+OUT2 */
	/* Optional NANMAN1 manifest at blob+0x900000, as on A64.  The
	 * header is read before the guest copy (length bound), but the
	 * SHA-256 runs over the copied guest in guest memory afterwards:
	 * the core scratch overlaps the blob guest image, so hashing the
	 * blob in place would corrupt its own input.  Absent magic
	 * (s6 = 0) skips verification (dev blobs).  s11 = guest byte len. */
	la t0, _start
	li t1, 0x900000
	add t0, t0, t1
	ld t2, 0(t0)
	li t3, 0x00314E414D4E414E
	bne t2, t3, man_none
	lwu s11, 12(t0)
	li t5, 0x800000
	bgtu s11, t5, man_bad
	mv s6, t0
	j man_copy
man_none:
	li s6, 0
man_copy:
	/* copy guest words: blob+0x20000 -> 0x81000000, 0x100000 words */
	la t0, _start
	li t1, 0x20000
	add t0, t0, t1
	li t2, 0x81000000
	li t3, 0x100000
1:	ld t4, 0(t0)
	sd t4, 0(t2)
	addi t0, t0, 8
	addi t2, t2, 8
	addi t3, t3, -1
	bnez t3, 1b
	beqz s6, man_done
	li a0, 0x81000000
	mv a1, s11
	call sha256_rv
	li t0, 0x80080140
	li t1, 0
man_cmp:
	li t2, 32
	bgeu t1, t2, man_done
	lwu t3, 0(t0)
	add t4, s6, t1
	addi t4, t4, 16
	lbu t5, 0(t4)
	slli t5, t5, 24
	lbu t6, 1(t4)
	slli t6, t6, 16
	or t5, t5, t6
	lbu t6, 2(t4)
	slli t6, t6, 8
	or t5, t5, t6
	lbu t6, 3(t4)
	or t5, t5, t6
	bne t3, t5, man_bad
	addi t0, t0, 4
	addi t1, t1, 4
	j man_cmp
man_bad:
	la t0, msg_man
1:	lbu t1, 0(t0)
	beqz t1, halt
2:	lbu t2, 5(s5)
	andi t2, t2, 0x20
	beqz t2, 2b
	sb t1, 0(s5)
	addi t0, t0, 1
	j 1b
msg_man:
	.ascii "!MAN\n\0"
man_done:
	li s0, 0x81000000
	li s2, 0x80080000
	li s4, 0x1FFFFFF
	li s6, 0xFFFFFF
	la s7, optab
	li s1, 0
	li s3, 0
	li t0, 16
1:	addi t1, t0, -1
	slli t1, t1, 2
	add t1, s2, t1
	sw zero, 0(t1)
	addi t0, t0, -1
	bnez t0, 1b
	/* Zero the rest of the core scratch (CPUID buffer, port cells,
	 * in_kernel flag, timer countdown): this area overlaps the
	 * QEMU-loaded blob image, so it does not start out zero. */
	addi t1, s2, 0x40
	li t0, 0x100
2:	sw zero, 0(t1)
	addi t1, t1, 4
	addi t0, t0, -4
	bnez t0, 2b
	/* FB geometry defaults (as the A64 core's _start): 80x25, buffer
	 * at 0x80800000 (ports base PB = s2+0x50; cells at PB+0xC4..). */
	addi t1, s2, 0x50
	li t0, 80
	sw t0, 0xC4(t1)
	li t0, 25
	sw t0, 0xC8(t1)
	li t0, 64000
	sw t0, 0xCC(t1)
	li t0, 0x80800000
	sw t0, 0xD0(t1)

.macro GLOAD dst, src
	slli t5, \src, 2
	add t5, s2, t5
	lwu \dst, 0(t5)
.endm
.macro GSTORE src, idx
	slli t5, \idx, 2
	add t5, s2, t5
	sw \src, 0(t5)
.endm

loop:
	addi t2, s2, 0x50
	lwu t0, 0xE0(t2)		/* in_kernel flag */
	bnez t0, 2f
	lwu t0, 8(t2)			/* timer interval (port 0x4E02) */
	beqz t0, 2f
	lwu t1, 0xE4(t2)		/* countdown (seeded by OUTL) */
	addi t1, t1, -1
	sw t1, 0xE4(t2)
	bnez t1, 2f
	sw t0, 0xE4(t2)		/* reload */
	j timer_fire
2:
	slli t0, s1, 3
	add t0, s0, t0
	ld s8, 0(t0)			/* s8 = guest word (cls-safe) */
	srli a0, s8, 48
	call cls			/* a0 = near class or -1 */
	li t0, -1
	beq a0, t0, trap_g
	slli a7, a0, 2			/* a7 = near<<2 */
	slli t1, s8, 48
	srli t1, t1, 48			/* lo16 */
	andi t2, t1, 0xFF
	slli t2, t2, 8
	srli t1, t1, 8
	or a0, t2, t1			/* far head (byte-swapped lo16) */
	call cls
	li t0, -1
	beq a0, t0, trap_g
	or a7, a7, a0			/* a7 = class nibble n */
	srli a1, s8, 16			/* payload */
	slli a1, a1, 32
	srli a1, a1, 32
	srli a2, a1, 24			/* op */
	srli a3, a1, 20
	andi a3, a3, 15			/* d */
	srli a4, a1, 16
	andi a4, a4, 15			/* a */
	slli a5, a1, 48
	srli a5, a5, 48			/* imm16 */
	andi a6, a5, 15			/* b */
	addi s1, s1, 1
	and s1, s1, s6
	li t0, 255
	beq a2, t0, halt
	li t0, 0x64
	bgeu a2, t0, trap_o
	beqz a2, dispatch		/* op 0 (BOOL) is never predicated */
	srl t1, a7, s3
	andi t1, t1, 1
	beqz t1, loop
dispatch:
	slli t0, a2, 2
	add t0, s7, t0
	lwu t1, 0(t0)
	jalr x0, t1, 0

/* cls: a0 = head16 -> a0 = class 0..3 (c = 2Q+S) or -1 */
cls:
	andi t0, a0, 8
	srli t0, t0, 3			/* Q */
	srli t1, a0, 15			/* S */
	li t2, 0x7FF1
	li t3, 7
	mul t3, t0, t3
	add t2, t2, t3
	slli t1, t1, 15
	add t2, t2, t1
	bne a0, t2, cls_bad
	srli t1, a0, 15			/* S again (t1 clobbered above) */
	slli a0, t0, 1
	or a0, a0, t1
	ret
cls_bad:
	li a0, -1
	ret

/* mkhead: a0 = class -> a0 = head16 */
mkhead:
	andi t0, a0, 2
	srli t0, t0, 1			/* Q */
	andi t1, a0, 1			/* S */
	li t2, 0x7FF1
	li t3, 7
	mul t3, t0, t3
	add t2, t2, t3
	slli t1, t1, 15
	add a0, t2, t1
	ret

/* uart_c: a0 = char -> THR (leaf, clobbers t0) */
uart_c:
	lbu t0, 5(s5)
	andi t0, t0, 0x20
	beqz t0, uart_c
	sb a0, 0(s5)
	ret

/* fin_z: store a0 (masked to 32 bits) to r[d]; Z = (a0==0), L = 0 */
fin_z:
	slli a0, a0, 32
	srli a0, a0, 32
	GSTORE a0, a3
	seqz s3, a0
	slli s3, s3, 1
	j loop
/* fin_zl: store a0; Z = (a0==0), L = a1 */
fin_zl:
	slli a0, a0, 32
	srli a0, a0, 32
	GSTORE a0, a3
	seqz t0, a0
	slli t0, t0, 1
	or s3, t0, a1
	j loop

h_bool:
	GLOAD t0, a4
	GLOAD t1, a6
	not t2, t0
	not t3, t1
	and a0, t2, t3
	andi t4, a7, 1
	neg t4, t4
	and a0, a0, t4
	and t4, t2, t1
	srli t5, a7, 1
	andi t5, t5, 1
	neg t5, t5
	and t4, t4, t5
	or a0, a0, t4
	and t4, t0, t3
	srli t5, a7, 2
	andi t5, t5, 1
	neg t5, t5
	and t4, t4, t5
	or a0, a0, t4
	and t4, t0, t1
	srli t5, a7, 3
	andi t5, t5, 1
	neg t5, t5
	and t4, t4, t5
	or a0, a0, t4
	j fin_z
h_movi:
	GSTORE a5, a3
	j loop
h_movhi:
	GLOAD t0, a3
	slli t0, t0, 48
	srli t0, t0, 48
	slli a5, a5, 16
	or a0, t0, a5
	GSTORE a0, a3
	j loop
h_add:
	GLOAD t0, a4
	GLOAD t1, a6
	add a0, t0, t1
	slli a0, a0, 32
	srli a0, a0, 32
	sltu a1, a0, t0
	j fin_zl
h_sub:
	GLOAD t0, a4
	GLOAD t1, a6
	sub a0, t0, t1
	slli a0, a0, 32
	srli a0, a0, 32
	sltu a1, t0, a0
	j fin_zl
h_shl:
	andi t1, a5, 31
	GLOAD t0, a4
	sll a0, t0, t1
	j fin_z
h_shr:
	andi t1, a5, 31
	GLOAD t0, a4
	srl a0, t0, t1
	j fin_z
h_sar:
	andi t1, a5, 31
	GLOAD t0, a4
	slli t0, t0, 32
	srai t0, t0, 32
	sra a0, t0, t1
	j fin_z
h_cmp:
	GLOAD t0, a4
	GLOAD t1, a6
	sub t2, t0, t1
	seqz t2, t2
	slli t2, t2, 1
	sltu t3, t0, t1
	or s3, t2, t3
	j loop
h_cmps:
	GLOAD t0, a4
	GLOAD t1, a6
	slli t0, t0, 32
	srai t0, t0, 32
	slli t1, t1, 32
	srai t1, t1, 32
	sub t2, t0, t1
	seqz t2, t2
	slli t2, t2, 1
	slt t3, t0, t1
	or s3, t2, t3
	j loop
h_ld:
	GLOAD t0, a4
	add t0, t0, a5
	and t0, t0, s4
	slli t0, t0, 3
	add t0, s0, t0
	ld t0, 0(t0)
	srli a0, t0, 16
	slli a0, a0, 32
	srli a0, a0, 32
	GSTORE a0, a3
	j loop
h_st:
	GLOAD t0, a4
	add t0, t0, a5
	and t0, t0, s4
	GLOAD t1, a3
	li t2, 0x7FF800000000F87F
	slli t1, t1, 16
	or t2, t2, t1
	slli t0, t0, 3
	add t0, s0, t0
	sd t2, 0(t0)
	j loop
h_jmp:
	mv s1, a5
	j loop
h_call:
	sw s1, 60(s2)
	mv s1, a5
	j loop
h_ret:
	lwu s1, 60(s2)
	and s1, s1, s6
	j loop
h_jmpr:
	GLOAD s1, a4
	and s1, s1, s6
	j loop
h_callr:
	sw s1, 60(s2)
	GLOAD s1, a4
	and s1, s1, s6
	j loop
h_jmpf:
	li t0, 0xFFFFFF
	and s1, a1, t0
	and s1, s1, s6
	j loop
h_callf:
	sw s1, 60(s2)
	li t0, 0xFFFFFF
	and s1, a1, t0
	and s1, s1, s6
	j loop
h_nop:
	j loop
/* CPUID d,a,b: leaf = r[a], subleaf = r[b]; result = buf[subleaf & 3],
 * buf at s2+0x40 (16 bytes past the guest register file).  Mirrors the
 * A64 core: leaf 0x4E4D00FF (MEMQ) reports mask + usable words (the
 * 32M-word guest window fits the 512M RAM here), leaf 0 / 1 fixed. */
h_cpuid:
	GLOAD t0, a4
	GLOAD t1, a6
	addi t2, s2, 0x40
	sw zero, 0(t2)
	sw zero, 4(t2)
	sw zero, 8(t2)
	sw zero, 12(t2)
	li t3, 0x4E4D00FF
	beq t0, t3, cpuid_memq
	bnez t0, cpuid_leaf1
	li t3, 0x16
	sw t3, 0(t2)
	li t3, 0x314E614E
	sw t3, 4(t2)
	li t3, 0x4D565F65
	sw t3, 8(t2)
	li t3, 0x726F4336
	sw t3, 12(t2)
	j cpuid_sel
cpuid_leaf1:
	li t3, 1
	bne t0, t3, cpuid_sel
	li t3, 0x0F10
	sw t3, 0(t2)
	li t3, 1
	sw t3, 12(t2)
	j cpuid_sel
cpuid_memq:
	sw s4, 0(t2)
	li t3, 0x02000000
	sw t3, 4(t2)
	li t3, 0x4E160001
	sw t3, 8(t2)
	li t3, 0x08000000
	sw t3, 12(t2)
cpuid_sel:
	andi t1, t1, 3
	slli t1, t1, 2
	add t1, t2, t1
	lwu t1, 0(t1)
	GSTORE t1, a3
	j loop
/* S1 KABI ports 0x4E00..0x4E19: cell file at s2+0x50 (past the CPUID
 * buffer).  INL 0x4E0F (CPU count) = 1, 0x4E0E (AP bitmap) = 0 on this
 * single-hart M-mode core; other ports store/load cells, rest read 0.
 * OUTB/OUTW mask the value to 8/16 bits like the A64 core. */
h_outb:
	GLOAD t0, a4
	GLOAD t1, a3
	li t2, 0xFFFF
	and t0, t0, t2
	andi t1, t1, 0xFF
	j port_store
h_outw:
	GLOAD t0, a4
	GLOAD t1, a3
	li t2, 0xFFFF
	and t0, t0, t2
	and t1, t1, t2
	j port_store
h_outl:
	GLOAD t0, a4
	GLOAD t1, a3
	li t2, 0xFFFF
	and t0, t0, t2
	li t2, 0x4E0B
	beq t0, t2, kabi_cas
	li t2, 0x4E0C
	beq t0, t2, kabi_fadd
	li t2, 0x4E0D
	beq t0, t2, kabi_fence
	li t2, 0x4E02
	bne t0, t2, outl_nomir
	addi t3, s2, 0x50
	sw t1, 0xE4(t3)		/* seed timer countdown */
outl_nomir:
port_store:
	li t2, 0x4E1A
	bgeu t0, t2, 1f
	li t2, 0x4E00
	bltu t0, t2, 1f
	sub t0, t0, t2
	slli t0, t0, 2
	addi t2, s2, 0x50
	add t2, t2, t0
	sw t1, 0(t2)
1:	j loop
h_inb:
	GLOAD t0, a4
	li t2, 0xFFFF
	and t0, t0, t2
	j port_load
h_inw:
	GLOAD t0, a4
	li t2, 0xFFFF
	and t0, t0, t2
	j port_load
h_inl:
	GLOAD t0, a4
	li t2, 0xFFFF
	and t0, t0, t2
port_load:
	li t2, 0x4E0F
	beq t0, t2, pl_one
	li t2, 0x4E0E
	beq t0, t2, pl_zero
	li t3, 0x4E1A
	bgeu t0, t3, pl_zero
	li t3, 0x4E00
	bltu t0, t3, pl_zero
	sub t0, t0, t3
	slli t0, t0, 2
	addi t2, s2, 0x50
	add t2, t2, t0
	lwu t1, 0(t2)
	j pl_store
pl_one:
	li t1, 1
	j pl_store
pl_zero:
	li t1, 0
pl_store:
	GSTORE t1, a3
	j loop
/* SVC/SVCRET trap machinery (S1 KABI), mirroring the A64 core: SVC
 * (op 78) builds the 24-word frame at the kframe port (0x4E01) with
 * cause 0 (imm = svc number), sets in_kernel, applies the kstack
 * port (0x4E03) to guest r14 and jumps to the kentry port (0x4E00).
 * SVCRET (op 79) restores regs/pc/flags and r1 = frame[21] when the
 * cause was SVC.  The instruction-count timer (interval from port
 * 0x4E02, countdown at ports+0xE4) fires cause 1 with the frame pc
 * naming the next instruction, only outside kernel mode.  Frame
 * words are integer-encoded (0x7FF8..F87F, payload at bits 16..47).
 * s9 = kframe, s10 = cause, s11 = svc imm across svc_build. */
.macro FPUT idx, val
	add t5, s9, \idx
	and t5, t5, s4
	slli t5, t5, 3
	add t5, s0, t5
	li a0, 0x7FF800000000F87F
	slli t6, \val, 16
	or a0, a0, t6
	sd a0, 0(t5)
.endm
.macro FGET idx
	add t5, s9, \idx
	and t5, t5, s4
	slli t5, t5, 3
	add t5, s0, t5
	ld t6, 0(t5)
	srli t6, t6, 16
	slli t6, t6, 32
	srli t6, t6, 32
.endm
svc_build:
	li t4, 0
sb_regs:
	li t5, 16
	bgeu t4, t5, sb_meta
	slli t5, t4, 2
	add t5, s2, t5
	lwu t6, 0(t5)
	FPUT t4, t6
	addi t4, t4, 1
	j sb_regs
sb_meta:
	li t4, 16
	mv t6, a1
	FPUT t4, t6
	li t4, 17
	mv t6, s3
	FPUT t4, t6
	li t4, 18
	li t6, 0
	FPUT t4, t6
	li t4, 19
	mv t6, s10
	FPUT t4, t6
	li t4, 20
	mv t6, s11
	FPUT t4, t6
	li t4, 21
	li t6, 0
	FPUT t4, t6
	li t4, 22
	lwu t6, 56(s2)
	FPUT t4, t6
	li t4, 23
	li t6, 0
	FPUT t4, t6
	ret
svc_enter:
	addi t2, s2, 0x50
	li t0, 1
	sw t0, 0xE0(t2)
	lwu t0, 12(t2)
	beqz t0, 1f
	li t1, -1
	beq t0, t1, 1f
	sw t0, 56(s2)
1:	lwu s1, 0(t2)
	and s1, s1, s6
	j loop
h_svc:
	addi t2, s2, 0x50
	lwu t0, 0(t2)
	beqz t0, trap_o
	li t1, -1
	beq t0, t1, trap_o
	lwu t1, 0xE0(t2)
	bnez t1, trap_o
	lwu t3, 4(t2)
	beqz t3, trap_o
	mv s9, t3
	li s10, 0
	mv s11, a5
	mv a1, s1
	call svc_build
	j svc_enter
timer_fire:
	lwu t3, 4(t2)
	beqz t3, trap_o
	lwu t0, 0(t2)
	beqz t0, trap_o
	mv s9, t3
	li s10, 1
	li s11, 0
	mv a1, s1
	call svc_build
	j svc_enter
h_svcret:
	addi t2, s2, 0x50
	lwu t0, 0xE0(t2)
	beqz t0, trap_o
	lwu s9, 4(t2)
	li t4, 0
svr_regs:
	li t5, 16
	bgeu t4, t5, svr_meta
	FGET t4
	slli t5, t4, 2
	add t5, s2, t5
	sw t6, 0(t5)
	addi t4, t4, 1
	j svr_regs
svr_meta:
	li t4, 16
	FGET t4
	and s1, t6, s6
	li t4, 17
	FGET t4
	andi s3, t6, 3
	li t4, 19
	FGET t4
	bnez t6, svr_done
	li t4, 21
	FGET t4
	sw t6, 4(s2)
svr_done:
	addi t2, s2, 0x50
	sw zero, 0xE0(t2)
	j loop
/* KABI atomics (single hart: plain load/compare/store).  The OUTL
 * value is the guest address of [ptr, expected, new] (CAS) or
 * [ptr, delta] (FADD) payload words; the old payload returns via
 * the port cell itself (11 = CAS, 12 = FADD, 13 = FENCE). */
kabi_cas:
	and t0, t1, s4
	slli t0, t0, 3
	add t0, s0, t0
	ld t1, 0(t0)
	srli t1, t1, 16
	slli t1, t1, 32
	srli t1, t1, 32
	and t1, t1, s4
	slli t2, t1, 3
	add t2, s0, t2
	ld t3, 0(t2)
	srli t4, t3, 16
	slli t4, t4, 32
	srli t4, t4, 32
	ld t5, 8(t0)
	srli t5, t5, 16
	slli t5, t5, 32
	srli t5, t5, 32
	ld t6, 16(t0)
	srli t6, t6, 16
	slli t6, t6, 32
	srli t6, t6, 32
	bne t4, t5, kc_done
	srli t5, t3, 48
	slli t5, t5, 48
	li a0, 0xFFFF
	and a0, a0, t3
	or t5, t5, a0
	slli t6, t6, 16
	or t3, t5, t6
	sd t3, 0(t2)
kc_done:
	addi t0, s2, 0x50
	sw t4, 44(t0)
	j loop
kabi_fadd:
	and t0, t1, s4
	slli t0, t0, 3
	add t0, s0, t0
	ld t1, 0(t0)
	srli t1, t1, 16
	slli t1, t1, 32
	srli t1, t1, 32
	and t1, t1, s4
	slli t2, t1, 3
	add t2, s0, t2
	ld t3, 0(t2)
	srli t4, t3, 16
	slli t4, t4, 32
	srli t4, t4, 32
	ld t5, 8(t0)
	srli t5, t5, 16
	slli t5, t5, 32
	srli t5, t5, 32
	add t5, t5, t4
	slli t5, t5, 32
	srli t5, t5, 32
	srli t6, t3, 48
	slli t6, t6, 48
	li a0, 0xFFFF
	and a0, a0, t3
	or t6, t6, a0
	slli t5, t5, 16
	or t3, t6, t5
	sd t3, 0(t2)
	addi t0, s2, 0x50
	sw t4, 48(t0)
	j loop
kabi_fence:
	addi t0, s2, 0x50
	sw zero, 52(t0)
	j loop
/* Framebuffer state (PB-relative): +0xC0 mode, +0xC4 width,
 * +0xC8 height, +0xCC fb bytes, +0xD0 fb host base, +0xD4 raw submode.
 * FB memory is a host RAM buffer at 0x80800000 (8MB, below guest mem);
 * there is no display device on -M virt, as on the A64 core. */
h_dispq:
	li t0, 0x31950
	GSTORE t0, a3
	j loop
h_dispset:
	GLOAD t0, a3
	addi t1, s2, 0x50
	sw t0, 0xC0(t1)
	li t2, 0x10000
	bgeu t0, t2, ds_raw
	li t2, 0x100
	bgeu t0, t2, ds_vbe
	li t2, 0x13
	beq t0, t2, ds_13
	/* text mode: 80x25 over the RAM framebuffer */
	li t2, 0x80800000
	sw t2, 0xD0(t1)
	li t2, 80
	sw t2, 0xC4(t1)
	li t2, 25
	sw t2, 0xC8(t1)
	sw zero, 0xCC(t1)
	li t2, 0x80800000
	li t3, 1000
1:	sw zero, 0(t2)
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
ds_13:
	li t2, 0x80800000
	sw t2, 0xD0(t1)
	li t2, 64000
	sw t2, 0xCC(t1)
	li t2, 320
	sw t2, 0xC4(t1)
	li t2, 200
	sw t2, 0xC8(t1)
	li t2, 0x80800000
	li t3, 16000
1:	sw zero, 0(t2)
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
ds_vbe:
	srli t2, t0, 16
	sw t2, 0xC4(t1)
	li t2, 0xFFFF
	and t2, t0, t2
	sw t2, 0xC8(t1)
	lwu t3, 0xC4(t1)
	lwu t4, 0xC8(t1)
	mul t3, t3, t4
	sw t3, 0xCC(t1)
	li t2, 0x80800000
	sw t2, 0xD0(t1)
	j loop
ds_raw:
	andi t2, t0, 0xFF
	sw t2, 0xD4(t1)
	j loop
h_fbinfo:
	addi t1, s2, 0x50
	lwu t0, 0xC4(t1)
	slli t0, t0, 16
	lwu t2, 0xC8(t1)
	or t0, t0, t2
	GSTORE t0, a3
	j loop
h_vsync:
	j loop
h_fbcopy:
	GLOAD t0, a3		/* len */
	beqz t0, loop
	addi t1, s2, 0x50
	lwu t2, 0xD0(t1)		/* fb base */
	GLOAD t3, a4
	GLOAD t4, a6
	/* clamp len to the 8MB framebuffer for both ends */
	li t5, 0x800000
	bgeu t3, t5, loop
	bgeu t4, t5, loop
	sub t5, t5, t3
	bgeu t5, t0, fc_ok2
	mv t0, t5
fc_ok2:
	li t5, 0x800000
	sub t5, t5, t4
	bgeu t5, t0, fc_ok
	mv t0, t5
fc_ok:
	add t2, t2, t3		/* dst */
	add t3, t1, 0		/* keep ports base in t3? (fb base reuse below) */
	lwu t1, 0xD0(t3)
	add t1, t1, t4		/* src */
	srli t4, t0, 2
	beqz t4, fc_tail
1:	lw t5, 0(t1)
	sw t5, 0(t2)
	addi t1, t1, 4
	addi t2, t2, 4
	addi t4, t4, -1
	bnez t4, 1b
fc_tail:
	andi t4, t0, 3
	beqz t4, loop
2:	lb t5, 0(t1)
	sb t5, 0(t2)
	addi t1, t1, 1
	addi t2, t2, 1
	addi t4, t4, -1
	bnez t4, 2b
	j loop
h_fbfill:
	GLOAD t0, a3		/* len */
	GLOAD t1, a6		/* color reg */
	andi t1, t1, 0xFF
	slli t2, t1, 8
	or t1, t1, t2
	slli t2, t1, 16
	or t1, t1, t2		/* replicated pattern */
	addi t2, s2, 0x50
	lwu t2, 0xD0(t2)
	GLOAD t3, a4
	li t4, 0x800000
	bgeu t3, t4, loop
	sub t4, t4, t3
	bgeu t4, t0, ff_ok
	mv t0, t4
ff_ok:
	add t2, t2, t3		/* dst */
	srli t4, t0, 2
	beqz t4, ff_tail
1:	sw t1, 0(t2)
	addi t2, t2, 4
	addi t4, t4, -1
	bnez t4, 1b
ff_tail:
	andi t4, t0, 3
	beqz t4, loop
2:	sb t1, 0(t2)
	addi t2, t2, 1
	addi t4, t4, -1
	bnez t4, 2b
	j loop
/* KEY d: blocking read of one UART byte (0x7F -> 8).  KEYQ d: same
 * but returns 0 when no byte is ready (NS16550 LSR.DataReady). */
h_key:
	lbu t0, 5(s5)
	andi t0, t0, 1
	beqz t0, h_key
	j k_rd_rv
h_keyq:
	lbu t0, 5(s5)
	andi t0, t0, 1
	beqz t0, kq_zero
k_rd_rv:
	lbu t0, 0(s5)
	li t1, 0x7F
	bne t0, t1, k_st_rv
	li t0, 8
k_st_rv:
	GSTORE t0, a3
	j loop
kq_zero:
	GSTORE zero, a3
	j loop
/* FP ops: operands are f32 bit patterns in guest regs (u32).  Results
 * store r[d] with flags cleared (0), matching the A64 core.  FCMP sets
 * flags only: Z = (a==b), L = (a<b or unordered).  CVTFI truncates
 * toward zero (ARM fcvtzs) and maps NaN to 0. */
h_fadd:
	GLOAD t0, a4
	GLOAD t1, a6
	fmv.w.x ft0, t0
	fmv.w.x ft1, t1
	fadd.s ft2, ft0, ft1
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_fsub:
	GLOAD t0, a4
	GLOAD t1, a6
	fmv.w.x ft0, t0
	fmv.w.x ft1, t1
	fsub.s ft2, ft0, ft1
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_fmul:
	GLOAD t0, a4
	GLOAD t1, a6
	fmv.w.x ft0, t0
	fmv.w.x ft1, t1
	fmul.s ft2, ft0, ft1
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_fdiv:
	GLOAD t0, a4
	GLOAD t1, a6
	fmv.w.x ft0, t0
	fmv.w.x ft1, t1
	fdiv.s ft2, ft0, ft1
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_fsqrt:
	GLOAD t0, a4
	fmv.w.x ft0, t0
	fsqrt.s ft2, ft0
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_fcmp:
	GLOAD t0, a4
	GLOAD t1, a6
	fmv.w.x ft0, t0
	fmv.w.x ft1, t1
	feq.s t2, ft0, ft1
	flt.s t3, ft0, ft1
	/* unordered if either operand is NaN: exp==0xFF, mantissa!=0 */
	srli t4, t0, 23
	andi t4, t4, 0xFF
	li t5, 0xFF
	bne t4, t5, fc_b
	li t4, 0x7FFFFF
	and t4, t0, t4
	bnez t4, fc_uno
fc_b:
	srli t4, t1, 23
	andi t4, t4, 0xFF
	li t5, 0xFF
	bne t4, t5, fc_done
	li t4, 0x7FFFFF
	and t4, t1, t4
	beqz t4, fc_done
fc_uno:
	li t3, 1
fc_done:
	slli t2, t2, 1
	or s3, t2, t3
	j loop
h_cvtif:
	GLOAD t0, a4
	fcvt.s.w ft2, t0
	fmv.x.w t0, ft2
	GSTORE t0, a3
	li s3, 0
	j loop
h_cvtfi:
	GLOAD t0, a4
	/* NaN -> 0 (ARM fcvtzs); else truncate toward zero */
	srli t1, t0, 23
	andi t1, t1, 0xFF
	li t2, 0xFF
	bne t1, t2, cvtfi_go
	li t1, 0x7FFFFF
	and t1, t0, t1
	beqz t1, cvtfi_go
	li a0, 0
	li a1, 0
	j fin_zl
cvtfi_go:
	fmv.w.x ft0, t0
	csrr t2, frm
	li t3, 1		/* frm = rtz */
	csrw frm, t3
	fcvt.w.s a0, ft0
	csrw frm, t2
	li a1, 0
	j fin_zl
/* RDTSC d,a: r[d] = lo/hi half of the call counter (r[a]==0 -> lo),
 * incremented per call, as on the A64 core.  Cells at PB+0xD8/0xDC. */
h_rdtsc:
	addi t2, s2, 0x50
	lwu t0, 0xD8(t2)
	lwu t1, 0xDC(t2)
	addi t0, t0, 1
	sw t0, 0xD8(t2)
	bnez t0, rtsc_no
	addi t1, t1, 1
	sw t1, 0xDC(t2)
rtsc_no:
	GLOAD t3, a4
	bnez t3, rtsc_hi
	mv t0, t0
	j rtsc_st
rtsc_hi:
	lwu t0, 0xDC(t2)
rtsc_st:
	GSTORE t0, a3
	j loop
/* OUTSW d,a,b: write r[d] 16-bit payload words from guest addr r[b]
 * to port r[a] (cells 0x4E00..0x4E07), as on the A64 core. */
h_outsw:
	GLOAD t0, a3		/* count */
	beqz t0, loop
	GLOAD t1, a4		/* port */
	li t2, 0xFFFF
	and t1, t1, t2
	GLOAD t2, a6		/* guest addr */
1:	and t3, t2, s4
	slli t3, t3, 3
	add t3, s0, t3
	ld t4, 0(t3)
	srli t4, t4, 16
	li t5, 0xFFFF
	and t4, t4, t5
	li t3, 0x4E08
	bgeu t1, t3, 2f
	li t3, 0x4E00
	bltu t1, t3, 2f
	sub t3, t1, t3
	slli t3, t3, 2
	addi t5, s2, 0x50
	add t5, t5, t3
	sw t4, 0(t5)
2:	addi t2, t2, 1
	addi t0, t0, -1
	bnez t0, 1b
	j loop
/* FEXP/FTANH/FLOG: polynomial ports of the A64 core (same constants
 * and Horner sequences, so results match bit-for-bit there). */
h_fexp:
	GLOAD t0, a4
	fmv.w.x ft0, t0
	call exp_core
	fmv.x.w t0, ft5
	GSTORE t0, a3
	li s3, 0
	j loop
/* exp_core: ft0 = x (input), ft5 = exp(x).  Clobbers ft0-ft5, t1. */
exp_core:
	li t1, 0x42B00000		/* 88.0 */
	fmv.w.x ft4, t1
	fmin.s ft0, ft0, ft4
	li t1, 0xC2B00000		/* -88.0 */
	fmv.w.x ft4, t1
	fmax.s ft0, ft0, ft4
	li t1, 0x3FB8AA3B		/* log2e */
	fmv.w.x ft4, t1
	fmul.s ft1, ft0, ft4
	fcvt.w.s t1, ft1		/* frintn round-trip */
	fcvt.s.w ft1, t1
	li t1, 0x3F317218		/* ln2 */
	fmv.w.x ft4, t1
	fmul.s ft2, ft1, ft4
	fsub.s ft2, ft0, ft2		/* r */
	fcvt.w.s t1, ft1
	addi t1, t1, 127
	slli t1, t1, 23
	fmv.w.x ft3, t1			/* 2^k */
	li t1, 0x3AB60B61
	fmv.w.x ft5, t1
	li t1, 0x3C088889
	fmv.w.x ft4, t1
	fmadd.s ft5, ft5, ft2, ft4
	li t1, 0x3D2AAAAB
	fmv.w.x ft4, t1
	fmadd.s ft5, ft5, ft2, ft4
	li t1, 0x3E2AAAAB
	fmv.w.x ft4, t1
	fmadd.s ft5, ft5, ft2, ft4
	li t1, 0x3F000000
	fmv.w.x ft4, t1
	fmadd.s ft5, ft5, ft2, ft4
	li t1, 0x3F800000
	fmv.w.x ft4, t1
	fmadd.s ft5, ft5, ft2, ft4
	fmadd.s ft5, ft5, ft2, ft4
	fmul.s ft5, ft5, ft3
	ret
h_ftanh:
	GLOAD t0, a4
	srli t1, t0, 23
	andi t1, t1, 0xFF
	li t2, 0xFF
	bne t1, t2, ft_main
	li t1, 0x7FFFFF
	and t1, t0, t1
	beqz t1, ft_main
	li t1, 0x400000		/* quiet NaN */
	or t0, t0, t1
	GSTORE t0, a3
	li s3, 0
	j loop
ft_main:
	fmv.w.x ft0, t0
	li t1, 0x41100000		/* 9.0 */
	fmv.w.x ft4, t1
	flt.s t2, ft4, ft0
	bnez t2, ft_plus1
	li t1, 0xC1100000		/* -9.0 */
	fmv.w.x ft4, t1
	flt.s t2, ft0, ft4
	bnez t2, ft_minus1
	li t1, 0x40000000		/* 2.0 */
	fmv.w.x ft4, t1
	fmul.s ft0, ft0, ft4		/* exp(2x) */
	call exp_core
	li t1, 0x3F800000		/* 1.0 */
	fmv.w.x ft4, t1
	fsub.s ft0, ft5, ft4
	fadd.s ft1, ft5, ft4
	fdiv.s ft0, ft0, ft1
	fmv.x.w t0, ft0
	GSTORE t0, a3
	li s3, 0
	j loop
ft_plus1:
	li t0, 0x3F800000
	GSTORE t0, a3
	li s3, 0
	j loop
ft_minus1:
	li t0, 0xBF800000
	GSTORE t0, a3
	li s3, 0
	j loop
h_flog:
	GLOAD t0, a4
	srli t1, t0, 23
	andi t1, t1, 0xFF
	li t2, 0xFF
	bne t1, t2, fl_sign
	li t1, 0x7FFFFF
	and t1, t0, t1
	beqz t1, fl_sign
	li t1, 0x400000		/* quiet NaN in */
	or t0, t0, t1
	j flog_store
fl_sign:
	li t1, 0x7FFF0000
	and t1, t0, t1
	bnez t1, fl_negchk
	li t0, 0xFF800000	/* log(+-0) = -inf */
	j flog_store
fl_negchk:
	srli t1, t0, 31
	beqz t1, flog_main
	li t0, 0x7FC00000	/* log(negative) = qNaN */
	j flog_store
flog_main:
	srli t1, t0, 23
	andi t1, t1, 0xFF
	addi t1, t1, -127	/* e in t1 */
	li t2, 0x807FFFFF
	and t2, t0, t2
	li t3, 0x3F800000
	or t2, t2, t3		/* f in [1,2) bits */
	fmv.w.x ft0, t2
	li t2, 0x3FB504F3	/* sqrt(2) */
	fmv.w.x ft4, t2
	flt.s t3, ft4, ft0
	beqz t3, fl_t
	li t2, 0x3F000000	/* 0.5 */
	fmv.w.x ft4, t2
	fmul.s ft0, ft0, ft4
	addi t1, t1, 1
fl_t:
	li t2, 0x3F800000	/* 1.0 */
	fmv.w.x ft4, t2
	fsub.s ft1, ft0, ft4
	fadd.s ft2, ft0, ft4
	fdiv.s ft0, ft1, ft2	/* t = (f-1)/(f+1) */
	fmul.s ft2, ft0, ft0	/* u = t*t */
	li t2, 0x3DBA2E8C
	fmv.w.x ft5, t2
	li t2, 0x3DE38E39
	fmv.w.x ft4, t2
	fmadd.s ft5, ft5, ft2, ft4
	li t2, 0x3E124925
	fmv.w.x ft4, t2
	fmadd.s ft5, ft5, ft2, ft4
	li t2, 0x3E4CCCCD
	fmv.w.x ft4, t2
	fmadd.s ft5, ft5, ft2, ft4
	li t2, 0x3EAAAAAB
	fmv.w.x ft4, t2
	fmadd.s ft5, ft5, ft2, ft4
	li t2, 0x3F800000
	fmv.w.x ft4, t2
	fmadd.s ft5, ft5, ft2, ft4
	fmul.s ft5, ft5, ft0	/* acc *= t */
	li t2, 0x40000000	/* 2.0 */
	fmv.w.x ft4, t2
	fmul.s ft5, ft5, ft4	/* ln(f) */
	fcvt.s.w ft1, t1	/* e * ln2 */
	li t2, 0x3F317218
	fmv.w.x ft4, t2
	fmul.s ft1, ft1, ft4
	fadd.s ft0, ft5, ft1
	fmv.x.w t0, ft0
flog_store:
	GSTORE t0, a3
	li s3, 0
	j loop
/* SHA-256 (memory-based, H at 0x80080140 in s9, W at 0x80080160 in
 * s10, K table in s11).  sha256_rv: a0 = src, a1 = len; result H words
 * at 0x80080140.  Clobbers t0-t6, a0-a5, s9-s11; preserves s5/s6. */
sha256_rv:
	addi sp, sp, -16
	sd ra, 8(sp)
	li s9, 0x80080140
	li s10, 0x80080160
	li s8, 0x80080300		/* padding tail buffer, clear of W */
	la s11, sha_k
	li t0, 0x6A09E667
	sw t0, 0(s9)
	li t0, 0xBB67AE85
	sw t0, 4(s9)
	li t0, 0x3C6EF372
	sw t0, 8(s9)
	li t0, 0xA54FF53A
	sw t0, 12(s9)
	li t0, 0x510E527F
	sw t0, 16(s9)
	li t0, 0x9B05688C
	sw t0, 20(s9)
	li t0, 0x1F83D9AB
	sw t0, 24(s9)
	li t0, 0x5BE0CD19
	sw t0, 28(s9)
	li t1, 0x80080298
	sw zero, 0(t1)			/* debug print flag */
	slli t0, a1, 3
	li t1, 0x80080280
	sd t0, 0(t1)			/* bitlen */
	li t1, 0x80080288
	sd a0, 0(t1)			/* cursor */
	add t0, a0, a1
	li t1, 0x80080290
	sd t0, 0(t1)			/* end */
sha_main:
	li t5, 0x80080288
	ld t6, 0(t5)
	li t5, 0x80080290
	ld t0, 0(t5)
	sub t1, t0, t6
	li t2, 64
	bltu t1, t2, sha_tail
	mv a0, t6
	call sha_block
	li t5, 0x80080288
	ld t6, 0(t5)
	addi t6, t6, 64
	sd t6, 0(t5)
	j sha_main
sha_tail:
	li t5, 0x80080288
	ld t6, 0(t5)
	li t5, 0x80080290
	ld t0, 0(t5)
	sub t1, t0, t6		/* r = remaining */
	li t2, 0
st_copy:
	bgeu t2, t1, st_pad
	add t3, t6, t2
	lbu t4, 0(t3)
	add t3, s8, t2
	sb t4, 0(t3)
	addi t2, t2, 1
	j st_copy
st_pad:
	add t3, s8, t1
	li t4, 0x80
	sb t4, 0(t3)
	addi t2, t1, 1
	li t3, 56
	bltu t1, t3, st_len1
	li t3, 120
st_len1:
	mv s7, t3		/* len offset: 56 or 120 */
st_z:
	bgeu t2, t3, st_len
	add t4, s8, t2
	sb zero, 0(t4)
	addi t2, t2, 1
	j st_z
st_len:
	li t6, 0x80080280
	ld t5, 0(t6)		/* bitlen */
	li t6, 56
	mv t2, s7
st_lenl:
	bltz t6, st_blocks
	srl t4, t5, t6
	andi t4, t4, 0xFF
	add t3, s8, t2
	sb t4, 0(t3)
	addi t2, t2, 1
	addi t6, t6, -8
	j st_lenl
st_blocks:
	mv a0, s8
	call sha_block
	li t0, 120
	bne s7, t0, st_fin
	addi a0, s8, 64
	call sha_block
st_fin:
	ld ra, 8(sp)
	addi sp, sp, 16
	ret
/* sha_block: a0 = 64-byte block.  Loads W BE, expands, compresses. */
sha_block:
	addi sp, sp, -16
	sd ra, 8(sp)
	li t0, 0
sb_w:
	li t1, 64
	bgeu t0, t1, sb_exp
	add t2, s10, t0
	add t3, a0, t0
	li t4, 0
	lbu t5, 0(t3)
	slli t5, t5, 24
	or t4, t4, t5
	lbu t5, 1(t3)
	slli t5, t5, 16
	or t4, t4, t5
	lbu t5, 2(t3)
	slli t5, t5, 8
	or t4, t4, t5
	lbu t5, 3(t3)
	or t4, t4, t5
	sw t4, 0(t2)
	addi t0, t0, 4
	j sb_w
sb_exp:
	li t0, 16
sb_expl:
	li t1, 64
	bgeu t0, t1, sb_rounds
	addi t1, t0, -15
	slli t1, t1, 2
	add t1, s10, t1
	lwu t2, 0(t1)
	srli t3, t2, 7
	slli t4, t2, 25
	or t3, t3, t4
	srli t4, t2, 18
	slli t5, t2, 14
	or t4, t4, t5
	xor t3, t3, t4
	srli t4, t2, 3
	xor t3, t3, t4		/* s0msg in t3 */
	addi t1, t0, -2
	slli t1, t1, 2
	add t1, s10, t1
	lwu t2, 0(t1)
	srli t4, t2, 17
	slli t5, t2, 15
	or t4, t4, t5
	srli t5, t2, 19
	slli t6, t2, 13
	or t5, t5, t6
	xor t4, t4, t5
	srli t5, t2, 10
	xor t4, t4, t5		/* s1msg in t4 */
	addi t1, t0, -16
	slli t1, t1, 2
	add t1, s10, t1
	lwu t2, 0(t1)
	addi t1, t0, -7
	slli t1, t1, 2
	add t1, s10, t1
	lwu t1, 0(t1)
	add t2, t2, t3
	add t2, t2, t1
	add t2, t2, t4
	slli t2, t2, 32
	srli t2, t2, 32
	slli t1, t0, 2
	add t1, s10, t1
	sw t2, 0(t1)
	addi t0, t0, 1
	j sb_expl
sb_rounds:
	/* save H to 0x80080260 */
	li t6, 0x80080260
	li t0, 0
sb_sv:
	li t1, 32
	bgeu t0, t1, sb_r0
	add t2, s9, t0
	lwu t3, 0(t2)
	add t2, t6, t0
	sw t3, 0(t2)
	addi t0, t0, 4
	j sb_sv
sb_r0:
	li t0, 0
sc_r:
	li t1, 64
	bgeu t0, t1, sc_add
	lwu t2, 16(s9)		/* e */
	lwu t3, 20(s9)		/* f */
	and a0, t2, t3
	not t3, t2
	lwu t4, 24(s9)		/* g */
	and t3, t3, t4
	xor a0, a0, t3		/* ch */
	srli t3, t2, 6
	slli t4, t2, 26
	or t3, t3, t4
	srli t4, t2, 11
	slli t5, t2, 21
	or t4, t4, t5
	xor t3, t3, t4
	srli t4, t2, 25
	slli t5, t2, 7
	or t4, t4, t5
	xor t3, t3, t4		/* S1 in t3 */
	slli t4, t0, 2
	add t4, s11, t4
	lwu a1, 0(t4)		/* K[t] */
	slli t4, t0, 2
	add t4, s10, t4
	lwu a2, 0(t4)		/* W[t] */
	lwu a3, 28(s9)		/* h */
	add a3, a3, t3
	add a3, a3, a0
	add a3, a3, a1
	add a3, a3, a2
	slli a3, a3, 32
	srli a3, a3, 32		/* t1 in a3 */
	lwu t2, 0(s9)		/* a */
	lwu t3, 4(s9)		/* b */
	lwu t4, 8(s9)		/* c */
	srli t5, t2, 2
	slli t6, t2, 30
	or t5, t5, t6
	srli t6, t2, 13
	slli a0, t2, 19
	or t6, t6, a0
	xor t5, t5, t6
	srli t6, t2, 22
	slli a0, t2, 10
	or t6, t6, a0
	xor t5, t5, t6		/* S0 in t5 */
	and a1, t2, t3
	and a0, t2, t4
	xor a1, a1, a0
	and a0, t3, t4
	xor a1, a1, a0		/* maj in a1 */
	add a2, t5, a1
	slli a2, a2, 32
	srli a2, a2, 32		/* t2sum in a2 */
	lwu t5, 24(s9)
	sw t5, 28(s9)
	lwu t5, 20(s9)
	sw t5, 24(s9)
	lwu t5, 16(s9)
	sw t5, 20(s9)
	lwu t5, 12(s9)
	add t5, t5, a3
	slli t5, t5, 32
	srli t5, t5, 32
	sw t5, 16(s9)
	lwu t5, 8(s9)
	sw t5, 12(s9)
	lwu t5, 4(s9)
	sw t5, 8(s9)
	lwu t5, 0(s9)
	sw t5, 4(s9)
	add a3, a3, a2
	slli a3, a3, 32
	srli a3, a3, 32
	sw a3, 0(s9)
	addi t0, t0, 1
	j sc_r
sc_add:
	li t6, 0x80080260
	li t0, 0
sc_addl:
	li t1, 32
	bgeu t0, t1, sb_done
	add t2, s9, t0
	lwu t3, 0(t2)
	add t4, t6, t0
	lwu t4, 0(t4)
	add t3, t3, t4
	slli t3, t3, 32
	srli t3, t3, 32
	sw t3, 0(t2)
	addi t0, t0, 4
	j sc_addl
sb_done:
	ld ra, 8(sp)
	addi sp, sp, 16
	ret
	.balign 4
sha_k:
	.word 0x428A2F98, 0x71374491, 0xB5C0FBCF, 0xE9B5DBA5
	.word 0x3956C25B, 0x59F111F1, 0x923F82A4, 0xAB1C5ED5
	.word 0xD807AA98, 0x12835B01, 0x243185BE, 0x550C7DC3
	.word 0x72BE5D74, 0x80DEB1FE, 0x9BDC06A7, 0xC19BF174
	.word 0xE49B69C1, 0xEFBE4786, 0x0FC19DC6, 0x240CA1CC
	.word 0x2DE92C6F, 0x4A7484AA, 0x5CB0A9DC, 0x76F988DA
	.word 0x983E5152, 0xA831C66D, 0xB00327C8, 0xBF597FC7
	.word 0xC6E00BF3, 0xD5A79147, 0x06CA6351, 0x14292967
	.word 0x27B70A85, 0x2E1B2138, 0x4D2C6DFC, 0x53380D13
	.word 0x650A7354, 0x766A0ABB, 0x81C2C92E, 0x92722C85
	.word 0xA2BFE8A1, 0xA81A664B, 0xC24B8B70, 0xC76C51A3
	.word 0xD192E819, 0xD6990624, 0xF40E3585, 0x106AA070
	.word 0x19A4C116, 0x1E376C08, 0x2748774C, 0x34B0BCB5
	.word 0x391C0CB3, 0x4ED8AA4A, 0x5B9CCA4F, 0x682E6FF3
	.word 0x748F82EE, 0x78A5636F, 0x84C87814, 0x8CC70208
	.word 0x90BEFFFA, 0xA4506CEB, 0xBEF9A3F7, 0xC67178F2
/* Vector family: 16 x 64B vector regs at 0x80080400 (clear of the
 * SHA scratch and the stack; overlaps only already-copied blob
 * bytes).  VLOAD/VSTORE use guest byte addressing into payloads. */
h_vzero:
	li t0, 0x80080400
	slli t1, a3, 6
	add t0, t0, t1
	li t1, 8
1:	sd zero, 0(t0)
	addi t0, t0, 8
	addi t1, t1, -1
	bnez t1, 1b
	j loop
h_vbcast:
	GLOAD t0, a4
	li t1, 0x80080400
	slli t2, a3, 6
	add t1, t1, t2
	li t2, 16
1:	sw t0, 0(t1)
	addi t1, t1, 4
	addi t2, t2, -1
	bnez t2, 1b
	j loop
h_vload:
	GLOAD t0, a4
	li t1, 0x80080400
	slli t2, a3, 6
	add t1, t1, t2
	li t2, 0
1:	add t3, t0, t2
	srli t4, t3, 2
	and t4, t4, s4
	slli t4, t4, 3
	add t4, s0, t4
	ld t4, 0(t4)
	srli t4, t4, 16
	andi t5, t3, 3
	slli t5, t5, 3
	srl t4, t4, t5
	andi t4, t4, 0xFF
	sb t4, 0(t1)
	addi t1, t1, 1
	addi t2, t2, 1
	li t3, 64
	bltu t2, t3, 1b
	j loop
h_vstore:
	GLOAD t0, a4
	li t1, 0x80080400
	slli t2, a3, 6
	add t1, t1, t2
	li t2, 0
1:	add t3, t0, t2
	srli t4, t3, 2
	and t4, t4, s4
	slli t6, t4, 3
	add t6, s0, t6
	ld t4, 0(t6)
	srli t4, t4, 16
	slli t4, t4, 32
	srli t4, t4, 32
	andi t5, t3, 3
	slli t5, t5, 3
	li a0, 0xFF
	sll a0, a0, t5
	not a0, a0
	and t4, t4, a0
	lbu a0, 0(t1)
	sll a0, a0, t5
	or t4, t4, a0
	li a0, 0x7FF800000000F87F
	slli t4, t4, 16
	or a0, a0, t4
	sd a0, 0(t6)
	addi t1, t1, 1
	addi t2, t2, 1
	li t3, 64
	bltu t2, t3, 1b
	j loop
h_vadd8:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 64
1:	lbu t4, 0(t0)
	lbu t5, 0(t1)
	add t4, t4, t5
	sb t4, 0(t2)
	addi t0, t0, 1
	addi t1, t1, 1
	addi t2, t2, 1
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vsub8:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 64
1:	lbu t4, 0(t0)
	lbu t5, 0(t1)
	sub t4, t4, t5
	sb t4, 0(t2)
	addi t0, t0, 1
	addi t1, t1, 1
	addi t2, t2, 1
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vadd32:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 16
1:	lw t4, 0(t0)
	lw t5, 0(t1)
	add t4, t4, t5
	sw t4, 0(t2)
	addi t0, t0, 4
	addi t1, t1, 4
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vsub32:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 16
1:	lw t4, 0(t0)
	lw t5, 0(t1)
	sub t4, t4, t5
	sw t4, 0(t2)
	addi t0, t0, 4
	addi t1, t1, 4
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vmul32:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 16
1:	lw t4, 0(t0)
	lw t5, 0(t1)
	mul t4, t4, t5
	sw t4, 0(t2)
	addi t0, t0, 4
	addi t1, t1, 4
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vdp4b:
	li t0, 0x80080400
	slli t5, a4, 6
	add t0, t0, t5
	li t1, 0x80080400
	slli t5, a6, 6
	add t1, t1, t5
	li t2, 0x80080400
	slli t5, a3, 6
	add t2, t2, t5
	li t3, 16
1:	lw t4, 0(t0)
	lw t5, 0(t1)
	li a0, 0
	li a1, 4
2:	andi t6, t4, 0xFF
	slli t6, t6, 24
	srai t6, t6, 24
	andi a2, t5, 0xFF
	slli a2, a2, 24
	srai a2, a2, 24
	mul t6, t6, a2
	add a0, a0, t6
	srli t4, t4, 8
	srli t5, t5, 8
	addi a1, a1, -1
	bnez a1, 2b
	sw a0, 0(t2)
	addi t0, t0, 4
	addi t1, t1, 4
	addi t2, t2, 4
	addi t3, t3, -1
	bnez t3, 1b
	j loop
h_vdp4b4:
	li t0, 0x80080400
	slli t1, a4, 6
	add t0, t0, t1
	li t1, 0x80080400
	slli t2, a6, 6
	add t1, t1, t2
	addi t2, a6, 1
	andi t2, t2, 15
	slli t2, t2, 6
	li t3, 0x80080400
	add t2, t2, t3
	li t3, 0x80080400
	slli t4, a3, 6
	add t3, t3, t4
	li t4, 16
1:	lw t5, 0(t0)
	lw t6, 0(t1)
	lw a2, 0(t2)
	li a0, 0
	li a1, 4
2:	andi a3, t5, 15
	slli a3, a3, 28
	srai a3, a3, 28
	andi a4, t6, 0xFF
	slli a4, a4, 24
	srai a4, a4, 24
	mul a3, a3, a4
	add a0, a0, a3
	srli t5, t5, 4
	srli t6, t6, 8
	addi a1, a1, -1
	bnez a1, 2b
	li a1, 4
3:	andi a3, t5, 15
	slli a3, a3, 28
	srai a3, a3, 28
	andi a4, a2, 0xFF
	slli a4, a4, 24
	srai a4, a4, 24
	mul a3, a3, a4
	add a0, a0, a3
	srli t5, t5, 4
	srli a2, a2, 8
	addi a1, a1, -1
	bnez a1, 3b
	sw a0, 0(t3)
	addi t0, t0, 4
	addi t1, t1, 4
	addi t2, t2, 4
	addi t3, t3, 4
	addi t4, t4, -1
	bnez t4, 1b
	j loop
h_vget:
	li t0, 0x80080400
	slli t1, a4, 6
	add t0, t0, t1
	andi t1, a5, 15
	slli t1, t1, 2
	add t0, t0, t1
	lw t0, 0(t0)
	GSTORE t0, a3
	j loop
h_vset:
	GLOAD t0, a4
	li t1, 0x80080400
	slli t2, a3, 6
	add t1, t1, t2
	andi t2, a5, 15
	slli t2, t2, 2
	add t1, t1, t2
	sw t0, 0(t1)
	j loop
/* DP4B d,a,b: r[d] = sum of 4 signed byte products of r[a] and r[b]. */
h_dp4b:
	GLOAD t0, a4
	GLOAD t1, a6
	li a0, 0
	li t3, 4
1:	li t4, 0xFF
	and t4, t0, t4
	slli t5, t4, 24
	srai t5, t5, 24
	li t4, 0xFF
	and t4, t1, t4
	slli t4, t4, 24
	srai t4, t4, 24
	mul t5, t5, t4
	add a0, a0, t5
	srli t0, t0, 8
	srli t1, t1, 8
	addi t3, t3, -1
	bnez t3, 1b
	li a1, 0
	j fin_zl
h_bswapm:
	GLOAD t0, a4
	add t0, t0, a5
	and t0, t0, s4
	slli t1, t0, 3
	add t1, s0, t1
	ld t0, 0(t1)
	li t2, 0xFF00FF00FF00FF00
	li t3, 0x00FF00FF00FF00FF
	slli t4, t0, 8
	srli t5, t0, 8
	and t4, t4, t2
	and t5, t5, t3
	or t0, t4, t5
	li t2, 0xFFFF0000FFFF0000
	li t3, 0x0000FFFF0000FFFF
	slli t4, t0, 16
	srli t5, t0, 16
	and t4, t4, t2
	and t5, t5, t3
	or t0, t4, t5
	li t2, 0xFFFFFFFF00000000
	li t3, 0x00000000FFFFFFFF
	slli t4, t0, 32
	srli t5, t0, 32
	and t4, t4, t2
	and t5, t5, t3
	or t0, t4, t5
	sd t0, 0(t1)
	j loop
h_putc:
	GLOAD t0, a3
	andi a0, t0, 0xFF
	call uart_c
	j loop
h_stw:
	GLOAD t1, a6
	andi a6, t1, 15		/* a6 = class (mkhead-safe) */
	srli a0, a6, 2
	call mkhead
	slli a7, a0, 48		/* near head in a7 (mkhead-safe) */
	andi a0, a6, 3
	call mkhead
	andi t4, a0, 0xFF
	slli t4, t4, 8
	srli a0, a0, 8
	or t4, t4, a0		/* far head, byte-swapped for LE store */
	or t3, a7, t4
	GLOAD t0, a4
	and t0, t0, s4
	GLOAD t2, a3
	slli t2, t2, 16
	or t3, t3, t2
	slli t0, t0, 3
	add t0, s0, t0
	sd t3, 0(t0)
	j loop
h_ldn:
	GLOAD t0, a4
	add t0, t0, a5
	and t0, t0, s4
	slli t1, t0, 3
	add t1, s0, t1
	ld t0, 0(t1)
	mv t6, t0
	srli a0, t0, 48
	call cls
	li t1, -1
	beq a0, t1, ldn_bad
	slli a7, a0, 2		/* near class, mkhead/cls-safe reg */
	slli a0, t6, 48
	srli a0, a0, 48		/* lo16 */
	andi t1, a0, 0xFF
	slli t1, t1, 8
	srli a0, a0, 8
	or a0, t1, a0		/* far head byte-swapped */
	call cls
	li t1, -1
	beq a0, t1, ldn_bad
	or a0, a0, a7
	GSTORE a0, a3
	j loop
ldn_bad:
	li a0, -1
	GSTORE a0, a3
	j loop
h_lds:
	li t0, 0xF0000
	add t0, t0, a5
	and t0, t0, s4
	slli t0, t0, 3
	add t0, s0, t0
	ld t0, 0(t0)
	srli a0, t0, 16
	slli a0, a0, 32
	srli a0, a0, 32
	GSTORE a0, a3
	j loop
h_sts:
	li t0, 0xF0000
	add t0, t0, a5
	and t0, t0, s4
	GLOAD t1, a3
	li t2, 0x7FF800000000F87F
	slli t1, t1, 16
	or t2, t2, t1
	slli t0, t0, 3
	add t0, s0, t0
	sd t2, 0(t0)
	j loop
h_mul:
	GLOAD t0, a4
	GLOAD t1, a6
	mul a0, t0, t1
	j fin_z
h_mulh:
	GLOAD t0, a4
	GLOAD t1, a6
	slli t0, t0, 32
	srai t0, t0, 32
	slli t1, t1, 32
	srai t1, t1, 32
	mulh a0, t0, t1
	j fin_z
h_mulhu:
	GLOAD t0, a4
	GLOAD t1, a6
	mulhu a0, t0, t1
	j fin_z
dz_q:
	GSTORE zero, a3
	li s3, 3
	j loop
dz_r:
	GSTORE t0, a4
	li s3, 3
	j loop
h_div:
	GLOAD t0, a4
	GLOAD t1, a6
	beqz t1, dz_q
	slli t0, t0, 32
	srai t0, t0, 32
	slli t1, t1, 32
	srai t1, t1, 32
	div a0, t0, t1
	j fin_z
h_mod:
	GLOAD t0, a4
	GLOAD t1, a6
	beqz t1, dz_r
	slli t0, t0, 32
	srai t0, t0, 32
	slli t1, t1, 32
	srai t1, t1, 32
	rem a0, t0, t1
	j fin_z
h_divu:
	GLOAD t0, a4
	GLOAD t1, a6
	beqz t1, dz_q
	divu a0, t0, t1
	j fin_z
h_modu:
	GLOAD t0, a4
	GLOAD t1, a6
	beqz t1, dz_r
	remu a0, t0, t1
	j fin_z
h_addi:
	GLOAD t0, a4
	slli t1, a5, 48
	srai t1, t1, 48
	add a0, t0, t1
	slli t2, a0, 32
	srli t2, t2, 32
	sltu a1, t2, t0
	j fin_zl
h_ldb:
	GLOAD t0, a4
	add t0, t0, a5
	srli t1, t0, 2
	and t1, t1, s4
	slli t1, t1, 3
	add t1, s0, t1
	ld t1, 0(t1)
	srli t1, t1, 16
	slli t1, t1, 32
	srli t1, t1, 32
	andi t2, t0, 3
	slli t2, t2, 3
	srl a0, t1, t2
	andi a0, a0, 0xFF
	GSTORE a0, a3
	j loop
h_stb:
	GLOAD t0, a4
	add t0, t0, a5
	srli t1, t0, 2
	and t1, t1, s4
	slli t2, t1, 3
	add t2, s0, t2
	ld t2, 0(t2)
	srli t2, t2, 16
	slli t2, t2, 32
	srli t2, t2, 32
	andi t3, t0, 3
	slli t3, t3, 3
	li t4, 255
	sll t4, t4, t3
	not t4, t4
	and t2, t2, t4
	GLOAD t4, a3
	andi t4, t4, 0xFF
	sll t4, t4, t3
	or t2, t2, t4
	li t4, 0x7FF800000000F87F
	slli t2, t2, 16
	or t2, t2, t4
	slli t1, t1, 3
	add t1, s0, t1
	sd t2, 0(t1)
	j loop
h_bcopy:
	GLOAD t0, a3		/* dst */
	GLOAD t1, a4		/* src */
	GLOAD t2, a6		/* cnt */
	beqz t2, loop
	bleu t0, t1, bc_fwd
bc_back:
	addi t2, t2, -1
	add t3, t1, t2
	and t3, t3, s4
	slli t3, t3, 3
	add t3, s0, t3
	ld t4, 0(t3)
	add t3, t0, t2
	and t3, t3, s4
	slli t3, t3, 3
	add t3, s0, t3
	sd t4, 0(t3)
	bnez t2, bc_back
	j loop
bc_fwd:
	li t3, 0
bc_f1:
	add t4, t1, t3
	and t4, t4, s4
	slli t4, t4, 3
	add t4, s0, t4
	ld t5, 0(t4)
	add t4, t0, t3
	and t4, t4, s4
	slli t4, t4, 3
	add t4, s0, t4
	sd t5, 0(t4)
	addi t3, t3, 1
	bne t3, t2, bc_f1
	j loop
h_bfill:
	GLOAD t0, a3		/* dst */
	GLOAD t1, a4		/* value */
	GLOAD t2, a6		/* cnt */
	li t3, 0x7FF800000000F87F
	slli t1, t1, 16
	or t3, t3, t1
	li t4, 0
bf_l:
	add t5, t0, t4
	and t5, t5, s4
	slli t5, t5, 3
	add t5, s0, t5
	sd t3, 0(t5)
	addi t4, t4, 1
	bne t4, t2, bf_l
	j loop

trap_o:
	mv t5, a2		/* faulting op */
	li a0, 33		/* '!' */
	call uart_c
	li a0, 79		/* 'O' */
	call uart_c
	mv a0, t5
	srli a0, a0, 4
	call trap_hex2
	mv a0, t5
	andi a0, a0, 15
	call trap_hex2
	mv t4, s1
	li t3, 28
	j trap_hex
trap_hex2:
	li t2, 10
	bltu a0, t2, 1f
	addi a0, a0, 55
	j uart_c
1:	addi a0, a0, 48
	j uart_c
trap_g:
	li a0, 71		/* 'G' */
trap_pc:
	mv t6, a0
	li a0, 33		/* '!' */
	call uart_c
	mv a0, t6
	call uart_c
	mv t4, s1
	li t3, 28
trap_hex:
	srl t1, t4, t3
	andi t1, t1, 15
	li t2, 10
	bltu t1, t2, trap_dig
	addi a0, t1, 55
	j trap_out
trap_dig:
	addi a0, t1, 48
trap_out:
	call uart_c
	addi t3, t3, -4
	bgez t3, trap_hex
halt:
	wfi
	j halt

	.align 3
optab:
	.word h_bool, h_movi, h_movhi, h_add
	.word h_sub, h_shl, h_shr, h_cmp
	.word h_ld, h_st, h_jmp, h_call
	.word h_ret, h_jmpr, trap_o, h_nop
	.word trap_o, trap_o, h_key, h_nop
	.word h_bswapm, h_putc, h_stw, h_ldn
	.word h_dispq, h_dispset, h_keyq, h_nop
	.word h_lds, h_sts, trap_o, trap_o
	.word h_mul, h_mulh, h_mulhu, h_div
	.word h_mod, h_divu, h_modu, h_sar
	.word h_cmps, h_addi, h_ldb, h_stb
	.word h_callr, h_bcopy, h_bfill, h_nop
	.word h_fadd, h_fsub, h_fmul, h_fdiv
	.word h_fsqrt, h_fcmp, h_cvtif, h_cvtfi
	.word h_jmpf, h_callf, h_fbinfo, h_vsync
	.word h_fbcopy, h_fbfill, h_outb, h_inb
	.word h_inw, h_outw, h_outsw, h_outl
	.word h_cpuid, h_rdtsc, h_fexp, h_ftanh
	.word h_flog, trap_o, h_dp4b, trap_o
	.word h_vdp4b4, h_inl, h_svc, h_svcret
	.word h_vzero, h_vbcast, h_vload, h_vstore
	.word h_vadd8, h_vsub8, h_vadd32, h_vsub32
	.word h_vmul32, h_vdp4b, trap_o, trap_o
	.word trap_o, trap_o, h_vget, h_vset
