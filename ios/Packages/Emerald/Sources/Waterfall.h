#ifndef EMERALD_WATERFALL_H
#define EMERALD_WATERFALL_H

// Shared by the rider, camera, spray, terrain and its shadow caster. A span
// runs from the centre of the first flat pool tile to the opposite pool.
// Roll over the sill, accelerate onto the face and flatten into the boil.
static inline float waterfallEase(float x) {
    return x <= 0 ? 0 : x >= 1 ? 1 : x*x*(3.f - 2.f*x);
}

static inline float waterfallHeight(float x, float z, float mid, float radius,
                                    float top, float bottom) {
    if (radius <= 0 || z >= bottom || z <= top - 8.f) return 0;
    float side = (x > mid ? x - mid : mid - x) - radius;
    if (side >= 7.f) return 0;
    float width = 1.f - waterfallEase((side - .8f) / 6.2f);
    float basin = waterfallEase((z - top + 8.f) / 5.5f);
    float run = bottom - top;
    float t = (z - top) / run;
    float fall = waterfallEase((t - .07f) / .84f);
    float sill = waterfallEase((t + .1f) * 5.f) * (1.f - waterfallEase((t - .1f) * 6.f));
    return width * basin * ((1.03f + .273f * run) * (1.f - fall) + .097f * sill);
}

#ifdef __METAL_VERSION__

static inline float waterfallLevel(float2 p, float4 bank) {
    return waterfallHeight(p.x, p.y, bank.x, bank.y, bank.z, bank.w);
}

static inline float waterfallBase(float2 p, constant float4 *falls) {
    return waterfallLevel(p,falls[0]) + waterfallLevel(p,falls[1]);
}

// The region packs already have hand-painted pools, streaks and boulders.
// Fold those actual triangles over the lip in BOTH passes. Apply the inverse
// transpose of the height shear to preserve wet highlights on the new slope.
static inline void waterfallFold(thread float3 &p, thread float3 &n, float4 bank) {
    float h = waterfallLevel(p.xz, bank);
    if (h <= 0.f) return;
    float2 grad = float2(waterfallLevel(p.xz + float2(.025f,0),bank),
                         waterfallLevel(p.xz + float2(0,.025f),bank));
    n.xz -= (grad - h) * (40.f * n.y);
    p.y += h;
}

// s is travel time down an accelerating streamline. Each fold breaks
// into smaller threads as it stretches, then sweeps into a return eddy.
static inline float3 waterfallLight(float3 c, float3 p, float3 n, float4 bank,
                                    float4 flow, bool actor, float sun) {
    float x = p.x - bank.x, z = p.z - bank.z, span = bank.w - bank.z;
    float side = bank.y - abs(x);
    if (bank.y <= 0 || side < -2.8f || z < -1.2f || z > span + 1.7f) return c;
    float y = p.y - waterfallLevel(p.xz, bank);
    float t = saturate(z / span);
    float toe = z - span + .33f;
    float splash = exp2(-2.4f*toe*toe);
    float envelope = smoothstep(-2.8f,0.f,side) * smoothstep(-1.2f,.1f,z)
        * (1.f - smoothstep(span,span + 1.7f,z));
    float time = flow.z;
    float3 ice = float3(.66f,.963f,1.f);
    if (actor) {
        float rim = saturate(.58f - dot(n,float3(0,.66f,.72f)));
        return c + ice * envelope * (.036f+.19f*splash+.12f*flow.w)
            * rim * saturate(1.28f-y);
    }
    float sheet = smoothstep(-.08f,.16f,side) * (1.f - smoothstep(.15f,.38f,abs(y)));
    // Wet strata follow the original rock height. Keep the grain fixed
    // when the light moves. Blue reflected light catches the lower bevel.
    float seam = sin(12.f*x + 4.6f*z) + .52f*cos(21.f*x - 9.f*z + 2.f*time);
    float stone = envelope * (1.f-sheet) * (1.f-smoothstep(.37f,1.86f,y));
    float damp = stone * (1.f - smoothstep(.15f,.92f,y));
    float layer = 9.f*p.y + 1.67f*sin(x*2.4f+.62f*z) + .42f*sin(8.f*z+x);
    float crack = smoothstep(.76f,.97f,cos(layer));
    float wet = exp2(-14.f*abs(cos(layer+.65f)-.98f));
    c *= 1.f - stone*(.09f+.24f*crack) - damp * float3(.34f,.18f,.071f);
    c += stone*(.076f+.17f*wet)*float3(.29f,.65f,.78f);
    c += damp * ice * (.045f + .34f*exp2(-96.f*abs(y-.12f-.044f*seam)));
    if (sheet <= 0.f) return c;
    float s = sqrt(max(.01f, .22f + z)) - .95f*time;
    float u = x*(1.04f-.08f*t) + .038f*sin(2.8f*z + x*5.3f - 2.f*time);
    float flutes = sin(12.4f*u + sin(5.7f*u) + .48f*cos(4.f*s)) + .55f*cos(31.f*u-3.f*s);
    float threadLine = exp2(-19.f*flutes*flutes);
    float crest = exp2(-9.4f*(z-.43f)*(z-.43f));
    float wave = sin(13.f*s+9.f*u) + .58f*cos(25.f*s-17.f*u) + .32f*seam;
    float lace = smoothstep(.51f,1.54f,wave) * (.19f+.8f*threadLine);
    float2 d = p.xz - flow.xy;
    float bow = flow.w * exp2(-19.f*dot(d,d));
    float wake = flow.w * exp2(-8.f*d.y*d.y-52.f*(abs(d.x)-.52f)*(abs(d.x)-.52f));
    float jet = 1.f - smoothstep(-.61f,.21f,toe);
    float fizz = cos(19.f*u+6.f*toe+sin(time*3.f+toe*8.f)) +
        sin(13.f*toe-6.f*time+2.7f*cos(5.f*x-time));
    float boil = smoothstep(.62f,1.16f,fizz) * exp2(-3.3f*toe*toe);
    float foam = saturate(jet*(.37f*threadLine + lace) + .49f*crest +
        splash*(.4f+.18f*wave) + .43f*boil + .52f*wake);
    float3 water = c * (.91f+jet*(.095f*flutes-.12f)) + jet*float3(.01f,.103f,.164f);
    water = mix(water,ice,foam*.78f) * (.82f+.18f*sun);
    water += float3(.6f,.91f,.94f)*lace*crest;
    return mix(c,water*(1.f-.41f*bow),sheet*envelope);
}

#else
#include <stdbool.h>

typedef enum {
    WaterfallIdle, WaterfallApproach, WaterfallPrompt, WaterfallCall,
    WaterfallClimb, WaterfallLip, WaterfallDown
} WaterfallPhase;

typedef struct {
    int left, right, top, bottom; // inclusive columns, flat water at each end
} WaterfallSpan;

typedef struct {
    WaterfallSpan first, second; // empty when bottom == 0
    WaterfallPhase phase;
    int map, x, partner;
    float z;                     // sub-tile centre, only for travel phases
    float charge;                // live outdoor or cave field-move scroll
} WaterfallState;

// One read per BPEE field sample. True also covers ambient scenery.
// Only Call and Climb may bridge a field lock. The original printer,
// Yes/No task, party move selection and all buttons stay with their owners.
bool fieldWaterfallRead(WaterfallState *out);
#endif
#endif
