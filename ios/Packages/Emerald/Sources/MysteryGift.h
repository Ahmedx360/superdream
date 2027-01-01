#pragma once
#include <stdbool.h>

typedef enum {
  GiftRefusal,
  GiftDesk,
  GiftNotice,
  GiftSource,
  GiftViewer,
  GiftActions,
  GiftDiscard,
  GiftAttempt,
  GiftError,
  GiftSaving,
  GiftTransition
} GiftMode;

typedef struct {
  GiftMode mode;
  bool news, ready;
  int held, cursor, count, revealed, theme, limit;
  float opacity, scroll;
  char title[64], message[384], choices[4][64];
  char lines[11][192], seal[24], stamps[7][24];
  int slots;
} MysteryGiftState;

// The shared link-error callback is eligible only following a Gift attempt.
bool mysteryGiftRead(MysteryGiftState *out, bool *followingAttempt);
