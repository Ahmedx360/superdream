#ifndef FIELD_STORAGE_H
#define FIELD_STORAGE_H
#include <stdbool.h>
#include <stdint.h>

#include "Walda.h"

// The cartridge owns every box, the clipboard and all confirmation prompts.
// This API exposes the visible PC session only. It never writes to the core.
typedef enum {
    StorageTerminal, StoragePersonal, StorageItems, StorageSystem, StorageNotice,
    StorageBrowse, StorageActions, StorageTags, StoragePicker, StorageAlert,
    StorageConfirm, StorageRelease, StorageBusy,
    StorageInbox, StorageLetter, StorageErase, StorageRecipient
} StorageMode;

// The release task owns both the flight and the intervening A/B prompts.
typedef enum {
    StorageStill, StorageLeaving, StorageAway, StorageReturning, StorageReturned
} StorageFlight;

enum { StorageRows = 11 }; // Ten pieces of mail, plus CANCEL.
// option 0...3 are the box modes. Keep mailbox alerts distinct from
// browser alerts even when a player has named a box MAILBOX.
enum { StorageMailboxOption = 4, StorageRefusedOption };
// Recipient row IDs. A held item still permits a selection and lets
// Emerald explain the refusal. The cartridge ignores A on an Egg.
enum { StorageRecipientFree, StorageRecipientHeld, StorageRecipientEgg };
typedef struct {
    StorageMode mode;
    int cursor, count;
    bool ready;
    char prompt[144];
    int option, box, wallpaper, area, slot; // 0 = box, 1 = party, 2 = title, 3 = footer
    int species, level, marks, filled;
    int groupStart, groupWidth, groupHeight;
    bool carrying, quick, navigating;
    char nickname[32], boxName[32], heldItem[48], carriedItem[48];
    StorageFlight flight;
    float iconScale;
    bool checkingHM;
    char hmMoves[64]; // Moves still unmatched in the cartridge's release check.
    WaldaDesign design;
} StorageState;
typedef struct {
    char label[48];
    int id; // Command, inbox stationery item, or recipient status.
} StorageAction;
typedef struct {
    int species, marks;
    char nickname[32];
    bool holdingItem;
    int movingSpecies, movingMarks;
    char movingName[32];
} StorageCell;

bool storageVisible(void);
bool storageRead(StorageState *out, StorageAction actions[StorageRows]);
bool storageGrid(StorageCell cells[30]);
bool storageIcon(int slot, int species, uint32_t pixels[1024]);
bool storageReleasePortrait(int species, uint32_t pixels[4096]);
#endif
