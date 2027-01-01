#pragma once
#include <stdbool.h>

typedef struct {
  unsigned style, lines;
  bool ready;
  char title[48], detail[256];
} MailPreviewState;

bool mailPreviewRead(MailPreviewState *out);
