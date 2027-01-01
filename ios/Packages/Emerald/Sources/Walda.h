#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint16_t ground, ink;
  uint8_t icon, pattern;
  bool visible;
} WaldaDesign;

// Called only alongside a live field dialogue.
bool waldaReward(WaldaDesign *out);
