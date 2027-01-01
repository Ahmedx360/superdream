#ifndef EMERALD_TUTORIAL_H
#define EMERALD_TUTORIAL_H

#include "BattleReader.h"

// One uninterrupted presentation, including both black-screen transfers.
enum {
    TutorialSetup = 1, TutorialBattle, TutorialBagSetup, TutorialBag, TutorialBagReturn
};
enum { TutorialNoPointer, TutorialItemPointer, TutorialActionPointer };

typedef struct {
    int pocket, item, quantity; // 0 Items, 1 Poké Balls. Single item followed by Close Bag.
    int pointer, cursor;       // pointer kind and zero-based list row (-1 during a pocket turn)
    int actionCount, actionCursor; // -1 cursor until the Use/Cancel window opens
    uint8_t actions[2];        // battle Use and Cancel, in BagPage order
    int timer, turn;           // Wally task clock and pocket turn progress (0...16)
    bool changing, departing;
    char label[32], close[32], detail[128]; // detail becomes the selection message
} TutorialBagState;

typedef struct {
    bool visible; // enabled in the sprite engine, possibly still off screen
    int x, y;     // center including motion offsets in 240 x 160 cartridge coordinates
    int animation, frame;
} TutorialSprite;

enum {
    TutorialNoBall, TutorialSendOut, TutorialRelease, TutorialWindup, TutorialFlight,
    TutorialOpen, TutorialDrawIn, TutorialClose, TutorialBounce, TutorialSettle,
    TutorialShake, TutorialLock, TutorialFade
};
typedef struct {
    TutorialSprite sprite;
    int phase, item; // capture item ID, zero for send-out
    int shakes;      // completed oscillations, independent of battle.outcome
    int step;        // bounce/shake substep, then ticks locked or fade amount (0...16)
} TutorialBall;

typedef struct {
    BattleFrame battle; // battlers 0/1 are the borrowed player mon and wild foe throughout
    int phase, bagFade; // 0 clear ... 16 black across the transfers into and out of the Bag
    int actionStep, moveStep, actionTimer, moveTimer; // Wally's two scripted selectors
    bool coaching; // Wally's spoken instructions, including the printed hold
    TutorialSprite wally, ally, foe;
    TutorialBall ball;
    TutorialBagState bag; // populated in TutorialBag only
} TutorialFrame;

// BPEE rev 0, call on the core thread after each emulation tick, also after restore.
// All cursors are demonstrations. Never route menu input to them. False clears
// the entire output. No retained state, including across checkpoint restores.
bool tutorialRead(TutorialFrame *out);

#endif
