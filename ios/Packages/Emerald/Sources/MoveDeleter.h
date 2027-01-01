#pragma once
#include "LearnMove.h"

typedef struct {
  bool loading, ready, held, contest;
  int cursor, count, level, species, slot, dim;
  char name[32];
  LearnSlot moves[4];
} MoveDeleterState;

bool moveDeleterField(void);
bool moveDeleterParty(void);
bool moveDeleterRead(MoveDeleterState *out);
