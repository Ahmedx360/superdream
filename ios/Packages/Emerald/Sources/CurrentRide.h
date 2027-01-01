#ifndef LITTLEROOT_CURRENT_RIDE_H
#define LITTLEROOT_CURRENT_RIDE_H
#include <stdbool.h>
#include <stdint.h>

// English BPEE. x,z are the destination in region coordinates. Directions
// match FieldActor.face. Only the six-tick action is forced. An ordinary
// eight-tick Surf approach can see the bend but still belongs to the player.
typedef struct {
    int map, x, z;
    int incoming, face, outgoing; // zero outgoing means slack water or a blocked exit
    int frame, duration;
    bool forced;
    // Local 8x8 spray footprint including connected-map padding. Bit 0
    // is (x-4,z-4), bit 1 is (x-3,z-4), bit 8 is (x-4,z-3).
    uint64_t water;
} FieldCurrent;

bool fieldCurrentRead(FieldCurrent *out);
#endif
