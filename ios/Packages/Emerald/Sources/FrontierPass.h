#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  uint32_t frame;
  uint16_t points, zoom;
  uint8_t symbols[7], focus, x, y, row, playerX, playerY;
  bool map, ready, moving, record, located, closing;
  char trainer[32], hint[96];
} FrontierPassState;

typedef struct {
  uint16_t x, y;
  char name[32], detail[128], symbol[64];
} FrontierFacility;

bool frontierPassRead(FrontierPassState *out);
bool frontierPassFacility(unsigned index, FrontierFacility *out);

// Noninteractive chart while the field loader owns the cartridge.
typedef struct {
  uint32_t frame;
  uint16_t points;
  uint8_t stage;
  int8_t facility;
  bool dome, recording, returning;
  char trainer[32];
} FrontierTransit;

bool frontierTransitRead(bool leavingPass, FrontierTransit *out);
