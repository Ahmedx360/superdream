#ifndef EMERALD_ICE_GYM_H
#define EMERALD_ICE_GYM_H
#include <stdint.h>
#include <stdbool.h>

enum { IceGymMap = 15, IceGymBelow = 0x10f, IcePillar = 0x5218, IcePillarBelow = 0x5118,
       IceCellLimit = 96 };
enum { IceSheet, IceBroken, IceHole, IceChute, IceStair, IceStone, IceShaft };
enum { IceWalk, IceUnlock, IceFracture, IceGive, IcePlunge, IceCover,
       IceReveal, IceDescent, IceImpact };

typedef struct {
    uint32_t tick;
    uint16_t map;
    uint8_t x, z, face, graphic; // Committed avatar, even under script concealment
    uint8_t count, phase, progress, fade;
} IceGymState;

typedef struct { uint8_t x, z, kind; } IceGymCell;

// The controller owns every tile change. Returns either a complete snapshot
// or false without touching either output, including during a map rebuild.
bool iceGymRead(IceGymState *out, IceGymCell cells[IceCellLimit]);

#endif
