/* bootx64.S - UEFI x86-64 loader for the universal image.
 *
 * Entry: EFI application (ImageHandle, SystemTable).  Reads payload
 * files from the ESP via SimpleFileSystem:
 *   \EFI\BOOT\NANUNI1.BIN  512-byte NANUNI1 header sector
 *   \EFI\BOOT\WINX64.BIN   x86-64 adapter window (boot + kernel)
 * Places the boot sector at 0x7C00 and the kernel window at 0x10000
 * (its linked base), exits boot services and jumps to the kernel
 * entry in long mode.  Guest integrity is enforced by the kernel's
 * own manifest verification (OTS) before the first guest fetch,
 * exactly as on the BIOS path.
 *
 * Built with clang --target=x86_64-windows; linked as a PE EFI
 * application (the gate patches the subsystem field to
 * IMAGE_SUBSYSTEM_EFI_APPLICATION).
 *
 * EFI offsets used: SystemTable+96 = BootServices;
 *   BootServices: AllocatePages +40, GetMemoryMap +56,
 *     ExitBootServices +232, LocateProtocol +320
 *   SimpleFileSystem: OpenVolume +8
 *   FileProtocol: Open +8, Read +32
 */
	.text
	.globl efi_main
efi_main:
	movq %rcx, img_handle(%rip)
	movq %rdx, sys_table(%rip)
	movq 96(%rdx), %rax
	movq %rax, boot_services(%rip)
	subq $56, %rsp			/* shadow space + stack args */
	leaq msg_start(%rip), %rsi
	call puts
	/* LocateProtocol(&guid_sfs, NULL, &sfs) */
	leaq guid_sfs(%rip), %rcx
	xorq %rdx, %rdx
	leaq sfs(%rip), %r8
	movq boot_services(%rip), %rax
	call *320(%rax)
	testq %rax, %rax
	jnz fail
	/* OpenVolume(&root) */
	movq sfs(%rip), %rcx
	leaq root(%rip), %rdx
	movq %rcx, %rax
	call *8(%rax)
	testq %rax, %rax
	jnz fail
	/* read NANUNI1.BIN -> hdr_buf */
	leaq name_hdr(%rip), %rsi
	leaq hdr_buf(%rip), %rdx
	movq $512, %rcx
	call read_file
	testq %rax, %rax
	jz fail
	leaq hdr_buf(%rip), %rax
	movabsq $0x0031494E554E414E, %rdx
	cmpq %rdx, (%rax)
	jne fail
	leaq msg_found(%rip), %rsi
	call puts
	/* AllocatePages(Any=0, BootServicesData=4, 17, &staging) */
	movq $0, %rcx
	movq $4, %rdx
	movq $17, %r8
	leaq staging(%rip), %r9
	movq boot_services(%rip), %rax
	call *40(%rax)
	testq %rax, %rax
	jnz fail
	leaq name_win(%rip), %rsi
	movq staging(%rip), %rdx
	movq $131072, %rcx
	call read_file
	testq %rax, %rax
	jz fail
	/* copy boot sector -> 0x7C00, kernel window -> 0x10000 */
	movq staging(%rip), %rsi
	movq $0x7c00, %rdi
	movq $512, %rcx
	rep movsb
	movq staging(%rip), %rsi
	movq $0x7e00, %rdi		/* pristine boot copy for the verifier */
	movq $512, %rcx
	rep movsb
	movq staging(%rip), %rsi
	addq $512, %rsi
	movq $0x10000, %rdi
	movq $65536, %rcx
	rep movsb
	/* Pre-load the guest at MGUEST (0x200000) and its first 512 KiB
	 * at the floppy-staging area (0x20000): the kernel reloads from
	 * IDE when the probe passes, or copies the staging copy when
	 * the firmware left the ATA channel unresponsive. */
	leaq name_guest(%rip), %rsi
	movabsq $0x200000, %rdx
	movq $8388608, %rcx
	call read_file
	testq %rax, %rax
	jz fail
	leaq name_guest(%rip), %rsi
	movabsq $0x20000, %rdx
	movq $524288, %rcx
	call read_file
	testq %rax, %rax
	jz fail
	leaq msg_loaded(%rip), %rsi
	call puts
	/* GetMemoryMap then ExitBootServices */
	leaq mmap_size(%rip), %rcx
	leaq mmap_buf(%rip), %rdx
	leaq mmap_key(%rip), %r8
	leaq mmap_descsz(%rip), %r9
	leaq mmap_descver(%rip), %rax
	movq %rax, 32(%rsp)
	movq boot_services(%rip), %rax
	call *56(%rax)
	movq img_handle(%rip), %rcx
	movq mmap_key(%rip), %rdx
	movq boot_services(%rip), %rax
	call *232(%rax)
	testq %rax, %rax
	jnz fail
	cli
	/* Build the identity page tables the BIOS boot stub would have
	 * built at 0x30000 (PML4 -> PDPT with 1 GiB pages) and load CR3:
	 * the kernel and its AP trampolines run on these tables. */
	movq $0x30000, %rdi
	xorq %rax, %rax
	movq $65536, %rcx
	rep stosb
	movq $0x31003, %rax
	movq %rax, 0x30000
	movq $0x83, %rax
	movq %rax, 0x31000
	movq $0x40000083, %rax
	movq %rax, 0x31008
	movq $0x80000083, %rax
	movq %rax, 0x31010
	movq $0xC0000083, %rax
	movq %rax, 0x31018
	movq $0x30000, %rax
	movq %rax, %cr3
	/* Build the E820 table the BIOS boot sector would have left:
	 * count (u16) at 0x5FC, 24-byte records at 0x600, from the UEFI
	 * memory map (type 7 = EfiConventionalMemory -> E820 type 1).
	 * mem_size() in the kernel reads exactly this layout. */
	movq $0x600, %rdi
	xorq %rbx, %rbx
	leaq mmap_buf(%rip), %rsi
	movq mmap_descsz(%rip), %rcx
	movq mmap_size(%rip), %rdx
	testq %rcx, %rcx
	jz e820_fallback
