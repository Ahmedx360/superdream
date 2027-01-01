#pragma once
#include "BattleReader.h"
#include <stdio.h>

// The selection is over party move slots, not battle commands or the
// action table. The cartridge decides whether the chosen move can gain PP.
static inline bool partyMoveChoices(int slot, int count, uint8_t *indices,
                                    char *labels) {
  BattleMon member;
  if (count < 1 || count > BattleMoves || !battleReadPartySlot(slot, &member))
    return false;
  for (int i = 0; i < BattleMoves; ++i) {
    const BattleMove *move = &member.moves[i];
    if ((i < count) != !!move->id)
      return false;
    if (i < count) {
      indices[i] = i;
      int n = snprintf(labels + i * 72, 72, "%s  %d/%d PP", move->name,
                       move->pp, move->maxPP);
      if (n <= 0 || n >= 72)
        return false;
    }
  }
  return true;
}
