/* bootaa64.S - UEFI AArch64 loader for the universal image.
 *
 * Entry: EFI application (ImageHandle in x0, SystemTable in x1).
 * Reads payload files from the ESP via SimpleFileSystem:
 *   \EFI\BOOT\NANUNI1.BIN  512-byte NANUNI1 header sector
 *   \EFI\BOOT\CORE_A64.BIN A64 native core blob
 *   \EFI\BOOT\GUEST.BIN    shared guest word image
 *   \EFI\BOOT\NANMAN.BIN   NANMAN1 manifest sector (guest SHA-256)
 * Places the core at 0x40080000, the guest at 0x40100000 and the
 * manifest at 0x40980000 (blob+0x900000), exits boot services, drops
 * to EL1 with the MMU off and jumps to the core entry — the same
 * state the -kernel dev path provides.  The core verifies the
 * manifest SHA-256 before copying the guest (!MAN on mismatch).
 *
 * Built with clang --target=aarch64-windows; linked as a PE EFI
 * application (the gate patches the subsystem field).
 */
	.text
	.globl efi_main
efi_main:
	.word 0xD50343DF		/* msr daifset, #3: mask IRQ/FIQ.
					 * Firmware handlers are gone
					 * after ExitBootServices, and an
					 * async IRQ must not clobber our
					 * caller-saved regs mid-call. */
	movz w23, #0			/* last EFI status (fail diag) */
	mov x20, x0			/* ImageHandle */
	mov x19, x1			/* SystemTable */
	ldr x19, [x19, #96]		/* BootServices -> x19 */
	movz x21, #0x0900, lsl #16	/* PL011 base */
	adr x0, msg_start
	bl puts
	/* LocateProtocol(&guid_sfs, NULL, &sfs) */
	ldr x0, =guid_sfs
	mov x1, xzr
	ldr x2, =sfs
	ldr x3, [x19, #320]
	blr x3
	cbnz x0, fail
	/* OpenVolume(&root) */
	ldr x0, =sfs
	ldr x0, [x0]
	ldr x1, =root
	ldr x3, [x0, #8]
	blr x3
	cbnz x0, fail
	/* read NANUNI1.BIN -> hdr_buf, check magic */
	ldr x0, =name_hdr
	ldr x1, =hdr_buf
	movz x2, #512
	bl read_file
	cbz x0, fail
	ldr x1, =hdr_buf
	ldr x0, [x1]
	movz x2, #0x414E
	movk x2, #0x554E, lsl #16
	movk x2, #0x494E, lsl #32
	movk x2, #0x0031, lsl #48
	cmp x0, x2
	b.ne fail
	adr x0, msg_found
	bl puts
	/* CORE_A64.BIN -> 0x40080000 (want <= 0x80000) */
	ldr x0, =name_core
	movz x1, #0x4008, lsl #16
	movz x2, #0x8, lsl #16
	bl read_file
	cbz x0, fail
	/* GUEST.BIN -> 0x40100000 */
	ldr x0, =name_guest
	movz x1, #0x4010, lsl #16
	movz x2, #0x88, lsl #16
	bl read_file
	cbz x0, fail
	/* NANMAN.BIN -> 0x40980000 */
	ldr x0, =name_man
	movz x1, #0x4098, lsl #16
	movz x2, #512
	bl read_file
	cbz x0, fail
	adr x0, msg_loaded
	bl puts
	/* GetMemoryMap + ExitBootServices.  AAPCS64: all five args in
	 * registers x0-x4 (passing the last on the stack corrupts the
	 * firmware).  Bounded retries share one counter. */
	movz w22, #0
ebs_try:
	ldr x0, =mmap_size
	ldr x1, =mmap_buf
	ldr x2, =mmap_key
	ldr x3, =mmap_descsz
	ldr x4, =mmap_descver
	ldr x5, [x19, #56]		/* BS->GetMemoryMap */
	blr x5
	mov w23, w0
	cbnz x0, ebs_retry
	mov x0, x20			/* ImageHandle */
	ldr x1, =mmap_key
	ldr x1, [x1]
	ldr x2, [x19, #232]		/* BS->ExitBootServices */
	blr x2
	mov w23, w0
	cbz x0, ebs_ok
ebs_retry:
	add w22, w22, #1
	cmp w22, #4
	b.lo ebs_try
	b fail
ebs_ok:
	/* Clean/invalidate the payload range so the core's instruction
	 * fetch sees the SFS-loaded bytes, clear the MMU bit at the
	 * current EL, and branch to the core — the same entry state the
	 * -kernel dev path provides (the core drops EL2->EL1 itself). */
	movz x0, #0x4008, lsl #16
	movz x1, #0x4098, lsl #16
	add x1, x1, #4096
cache_loop:
	.word 0xD50B7B20		/* dc cvau, x0 */
	.word 0xD50B7520		/* ic ivau, x0 */
	add x0, x0, #64
	cmp x0, x1
	b.lo cache_loop
	.word 0xD5033B9F		/* dsb ish */
	.word 0xD5033FDF		/* isb */
	/* Own the exception vectors before handing over: the core sets
	 * no VBAR and firmware's handlers must not run after
	 * ExitBootServices (its dump path would fault recursively). */
	adr x1, vectors
	.word 0xD518C000		/* msr VBAR_EL1, x1 */
	.word 0xD5384240		/* mrs x0, CurrentEL */
	and x0, x0, #0xC
	cmp x0, #8
	b.ne mmu_el1
	.word 0xD51CC000		/* msr VBAR_EL2, x1 */
	.word 0xD53C1000		/* mrs x0, SCTLR_EL2 */
	bic x0, x0, #1
	.word 0xD51C1000		/* msr SCTLR_EL2, x0 */
	b mmu_done
mmu_el1:
	.word 0xD5381000		/* mrs x0, SCTLR_EL1 */
	bic x0, x0, #1
	.word 0xD5181000		/* msr SCTLR_EL1, x0 */
mmu_done:
	.word 0xD5033FDF		/* isb */
	movz x0, #0x4008, lsl #16
	br x0
fail:
	adr x0, msg_fail
	bl puts
	mov w0, w23
	bl print_hex8			/* last EFI status, 8 hex digits */
	adr x0, msg_crlf
	bl puts
hang:
	.word 0xD503205F		/* wfe */
	b hang

/* read_file: x0 = ASCII name, x1 = dest, x2 = want bytes.
 * Returns x0 = bytes read (0 on error).
 * Loop state lives in callee-saved x24/x25/x26 (firmware may clobber
 * x0-x18 and x30 across calls); x30 is saved on the stack. */
read_file:
	sub sp, sp, #16
	str x30, [sp]
	mov x24, x1			/* dest */
	mov x25, x2			/* want */
	mov x9, x0
	ldr x12, =name16_buf
rf_w:
	ldrb w13, [x9], #1
	strh w13, [x12], #2
	cbnz w13, rf_w
	/* root->Open(&f, name16, READ=1, 0) */
	ldr x0, =root
	ldr x0, [x0]
	ldr x1, =rf_file
	ldr x2, =name16_buf
	movz x3, #1
	mov x4, xzr
	ldr x5, [x0, #8]
	blr x5
	cbnz x0, rf_err
	mov x26, xzr			/* total */
rf_rd:
	cmp x26, x25
	b.hs rf_done
	ldr x0, =rf_file
	ldr x0, [x0]
	ldr x1, =rf_size
	sub x2, x25, x26
	str x2, [x1]
	add x2, x24, x26
	ldr x3, [x0, #32]
	blr x3
	cbnz x0, rf_err
	ldr x0, =rf_size
	ldr x0, [x0]
	cbz x0, rf_done
	add x26, x26, x0
	b rf_rd
rf_done:
	mov x0, x26
	ldr x30, [sp]
	add sp, sp, #16
	ret
rf_err:
	mov x0, xzr
	ldr x30, [sp]
	add sp, sp, #16
	ret

/* puts: x0 = NUL-terminated ASCII.  Saves x30: the nested bl putc
 * would otherwise overwrite the return address and ret would jump
 * back into the loop, streaming memory past the NUL. */
puts:
	mov x9, x0
	sub sp, sp, #16
	str x30, [sp]
puts_l:
	ldrb w10, [x9], #1
	cbz w10, puts_d
	mov x0, x10
	bl putc
	b puts_l
puts_d:
	ldr x30, [sp]
	add sp, sp, #16
	ret
/* print_hex8: w0 = value.  Saves x30 across bl putc (see puts). */
print_hex8:
	sub sp, sp, #16
	str x30, [sp]
	mov w12, w0
	movz w13, #28
ph_loop:
	lsr w14, w12, w13
	and w14, w14, #15
	cmp w14, #10
	b.lo ph_dig
	add w14, w14, #55		/* 'A' - 10 */
	b ph_put
ph_dig:
	add w14, w14, #48		/* '0' */
ph_put:
	mov x0, x14
	bl putc
	subs w13, w13, #4
	b.hs ph_loop
	ldr x30, [sp]
	add sp, sp, #16
	ret

/* putc: w0 = char (low byte) */
putc:				/* wait while PL011 FR.TXFF (bit5) = 1 */
	ldr w11, [x21, #0x18]
	tbz w11, #5, putc_w
	b putc
putc_w:
	strb w0, [x21]
	ret

/* Exception vector table (2K-aligned): every slot parks in hang. */
	.balign 2048
vectors:
	.rept 16
	b hang
	.word 0xD503201F		/* nop */
	.word 0xD503201F
	.word 0xD503201F
	.word 0xD503201F
	.word 0xD503201F
	.word 0xD503201F
	.word 0xD503201F
	.endr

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
name_core:	.ascii "\\EFI\\BOOT\\CORE_A64.BIN\0"
name_guest:	.ascii "\\EFI\\BOOT\\GUEST.BIN\0"
name_man:	.ascii "\\EFI\\BOOT\\NANMAN.BIN\0"
msg_start:	.ascii "UEFI AA64 START\r\n\0"
msg_found:	.ascii "UEFI AA64 NANUNI1 OK\r\n\0"
msg_loaded:	.ascii "UEFI AA64 LOADED\r\n\0"
msg_fail:	.ascii "UEFI AA64 FAIL 0x\0"
msg_crlf:	.ascii "\r\n\0"
	.bss
hdr_buf:	.space 512
name16_buf:	.space 256
mmap_buf:	.space 16384
