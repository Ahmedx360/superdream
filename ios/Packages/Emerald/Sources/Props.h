#ifndef LITTLEROOT_PROPS_H
#define LITTLEROOT_PROPS_H
#include <stdbool.h>
#include <stdint.h>

typedef struct {
    int id, graphic, x, z;
    int stage, berry, yieldCount, watered;
} FieldProp;

// English BPEE. Coordinates and visibility are cartridge state, never a
// second inventory. A zero result also covers routing between maps.
int regionProps(int mapID, FieldProp *result, int capacity);

// Presentation only. Zero clocks mean the corresponding effect is idle.
typedef struct {
  int stage, sparkle, pour, dx, dz;
} BerryMotion;
BerryMotion berryMotion(int mapID, FieldProp plot);

// Live collision of one tile. It also answers while a battle or a warp
// suspends the field, as long as the grid still belongs to this map.
bool regionTileSolid(int mapID, int x, int z);

// Phase 1 calls the partner. Phase 2 removes Cut and Rock Smash targets.
// Strength leaves its boulder live. Flash prepares after the Party fade,
// then calls the selected partner before the cartridge widens the light.
enum { FieldFlashPrepare = 3, FieldFlashCall = 4 };
typedef struct {
    int graphic, phase, id, x, z, species;
} FieldObstacle;
int fieldObstacleRead(FieldObstacle *out);

// The ferry retains a hidden player object across route boundaries.
int ferryPassenger(void);
enum { FieldApprenticeMenu = 100 };
int fieldScriptMenu(void); // 0 none, 1 ferry, 2 bikes, 3 cave, 4+ ROM list

typedef struct {
    int source, graphic, tick;
} FieldCable;
int fieldCableRead(FieldCable *out); // 1 departure, 2 travel, 0 unrelated

typedef struct {
    // Jumps use 0...32. During a plunge or ascent, the call scrolls 1...80.
    int partner, frame;
} SurfState;
int fieldSurfRead(SurfState *out); // 1 launch, 2 board, 3 cruising, 4 landing, 5 underwater
void shoreFootGrid(uint16_t *cells, int count);

typedef struct {
    int step, count, graphic, x, z, face, leap;
} SpringState;
// 1 pit, 2 fall, 3 vent, 4 hop onto the upper floor. Zero elsewhere.
int fieldSpringRead(SpringState *out);

// Bit n marks a trainer hidden under the paving. A nonzero challenger is
// the one currently surfacing and height is the live jump in pixels.
typedef struct {
    unsigned buried;
    int challenger, height;
} SpringTrainers;
SpringTrainers fieldSpringTrainers(void);

// Only during the matching English BPEE orb script. -1 elsewhere.
int fieldAwakeningFrame(void);

typedef struct {
    int arrival, seed, cinematic;
    unsigned clock;
} CalderaState;
// 1 storm layout, 2 verified cinematic or virtual camera, 0 elsewhere
int fieldCalderaRead(CalderaState *out);

#endif
