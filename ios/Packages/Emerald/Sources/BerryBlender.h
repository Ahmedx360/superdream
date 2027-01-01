#pragma once
#include <stdbool.h>

typedef enum {
  BlendIntro,
  BlendLoad,
  BlendCount,
  BlendSpin,
  BlendBrake,
  BlendRank,
  BlendResults,
  BlendAward,
  BlendAgain,
  BlendEmpty,
  BlendLeave
} BlendPhase;

typedef struct {
  char name[32], berry[32];
  int target, perfect, good, miss, rank;
} BlendSeat;

typedef struct {
  BlendPhase phase;
  int count, angle, speed, rpm, peak, progress, frames;
  int choice, countdown, drop, x, y, held;
  int blockColor;
  bool ready;
  char text[192];
} BlendFrame;

bool berryBlenderRead(BlendFrame *out, BlendSeat seats[4]);
