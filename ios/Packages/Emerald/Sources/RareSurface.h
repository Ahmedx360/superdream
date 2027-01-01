#pragma once
#include "Markings.h"
#include <metal_stdlib>
using namespace metal;

// The skin of a rare-coloured battler. `clock` is 0 for everyone else, below 1
// until the chime sequence, and 1 + elapsed seconds afterwards. The light
// moves over a single shiny surface throughout the encounter. `along` runs from
// the tail (about 0) to the face (about 1) over the unposed body, so the light
// follows every bend of it.
static inline float3 rareFlake(float2 cell) {
  float3 q = fract(float3(cell.xyx) * float3(.1031f, .1030f, .0973f));
  q += dot(q, q.yxz + 33.33f);
  return fract((q.xxy + q.yzz) * q.zyx);
}
static inline float3 rareFilm(float path) {
  return .5f + .5f * cos(6.2831853f * (path + float3(0.f, .33f, .67f)));
}
static inline float rareAlong(float3 rest, float tall) {
  return .16f + (.50f * rest.y + .47f * rest.z) / max(.1f, tall);
}
constant float rareSweep =
    62.f / 60; // seconds from the tail to the face, see RareArrival
// How far the light has come. The band behind it runs clear of the face too.
static inline float rareFront(float t) {
  return t < 0.f ? -9.f : -.06f + 1.12f * t / rareSweep;
}
// A long body measures along itself: tail, coil, neck, head.
static inline float rareCoil(float3 p) {
  const float4 path[6] = {
      float4(-2.30f, .78f, 0, 0),     float4(-1.25f, .55f, 1.07f, 0),
      float4(.30f, .28f, 2.64f, 0),   float4(1.15f, .55f, 3.53f, 0),
      float4(1.26f, 1.55f, 4.54f, 0), float4(2.45f, 1.68f, 5.74f, 0)};
  float sum = 0.f, all = 0.f;
  for (int i = 0; i < 5; ++i) {
    float2 a = path[i].xy, b = path[i + 1].xy, q = p.zy - a, d = b - a;
    float u = saturate(dot(q, d) / dot(d, d));
    float2 e = q - d * u;
    float w = exp(-9.f * dot(e, e)) + 1e-9f;
    sum += w * mix(path[i].z, path[i + 1].z, u);
    all += w;
  }
  return sum / all / 5.74f;
}

// Where the light has passed: 0 ahead of it, 1 behind.
static inline float rareBehind(float along, float3 n, float clock) {
  return clock < 1.f ? 0.f
                     : smoothstep(-.012f, .012f,
                                  rareFront(clock - 1.f) - along + .035f * n.y);
}

// What polished metal sees on a bright day by the water.
static inline float3 rareRoom(float3 R, float3 L, float sun) {
  float3 sky = mix(float3(.62f, .86f, 1.10f), float3(.10f, .26f, .62f),
                   smoothstep(.05f, .85f, R.y));
  float3 low = mix(float3(.30f, .27f, .20f), float3(.035f, .05f, .07f),
                   smoothstep(0.f, -.75f, R.y));
  float3 room = mix(low, sky, smoothstep(-.05f, .06f, R.y));
  float rim = (R.y - .10f) / .10f;
  room += float3(1.25f, 1.12f, .92f) * exp2(-rim * rim);
  // Two broad soft lights give the form its long highlights.
  float key = saturate(dot(R, L)),
        fill = saturate(dot(R, normalize(float3(-.75f, .55f, .60f))));
  room += float3(1.f, .93f, .80f) *
          (2.6f * pow(key, 42.f) + .55f * pow(key, 7.f)) * (.35f + .65f * sun);
  room += float3(.70f, .86f, 1.f) * .85f * pow(fill, 16.f);
  return room;
}

