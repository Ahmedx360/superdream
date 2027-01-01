#pragma once
#include <stdbool.h>

typedef struct {
  char name[32];
  int cost;
} GlassRow;

typedef struct {
  int ash, cursor, heat;
  bool ready;
  char message[256];
} GlassState;

bool glassRead(GlassState *state, GlassRow rows[8]);
