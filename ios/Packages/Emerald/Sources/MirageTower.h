#pragma once
#include "GameRead.h"
#include "IceGym.h"

enum { MirageFirst = 0x5e18, MirageSecond = 0x5f18, MirageThird = 0x6018 };

static inline bool mirageFloor(unsigned map) {
  return map == MirageSecond || map == MirageThird;
}

// These two layouts use the Cave trapdoors, not Sky Pillar's tiles.
// Compare with the loaded ROM layout so an unrelated hole cannot become
// a landing site. The original footprint survives a fast bike crossing.
static inline bool mirageCells(const GameReadPort *c, IceGymState *s,
                               IceGymCell *cells) {
  unsigned base = c->word(c->word(0x02037318) + 12);
  if (base < 0x08000000 || base > 0x09000000 - 21 * 17 * 2)
    return false;
  for (unsigned z = 0; z < 17; ++z)
    for (unsigned x = 0; x < 21; ++x) {
      if ((c->half(base + 2 * (21 * z + x)) & 1023) != 0x22f)
        continue;
      unsigned tile = c->half(0x02032318 + 2 * ((z + 7) * 36 + x + 7)) & 1023;
      if ((tile != 0x22f && tile != 0x206) || s->count >= IceCellLimit)
        return false;
      cells[s->count++] =
          (IceGymCell){x, z, tile == 0x22f ? IceStone : IceShaft};
    }
  return s->count > 0;
}
