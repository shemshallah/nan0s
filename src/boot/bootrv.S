/* bootrv.S - UEFI RISC-V64 loader for the universal image.
 *
 * Entry: EFI application (ImageHandle in a0, SystemTable in a1).
 * Reads payload files from the ESP via SimpleFileSystem:
 *   \EFI\BOOT\NANUNI1.BIN  512-byte NANUNI1 header sector
 *   \EFI\BOOT\CORE_RV.BIN  RV64 core blob (core + guest at +0x20000)
 * Places the blob at 0x80100000 (linked there; 0x80000000 is
 * OpenSBI/PEI-reserved), exits boot services, masks S-mode
 * interrupts, installs a hang vector, and jumps to the core — the
 * same entry state the -bios none -kernel dev path provides.
 *
 * Built with clang --target=riscv64 to a flat binary (this toolchain
 * emits no RISC-V COFF objects); the gate wraps it in a minimal PE
 * (machine 0x5064, subsystem EFI_APPLICATION).  The code is fully
 * position-independent (la/jal only), so it needs no relocations.
 *
 * Registers: s1 = BootServices, s2 = ImageHandle, s3 = UART base.
 */
	.text
	.globl efi_main
efi_main:
	mv s2, a0			/* ImageHandle */
	mv s1, a1
	ld s1, 96(s1)			/* BootServices */
	li s3, 0x10000000		/* NS16550A UART */
	la a0, msg_start
	call puts
	/* LocateProtocol(&guid_sfs, NULL, &sfs) */
	la a0, guid_sfs
	li a1, 0
	la a2, sfs
	ld a3, 320(s1)
	jalr ra, a3
	bnez a0, fail
	/* OpenVolume(&root) */
	la a0, sfs
	ld a0, 0(a0)
	la a1, root
	ld t0, 8(a0)
	jalr ra, t0
	bnez a0, fail
	/* NANUNI1.BIN -> hdr_buf, check magic */
	la a0, name_hdr
	la a1, hdr_buf
	li a2, 512
	call read_file
	beqz a0, fail
	la t0, hdr_buf
	ld t1, 0(t0)
	li t2, 0x0031494E554E414E	/* "NANUNI1\0" LE */
	bne t1, t2, fail
	la a0, msg_found
	call puts
	/* CORE_RV.BIN -> 0x80100000 (want up to 8 MiB); the dev base
	 * 0x80000000 is OpenSBI/PEI-reserved and inaccessible in S-mode.
	 * The UEFI blob is linked at 0x80100000 for this reason. */
	la a0, name_core
	li a1, 0x80100000
	li a2, 0xA00000		/* blob incl. manifest at +0x900000 */
	call read_file
	beqz a0, fail
	la a0, msg_loaded
	call puts
	/* GetMemoryMap + ExitBootServices (bounded retries) */
	li s4, 0
ebs_try:
	la a0, mmap_size
	la a1, mmap_buf
	la a2, mmap_key
	la a3, mmap_descsz
	la a4, mmap_descver
	ld t0, 56(s1)
	jalr ra, t0
	bnez a0, ebs_retry
	mv a0, s2
	la t1, mmap_key
	ld a1, 0(t1)
	ld t0, 232(s1)
	jalr ra, t0
	beqz a0, ebs_ok
ebs_retry:
	addi s4, s4, 1
	li t0, 4
	bltu s4, t0, ebs_try
	j fail
ebs_ok:
	/* Mask S-mode interrupts (firmware handlers are gone), take
	 * traps at our hang vector, sync icache, jump to the core. */
	csrci sstatus, 2
	csrw sie, zero
	la t0, vec
	csrw stvec, t0
	fence.i
	csrw satp, zero		/* bare mode: VA = PA, as on the dev path */
	li t0, 0x80100000
	jalr x0, t0, 0
fail:
	la a0, msg_fail
	call puts
hang:
	wfi
	j hang
	.balign 4
vec:
	addi sp, sp, -16
	sd ra, 8(sp)
	li a0, 33		/* '!' */
	call putc
	csrr a0, scause
	call print_hex64
	li a0, 32
	call putc
	csrr a0, stval
	call print_hex64
	ld ra, 8(sp)
	addi sp, sp, 16
	j hang
