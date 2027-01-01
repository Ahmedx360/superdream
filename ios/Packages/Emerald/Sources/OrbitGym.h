#ifndef EMERALD_ORBIT_GYM_H
#define EMERALD_ORBIT_GYM_H

#include <stdbool.h>
#include <stdint.h>

enum { OrbitGymMap = 14, OrbitGymCount = 36, OrbitGymStatue = 224 };
enum { OrbitIdle, OrbitPress, OrbitSlide, OrbitTurn };
enum { OrbitDepart = -1, OrbitArrive = 1 };

typedef struct {
    uint32_t tick;
    uint8_t x, z;           // Committed avatar cell, even during a step
    uint8_t bank;           // 1..5 = yellow, blue, green, purple, red
    uint8_t phase, travel;  // Switch script and shared 0..16 slide cursor
    int8_t warp;            // -1 outgoing, +1 incoming, 0 outside a transfer
    uint8_t fade;           // 0..16, increasing in either direction of travel
    uint8_t fromX, fromZ, toX, toZ;
} OrbitGymState;

typedef struct {
    uint8_t graphic, face, action;
    uint8_t x, z, prevX, prevZ; // Both reserved cells while moving
    uint8_t step;              // Sixteenths from previous to current cell
    uint8_t bank;              // Arrow bank under this piece, or zero
    bool live, hidden, trainer, defeated;
} OrbitGymPiece;

// Display thread, after stepping. Index by local event ID minus one.
// On failure neither buffer changes. No emulator pointers escape the call.
bool orbitGymRead(OrbitGymState *state, OrbitGymPiece pieces[OrbitGymCount]);

#endif
