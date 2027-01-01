#ifndef FIELD_MARKET_H
#define FIELD_MARKET_H

#include <stdbool.h>
#include <stdint.h>

// English BPEE only. Sample after every emulated frame, including the
// suspended field script. Handoff has no interactive controls.
typedef enum {
    MarketHandoff, MarketSpeech, MarketCounter, MarketBrowse,
    MarketPrinting, MarketQuantity, MarketConfirm, MarketReceipt
} MarketMode;

enum { MarketCapacity = 32 };
typedef struct {
    int id, price, owned;
} MarketItem;
typedef struct {
    MarketMode mode;
    int money, count, cursor, quantity, limit, total, choice;
    bool ready, waiting;
    int returnStep; // 1 at Buy exit, then 2...5 from the field loader
} MarketState;

bool marketMenuVisible(void);
bool marketMenuRead(MarketState *state, MarketItem items[MarketCapacity], char message[256]);
// Immutable for a given cartridge. ID zero denotes the Cancel row.
bool marketProductRead(int id, char name[48], char detail[256], uint32_t pixels[576]);

#endif
