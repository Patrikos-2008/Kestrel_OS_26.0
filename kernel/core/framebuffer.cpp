#include "framebuffer.hpp"
#include <cstdint>

static uint8_t* fb_ptr = nullptr;
static uint32_t fb_w = 0, fb_h = 0, fb_pitch = 0;
static uint8_t fb_bpp = 0;

void Framebuffer::init(uintptr_t addr, uint32_t width, uint32_t height, uint32_t pitch, uint8_t bpp) {
    fb_ptr = reinterpret_cast<uint8_t*>(addr);
    fb_w = width; fb_h = height; fb_pitch = pitch; fb_bpp = bpp;
}

void Framebuffer::putPixel(uint32_t x, uint32_t y, uint32_t color) {
    if (!fb_ptr) return;
    if (x >= fb_w || y >= fb_h) return;
    uint8_t* pixel = fb_ptr + y * fb_pitch + x * (fb_bpp / 8);
    if (fb_bpp == 32) *(uint32_t*)pixel = color;
    else if (fb_bpp == 24) { pixel[0] = (color >> 16) & 0xFF; pixel[1] = (color >> 8) & 0xFF; pixel[2] = color & 0xFF; }
    else if (fb_bpp == 16) {
        uint8_t r = (color >> 16) & 0xFF, g = (color >> 8) & 0xFF, b = color & 0xFF;
        uint16_t rgb565 = ((r >> 3) << 11) | ((g >> 2) << 5) | (b >> 3);
        *(uint16_t*)pixel = rgb565;
    }
}

void Framebuffer::clear(uint32_t color) {
    for (uint32_t y = 0; y < fb_h; ++y)
        for (uint32_t x = 0; x < fb_w; ++x)
            putPixel(x, y, color);
}

uint32_t Framebuffer::width() { return fb_w; }
uint32_t Framebuffer::height() { return fb_h; }
