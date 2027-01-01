#pragma once
#include "GameRead.h"

// At an item receipt the card's OBJ still shows the previous item until
// the player dismisses it. Read the committed growth block, as BattleReader
// does, and require the entire boxed checksum. Never unpack an Egg.
static inline int growthData(const GameReadPort *c, unsigned mon, unsigned *species) {
    static const unsigned char growth[24] = {
        0,0,0,0,0,0, 1,1,2,3,2,3, 1,1,2,3,2,3, 1,1,2,3,2,3
    };
    if ((c->byte(mon+19)&7) != 2) return -1;
    unsigned personality = c->word(mon), mask = personality ^ c->word(mon+4);
    unsigned slot = 3*growth[personality%24], record = 0, sum = 0;
    for (unsigned i = 0; i < 12; ++i) {
        unsigned value = c->word(mon+32+4*i) ^ mask;
        sum += (value & 65535) + (value >> 16);
        if (i == slot) record = value;
    }
    unsigned item = record >> 16;
    if ((uint16_t)sum != c->half(mon+28) || item >= 377) return -1;
    if (species) *species = record & 65535;
    return item;
}
