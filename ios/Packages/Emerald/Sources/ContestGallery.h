#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t personality, trainer;
  int32_t species, category, choice;
  unsigned fade, held;
  float distance;
  bool artist, covered, award, speaking, waiting, ready;
  char text[512], answers[12];
} ContestGalleryState;

bool contestGalleryRead(ContestGalleryState *out);
