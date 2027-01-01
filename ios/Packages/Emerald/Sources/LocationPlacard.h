#pragma once
#include <stdbool.h>
#include <stdint.h>

// Zero on session change. The caption belongs to the printed window, which
// can outlive the current map on a quick return across a connection.
typedef struct {
  char name[64];
  uint32_t frame;
  uint8_t slot, revealed;
} LocationPlacard;

bool locationPlacardRead(LocationPlacard *placard);

// Sample a restored field even when the title's original window has expired.
bool locationOnResume(LocationPlacard *placard);
