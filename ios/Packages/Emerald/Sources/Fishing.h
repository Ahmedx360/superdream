#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  int step, timer, dots, pulls, limit, partner, retract, printed;
  uint8_t costume;
  bool mounted, waiting;
  char rod[32], message[80];
} FishingFrame;

bool fishingRead(FishingFrame *out);
bool fishingBattleStart(void);
bool fishingBagReturn(void);
