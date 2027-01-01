// Beaches, seas, lakes and rivers of the walkable maps, materials 48 (sea) and
// 49 (fresh water). Field.metal, shadeShore. Sand, ripples, waves and foam are
// shared with the battle beach through MeadowNature.h.
//
// ios/Tools/shoreline.mjs lays one sheet at the height of the water. Dry sand
// belongs to the same sheet, so nothing meets at the waterline. The bed is
// worked out here, where the bent ray would reach it.
//   normal.xz / normal.y  sea: points away from the beach, as long as the water
//                         is open. Fresh water: the way a river runs, in tiles
//                         a beat; nothing on a lake
//   uv.x  distance out from the waterline, in tiles     uv.y  depth
//   lap   foam round whatever stands in the water; on dry sand, how trodden it is
//   colour  sand or bank
#include "MeadowNature.h"
using namespace outdoors;

static inline float mapRun(float2 p, float t, thread float &fresh) {
    float lobe = softNoise(p*.42f+2.7f)+.35f*softNoise(p*1.25f+9.2f);
    float beat = t*.16f+.55f*lobe+.30f, n = floor(beat), f = beat-n;
    float power = .30f+.70f*softNoise(p*.26f+n*5.3f);
    float rise = smoothstep(0.f,.30f,f)*(1.f-smoothstep(.34f,1.f,f));
    fresh = smoothstep(0.f,.16f,f)*(1.f-smoothstep(.28f,.62f,f));
    return .02f+.17f*power*rise+.05f*(softNoise(p*2.1f)-.5f);
}
//   cloud the sun that a drifting cloud leaves, the same as on the land beside
//   it wake  slope of the ripples round whoever stands or swims here, and their
//   foam
float3 mapWater(bool pond, float3 p, float3 n, float3 pigment, float2 uv,
                float lap, float3 wake, float3 eye, float t, float2 home,
                constant float4x4 &sunView, constant float4 *contacts,
                float cloud, texture2d<half> tile, depth2d<float> shadows) {
  float3 to = eye - p;
  float range = length(to);
  float3 V = to / range;
  float s = uv.x, depth = uv.y;
  // Patterns are laid out on the whole land, not on the map one stands in.
  float2 ground = p.xz + home;
  float2 seaward = n.xz / max(n.y, .2f), flow = pond ? seaward : float2(0);
  if (pond)
    seaward = 0.f;
  float open = saturate(length(seaward));
  float fresh = 0.f;
  // Waves run up, foam and wet sand end 1.6 tiles out. Nothing of them is
  // worked out beyond.
  bool near = s < 1.6f;
  float reach = pond   ? .3f
                : near ? mapRun(ground, t, fresh) * (.35f + .65f * open)
                       : .1f;
  float inside = s + reach, cover = smoothstep(0.f, .05f, inside);
  float foot = range * .00075f / max(V.y, .15f);

  float film = max(depth, .045f * saturate(inside * 1.4f));
  float lift = .66f * (1.f - exp(-film / .95f));
  float2 at = ground - V.xz / max(V.y, .3f) * lift * cover;
  float swing = dot(at - ground, seaward);
  SeaPoint k;
  if (cover > 0.f) {
    float2 drift = 0.f;
    if (dot(flow, flow) > .001f)
      drift = -flow * (fract(t * .23f + softNoise(ground * .31f)) - .5f) * 2.2f;
    k = seaSkin(ground + drift, V, range, film, s, seaward, t, tile);
    if (pond) {
      k.w.height = 0.f;
      k.w.breaking = 0.f;
      if (dot(flow, flow) > .001f) {
        // The current carries the ripples along. Two layers take turns,
        // so neither is ever seen to jump back.
        float f = fract(t * .23f + softNoise(ground * .31f)),
              turn = abs(2.f * f - 1.f);
        float2 other = ground - flow * (fract(f + .5f) - .5f) * 2.2f;
        float2 a2 = float2(tile.sample(tiling, other * .155f).rg) - .5f,
               b2 = float2(tile.sample(tiling, other.yx * .37f).gr) - .5f;
        k.chop = mix(k.chop,
                     (a2 * 1.2f + b2 * .95f) *
                         mix(.30f, 1.f, smoothstep(.02f, .55f, film)),
                     turn) *
                 1.25f;
        k.q = ground;
      }
      k.slope = k.chop * .46f;
      k.s = .7f; // no road of glitter on a pond
    } else {
      float calm = open * smoothstep(5.6f, 3.0f, s);
      k.w.height *= calm;
      k.slope = mix(k.chop * .62f, k.slope, calm);
      k.w.breaking *= .78f * open * open;
      // Out at sea two long swells cross. They run on over every map.
      float off =
          smoothstep(4.f, 9.f, s) * (1.f - smoothstep(38.f, 70.f, range));
      if (off > 0.f) {
        const float2 one = float2(.83f, .56f), two = float2(-.42f, .91f);
        float a = cos(dot(ground, one) * 1.05f + t * .80f + 2.6f * k.broad),
              b = cos(dot(ground, two) * 1.72f + t * 1.05f - 1.9f * k.broad);
        float2 roll = (one * a * .11f + two * b * .075f) * off;
        k.slope += roll;
        k.chop += roll * 1.3f;
      }
    }
    k.slope += wake.xy;
    k.chop += wake.xy;
    float2 bend = -k.slope * min(film, .8f) * .42f;
    at += bend;
    swing += dot(bend, seaward);
  }
  float sun = sunlight(p, float3(0, 1, 0), sunView, shadows) * cloud;
  float contact = standing(p.xz, contacts);

  float3 c = 0.f;
  if (depth < 2.9f || cover < 1.f) {
    float here = min(s + swing, s + .4f);
    float wetBed = smoothstep(-.4f, .8f, here),
          fine = 1.f - smoothstep(.05f, .13f, foot);
    float3 relief = float3(0, 0, 1);
    // On dry sand `lap` tells where feet and houses keep the wind from drawing
    // ripples.
    float still = 1.f - saturate(lap * 1.15f);
    float strength =
        fine * open *
        (here < -.4f
             ? still * smoothstep(-.8f, -1.9f, here) *
                   smoothstep(.40f, .72f,
                              softNoise(at * float2(.23f, .31f) + 2.6f)) *
                   (.35f + .65f * softNoise(at * 1.3f + 9.f)) * .62f
             : (.25f + .6f * ripplePatch(at * .8f + 3.f)) *
                   smoothstep(.15f, .8f, here));
    if (pond)
      strength = 0.f;
    if (strength > .02f) {
      relief =
          rippleRelief(at, here, seaward, mix(7.6f, 4.6f, step(-.4f, here)),
                       mix(.0100f, .012f, wetBed) * strength);
      relief.z = mix(1.f, relief.z, strength);
    }
    if (!pond && here < -.8f) {
      // Wind leaves low mounds and hollows in dry sand.
      float2 q = at * float2(.62f, .95f);
      float h = softNoise(q);
      relief.xy += float2(softNoise(q + float2(.12f, 0)) - h,
                          softNoise(q + float2(0, .12f)) - h) *
                   open * smoothstep(-.8f, -2.f, here) * 1.1f;
    }
    float3 m = normalize(float3(-relief.x, 1.f, -relief.y));
    float tone = .6f * softNoise(at * float2(.36f, .52f) + 4.f) +
                 .4f * softNoise(at * float2(1.05f, 1.5f));
    float grain = softNoise(at * 83.f) - .5f;
    float3 sand =
        pigment * (1.f + .16f * (tone - .5f) +
                   .045f * grain * (1.f - smoothstep(9.f, 20.f, range)));
    float wet =
        smoothstep(-.80f, -.40f, s + .20f * (softNoise(ground * 1.7f) - .5f)) *
        (1.f - smoothstep(.1f, .9f, here));
    // Broad pale crowns and faint hollows keep a wide beach from going blank.
    if (!pond)
      sand *= 1.f +
              .20f *
                  (smoothstep(.30f, .72f, softNoise(at * .19f + 21.f)) - .5f) *
                  smoothstep(-.6f, -1.8f, here);
    float3 washed =
        pond ? mix(float3(.40f, .31f, .16f), float3(.52f, .44f, .24f), tone)
             : float3(.86f, .77f, .56f) * (1.f + .14f * (tone - .5f));
    sand = mix(pond ? sand : dampSand(sand, at, here - .1f), washed,
               smoothstep(-.1f, pond ? .2f : .9f, here));
    if (!pond)
      sand *= mix(float3(1.f), float3(.72f, .64f, .57f), wet);
    // Weed grows in beds where the water is about knee deep.
    float weed =
        here > .3f
            ? smoothstep(.50f, .66f,
                         .62f * softNoise(at * (pond ? 1.1f : .50f) + 21.f) +
                             .38f * softNoise(at * 3.9f + 4.f)) *
                  smoothstep(.25f, 1.2f, here)
            : 0.f;
    sand = mix(sand,
               (pond ? float3(.11f, .20f, .05f) : float3(.15f, .27f, .15f)) *
                   (.75f + .7f * softNoise(at * 9.f)),
               weed * (pond ? .85f : .70f));
    float grit = 1.f, drift = softNoise(at * float2(.55f, 1.1f) + 13.f) * .7f +
                              softNoise(at * 2.3f) * .3f;
    float crowd =
        smoothstep(.46f, .76f, drift) * smoothstep(-.6f, .5f, here) * .5f +
        .05f * smoothstep(-.8f, 0.f, here);
    if (pond)
      crowd = .14f + .42f * smoothstep(.35f, .7f, drift);
    crowd *= fine;
    float4 big = 0.f, small = 0.f;
    if (crowd > .012f)
      big = stones(at, pond ? 2.9f : 5.2f, crowd * .7f, sun, foot, grit),
      small = stones(at + 3.7f, pond ? 6.5f : 11.f, crowd, sun, foot, grit);
    c = groundLight(sand * grit, m, sun, contact) *
        mix(1.f, relief.z, .35f + .65f * sun);
    float shiny = mix(.72f, 1.f, smoothstep(.2f, .5f, here));
    c = mix(c, small.rgb * shiny, small.a);
    c = mix(c, big.rgb * shiny, big.a);
    if (!pond && cover < 1.f) {
      // The film left behind mirrors the sky until it sinks in.
      float shine =
          wet * smoothstep(-.34f, .0f, inside) * (.45f + .55f * fresh);
      float3 R = reflect(-V, normalize(m + float3(.05f * (tone - .5f), 0, 0)));
      float f = .04f + .66f * pow(1.f - saturate(V.y), 2.6f);
      c = mix(c,
              skyGradient(R) * mix(float3(.45f, .62f, .80f), float3(1.f), sun),
              saturate(shine * f + .30f * wet * f));
    }
    // The bed is out of sight before it is no longer worked out.
    c *= mix(1.f, 1.f - smoothstep(1.7f, 2.9f, depth), cover);
  }
  if (cover > 0.f) {
    float gather = depth > 2.9f
                       ? 0.f
                       : smoothstep(.02f, .20f, film) * exp2(-.9f * film) *
                             sun * (1.f - smoothstep(.06f, .2f, foot)) *
                             (pond ? .30f : 1.f);
    float3 under = c;
    if (gather > .02f) {
      float2 floorAt = at + .10f * k.chop;
      // Fine meshes that brighten and fade in slow patches.
      float net = causticNet(floorAt * 2.7f, t * .9f + .7f),
            wide = softNoise(floorAt * .9f + t * .10f);
      under *=
          1.f + gather * (1.05f * net * smoothstep(.22f, .80f, wide) - .07f);
    }
    // Each map has its own bed. Once it is out of sight, all of them share
    // one depth, so no straight edge shows where two of them meet.
    if (!pond)
      film = mix(film, 3.15f + .9f * (k.broad - .5f),
                 smoothstep(1.9f, 2.9f, film) * smoothstep(4.f, 8.f, s));
    // In a shadow the foam round a rock thins out instead of turning to paint.
    float3 sea = seaSurface(
        k, V, range, film, under,
        max(s > -.4f ? lap * mix(.52f, 1.f, sun) : 0.f, wake.z), sun, t, tile);
    // Over the shafts one can dive into, the light gives out.
    sea *= mix(float3(1.f), float3(.30f, .42f, .62f),
               smoothstep(4.f, 6.6f, depth));
    if (pond) {
      // Fresh water is greener at the edge and deep blue-green in the
      // middle, and a bank shades its own foot.
      sea *= mix(float3(1.f, .93f, .80f), float3(.80f, .84f, .92f),
                 smoothstep(.15f, 1.9f, film));
      sea *= mix(.66f, 1.f, smoothstep(0.f, .30f, s));
      float race = length(flow) * lap;
      if (race > .01f) {
        float body, foam = laceFoam(ground - flow * t * .05f, .5f * race, t,
                                    .04f, tile, body);
        sea = mix(sea, float3(.92f, 1.f, 1.f) * mix(.6f, 1.f, sun), foam * .8f);
      }
    } else if (near) {
      // The rolled lip, wide on some stretches and gone on others, the lace
      // it drags back, and a torn older line farther out.
      float along = softNoise(ground * 1.1f + t * .05f),
            width = mix(.016f, .060f, along * along);
      float gap = smoothstep(.22f, .46f,
                             .7f * along + .3f * softNoise(ground * 3.7f) +
                                 .25f * fresh);
      float edge = bump((inside - .03f - .5f * width) / width) *
                   (.60f + .28f * fresh) * gap;
      float trail = smoothstep(.03f, .12f, inside) *
                    exp2(-2.8f * max(inside, 0.f)) * (.40f + .34f * fresh) *
                    smoothstep(1.1f, 0.f, s);
      float old =
          .50f *
          bump((s - .42f - .30f * (softNoise(ground * .9f - t * .06f) - .5f)) /
               .09f) *
          smoothstep(.45f, .70f, softNoise(ground * 1.4f + 23.f + t * .04f));
      float froth = max(max(edge, trail), old) * (.45f + .55f * open) *
                    mix(.75f, 1.f, sun),
            body = 0.f;
      float foam =
          froth > .04f ? laceFoam(ground, froth, t, .07f, tile, body) : 0.f;
      float3 white =
          mix(float3(.76f, .90f, .93f), float3(1.12f, 1.11f, 1.05f), body);
      sea = mix(sea, white * mix(float3(.52f, .64f, .74f), float3(1.f), sun),
                foam * .88f);
      c *= 1.f - .10f * smoothstep(-.06f, .012f, inside);
    }
    c = mix(c, sea, cover);
  }
  return c;
}
