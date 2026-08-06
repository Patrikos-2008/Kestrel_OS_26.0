bits 64
section .multiboot align=8
multiboot_header:
    dd 0xe85250d6        ; magic (Multiboot2)
    dd 0                 ; architecture
    dd multiboot_header_end - multiboot_header ; header_length
    dd -(0xe85250d6 + 0 + (multiboot_header_end - multiboot_header)) ; checksum

    ; end tag (type=0, flags=0, size=8)
    dw 0
    dw 0
    dd 8

multiboot_header_end:

section .text
global _start

_start:
    extern kmain
    call kmain

.hang:
    cli
    hlt
    jmp .hang