e820_l:
	cmpq %rcx, %rdx
	jb e820_done
	cmpl $7, (%rsi)
	jne e820_next
	movq 8(%rsi), %rax
	movq %rax, (%rdi)
	movq 24(%rsi), %rax
	shlq $12, %rax
	movq %rax, 8(%rdi)
	movq $1, %rax
	movq %rax, 16(%rdi)
	addq $24, %rdi
	incq %rbx
	cmpq $40, %rbx
	jae e820_done
e820_next:
	addq %rcx, %rsi
	subq %rcx, %rdx
	jmp e820_l
e820_done:
	movw %bx, 0x5fc
	testq %rbx, %rbx
	jnz e820_ok
e820_fallback:
	movw $0, 0x5fc
	movw $65535, 0x413	/* BIOS memsize fallback: KiB at 0x413 */
e820_ok:
	/* Run the kernel's own manifest pre-verification (boot/kernel
	 * digests + OTS signature; sets SHAG from LMAX) exactly as the
	 * protected-mode stub would, then jump straight to
	 * core64_entry (kernel file offset 0x1000) in long mode.
	 * man_verify_pre is at kernel VA 0x15998 in the current GOLD
	 * layout; it returns normally or halts inside man_bad. */
	movq $0x80000, %rsp
	movabsq $0x15998, %rax
	call *%rax
	movq $0x80000, %rsp
	movabsq $0x11000, %rax
	jmp *%rax
fail:
	leaq msg_fail(%rip), %rsi
	call puts
hang:
	hlt
	jmp hang

/* read_file: rsi = ASCII name, rdx = dest, rcx = max bytes.
 * Returns rax = bytes read (0 on error).  Clobbers rax-r11, rsi-rdi. */
read_file:
	subq $8, %rsp			/* align for EFI calls */
	movq %rdx, rf_dest(%rip)
	movq %rcx, rf_want(%rip)
	movq %rsp, rf_stack(%rip)
	/* widen name into name16_buf */
	leaq name16_buf(%rip), %rdi
rf_w:
	movzbq (%rsi), %rax
	testb %al, %al
	jz rf_wd
	movw %ax, (%rdi)
	addq $2, %rdi
	incq %rsi
	jmp rf_w
rf_wd:
	movw $0, (%rdi)
	/* root->Open(&f, name16, EFI_FILE_MODE_READ(1), 0) */
	movq root(%rip), %rcx
	leaq rf_file(%rip), %rdx
	leaq name16_buf(%rip), %r8
	movq $1, %r9
	movq $0, 32(%rsp)
	movq %rcx, %rax
	call *8(%rax)
	testq %rax, %rax
	jnz rf_err
	xorq %r12, %r12			/* total read */
rf_rd:
	movq rf_want(%rip), %rax
	subq %r12, %rax
	jz rf_done
	movq %rax, rf_size(%rip)
	movq rf_file(%rip), %rcx
	leaq rf_size(%rip), %rdx
	movq rf_dest(%rip), %r8
	addq %r12, %r8
	movq %rcx, %rax
	call *32(%rax)
	testq %rax, %rax
	jnz rf_err
	movq rf_size(%rip), %rax
	testq %rax, %rax
	jz rf_done
	addq %rax, %r12
	jmp rf_rd
rf_done:
	movq %r12, %rax
	addq $8, %rsp
	ret
rf_err:
	xorq %rax, %rax
	addq $8, %rsp
	ret

puts:
	movb (%rsi), %al
	testb %al, %al
	jz puts_d
	call putc
	incq %rsi
	jmp puts
puts_d:
	ret
putc:
	movw $0x3fd, %dx
	inb %dx, %al
	testb $0x20, %al
	jz putc
	movw $0x3f8, %dx
	movb (%rsi), %al
	outb %al, %dx
	ret

	.data
img_handle:	.quad 0
sys_table:	.quad 0
boot_services:	.quad 0
sfs:		.quad 0
root:		.quad 0
staging:	.quad 0
rf_dest:	.quad 0
rf_want:	.quad 0
rf_stack:	.quad 0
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
name_win:	.ascii "\\EFI\\BOOT\\WINX64.BIN\0"
name_guest:	.ascii "\\EFI\\BOOT\\GUEST.BIN\0"
msg_start:	.ascii "UEFI X64 START\r\n\0"
msg_found:	.ascii "UEFI X64 NANUNI1 OK\r\n\0"
msg_loaded:	.ascii "UEFI X64 LOADED\r\n\0"
msg_fail:	.ascii "UEFI X64 FAIL\r\n\0"
	.bss
hdr_buf:	.space 512
name16_buf:	.space 128
mmap_buf:	.space 16384
