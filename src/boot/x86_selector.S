/* x86_selector.S - 512-byte BIOS mode selector (sector 0).
 *
 * Probes CPUID 0x80000001.EDX.LM: on a long-mode-capable CPU it loads the
 * x86-64 boot stub from LBA 1 and jumps to it; otherwise it loads the
 * i386 boot stub from LBA 2.  The boot drive in DL is preserved across
 * the load and the jump, per the BIOS boot convention.  On a load error
 * it prints 'E' to COM1 and halts.
 *
 * Layout contract for the gate image (and a future universal image):
 *   LBA 0  this selector (512 bytes)
 *   LBA 1  x86-64 boot stub (512 bytes, BIOS entry at 0x7C00)
 *   LBA 2  i386 boot stub (512 bytes, BIOS entry at 0x7C00)
 * Assembled with clang --target=i386 (.code16); the gate pads each
 * piece to 512 bytes and dd's them into a 1.44 MiB floppy image.
 */
	.code16
	.text
	.globl _start
_start:
	cli
	xorw %ax, %ax
	movw %ax, %ss
	movw $0x7c00, %sp
	sti
	pushw %dx		/* save boot drive in DL */
	movl $0x80000000, %eax
	cpuid
	cmpl $0x80000001, %eax
	jb no_lm
	movl $0x80000001, %eax
	cpuid
	testl $0x20000000, %edx
	jnz load_x64
no_lm:
	movb $3, %cl		/* CHS sector 3 = LBA 2 (i386 stub) */
	jmp do_load
load_x64:
	movb $2, %cl		/* CHS sector 2 = LBA 1 (x86-64 stub) */
do_load:
	xorw %ax, %ax
	movw %ax, %es
	movw $0x8000, %bx	/* load buffer clear of this sector */
	popw %dx		/* DL = boot drive */
	movb $2, %ah
	movb $1, %al
	movb $0, %ch
	movb $0, %dh
	int $0x13
	jc load_fail
	xorw %ax, %ax
	movw %ax, %ds
	movw $0x8000, %si
	movw $0x7c00, %di
	movw $256, %cx
	rep movsw
	jmp 0x7c00
load_fail:
	movw $0x3f8, %dx
	movb $69, %al		/* 'E' */
	outb %al, %dx
hang:
	hlt
	jmp hang
	.space 510-(.-_start), 0
	.word 0xaa55
