#pragma once
#include <stdbool.h>

typedef enum {
  MauvilleSong,
  MauvilleTales,
  MauvilleOffers,
  MauvilleGroups,
  MauvilleItems,
  MauvilleNotice,
  MauvilleTurn,
  MauvilleReturn
} MauvilleMode;

typedef struct {
  MauvilleMode mode;
  int cursor, first, count, total, fade;
  bool ready, performing, held;
  char text[256];
} MauvilleState;

typedef struct {
  char label[64];
  int quantity, capacity;
  bool used;
} MauvilleRow;

bool mauvilleRead(MauvilleState *state, MauvilleRow rows[9]);
