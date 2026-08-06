#include "kmain_cpp.hpp"
#include "serial.hpp"
#include "framebuffer.hpp"

namespace Kernel {
void entry(void* mb2_ptr) {
    // inicializace subsystémů
    Serial::init();
    Serial::puts("boot: serial initialized\n");
    // zpracování multiboot2 pointeru, framebuffer init, atd.
    for (;;) asm volatile("hlt");
}
}
