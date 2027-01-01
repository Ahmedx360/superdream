#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  char label[32], player[32], citation[128], award[64], issuer[48];
  char speech[256];
  bool designer, waiting, speaking;
  uint32_t frame;
  int fade;
  bool ready, national;
} DiplomaState;

bool diplomaRead(DiplomaState *out);
