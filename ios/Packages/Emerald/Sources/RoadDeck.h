#ifndef EMERALD_ROAD_DECK_H
#define EMERALD_ROAD_DECK_H

// Route 110 uses an open grating on the shared cells. Keep the packed
// vertices at their authored heights. Only the camera depth of the top
// sheet changes. These scalar functions also run in the host replay.
#ifndef __METAL_VERSION__
#include <math.h>
#include <stdbool.h>
#include <stdint.h>

enum { RoadDeckMap = 0x1900, RoadDeckCount = 37 };
typedef struct {
    uint16_t origin, destination; // live grid, including collision + height
    uint8_t current, previous;    // ObjectEvent elevation nibbles
    bool live;
} RoadDeckLevel;

// Index 0 is the avatar, 1...36 are local event IDs. Slots 1...8 can
// contain distant SaveBlock templates, just like townActors. No partial
// output on a foreign map, a hidden player or a map loading frame.
bool roadDeckRead(RoadDeckLevel out[RoadDeckCount]);
#endif

static inline float roadDeckEase(float t) {
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    return t*t*(3.f-2.f*t);
}

// This is a depth separation in the field projection (near term -.1).
// Translating clip.z leaves xy, perspective, world lighting and shadow
// coordinates alone. Preserve the native order within each sheet. Only
// material 1 is tagged as surface. Water, glints and the lower trail are
// below .055, including 1/768 quantisation. The ramps are outside the
// shared runs. Give riders the full offset across the entire grating.
static inline float roadDeckDepth(float tag, float x, float y, float z) {
    bool actor = tag == 1.f;
    if (!actor && (tag != 2.f || y < .055f)) return 0.f;
    // Shared runs, including the solid approaches under the same truss.
    // Use the actor's root for every vertex to keep its own depth rigid.
    if (z < 19.f && x < 24.f) return 0.f;
    float start = z < 19.f ? 14.5f : z < 55.f ? 22.5f : 68.5f;
    float end = z < 19.f ? 15.5f : z < 55.f ? 41.5f : 85.5f;
    float d = z < start ? start-z : z > end ? z-end : 0.f;
    return .045f * roadDeckEase(1.f - (d - (actor ? 1.f : 0.f))*.5f);
}

// Project the shoe and crown onto the grate along their actual eye rays.
// The rounded, feathered slot tracks sub-tile movement, including the
// camera's off-centre framing. No tile-entry toggle or whole-chunk hide.
static inline float roadDeckReveal(float dx, float dz, float reachX, float reachZ) {
    float t = (dx*reachX + dz*reachZ) / (reachX*reachX + reachZ*reachZ + .0001f);
    t = t < 0 ? 0 : t > 1 ? 1 : t;
    dx -= reachX*t;
    dz -= reachZ*t;
    return .96f * roadDeckEase((1.16f - dx*dx - dz*dz) / .94f);
}

#ifdef __METAL_VERSION__
// Field.metal: after o.clip in fieldVertex, for !d.flags.w only:
// float2 u = d.flags.z ? d.pose.xy : p.xz;
// o.clip.z -= roadDeckDepth(d.expression.z,u.x,p.y,u.y);
// In shade, after the material lighting and before the highlight rolloff:
// c = roadDeckLight(c,p,in.clip.xy,f.eye.xyz,f.player.xy,d.expression.zw);
static inline float3 roadDeckLight(float3 c, float3 p, float2 pixel, float3 eye,
                                   float2 hero, float2 layer) {
    if (layer.x == -1.f)
        return mix(c, c*float3(.48f,.68f,.86f)+float3(.011f,.022f,.042f), layer.y);
    if (layer.x != 2.f || layer.y <= 0.f || p.y < .055f) return c;
    float2 delta = p.xz - hero;
    if (any(abs(delta)>float2(4.f))) return c;
    float2 reach = (hero-eye.xz)*((1.7f-p.y)/max(1.f,eye.y-1.7f));
    // At the single-row portal the projected head falls on the first
    // solid boards north of the slats. Keep the slot open there too.
    float open = layer.y * roadDeckReveal(delta.x,delta.y,reach.x,reach.y)
               * roadDeckEase(roadDeckDepth(2.f,p.x,p.y,p.z)/.006f);
    // Spatial coverage on the opaque field pass. Screen-locked ordered
    // samples stay still at rest and leave slats visible at the perimeter.
    uint2 q = uint2(pixel);
    uint2 a = q & 1u, b = (q >> 1u) & 1u;
    uint rank = ((a.x^a.y)*2u+a.y)*4u + (b.x^b.y)*2u+b.y;
    if (open > (float(rank)+.5f)/16.f) discard_fragment();
    return c;
}
#endif
#endif
