#ifndef EMERALD_AIR_GATE_H
#define EMERALD_AIR_GATE_H

#include <stdbool.h>
#include <stdint.h>

enum { AirGateMap = 0x010c, AirGateCount = 8 };

typedef struct {
    uint8_t orientation; // Committed clockwise quarter turns. This is the collision state.
    int8_t remaining;    // Signed sixteenths of a quarter turn still to travel.
} AirGateRotor;

// Display thread, after stepping. Writes all eight rotors together on success.
bool airGateRead(AirGateRotor out[AirGateCount]);

#endif
