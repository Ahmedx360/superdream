#ifndef BATTLE_STAGE_H
#define BATTLE_STAGE_H
#include <stdbool.h>
#include <stdint.h>

// The two marks on Emerald's own health box that the live battle copy lacks.
typedef struct {
    int gender;     // 0 none, 1 male, 2 female
    float progress; // toward the next level, 0...1
} BattleStageMarks;
bool battleStageMarks(int species, uint32_t personality, uint32_t experience, int level,
                      BattleStageMarks *out);
#endif
