#ifndef FIELD_SELL_MENU_H
#define FIELD_SELL_MENU_H

#include <stdbool.h>
#include <stdint.h>

// English Emerald. Call between core steps. During a pocket turn or a
// window rebuild the previous page can stay visible with input suspended.
typedef enum {
    SellChanging, SellLeaving, SellBrowse, SellPrinting, SellQuantity, SellConfirm, SellReceipt
} SellMode;
enum { SellCapacity = 65 };
typedef struct {
    int id, owned, price; // this stack, unit offer
} SellItem;
typedef struct {
    SellMode mode;
    int pocket, money, count, cursor, choice, quantity, total;
    SellItem item; // original stack, even after the list has compacted
    bool ready, waiting, neutral;
} SellState;

bool sellMenuVisible(void);
bool sellMenuRead(SellState *state, SellItem rows[SellCapacity], char message[256]);
// index -1 requests the canonical transaction name. For a list index,
// read the Bag's formatted label (including TM moves and berry numbers).
bool sellItemRead(int index, int id, char label[72], char detail[256]);
// Eight 32-byte strings: pockets in game order, then Sell, Yes and No.
bool sellLabelsRead(char labels[256]);
// Current pocket's 64px Bag, or the focused item's 32px OBJ.
bool sellPortraitRead(bool backpack, uint32_t pixels[4096]);

#endif
