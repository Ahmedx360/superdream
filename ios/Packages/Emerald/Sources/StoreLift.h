#pragma once
#include <stdbool.h>

typedef struct {
  int origin, destination, cursor;
  float progress;
  bool advance;
  char message[256];
} StoreLiftState;

typedef struct {
  char name[32];
} StoreLiftRow;

bool storeLiftRead(StoreLiftState *state, StoreLiftRow rows[6]);
