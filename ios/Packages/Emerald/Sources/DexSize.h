#pragma once
#include "GameRead.h"
#include <stdint.h>

typedef struct {
  int scale, offset, top, bottom;
} DexFigure;

typedef struct {
  DexFigure subject, trainer;
  int inches;
  uint32_t personality;
  bool female;
} DexSizeState;

bool dexSizeFigures(const GameReadPort *c, unsigned task, unsigned number,
                    DexSizeState *out);
