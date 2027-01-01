#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t personality, trainer;
  int32_t species;
  unsigned category, fade;
  bool ready;
  char first[192], second[192];
} ContestPaintingState;

bool contestPaintingRead(ContestPaintingState *out);
