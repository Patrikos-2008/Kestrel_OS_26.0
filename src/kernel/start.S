/* Minimal multiboot2 header + entry for x86_64 */
    .section .multiboot_header
    .align 8
    .long 0xe85250d6          /* magic */
    .long 0x0                 /* architecture */
    .long header_end - header /* header_length */
    .long -(0xe85250d6 + 0x0 + (header_end - header))
header:
    /* minimal tag: end tag */
    .long 0 /* tag type 0 (end) */
    .long 8 /* size */
header_end:

    .section .text
    .global _start
    .type _start, @function
_start:
    /* set up a minimal stack */
    xor %rbp, %rbp
    mov $stack_top, %rsp

    /* call kernel_main */
    call kernel_main

    /* halt if kernel_main returns */
.halt:
    hlt
    jmp .halt

    .section .bss
    .align 16
    .lcomm stack, 16384
stack_top:
