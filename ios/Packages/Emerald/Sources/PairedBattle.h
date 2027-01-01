#ifndef PAIRED_BATTLE_H
#define PAIRED_BATTLE_H

#include "BattleReader.h"

// All masks and arrays use battler ID, never party slot or species.
// Near left/right = 0/2, far left/right = 3/1 from the player's viewpoint.
enum { PairedUndecided, PairedAttack, PairedItem, PairedSwitch, PairedRun };
typedef struct {
    int kind, move, moveSlot, target, switchSlot; // -1 for unused indices
    unsigned aim; // intended coverage, never a prediction of hits
} PairedOrder;

typedef struct {
    BattleFrame battle; // includes both full parties and four live battle copies
    unsigned controlled; // player positions, independent of HP, targets and current menu
    unsigned alive, sprites, entering, recalling, fainting;
    bool trainerIntro; // first send-out sequence only, never a mid-battle replacement
    bool vacantReturn; // first reserve after both sides were knocked out
    PairedOrder orders[BattleMaxBattlers]; // Steven team exposes only the player's choice
    int selectedTarget; // live player target cursor, -1 outside that controller
    unsigned selectable; // actual target menu only, includes a legal partner
    unsigned preview; // highlighted move's footprint, or the single cursor target
    int source, move, target; // announcement/animation only, -1 indices otherwise
    unsigned aim; // executing move's footprint, including spread recipients
    int proposed; // offered move during the paired level-up question
} PairedBattleFrame;

// Include this header in the app bridge. Sample once after each advance on
// the core thread. False clears *out. Let the existing party/Bag readers or
// original video own submenus. No retained core pointers, writes or key calls.
bool pairedBattleRead(PairedBattleFrame *out);
// Elapsed ticks in an uninterrupted, input-free transition. Zero outside it.
unsigned pairedBattleTransfer(const PairedBattleFrame *previous);

// Shared-party doubles only. The ordinary party reader handles the list and
// voluntary Shift. The mixed team list and its actions stay with Emerald.
typedef struct {
    uint32_t frame;
    int owner, row, cursor;
} PairedReplacement;
bool pairedReplacementRead(PairedReplacement *out);

#endif
