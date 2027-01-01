#ifndef FIELD_PC_ITEMS_H
#define FIELD_PC_ITEMS_H
#include <stdbool.h>
#include <stdint.h>

// The existing Storage menu owns the terminal and the four-way action menu.
// These are the child screens, including the PC-specific instance of the Bag.
typedef enum { PCWithdraw, PCDeposit, PCToss } PCOperation;
typedef enum {
    PCList, PCMove, PCQuantity, PCConfirm, PCReceipt, PCRefusal, PCEmpty,
    PCFlip, PCBusy
} PCItemsMode;

enum { PCSlots = 50, PCStackLimit = 999, PCRows = 65 }; // largest pocket + Close
typedef struct {
    int id, stock;
    char label[72];
} PCItemStack;
typedef struct {
    PCItemsMode mode;
    PCOperation operation;
    int count, first, cursor, moving, quantity, choice;
    int used, pocket, pocketUsed, pocketSize, bagLimit;
    int stored, carried, room; // totals for this item and available destination space
    bool important, ready;
    char detail[256], message[144];
} PCItemsState;

bool pcItemsVisible(void);
bool pcItemsRead(PCItemsState *state, PCItemStack rows[PCRows]);
bool pcItemsIcon(int item, uint32_t pixels[576]);
#endif
