#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  char name[32], trainer[32];
  int species, preliminary, appeal, total, gauge, place, marks, lit;
  bool penalty;
} ContestResultsRow;

typedef struct {
  uint32_t frame;
  int spotlight;
  char category[32], rank[32], message[96];
  bool preliminaryDone, scored, victory, waiting, held;
} ContestResultsFrame;

bool contestResultsRead(ContestResultsFrame *out, ContestResultsRow rows[4]);
