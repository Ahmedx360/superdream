#ifndef DAY_CARE_H
#define DAY_CARE_H
#include <stdint.h>
#include <stdbool.h>

typedef struct {
    uint32_t steps;
    int level,gender;
    char name[32];
} DayCareGuest;

typedef struct {
    DayCareGuest first, second;
    int cursor;
    bool ready;
    char prompt[128];
} DayCareState;

bool dayCareChoosing(void);
bool dayCareRead(DayCareState *state);

typedef struct {
    int phase, tick, drift, spring, choice, slot, count;
    uint32_t frame, pose;
    bool ready;
    char caption[160], note[128];
} HatchState;
bool hatchSummaryChanging(int slot);
bool hatchRead(HatchState *state);
bool hatchPortrait(uint32_t pixels[4096]);
#endif