static float3 rareSurface(float3 c, float3 p, float3 n, float2 uv, float3 eye,
                          float sun, float clock, float along) {
  float3 V = normalize(eye - p);
  float3 L = normalize(float3(1.62f, 1.f, .43f));
  float facing = saturate(dot(n, V)), graze = 1.f - facing;
  float t = clock - 1.f;
  float front = t < 0.f ? -9.f : rareFront(t);
  float h = along - .035f * n.y; // wraps round the form
  float behind = rareBehind(along, n, clock);
  float since = max(0.f, front - h);          // how far the light has gone on
  float fade = smoothstep(.28f, .56f, since); // the reflection settles

  float high = max(c.r, max(c.g, c.b)), low = min(c.r, min(c.g, c.b));
  float vivid = saturate((high - low) / max(.05f, high) * 1.5f);
  float3 tint = c / max(.10f, high);
  // Metal: the paint colours the mirror. Pale parts turn to pearl instead.
  float3 R = reflect(-V, n);
  float3 room = rareRoom(R, L, sun);
  float fres = pow(graze, 5.f);
  float3 metal =
      mix(tint * tint, float3(1), fres * .8f) * room * (.30f + .85f * high) +
      c * .20f;
  float3 film = rareFilm(1.35f * facing + .55f * h + .18f * n.y);
  float3 pearl =
      c * (.62f + .20f * room) + (film - .35f) * .20f + room * fres * .5f;
  float coat = behind * mix(1.f, .60f, fade);
  c = mix(c, mix(pearl, metal, vivid), coat * mix(.80f, .90f, vivid));
  // The oil film at the edges stays for the whole fight.
  c += film * film * (.10f + .75f * graze * graze) * behind *
       mix(1.f, .42f, fade) * (.30f + .70f * high);

  // Flakes ride on the skin and flash as it turns.
  float2 q = uv * 130.f;
  float width = max(length(dfdx(q)), length(dfdy(q)));
  float clear = 1.f - smoothstep(.30f, .75f, width);
  if (clear > 0.f && behind > 0.f) {
    float3 r = rareFlake(floor(q));
    float3 H = normalize(V + L);
    float spark = pow(saturate(dot(normalize(n + (r - .5f) * 1.1f), H)), 90.f);
    float2 d = fract(q) - .5f - (r.xy - .5f) * .4f;
    c += mix(float3(1), rareFilm(r.x + facing), .45f) * spark *
         (1.f - smoothstep(.14f, .36f, length(d))) * clear * step(.50f, r.z) *
         .9f * behind * fade;
  }
  if (t >= 0.f && t < rareSweep + .7f) {
    // One band of holographic foil rides behind the light, its colours in
    // order across it. Only the highlight travels over the underlying pigment.
    float band = behind * (1.f - smoothstep(.28f, .46f, since));
    float3 foil = rareFilm(since * 3.4f + .45f * facing + .25f * n.y);
    foil = foil * foil * (3.f - 2.f * foil);
    c = mix(c, foil * (.50f + .60f * facing + .35f * high) + .12f * room,
            .92f * band);
    // The light itself, a clean edge with a soft glow either side.
    float x = (h - front) / .012f, y = (h - front) / .05f;
    c += float3(1.f, .97f, .90f) * 1.5f * exp2(-x * x) +
         float3(1.f, .86f, .74f) * .14f * exp2(-y * y);
  }
  // A slower glint passes now and then for the rest of the fight.
  if (t > 6.f) {
    float y =
        (h - mix(-.3f, 1.4f, saturate(fract((t - 6.f) / 8.f) * 6.f))) / .05f;
    c += (rareFilm(h * 2.f + facing) * .45f + .25f) * exp2(-y * y) *
         (.45f + .55f * graze);
  }
  return c;
}

