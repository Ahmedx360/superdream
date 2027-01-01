#pragma once
#include <stdbool.h>

typedef enum {
  BerryUpdateBlank,
  BerryUpdateIntro,
  BerryUpdateCable,
  BerryUpdateWait
} BerryUpdatePage;

typedef struct {
  BerryUpdatePage page;
  unsigned held, frame;
  bool ready;
  char heading[48], partner[32], message[256];
} BerryUpdateState;

bool berryUpdateRead(BerryUpdateState *out);
