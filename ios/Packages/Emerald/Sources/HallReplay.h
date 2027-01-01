#pragma once
#include "HallOfFame.h"

typedef struct {
  uint32_t frame;
  int page, number, cursor, count;
  int insetX, insetY;
  bool ready, damaged, closing;
  HallLabels labels;
  char error[64];
} HallReplayState;

bool hallReplayRead(HallReplayState *out, HallRecord team[6]);
