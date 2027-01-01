#ifndef EMERALD_CLOCK_READER_H
#define EMERALD_CLOCK_READER_H
#include <stdbool.h>

typedef enum {
  BedroomClockEdit,
  BedroomClockConfirm,
  BedroomClockView,
  BedroomClockMount
} BedroomClockMode;
typedef struct {
    BedroomClockMode mode;
    int hour, minute, cursor, held;
    bool ready, moving;
    float opacity;
} BedroomClockState;

bool bedroomClockRead(BedroomClockState *out);
#endif
