#pragma once
#include <stdbool.h>
#include <stdint.h>

// Snapshots on the emulation thread. All indices are zero based, including
// the 28 x 15 selectable cells inside the affine background.
typedef enum {
    NPOpening, NPMap, NPCondition, NPCategories, NPParty, NPRanking,
    NPStats, NPMarks, NPCheck, NPRibbons, NPCollection, NPInspect, NPNoWinners
} NavPageKind;

enum { NPWindow = 8, NPChartWidth = 248, NPTerrain = NPChartWidth * 160, NPCells = 28 * 15 };
typedef struct {
    char name[48], place[48];
    int species, level, gender, rank;
} NavPageEntry;

typedef struct {
    NavPageKind kind;
    bool ready, closing;
    int cursor, count, first, rows, category;
    char title[64], detail[160], strategy[96], partners[96], intro[160];
    int member, marks, sheen;
    uint8_t traits[5], medals[32];
    int regular, gift;
    int x, y, playerX, playerY, focusX, focusY, zoom, section, areaType;
    bool enlarged;
    uint16_t visited;
    uint8_t streets[100];
} NavPageState;

bool navPagesVisible(void);
bool navPagesRead(NavPageState *out, NavPageEntry entries[NPWindow]);
// Expensive static art is copied only on demand. No pointers into the core
// survive a sample. Terrain is the map layer alone, without windows or OBJ.
bool navPagesAtlas(uint8_t terrain[NPTerrain], uint8_t sections[NPCells]);
bool navPagesPortrait(uint32_t pixels[4096]);
// The twelve shapes and five palettes are shared by all 32 ribbon IDs.
bool navPagesRibbonSheet(uint32_t pixels[32 * 1024]);
