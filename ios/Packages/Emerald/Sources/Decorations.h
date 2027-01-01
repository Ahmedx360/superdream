#pragma once
#include <stdbool.h>
#include <stdint.h>

typedef enum {
  DecorIdle,
  DecorPC,
  DecorActions,
  DecorGroups,
  DecorItems,
  DecorMove,
  DecorNotice,
  DecorConfirm,
  DecorWait
} DecorMode;

typedef struct {
  int id, group, width, depth;
  float x, z;
} DecorPiece;

typedef struct {
  int map, count;
  bool editing, removing, active;
  DecorPiece cursor;
  uint32_t tick;
} DecorRoom;

typedef struct {
  char name[48];
  int index, quantity, group;
  bool used;
} DecorRow;

typedef struct {
  DecorMode mode;
  int cursor, count;
  bool ready, editing;
  char title[48], detail[192];
} DecorMenu;

bool decorRoomRead(DecorRoom *room, DecorPiece pieces[16]);
bool decorMenuRead(DecorMenu *menu, DecorRow rows[9]);
