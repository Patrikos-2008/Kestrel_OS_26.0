#include "serial.hpp"
#include <stdint.h>
static inline void outb(uint16_t port, uint8_t val) { asm volatile ("outb %0, %1" : : "a"(val), "Nd"(port)); }
static inline uint8_t inb(uint16_t port) { uint8_t r; asm volatile ("inb %1, %0" : "=a"(r) : "Nd"(port)); return r; }

void Serial::init() {
    const uint16_t port = 0x3F8;
    outb(port + 1, 0x00); outb(port + 3, 0x80); outb(port + 0, 0x03); outb(port + 1, 0x00);
    outb(port + 3, 0x03); outb(port + 2, 0xC7); outb(port + 4, 0x0B);
}
void Serial::putc(char c) {
    const uint16_t port = 0x3F8;
    while ((inb(port + 5) & 0x20) == 0) {}
    outb(port, (uint8_t)c);
}
void Serial::puts(const char* s) {
    while (*s) { if (*s == '\n') putc('\r'); putc(*s++); }
}
