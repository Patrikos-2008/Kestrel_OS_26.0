#pragma once
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

void fb_init(uintptr_t addr, uint32_t width, uint32_t height, uint32_t pitch, uint8_t bpp);
void fb_putpixel(uint32_t x, uint32_t y, uint32_t color);
void fb_clear(uint32_t color);

#ifdef __cplusplus
}
#endif
