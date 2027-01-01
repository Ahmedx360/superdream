#pragma once
#include <stdbool.h>
#include <stdint.h>

// A single display tick. Strings are UTF-8 copies, never pointers into mGBA.
typedef enum {
    NavGift, NavFeature, NavPrompt, NavRegistration, NavScriptMenu, NavIncoming,
    NavPower, NavMain, NavDirectory, NavOptions, NavOutgoing
} MatchCallMode;

enum { MatchCallCapacity = 8, MatchCallGroup = 5 };
typedef struct {
    int id;
    char label[48], role[48];
    bool rematch;
} MatchCallRow;

typedef struct {
    MatchCallMode mode;
    int cursor, count, registered, first;
    uint32_t battles;
    bool ready, waiting, forced, ringing, closing, unreachable, rematch;
    char name[48], role[48], location[48], message[512];
} MatchCallState;

bool matchCallVisible(void);
bool matchCallRead(MatchCallState *out, MatchCallRow rows[MatchCallCapacity]);
