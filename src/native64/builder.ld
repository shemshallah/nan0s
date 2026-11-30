ENTRY(_start)
SECTIONS {
  . = 0x100000;
  .multiboot : { *(.multiboot) }
  .text : { *(.text) }
  .rodata : { *(.rodata) }
  .data : { *(.data) }
  . = 0x50000;
  .cache : { *(.cache) }
  . = 0x300000;
  .builder : { *(.builder) }
  .bss : { *(.bss) *(COMMON) }
}
