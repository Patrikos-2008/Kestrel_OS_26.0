PHDRS {
  text PT_LOAD FLAGS (PF_R | PF_X);
  data PT_LOAD FLAGS (PF_R | PF_W);
}

SECTIONS
{
  . = 0x100000;

  .text : {
    *(.multiboot)
    *(.text .text.*)
  } :text

  .rodata : {
    *(.rodata .rodata.*)
  } :text

  .data : {
    *(.data .data.*)
    *(.bss .bss.*)
    *(COMMON)
  } :data
}
