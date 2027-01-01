#pragma once
#include <stdbool.h>
#include <stdint.h>

// What a press would do right now, decoded from the English BPEE field. Read
// only. The order of the tests follows the cartridge's own interaction chain.
typedef enum {
    TouchNothing,
    TouchCheck,   // Something answers here, but its nature is not certain.
    TouchTalk, TouchRead, TouchPickUp, TouchOpen, TouchPC, TouchWatch, TouchPlay,
    TouchPlant, TouchWater, TouchPickBerry,
    TouchCut, TouchSmash, TouchStrength, TouchSurf, TouchClimb, TouchDive,
    TouchSurface, // Pressed with B, only under the sea
    TouchEnter    // A doorway. Walking into it is the action.
} TouchKind;

typedef struct {
    TouchKind kind;
    int key;      // Game Boy key which performs it
    int face;     // 1 south, 2 north, 3 west, 4 east. Zero acts in place
    int x, z;     // tile that owns the action, beyond a counter if there is one
    int object;   // local object id, or 0
} TouchTarget;

typedef struct {
    int x, z, face;
    bool still;            // standing on a tile, so a press is read at once
    bool mach, acro, surfing, underwater;
    bool shoes;
    int registered;        // item on SELECT, or 0
    TouchTarget around[4]; // indexed by face - 1
    TouchTarget here;      // Dive or Surface
} TouchField;

// False unless the player can act freely in the field.
bool touchFieldRead(TouchField *out);

// The cartridge acts on this direction even though the way looks blocked: a
// ledge, a mat that leads outside, or a boulder while Strength is active.
bool touchPassage(int face);
