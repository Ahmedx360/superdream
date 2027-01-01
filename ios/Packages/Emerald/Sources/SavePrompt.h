#pragma once
#include <stdbool.h>
#include <stdint.h>

// English Emerald, field Start → Save and the Tower clerk. The text is the
// current pair of lines. revealed counts cartridge glyphs (including a line
// break).
typedef enum {
    SavePromptOpening, SavePromptQuestion, SavePromptOverwrite, SavePromptWarning,
    SavePromptWriting, SavePromptSaved, SavePromptError, SavePromptClosing
} SavePromptMode;

typedef struct {
    SavePromptMode mode;
    int choice;                 // -1 without an active menu, 0 YES, 1 NO
    int revealed, hours, minutes, badges, owned; // owned = -1 before the Pokédex
    bool waiting;               // printer wait or dismissible result
    bool leftIsA;
    uint16_t held;
    char message[128], trainer[32], place[64];
    char title[12], player[12], badgeLabel[12], dex[12], time[12], answers[12];
} SavePromptState;

bool savePromptVisible(void);
bool savePromptRead(SavePromptState *out);
