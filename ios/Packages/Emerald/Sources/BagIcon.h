#include "GameRead.h"
#pragma once

// Arcade symbols, Bag/Party portraits and Summary panels use 16, 32,
// and 64 pixel square OBJ sprites respectively. One tile is eight pixels.
static bool menuTiles(const GameReadPort *c, unsigned attrs, unsigned size, uint32_t *pixels) {
    if (size < 1 || size > 3 || attrs > 65535) return false;
    unsigned across = 1u << size;
    unsigned tile = attrs & 1023;
    if (tile + across * across > 1024) return false;
    uint32_t palette[16] = {0};
    // Unfaded OBJ palette, followed by contiguous 4bpp tiles.
    for (int i = 1; i < 16; i++) {
        unsigned p = c->half(0x02037914 + 32 * (attrs >> 12) + i * 2);
        palette[i] = 0xff000000u | ((p & 31) * 255 / 31) |
            ((((p >> 5) & 31) * 255 / 31) << 8) | ((((p >> 10) & 31) * 255 / 31) << 16);
    }
    for (unsigned block = 0; block < across * across; block++) {
        for (int y = 0; y < 8; y++) {
            unsigned rowBits = c->word(0x06010000 + 32 * (tile + block) + y * 4);
            unsigned dest = (block / across * 8 + y) * across * 8 + block % across * 8;
            for (int x = 0; x < 8; x++) pixels[dest + x] = palette[(rowBits >> (x * 4)) & 15];
        }
    }
    return true;
}

static bool menuPortrait(const GameReadPort *c, unsigned sprite, unsigned size, uint32_t *pixels) {
    return (c->half(sprite + 2) >> 14) == size &&
        menuTiles(c, c->half(sprite + 4), size, pixels);
}

static inline bool menuIcon(const GameReadPort *c, unsigned sprite, uint32_t pixels[1024]) {
    return menuPortrait(c, sprite, 2, pixels);
}
