/* x86_stub_x64.S - stand-in x86-64 boot stub for the mode-selector gate.
 * Prints 'L' to COM1 and halts.  A real x86-64 boot sector (long-mode
 * entry + kernel load) takes this slot in the universal image. */
	.code16
	.text
	.globl _start
_start:
	movw $0x3f8, %dx
	movb $76, %al		/* 'L' */
	outb %al, %dx
hang:
	hlt
	jmp hang
	.space 510-(.-_start), 0
	.word 0xaa55
