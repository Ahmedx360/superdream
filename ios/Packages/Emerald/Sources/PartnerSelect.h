#pragma once
#include <stdbool.h>
#include <stdint.h>

// BPEE rev 0, Space Center 2F and local Battle Tower singles and doubles. No pointers into the live core.
typedef enum {
  PartnerRoster,
  PartnerActions,
  PartnerPrinting,
  PartnerQuestion,
  PartnerRefusal,
  PartnerRedraw,
  PartnerLeaving,
  PartnerArriving,
  PartnerConfirmed
} PartnerPhase;

typedef struct {
    int level, hp, maxHP, rank; // rank 1...4, or zero if not entered
    uint32_t status, icon;
    bool held, eligible;
    char name[32], mark[16];
} PartnerMember;

typedef struct {
    int id;
    char title[16];
} PartnerAction;

typedef struct {
    PartnerPhase phase;
    int count, slot, cursor, actionCount; // roster slots 0...5, CONFIRM 6, CANCEL 7
    int limit; // three entries for Steven or singles, four for doubles
    bool ready, tower;
    char partner[16], confirm[16], cancel[16], prompt[128];
    PartnerAction actions[3];
} PartnerSelectState;

bool partnerRegistrationRead(PartnerSelectState *state,
                             PartnerMember members[6]);
bool partnerSelectVisible(void);
bool partnerSelectRead(PartnerSelectState *state, PartnerMember members[6]);
bool partnerSelectIcon(int slot, uint32_t pixels[1024]);

// Automatic Space Center formation, separate from the editable order.
typedef struct {
  int count, spread;
  char partner[16], opponent[16], opponentB[16];
} PartnerLineup;

bool partnerLineupRead(PartnerLineup *out, PartnerMember members[6]);
