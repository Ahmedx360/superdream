#ifndef EMERALD_DOJO_LIGHT_H
#define EMERALD_DOJO_LIGHT_H

// Linear RGB shared by the obscured surfaces and the cave render-pass clear.
#define DOJO_INK_R 0.0014f
#define DOJO_INK_G 0.0026f
#define DOJO_INK_B 0.0078f

#ifdef __METAL_VERSION__
// Field.metal, after the distance haze and highlight rolloff in shade().
// Work in linear colour and preserve the indoor cutaway's alpha mask.
static inline float3 dojoAttenuate(float3 c, float3 p, float3 n, float4 lamp) {
    if (lamp.w <= 0.f) return c;
    float2 toHero = lamp.xy - p.xz;
    float r = length(toHero);
    float edge = r - lamp.z;

    // The footprint stays circular up walls and over standing people. A
    // small warm bounce catches the inward faces of the railings and mats.
    float3 ray = float3(toHero.x, 1.1f - p.y, toHero.y);
    float facing = saturate(dot(n, ray) * rsqrt(.24f + dot(ray, ray)));
    float core = 1.f - smoothstep(.38f, 1.48f, r);
    float3 warm = c * float3(1.f, .966f, .889f)
                + float3(.057f, .026f, .009f) * facing * (.38f + .62f * core);

    // Cool the penumbra before losing contrast. Beyond it even a white
    // costume or a sunlit wall must resolve to exactly the same deep ink.
    float shoulder = smoothstep(-.78f, .18f, edge);
    float3 pool = mix(warm, c * float3(.31f, .43f, .64f), shoulder);
    float cover = smoothstep(-.43f, .43f, edge);
    float3 ink = float3(DOJO_INK_R, DOJO_INK_G, DOJO_INK_B);
    return mix(c, mix(pool, ink, cover), lamp.w);
}
#else
#include <stdbool.h>
#include <stdint.h>

enum { DojoLightMap = 0x0303, DojoLightClear = 200 };
typedef struct {
    int level;            // SaveBlock1 level. Flash leaves a cave at 1, Brawly clears to 0.
    float radiusPixels;   // half-pixel steps between the two scanline buffers
    bool revealing;       // only the window-free Gym or HM05 radius script
    uint16_t map;         // saved map matched to the installed layout
} DojoLightState;

// The Gym has its own script. Other maps opt in via the ROM header.
bool dojoLightRequired(int map);
// BPEE v0 field only. A cleared gym is a valid sample. Never advances the core.
bool dojoLightRead(DojoLightState *out);
#endif
#endif
