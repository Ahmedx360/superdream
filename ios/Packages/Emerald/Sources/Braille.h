#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t frame, script;
  int map, columns, rows;
  uint8_t cells[56]; // two columns of three bits, zero for a space
  bool waiting, opening, shaking;
  int seals, scroll;
} BrailleState;

bool brailleRead(BrailleState *out, int previousMap, bool closing,
                 bool opening);
