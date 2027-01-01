#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t frame;
  int phase, timer, slot, held, source, target, level, element;
  int entry, lift, scroll, zoom, shellY, outgoingY, incomingY;
  bool offer, returning, shiny, receivedShiny, waiting;
  char before[32], after[32], text[128];
} NPCTradeState;

bool npcTradeRead(NPCTradeState *out);