// The body throws split light on everything around it. `at` is where it stands
// and its size, `glow` how strongly it throws. Red, green and blue bend by
// different amounts, so every bright line has coloured edges.
static float rareNet(float2 q, float time) {
  float a = sin(q.x + 1.5f * sin(q.y * 1.15f + time * .9f)) +
            sin(q.y * 1.2f + 1.5f * sin(q.x * .85f - time * .7f));
  float b = sin(q.x * 1.7f - q.y * .6f + 1.2f * sin(q.y * 1.4f - time * 1.1f)) +
            sin(q.y * 1.9f + 1.1f * sin(q.x * 1.3f + time * .8f));
  return pow(saturate(1.f - .55f * abs(a)), 7.f) +
         .7f * pow(saturate(1.f - .55f * abs(b)), 9.f);
}
static float rareSpoke(float a, float time) {
  float u = .5f + .5f * cos(a * 7.f + .9f * sin(a * 3.f) + time * .35f),
        v = .5f + .5f * cos(a * 11.f - 1.3f * sin(a * 2.f) - time * .27f);
  return pow(u, 16.f) + .8f * pow(v, 22.f);
}
static float3 rareCast(float3 c, float3 p, float3 n, float3 at, float glow,
                       float time, float3 eye) {
  float2 d = p.xz - at.xy;
  float r = length(d) / max(.5f, at.z);
  float near = exp2(-.42f * r * r) * glow * (.30f + .70f * saturate(n.y + .3f));
  near *= 1.f - smoothstep(1.0f, 2.05f, r);
  if (near < .004f)
    return c;
  float2 q = d * 2.1f + float2(p.y * 1.3f, -p.y * .9f);
  float3 net = float3(rareNet(q * .955f, time), rareNet(q, time),
                      rareNet(q * 1.05f, time));
  float a = atan2(d.y, d.x);
  float3 spoke = float3(rareSpoke(a - .050f, time), rareSpoke(a, time),
                        rareSpoke(a + .050f, time)) *
                 smoothstep(.25f, 1.0f, r);
  float3 hue = rareFilm(r * .55f - time * .13f);
  float3 light = net * (.25f + .95f * hue) * .40f * smoothstep(.05f, .6f, r) +
                 spoke * spoke * .36f + hue * hue * .08f;
  // On the level it mirrors: a broken column of colour that runs to the eye.
  float2 way = normalize(eye.xz - at.xy);
  float along = dot(d, way), across = dot(d, float2(-way.y, way.x));
  float w = across + .10f * sin(along * 9.f - time * 2.6f) +
            .05f * sin(along * 21.f + time * 3.4f);
  float column = exp2(-2.6f * w * w) * smoothstep(-.2f, .5f, along) *
                 exp2(-.35f * max(0.f, along)) * saturate(n.y);
  light += rareFilm(.55f + w * .55f + along * .10f) * column *
           (.55f + .45f * sin(along * 15.f - time * 2.f + 3.f * across)) * .38f;
  // Pale foam and sand have little room left: colour them rather than bleach
  // them.
  light *= near;
  float3 tint = light / max(.25f, max(light.r, max(light.g, light.b)));
  c *= mix(float3(1), .45f + .55f * tint,
           saturate(1.1f * max(light.r, max(light.g, light.b))) *
               saturate(1.6f * min(c.r, min(c.g, c.b))));
  return c + light * (1.f - .55f * saturate(c));
}

// The hush: everything but the battler sinks into shadow, most at a distance.
static inline float3 rareHush(float3 c, float3 p, float3 at, float dark,
                              float flash) {
  float r = length(p.xz - at.xy);
  c *= mix(float3(1),
           mix(float3(.30f, .36f, .52f), float3(.07f, .10f, .20f),
               smoothstep(.8f, 6.f, r)),
           dark);
  return c * (1.f + 0.65f * flash * exp2(-.10f * r * r)) +
         float3(1.f, .93f, .86f) * .05f * flash * exp2(-.16f * r * r);
}

// Foam and rings where a big swimmer breaks the surface. `body` holds its place
// and the way it faces, `power` its strength, `burst` the first surge.
static inline float foamNoise(float2 p) {
  float2 i = floor(p), f = p - i;
  f = f * f * (3.f - 2.f * f);
  return mix(
      mix(rareFlake(i).x, rareFlake(i + float2(1, 0)).x, f.x),
      mix(rareFlake(i + float2(0, 1)).x, rareFlake(i + float2(1, 1)).x, f.x),
      f.y);
}
static float3 breachFoam(float3 c, float3 p, float4 body, float power,
                         float burst, float time) {
  float2 d = p.xz - body.xy;
  float back = clamp(dot(d, -body.zw), 0.f, .85f);
  float r = length(d + body.zw * back);
  if (r > 3.6f)
    return c;
  float2 q = p.xz * 2.6f, w = float2(foamNoise(q + time * .30f),
                                     foamNoise(q.yx + 7.3f - time * .26f));
  float n = foamNoise(q * 1.5f + w * 2.2f),
        fine = foamNoise(q * 4.6f + w * 3.f);
  float lace = 1.f - abs(2.f * n - 1.f);
  float edge = .62f + .26f * w.x + 1.05f * burst;
  float cover = smoothstep(edge + .60f, edge - .55f, r);
  float churn = smoothstep(1.04f - .66f * cover, 1.20f - .50f * cover,
                           .72f * lace + .42f * fine) *
                step(.001f, cover);
  float rings = 0.f;
  for (int i = 0; i < 3; ++i) {
    float u = fract(time * .33f + float(i) / 3.f);
    float x = (r + .10f * (w.y - .5f) - .55f - 2.2f * u) / (.028f + .06f * u);
    rings += exp2(-x * x) * (1.f - u) * (1.f - u);
  }
  c = mix(c, float3(.86f, .94f, .96f), saturate(churn * .90f) * power);
  return c + float3(.20f, .30f, .30f) * rings * power * (.4f + .6f * fine);
}

