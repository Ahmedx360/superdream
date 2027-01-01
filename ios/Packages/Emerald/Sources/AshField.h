#ifndef EMERALD_ASH_FIELD_H
#define EMERALD_ASH_FIELD_H

#ifdef __METAL_VERSION__
// Call in fieldVertex just before the normal material-6 foot bend.
// Route 113 packs 23 tufts of five five-vertex blades together per tile.
// The first root is always within .15 of its owner. Tips can cross a seam.
// Fetch only that root, from this draw's existing local vertex buffer.
template <typename T>
static inline void ashBlade(const device T *vertices, uint id, thread T &a,
                            thread float3 &p, float4 action, float4 coat) {
    const uint span = 23 * 5 * 5;
    float2 root = float3(short3(vertices[id - id % span].position)).xz / 768.f;
    int2 cell = int2(round(root)) + 2;
    uint site = uint(clamp(cell.x + 5 * cell.y, 0, 24));
    uint mask = uint(coat.x) | (uint(coat.y) << 15);
    uint row = id % 5;
    float flex = row < 2 ? 0.f : row < 4 ? .36f : 1.f;
    a.wind = uchar(255.f * flex);
    float wave = sin(dot(p.xz, float2(1.8f, .71f)) + 17.f * coat.z);
    float flutter = sin(dot(p.xz, float2(4.5f, -2.3f)) + 39.f * coat.z);
    p.xz += float2(.061f * wave + .017f * flutter, -.023f * wave) * flex * coat.w;
    if ((mask & (1u << site)) == 0) return;

    // Strip the silver edge first. The green retains the artist's value
    // variation along the windward face, and the dark keel stays rooted.
    float t = site == uint(action.x) ? action.y : 1.f;
    float release = smoothstep(0.f, 1.f, t * 1.55f - .52f * (1.f - flex));
    float3 rgb = float3(a.r, a.g, a.b);
    float3 leaf = row < 2 ? float3(16, 44, 32) :
                  row < 4 ? float3(36, 87, 46) : float3(92, 130, 55);
    leaf *= .69f + .39f * rgb.g / (row < 4 ? 84.f : 140.f);
    uchar3 shade = uchar3(mix(rgb, leaf, release));
    a.r = shade.x;
    a.g = shade.y;
    a.b = shade.z;
    p.y *= 1.f - flex * (.085f * release + .24f * sin(M_PI_F * t));
}
#else
#include <stdint.h>
#include <stdbool.h>

enum {
    AshFieldMap = 0x1c00, AshPatchCount = 20 * 4,
    AshCovered = 0x20a, AshGreen = 0x212, AshWest = 1, AshEast = 2
};

typedef struct {
    uint32_t tick;
    uint16_t count, tile, west, east;
    uint8_t x, z, weather, cave;
    int8_t dx, dz; // Nonzero only during an actual one-tile stride on foot.
    bool sack, shedding;
} AshFieldState;

// One bit per green tile in each five-by-five render patch, row-major.
// All output is committed together. The caller samples on the core thread.
bool ashFieldRead(AshFieldState *out, uint32_t green[AshPatchCount]);
#endif
#endif
