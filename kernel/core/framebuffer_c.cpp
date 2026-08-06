#include "framebuffer.hpp"
#include <cstdint>

extern "C" {

void fb_init(uintptr_t addr, uint32_t width, uint32_t height, uint32_t pitch, uint8_t bpp) {
    Framebuffer::init(addr, width, height, pitch, bpp);
}

void fb_putpixel(uint32_t x, uint32_t y, uint32_t color) {
    Framebuffer::putPixel(x, y, color);
}

void fb_clear(uint32_t color) {
    Framebuffer::clear(color);
}

}
