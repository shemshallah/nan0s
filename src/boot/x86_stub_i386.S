/* x86_stub_i386.S - stand-in i386 boot stub for the mode-selector gate.
 * Prints '3' to COM1 and halts.  The real i386 boot sector takes this
 * slot in the universal image. */
	.code16
	.text
	.globl _start
_start:
	movw $0x3f8, %dx
	movb $51, %al		/* '3' */
	outb %al, %dx
hang:
	hlt
	jmp hang
	.space 510-(.-_start), 0
	.word 0xaa55
