#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef struct {
  int species, order, total, hearts, condition;
  bool attention, skip;
  char name[32], trainer[32];
} AppealEntry;

typedef struct {
  int id, appeal, jam;
  bool combo, repeatPenalty;
  char name[32], category[16], effect[192];
} AppealOption;

typedef struct {
  uint32_t frame;
  int slide, lift, awarded, style;
  int round, crowd, actor, cursor, count, held;
  bool loading, offstage, prompt, choosing, waiting, judge, performing, scoring,
      finished;
  char category[16], message[320], move[32];
} AppealFrame;

bool contestAppealRead(AppealFrame *frame, AppealEntry entries[4],
                       AppealOption choices[4]);