/* print_hex64: a0 = value (16 hex digits).  Clobbers t0-t2, a0. */
print_hex64:
	mv t1, a0
	li t2, 60
1:	srl t0, t1, t2
	andi t0, t0, 15
	li t3, 10
	bltu t0, t3, 2f
	addi a0, t0, 55
	j 3f
2:	addi a0, t0, 48
3:	call putc
	addi t2, t2, -4
	bgez t2, 1b
	ret

/* read_file: a0 = ASCII name, a1 = dest, a2 = want bytes.
 * Returns a0 = bytes read (0 on error).  Loop state in callee-saved
 * s4 (dest, saved by caller convention across jalr? no: firmware
 * preserves s-regs per psABI), s5 = want, s6 = total. */
read_file:
	mv s4, a1
	mv s5, a2
	addi sp, sp, -16
	sd ra, 8(sp)
	mv t1, a0
	la t2, name16_buf
rf_w:
	lbu t3, 0(t1)
	addi t1, t1, 1
	sh t3, 0(t2)
	addi t2, t2, 2
	bnez t3, rf_w
	la a0, root
	ld a0, 0(a0)
	la a1, rf_file
	la a2, name16_buf
	li a3, 1
	li a4, 0
	ld t0, 8(a0)
	jalr ra, t0
	bnez a0, rf_err
	li s6, 0
rf_rd:
	bgeu s6, s5, rf_done
	la a0, rf_file
	ld a0, 0(a0)
	la a1, rf_size
	sub a2, s5, s6
	sd a2, 0(a1)
	add a2, s4, s6
	ld t0, 32(a0)
	jalr ra, t0
	bnez a0, rf_err
	la a0, rf_size
	ld a0, 0(a0)
	beqz a0, rf_done
	add s6, s6, a0
	j rf_rd
rf_done:
	mv a0, s6
	ld ra, 8(sp)
	addi sp, sp, 16
	ret
rf_err:
	li a0, 0
	ld ra, 8(sp)
	addi sp, sp, 16
	ret

/* puts: a0 = NUL-terminated ASCII.  Cursor in t1 (putc clobbers
 * only t0/a0); ra saved across putc calls. */
puts:
	addi sp, sp, -16
	sd ra, 8(sp)
	mv t1, a0
puts_l:
	lbu t0, 0(t1)
	addi t1, t1, 1
	beqz t0, puts_d
	mv a0, t0
	call putc
	j puts_l
puts_d:
	ld ra, 8(sp)
	addi sp, sp, 16
	ret
/* putc: a0 = char.  Wait for NS16550 LSR.THRE (bit5). */
putc:
1:	lbu t0, 5(s3)
	andi t0, t0, 0x20
	beqz t0, 1b
	sb a0, 0(s3)
	ret

	.balign 4096
	.data
sfs:		.quad 0
root:		.quad 0
rf_file:	.quad 0
rf_size:	.quad 0
mmap_size:	.quad 16384
mmap_key:	.quad 0
mmap_descsz:	.quad 0
mmap_descver:	.quad 0
guid_sfs:
	.byte 0x22,0x5b,0x4e,0x96,0x59,0x64,0xd2,0x11
	.byte 0x8e,0x39,0x00,0xa0,0xc9,0x69,0x72,0x3b
name_hdr:	.ascii "\\EFI\\BOOT\\NANUNI1.BIN\0"
name_core:	.ascii "\\EFI\\BOOT\\CORE_RV.BIN\0"
msg_start:	.ascii "UEFI RV64 START\r\n\0"
msg_found:	.ascii "UEFI RV64 NANUNI1 OK\r\n\0"
msg_loaded:	.ascii "UEFI RV64 LOADED\r\n\0"
msg_fail:	.ascii "UEFI RV64 FAIL\r\n\0"
	.bss
	.balign 8
hdr_buf:	.space 512
	.balign 8
name16_buf:	.space 256
	.balign 8
mmap_buf:	.space 16384
