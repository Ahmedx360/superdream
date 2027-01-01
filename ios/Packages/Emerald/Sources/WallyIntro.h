#ifndef EMERALD_WALLY_INTRO_H
#define EMERALD_WALLY_INTRO_H

#include "Tutorial.h"

// In regionPhase's suspended-overworld case, return RegionBattlePan for
// this task too. Keep FieldHandoff in charge through RegionBattleLoad
// (defer Duel takeover until tutorialRead leaves TutorialSetup).
bool wallyIntroPan(void);

enum {
    WallySlide = 1, // approach across the grass, 0...120
    WallyCry,       // Ralts's entrance animation, 0...97
    WallyWatch,     // elapsed timed pause on the wild announcement, 0...127
    WallyCall,      // send-out printer, step is the pen offset
    WallyCast,      // -32...-1 windup, 0...44 ball in flight
    WallyEmerge     // 0 shell opens, 2 first visible, 17...55 Zigzagoon's animation
};
typedef struct {
    int phase, step;
} WallyIntroFrame;

// After tutorialRead on the same core tick. No retained clock. False and
// zeroed output outside the opening, including the later capture throw.
bool wallyIntroRead(const TutorialFrame *lesson, WallyIntroFrame *out);

#endif
