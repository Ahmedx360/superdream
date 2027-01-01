#ifndef FIELD_DEX_SEARCH_H
#define FIELD_DEX_SEARCH_H

#include "IndexBook.h"

// SELECT hands the ordinary IndexBook list to a separate task tree. All
// positions are zero based. Order and Mode are fields 4 and 5, OK is 6.
typedef enum {
    DexTabs, DexFields, DexOptions, DexSearching, DexComplete, DexEmpty,
    DexResults, DexShortcuts, DexResultEntry, DexLeaving
} DexSearchMode;

typedef struct {
    DexSearchMode mode;
    int tab, field, values[6]; // Name, Color, Type 1, Type 2, Order, Mode
    int count, cursor, menu, order;
    bool canSwitch, national, ready;
    char help[112];
} DexSearchState;

typedef struct { char label[24]; } DexSearchOption;

bool dexSearchVisible(void);
bool dexSearchRead(DexSearchState *out);
int dexSearchOptions(int field, DexSearchOption options[18]);
bool dexSearchList(IndexBookRow *rows, int count);
bool dexSearchEntry(int row, int species, IndexBookEntry *out);
bool dexSearchPortrait(int row, int species, uint32_t pixels[4096]);

#endif
