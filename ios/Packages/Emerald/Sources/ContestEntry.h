#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef enum {
  ContestDesk,
  ContestInfo,
  ContestRank,
  ContestCategory,
  ContestParty,
  ContestCancelPrint,
  ContestCancel,
  ContestShow,
  ContestVote,
  ContestResult
} ContestEntryPhase;

typedef struct {
  char name[48], detail[32];
  uint16_t species;
  uint8_t level;
} ContestEntryRow;

typedef struct {
  ContestEntryPhase phase;
  uint32_t frame;
  int count, cursor, hearts, ballot;
  bool waiting, fading;
  uint8_t shade;
  char prompt[512], category[48], rank[32];
} ContestEntryState;

bool contestEntryRead(ContestEntryState *state, ContestEntryRow rows[7]);
