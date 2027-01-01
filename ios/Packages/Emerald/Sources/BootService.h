#pragma once
#include <stdbool.h>

typedef enum {
  BootErase,
  BootClearing,
  BootNotice,
  BootCompare,
  BootEdit,
  BootClockMessage,
  BootBackup
} BootServiceMode;

typedef struct {
  int day, hour, minute, second;
} BootTime;

typedef struct {
  BootServiceMode mode;
  BootTime now, previous;
  unsigned source, held;
  int cursor, revealed;
  bool ready, busy;
  float opacity;
  char message[320], answers[16], present[40], prior[40], day[12], confirm[16];
} BootServiceState;

bool bootServiceRead(BootServiceState *out);
