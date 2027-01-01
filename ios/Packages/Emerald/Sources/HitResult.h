#pragma once
#include <stdbool.h>
#include <stdint.h>

// English BPEE, after gameStep. This is an overlay on an already supported
// battle. It never grants ownership of the screen or the controller.
enum {
    HitCritical = 1, HitImmune, HitStrong, HitResisted, HitRecoil,
    HitProtected, HitMissed, HitCounter, HitTotal
};

typedef struct {
    uint32_t frame;
    int kind, stringID, move, attacker, target, subject;
    int hits; // completed strikes only, zero outside a multi-hit sequence
    int remaining; // timed message hold, in cartridge frames
    bool printing, waiting;
    char text[512]; // visible UTF-8, empty on a bare counter
} HitResultState;

bool hitResultVisible(void);
bool hitResultRead(HitResultState *out);
