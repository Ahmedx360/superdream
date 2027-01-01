#ifndef FLY_MAP_H
#define FLY_MAP_H
#include <stdbool.h>
#include <stdint.h>

// Coordinates are pixel centers in the live 28 by 15 region map. Flight
// phases are observed only while Emerald owns its destination or Fly tasks.
typedef enum {
    FlyClosed, FlyPicking, FlyAccept, FlyCancel, FlyReturn, FlyLift, FlyCross, FlyLand
} FlightPhase;
typedef struct {
    FlightPhase phase;
    int section, kind, part, stage, descent;
    int x, y, homeX, homeY;
    uint32_t destinations, tick;
    bool ready, moving;
    uint16_t carrier;
    bool girl, shiny;
    char label[64];
} FlightState;

typedef struct {
    int section, x, y, width, height;
    char name[48];
} FlightPin;

bool flyRead(FlightState *state);
// Static ROM geography, also used by the creature index.
bool regionChart(FlightPin pins[17], uint8_t sections[420]);
bool flyChart(FlightPin pins[17], uint8_t sections[420]);
bool flyPortrait(uint32_t pixels[4096]);
#endif
