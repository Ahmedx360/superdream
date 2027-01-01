#ifndef TRANSFORM_READER_H
#define TRANSFORM_READER_H
#include <stdbool.h>
#include <stdint.h>

// One finished cartridge picture, taken apart along the hardware's own seams.
// Every visible pixel lands in exactly one plate, so stacking them again
// returns the picture unchanged. Reads the core only and never writes to it.
enum { TransformWidth = 240, TransformHeight = 160, TransformCards = 16 };
typedef struct {
    int id;              // object ID, 255 for the player, or battler 0...3
    float x, z;          // tile the sprite stands on, or its centre on screen
    float left, top, right, bottom; // screen pixels that hold its artwork
} TransformCard;
typedef struct {
    float x, z;          // world tile under the centre of the picture
    int count;
    TransformCard cards[TransformCards];
} TransformPicture;
// ground: scenery. cast: sprites, with card index + 1 in alpha. sign: windows
// and gauges that belong to the screen, not the place.
// The tile the player stands on, if the field is running.
bool transformSpot(float *x, float *z);
bool transformField(TransformPicture *out, uint32_t *ground, uint32_t *cast, uint32_t *sign);
// A battle also gives the two platforms: 1 or 2 in the top byte of the ground, and
// the plain backdrop behind them. disc holds left, top, right and bottom of each.
bool transformBattle(TransformPicture *out, uint32_t *ground, uint32_t *cast, uint32_t *sign,
                     uint32_t *bare, int disc[8]);

// Houses, trees, signs and other things that stand on the ground, found from the
// map's own blocked tiles. Piece 0 is the land itself.
enum { TransformSpan = 48, TransformPieces = 239, TransformSide = TransformSpan * 16 };
typedef struct {
    float x, z, base;             // middle of the footprint, and its front edge
    float wide, deep, low, high;  // tiles; heights come from the mesh
    float rise;                   // how far up the drawing the mesh reaches, in tiles
    float from, to;               // and from left to right
    int left, top, right, bottom; // board pixels it owns
    bool house;
    int under;                    // for a crown: the house it stands on
} TransformPiece;
typedef struct {
    int left, top, count;
    TransformPiece pieces[TransformPieces];
    uint8_t base[TransformSpan][TransformSpan]; // piece standing on each tile
    uint8_t art[TransformSpan][TransformSpan];  // piece drawn on each tile
    uint8_t skirt[TransformSpan][TransformSpan]; // house whose wall may end on this open tile
    bool over[TransformSpan][TransformSpan], plain[TransformSpan][TransformSpan];
} TransformMap;
// The rigid parts of one mesh, kept until all of them are known.
typedef struct { uint32_t *up; void *parts; int vertices; } TransformParts;
// The map around the picture, drawn from the cartridge's own tiles.
struct TransformBoard;
struct TransformGlance;
// The glance is taken from the game between two of its frames. Everything after it, up to
// transformSettle, may run on a worker using the captured cartridge image.
// transformFresh and transformPaint require the live emulation thread. They
// reject the old board if the cartridge was closed or replaced.
struct TransformGlance *transformGlance(void);
struct TransformBoard *transformBoard(struct TransformGlance *glance, float x, float z);
// Whether the game still shows what was looked at. Reads the game.
bool transformFresh(const struct TransformBoard *board);
void transformMiddle(const struct TransformBoard *board, float *x, float *z);
void transformBoardFree(struct TransformBoard *board);
unsigned transformCell(const struct TransformBoard *board, int i, int j, int *place);
bool transformDoor(const struct TransformBoard *board, int i, int j);
bool transformIndoor(const struct TransformBoard *board);
bool transformHollow(const struct TransformBoard *board);
// Signposts and notice boards, as x, z pairs.
int transformSigns(const struct TransformBoard *board, float *out, int capacity);
// Returns whether anything changed.
bool transformPaint(struct TransformBoard *board, uint32_t *out, uint8_t *roof);
// The same from the glance.
void transformFirst(struct TransformBoard *board, uint32_t *out, uint8_t *roof);
void transformGroup(TransformMap *map, float x, float z, const struct TransformBoard *board,
                    const float *doors, int doorCount, const float *signs, int signCount, bool indoor, const uint32_t *ground);
// Cuts the pieces out of the board: their number goes into its top byte, and into
// from the step to the open tile whose ground belongs under them.
void transformCut(TransformMap *map, uint32_t *ground, const uint8_t *roof, int8_t *from);
// After every mesh is sorted: lets go of what turned out to be no building.
void transformSettle(TransformMap *map, uint8_t *tags, long count);
// Then parts what stands on top of a house from the house, so that it can come last.
void transformCrown(TransformMap *map, TransformParts *sorted, uint8_t **tags, int many, uint32_t *ground);
// Every run of triangles that shares one list of vertices is sorted together.
typedef struct { long start; int count; } TransformRun;
int transformVertices(const uint8_t *mesh, const TransformRun *runs, int many);
TransformParts transformSort(TransformMap *map, const uint8_t *mesh, long vertex, const TransformRun *runs, int many, int vertices,
                   float ox, float oz, uint8_t *tags);
#endif
