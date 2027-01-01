#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  char label[48];
} ChatCell;
typedef struct {
  int32_t fade, kind, mode, columns, slots, slot, action, top, total, cursor,
      side, choice;
  bool alphabet, ready, quizSwitch;
  char title[96], first[96], second[96], group[48];
} EasyChatState;

// Nine draft slots and one visible window (up to four rows of seven keys).
bool easyChatRead(EasyChatState *state, ChatCell draft[9], ChatCell window[28]);
