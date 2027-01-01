#pragma once
#include <stdbool.h>
#include <stdint.h>

// English Emerald. Species are internal cartridge IDs (also the dex pack keys).
typedef struct {
    uint32_t frame;
    int phase, source, target, slot, level, effect, held;
    int fade;      // BPEE palette blend, 0...16
    int returning; // zero in the task, then battle cleanup and field loader
                   // stages
    int element; // type of the new species that gives the change its material
    bool canCancel, cancelled, transformed, printing, waiting, shiny;
    char nickname[32], before[32], after[32], text[160];
} EvolutionState;

bool evolutionVisible(void);
bool evolutionRead(EvolutionState *out);
// Advance only a previously sampled, completed result.
bool evolutionReturn(EvolutionState *state);
