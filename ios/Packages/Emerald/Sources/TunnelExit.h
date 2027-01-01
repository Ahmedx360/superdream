#ifndef TUNNEL_EXIT_H
#define TUNNEL_EXIT_H

#include <stdbool.h>
#include <stdint.h>

// English BPEE. All sampling is read-only on the emulation thread.
// The map and tile during the loader are the committed escape warp.
// No object list or collision grid is usable until TunnelArrival.
typedef enum {
    TunnelIdle, TunnelReturn, TunnelCommand, TunnelPartner, TunnelDive,
    TunnelFade, TunnelLoad, TunnelArrival, TunnelEmerge
} TunnelPhase;

typedef struct {
    TunnelPhase phase;
    int step, map, x, z, graphic, face, slot, species;
    uint32_t clock, personality, trainerID;
} TunnelFrame;

bool tunnelExitRead(TunnelFrame *out);

// A Dig-bearing field action list or its ready yes/no prompt only.
// Rows are in cartridge order. Negative digRow denotes confirmation.
typedef struct {
    int slot, cursor, count, digRow, species;
    char name[32], prompt[128], labels[8][32];
} TunnelMenu;

bool tunnelLeaving(uint32_t *tick);
bool tunnelMenuRead(TunnelMenu *out);
#endif
