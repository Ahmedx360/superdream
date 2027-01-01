#pragma once
#include <stdbool.h>
#include <stdint.h>

// Local Start card only. During a turn, back is the face being displayed
// and fold runs from 0 (flat) to 77 (edge on) and back to 0.
typedef struct {
    uint32_t money, frame;
    uint16_t trainerID, caught, hours, minutes;
    uint16_t debutHours, debutMinutes, debutSeconds;
    uint16_t wins, losses, trades, blocks, contests, points;
    uint8_t stars, badges, fold, light; // badge bits in gym order, light 0...31
    bool female, hasDex, colon, back, ready, turning, closing;
} TrainerCardState;

bool trainerCardVisible(void);
bool trainerCardReturning(void);
bool trainerCardRead(TrainerCardState *out, char trainer[32]);
