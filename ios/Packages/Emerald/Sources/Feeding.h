#pragma once
#include <stdbool.h>

typedef struct {
  char name[32];
  int species, level, stats[6];
} FeedingMember;

typedef struct {
  bool closing;
  int progress, printed, count, cursor, choice, color, focus;
  int monX, monY, blockX, blockY;
  bool updating, throwing, airborne, held, picking, confirm, refused, advance,
      applied;
  char block[40], message[160], labels[5][32];
  int changes[5];
} FeedingState;

bool feedingRead(FeedingState *out, FeedingMember members[6]);
