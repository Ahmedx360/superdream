#ifndef GAME_CORNER_H
#define GAME_CORNER_H
#include <stdint.h>
#include <stdbool.h>

typedef enum { CornerCoins=1, CornerDolls, CornerTMs, CornerConfirm, CornerNotice } CounterMode;
typedef struct {
    CounterMode mode;
    int money, coins, count, cursor;
    bool ready, wager;
    char message[256];
} CounterState;
bool cornerCounter(CounterState *state);
typedef struct {
    int phase, credit, payout, bet, reel, choice;
    int energy, turns, stage, dial, pose;
    bool ready, replay;
    uint8_t
        lamps[5]; // zero when inactive, otherwise 1 + live blend coefficient
} ReelsState;
bool cornerReels(ReelsState *state, int16_t marks[30]);
bool reelSymbol(int index, uint32_t pixels[1024]);
bool reelMascot(uint32_t pixels[4096]);

typedef enum {
  WheelGuide,
  WheelBet,
  WheelSpin,
  WheelLand,
  WheelHit,
  WheelMiss,
  WheelPay,
  WheelReset,
  WheelReplay,
  WheelShift,
  WheelEmpty
} WheelPhase;
typedef struct {
    WheelPhase phase;
    char notice[64];
    int credit, wager, cell, multiplier, landed, balls, choice;
    int guest, guestX, guestY, shadowX, shadowY;
    uint32_t occupied, visible;
    bool ready, flipped, shadow;
    // Degrees of the wheel and of the rolling ball, and its distance from the
    // hub.
    float turn, angle, distance;
} WheelState;
bool cornerWheel(WheelState *state, int16_t positions[36]);
bool wheelSymbol(int index, uint32_t pixels[256]);
bool wheelGuest(uint32_t pixels[1024]);
typedef struct {
    int number, matching, prize;
    bool picking, checking, dormant;
} TicketState;
bool lotteryDesk(TicketState *ticket);
#endif
