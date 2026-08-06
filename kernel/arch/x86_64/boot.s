# 0 "kernel/arch/x86_64/boot.S"
# 0 "<built-in>"
# 0 "<command-line>"
# 1 "/usr/include/stdc-predef.h" 1 3 4
# 0 "<command-line>" 2
# 1 "kernel/arch/x86_64/boot.S"
section .multiboot alloc load align=8
multiboot_header:
    dd 0xe85250d6 ; magic (Multiboot2)
    dd 0 ; architecture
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
    ; GRUB2 předává pointer do RDI, nic nepřesouváme
    call kmain

.hang:
    cli
    hlt
    jmp .hang
