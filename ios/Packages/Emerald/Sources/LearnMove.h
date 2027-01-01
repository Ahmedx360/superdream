#pragma once

#include "PartySummary.h"

// English Emerald, after a core frame. Transitions own no input.
typedef enum {
    LearnTransition, LearnMessage, LearnReplace, LearnStop, LearnPicker, LearnBlocked,
    LearnTeach, LearnTeam, LearnRecall, LearnRecallOffer, LearnRecallExit
} LearnMode;

typedef enum { CanLearn, CannotLearn, AlreadyLearned } LearnAbility;
typedef struct {
    int species, level;
    LearnAbility status;
    char name[32];
} LearnMember;

typedef struct {
    int id, pp, boosts;
} LearnSlot;

typedef struct {
    LearnMode mode;
    unsigned step;
    int candidate, cursor;
    bool evolution, contest, ready, waiting, keysHeld;
    char message[192];
    // Only a completed evolution result can fade out to the field.
    unsigned dim; // 0...16, including both palette halves
    uint32_t frame;
    // Only the summary screen owns the following display copy.
    int species, level, slot;
    char nickname[32];
    LearnSlot known[4];
    int machine, teamCount;
    LearnMember team[6];
    bool reminder, tutor;
    int recallCount; // The cartridge's 25th list entry is reserved for Cancel.
    uint16_t recall[24];
} LearnMoveState;

typedef struct {
    PartyMove move;
    char contest[12];
    bool hm;
} LearnMoveDetail;

bool learnMoveVisible(void);
bool learnMoveRead(LearnMoveState *state);
// Continuation only, from the last fully faded result sampled by the panel.
bool learnMoveReturning(int candidate, uint32_t fadedAt);
// pp == -1 denotes the offered move, at base PP without PP Ups.
bool learnMoveDetail(int id, int pp, int boosts, LearnMoveDetail *detail);
bool learnMovePortrait(uint32_t pixels[4096]);
bool learnMemberIcon(int row, uint32_t pixels[1024]);
