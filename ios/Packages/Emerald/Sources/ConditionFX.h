#ifndef CONDITION_FX_H
#define CONDITION_FX_H

#include <stdbool.h>
#include <stdint.h>

// An annotation on one Emerald message. The battle presentation still owns
// the scene, caption, menus and clock. No core pointers or retained history.
enum {
    ConditionAilment = 1, ConditionRecovery, ConditionStage, ConditionAbility,
    ConditionItem, ConditionResidual, ConditionVolatile
};
enum {
    ConditionSleep = 1, ConditionPoison, ConditionToxic, ConditionBurn,
    ConditionFreeze, ConditionParalysis, ConditionConfusion, ConditionLove
};
typedef struct {
    uint32_t frame, script, player, opponent;
    int owner, message, offset, step, waitElapsed, waitDuration;
    bool printing, waiting;
    char text[512]; // only the visible printer page, including line breaks

    int kind, subject, source; // subject and ability owner (otherwise subject)
    int ailment; // including the ailment just removed on a recovery message
    uint32_t status, status2, status3; // live subject, never the party copy
    int stat, stage, direction; // 1...7, signed total (-6...6), direction of this change
    int ability, item; // only when invoked by this message
    char name[32], label[48], cause[32];
} ConditionFXState;

// Game thread after gameStep. False clears the snapshot. A true result
// does not by itself authorize replacing original video or sending a key.
bool conditionFXVisible(void);
bool conditionFXRead(ConditionFXState *out);

#endif
