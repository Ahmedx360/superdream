#pragma once
#include <stdbool.h>
#include <stddef.h>

typedef enum {
  PowderRegistered,
  PowderMessage,
  PowderList,
  PowderQuestion
} PowderMode;
typedef struct {
  PowderMode mode;
  int balance, cost, first, cursor, list, count;
  bool ready, keysHeld;
  char message[256];
} PowderState;
typedef struct {
  char name[32], price[12];
} PowderRow;

bool powderRead(PowderState *state, PowderRow rows[6]);
// Only continues a previously visible, funded tutor prompt.
int powderTutorDim(int list);
bool emeraldPrinterText(char *text, size_t capacity);
