#ifndef MUSEUM_DESK_H
#define MUSEUM_DESK_H
#include <stdbool.h>
#include <stdint.h>

// Standard BPEE field money box at (0,0). Its presence alone never
// authorizes replacing a script, hiding another window or sending input.
typedef struct {
    int amount;
    char title[12];
} FieldMoneyState;

bool fieldMoneyRead(FieldMoneyState *out);

typedef struct {
    FieldMoneyState money;
    int fee, revealed, choice; // cartridge glyph count, -1 without an active choice
    bool waiting, ready, speaking;
    uint16_t held;
    char message[128], answers[12]; // current page for fitting, reveal only the prefix
} MuseumDeskState;

bool museumDeskRead(MuseumDeskState *out);
bool museumDeskVisible(void);
#endif
