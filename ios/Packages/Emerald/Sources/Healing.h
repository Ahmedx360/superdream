#ifndef FIELD_HEALING_H
#define FIELD_HEALING_H

#include <stdbool.h>
#include <stdint.h>

// BPEE. The question and the closing dialogue belong to the field printer.
typedef enum {
    HealingIntake, HealingLoad, HealingPulse, HealingRelease, HealingCommit, HealingThanks
} HealingPhase;

typedef struct {
    int species, level, hp, maxHP;
    uint32_t status;
    bool held;
    char name[32];
} HealingSlot;

typedef struct {
    HealingPhase phase;
    int count, placed;
    int ticks;  // ticks since last placement, start of pulses or start of release
    bool waiting, needsRelease;
    char title[24], text[128];
} HealingState;

bool healingVisible(void);
// During HealingCommit the cartridge is updating records in place. Keep
// the previous plate for those frames. No slots are returned until stable.
bool healingRead(HealingState *out, HealingSlot slots[6]);

#endif
