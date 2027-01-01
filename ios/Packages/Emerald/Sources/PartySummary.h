#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int tab, row, count, cursor, origin;
    bool detail, switching, changing, battle, ready;
} PartySummaryState;

typedef struct {
    int species, level, hp, maxHP, dex, gender, metLevel, trainerID;
    int attack, defense, specialAttack, specialDefense, speed, experience, toNext;
    unsigned status;
    bool rental;
    char name[32], speciesName[32], trainer[32], type1[16], type2[16];
    char nature[24], place[64], ability[32], effect[160], item[48];
} PartyProfile;

typedef struct {
    int id, pp, maxPP, accuracy, power, category, appeal, jam;
    char name[32], type[16], description[192], effect[192];
} PartyMove;

bool partySummaryVisible(void);
bool partySummaryRead(PartySummaryState *state);
bool partySummaryProfile(PartyProfile *profile);
bool partySummaryMove(int index, PartyMove *move);
bool partySummaryPortrait(uint32_t pixels[4096]);
