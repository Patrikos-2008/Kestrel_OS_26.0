#pragma once
#include <cstdint>

class Framebuffer {
public:
    static void init(uintptr_t addr, uint32_t width, uint32_t height, uint32_t pitch, uint8_t bpp);
    static void putPixel(uint32_t x, uint32_t y, uint32_t color);
    static void clear(uint32_t color);
    static uint32_t width();
    static uint32_t height();
};
