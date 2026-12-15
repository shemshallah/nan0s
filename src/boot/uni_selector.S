/* uni_selector.S - universal-image BIOS boot sector (LBA 0).
 *
 * Loaded by BIOS at 0x7C00.  Builds the E820 map (buffer 0x600, count
 * at 0x5FC, as kboot0), probes CPUID 0x80000001.EDX.LM, then EDD-loads
 * the booted window's boot sector to 0x7E00 (the pristine copy the
 * kernel manifest verifier hashes) and its 128-sector kernel body to
 * 0x10000: from LBA 1 on the i386 path, or from the patched xlba_lba
 * field + 1 on the LM path.  Enables A20, enters protected mode and
 * jumps to the kernel at 0x10000.  The boot drive (DL) is kept only
 * on the stack: this sector must stay byte-identical to the signed
 * image sector (the i386 window verifier hashes the 0x7E00 copy of
 * it).  The xlba_lba field is patched by tools/uni_image_gate.sh at
 * pack time.  Link at 0x7C00 (ld.lld --image-base=0 -Ttext=0x7C00).
 */
	.code16
	.text
	.globl _start
_start:
	cli
	xorw %ax, %ax
	movw %ax, %ss
	movw $0x7c00, %sp
	movw %ax, %ds
	movw %ax, %es
	sti
	pushw %dx		/* save boot drive on the stack */
	/* E820 map -> 0x600 (24B entries), count word at 0x5FC.
	 * Done first, before any int13 disk call can clobber ES/DS. */
	xorw %si, %si
	movw $0x600, %di
e8l:
	movl $0xE820, %eax
	movl $0x534D4150, %edx
	movl $24, %ecx
	int $0x15
	jc e8d
	cmpl $0x534D4150, %eax
	jne e8d
	incw %si
	addw $24, %di
	testl %ebx, %ebx
	jz e8d
	cmpw $40, %si
	jb e8l
e8d:
	movw %si, [0x5FC]
	movl $0x80000000, %eax
	cpuid
	cmpl $0x80000001, %eax
	jb kern_i386
	movl $0x80000001, %eax
	cpuid
	testl $0x20000000, %edx
	jnz kern_x64
kern_i386:
	xorl %esi, %esi		/* pristine boot sector LBA 0 (self) */
	movw $0x7e00, %di
	call edd1
	movl $1, %ebx		/* i386 kernel at LBA 1 */
	jmp kern_go
kern_x64:
	movl xlba_lba, %esi	/* pristine boot sector at XLBA */
	movw $0x7e00, %di
	call edd1
	movl xlba_lba, %ebx
	incl %ebx		/* x64 kernel at XLBA+1 */
kern_go:
	xorw %ax, %ax		/* int13 may clobber DS/ES */
	movw %ax, %ds
	movw %ax, %es
	/* EDD: 128 sectors from EBX to 0x10000, two 64-sector chunks.
	 * DAP at 0x0500 (DS=0 scratch), buffer 0x1000:0000/0x8000. */
	movw $0x500, %di
	movb $0x10, 0(%di)
	movb $0, 1(%di)
	movw $64, 2(%di)
	movw $0, 4(%di)
	movw $0x1000, 6(%di)
	movl %ebx, 8(%di)
	movl $0, 12(%di)
	movb $0x42, %ah
	movw $0x500, %si
	movw %sp, %bp
	movw (%bp), %dx
	int $0x13
	jc load_fail
	movw $0x8000, 4(%di)
	addl $64, 8(%di)
	movb $0x42, %ah
	movw $0x500, %si
	movw %sp, %bp
	movw (%bp), %dx
	int $0x13
	jc load_fail
	/* A20 via port 0x92 */
	inb $0x92, %al
	orb $2, %al
	outb %al, $0x92
	xorw %ax, %ax
	movw %ax, %ds
	movw %ax, %es
	cli
	lgdt [gdtr]
	movl %cr0, %eax
	orl $1, %eax
	movl %eax, %cr0
	ljmp $8, $pm
load_fail:
	movw $0x3f8, %dx
	movb $69, %al		/* 'E' */
	outb %al, %dx
hang:
	hlt
	jmp hang
/* edd1: ESI = LBA, DI = buffer offset (seg 0).  Loads one sector to
 * 0000:DI.  Reloads DL from the stacked boot drive (slot at BP+2
 * here, below the return address). */
edd1:
	movw $0x500, %bx
	movb $0x10, 0(%bx)
	movb $0, 1(%bx)
	movw $1, 2(%bx)
	movw %di, 4(%bx)
	movw $0, 6(%bx)
	movl %esi, 8(%bx)
	movl $0, 12(%bx)
	movw %sp, %bp
	movw 2(%bp), %dx
	movb $0x42, %ah
	movw $0x500, %si
	int $0x13
	jc load_fail
	ret
	.code32
pm:
	movw $0x10, %ax
	movw %ax, %ds
	movw %ax, %es
	movw %ax, %ss
	movw %ax, %fs
	movw %ax, %gs
	movl $0x1F0000, %esp
	movl $0x10000, %eax
	jmp *%eax
	.code16
	.balign 4
xlba_lba:
	.long 9283		/* patched by the packer (default: current XLBA) */
gdt:
	.long 0, 0
	.long 0x0000FFFF, 0x00CF9A00
	.long 0x0000FFFF, 0x00CF9200
gdtr:
	.word 23
	.long gdt
	.space 510-(.-_start), 0
	.word 0xaa55
