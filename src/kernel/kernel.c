/* Minimal kernel: init serial and print, then spin */
#include <stdint.h>

static inline void outb(uint16_t port, uint8_t val) {
	__asm__ volatile ("outb %0, %1" : : "a"(val), "Nd"(port));
}

/* inb helper to avoid assembler operand mismatch */
static inline uint8_t inb(uint16_t port) {
	uint8_t ret;
	__asm__ volatile ("inb %1, %0" : "=a"(ret) : "Nd"(port));
	return ret;
}

static inline void serial_init(void) {
	outb(0x3f8 + 1, 0x00);    // disable all interrupts
	outb(0x3f8 + 3, 0x80);    // enable DLAB (set baud rate divisor)
	outb(0x3f8 + 0, 0x03);    // divisor low byte (38400 baud)
	outb(0x3f8 + 1, 0x00);    // divisor high byte
	outb(0x3f8 + 3, 0x03);    // 8 bits, no parity, one stop bit
	outb(0x3f8 + 2, 0xC7);    // enable FIFO, clear them, with 14-byte threshold
	outb(0x3f8 + 4, 0x0B);    // IRQs enabled, RTS/DSR set
}

static inline void serial_putc(char c) {
	/* wait for transmit ready */
	for (;;) {
		unsigned char status;
		status = inb(0x3f8 + 5);
		if (status & 0x20) break;
	}
	outb(0x3f8, (uint8_t)c);
}

static void puts(const char *s) {
	while (*s) serial_putc(*s++);
}

void kernel_main(void) {
	serial_init();
	puts("Kestrel minimal kernel: hello from kernel_main\n");
	puts("Handing off to initramfs (if present)...\n");

	/* simple loop to keep CPU busy; initramfs should run user init */
	for (;;) {
		__asm__ volatile ("hlt");
	}
}
