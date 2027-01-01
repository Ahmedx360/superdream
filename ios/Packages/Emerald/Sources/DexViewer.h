#pragma once
#include <stdbool.h>
#include <stdint.h>
#include "DexSize.h"

typedef struct {
  uint32_t frame;
  int species;
  char name[24];
  uint8_t dim; // live palette fade coefficient, 0...16
  DexSizeState comparison;
  bool size, caught, cry, ready, loaded, leaving, replay;
  // Two samples consumed by the cartridge scope this tick, signed PCM.
  int8_t samples[2];
  bool sounding;
  uint8_t habitat[420];
  int landmarks;
  uint8_t points[64]; // half-cell coordinates
} DexViewerState;

bool dexViewerRead(DexViewerState *out);