// A body below the surface: its colour sinks into the sea's, and foam on the
// surface covers it as it does the bed.
static float3 breachWater(float3 c, float3 p, float3 V, float4 body,
                          float4 tide, float level, float time) {
  float path = (level - p.y) / max(V.y, .15f);
  c *= mix(float3(1), float3(.42f, .90f, .88f), 1.f - exp(-3.2f * path));
  c = mix(c, float3(.10f, .50f, .52f), 1.f - exp(-1.25f * path));
  float3 top = p + V * path;
  // Foam lies on the water, so it only gathers where the skin goes under.
  c = mix(c, breachFoam(c, top, body, tide.y, tide.z, time),
          max(.10f, exp(-16.f * path)));
  return tide.w > 0.f ? rareCast(c, top, float3(0, 1, 0), float3(body.xy, 2.2f),
                                 tide.w * .4f, time, p + V)
                      : c;
}

// Decals follow the sphere through the throw. Each coat can specify a
// mirrored dot, a bounded band and up to two strokes printed on its front.
// Keep the dynamic decal lookup out of the large arena fragment. Inlining
// it trips the AGX backend when specializing the shore with supplied paint.
__attribute__((noinline)) static float3
ballPaint(float3 source, float3 p, float yaw, float tilt, int kind,
          constant marks::Sheet *sheet) {
  if (kind < 1 || kind > 3)
    return source;
  if (!sheet || sheet->coats[kind - 1].base.w == 0.f) {
    // Jewel enamels distinguish the items even with a monochrome base mesh.
    return kind == 1   ? float3(.085f, .28f, .33f)
           : kind == 2 ? float3(.62f, .28f, .045f)
                       : float3(.225f, .12f, .4f);
  }
  constant marks::Coat &coat = sheet->coats[kind - 1];
  float3 face = float3(sin(yaw) * cos(tilt), -sin(tilt), cos(yaw) * cos(tilt)),
         side = float3(cos(yaw), 0, -sin(yaw));
  float3 q =
      normalize(float3(dot(p, side), dot(p, cross(face, side)), dot(p, face)));
  float x = abs(q.x);
  float3 c = coat.base.xyz;
  if (coat.normal.w > coat.spot.w) {
    float3 axis = coat.normal.xyz;
    axis.x = q.x < 0.f ? -axis.x : axis.x;
    c = mix(c, coat.spot.xyz,
            smoothstep(coat.spot.w, coat.normal.w, dot(q, normalize(axis))));
  }
  float4 limits = coat.limits;
  if (limits.x < limits.y) {
    float coverage =
        smoothstep(limits.x, limits.y, x) * smoothstep(limits.z, limits.w, x);
    if (coat.start.x < coat.start.y)
      coverage *= smoothstep(coat.start.x, coat.start.y, q.y);
    c = mix(c, coat.stripe.w > 0.f ? coat.stripe.xyz : source, coverage);
  }
  float aa = coat.pigment.w;
  if (aa > 0.f && q.z > 0.f) {
    float2 v = float2(x, q.y - coat.print.x);
    float2 box = abs(v - coat.box.xy) - coat.box.zw;
    float4 line = coat.stroke;
    float d = max(abs(v.y - (line.x + v.x * line.y)) * line.z - line.w,
                  v.x - coat.print.y);
    c = mix(c, coat.pigment.xyz,
            1.f - smoothstep(-aa, aa, min(max(box.x, box.y), d)));
  }
  return c;
}
