#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  char name[32];
  uint8_t wins;
  bool player, out;
} DomeSeed;

typedef struct {
  char role[32], first[24], second[24], third[24];
  uint8_t row;
} DomeTeam;

typedef struct {
  uint32_t frame;
  uint8_t round, cursor, arrows, slide, tick;
  bool card, match, ready, closing, loading, results;
  DomeSeed seeds[16];
  DomeTeam left, right;
  char heading[48], style[64], training[64], commentary[160];
} DomeState;

bool domeRead(DomeState *out);
unsigned domeDirection(unsigned from, unsigned to, unsigned round);
