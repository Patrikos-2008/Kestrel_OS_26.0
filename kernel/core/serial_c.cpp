#include "serial.hpp"
extern "C" {
void serial_init() { Serial::init(); }
void serial_puts(const char* s) { Serial::puts(s); }
}
