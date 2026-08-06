/* kernel/arch/x86_64/multiboot_header.S */
    .section .multiboot, "a"
    .align 4
    .global multiboot_header
multiboot_header:
    /* multiboot2 magic, architecture (0), header_length (24), checksum */
    .long 0xE85250D6
    .long 0x00000000
    .long 24
    .long 0x17ADAF12
    /* end tag (type 0, size 8) */
    .long 0x00000000
    .long 0x00000008
