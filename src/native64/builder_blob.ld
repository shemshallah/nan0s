/* The C supervisor blob is linked at 0x300000 and embedded in the 32-bit
   multiboot wrapper.  builder_main must be the first byte. */
ENTRY(builder_main)
SECTIONS {
  . = 0x300000;
  .text : { *(.text.builder_main) *(.text*) }
  .rodata : { *(.rodata*) }
  .data : { *(.data*) }
  .bss : { *(.bss*) *(COMMON) }
  /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
