#include "Mesh.h"
using namespace metal;

struct FlightLens {
  float4x4 clip;
  float4 eye, forward, right, up, sun, seat, course, route, inlet;
};
struct FlightScreen {
  float4 position [[position]];
  float3 ray;
  float3 slope;
};
struct FlightOut {
  float4 position [[position]];
  float3 p, n;
  float2 uv;
};

static float flHash(float2 p) {
  float3 q = fract(p.xyx * float3(.1031, .1030, .0973));
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}
static float flNoise(float2 p) {
  float2 a = floor(p), b = fract(p);
  b = b * b * (3 - 2 * b);
  return mix(mix(flHash(a), flHash(a + float2(1, 0)), b.x),
             mix(flHash(a + float2(0, 1)), flHash(a + 1), b.x), b.y);
}
static float2 flGrid(uint id, uint width) {
  uint cell = id / 6, i = id % 6;
  return float2(cell % width, cell / width) +
         float2(i == 1 || i == 4 || i == 5, i == 2 || i == 3 || i == 5);
}

// Slow rolling cloud banks and a trade-wind sky sample this volume in
// world space. Cell corners wrap at each octave so no seam can cross a ray.
static float flLattice(float3 a, float cells) {
  float3 q =
      fract((a - floor(a / cells) * cells) * float3(.1031, .11369, .13787));
  q += dot(q, q.yxz + 19.19);
  return fract((q.x + q.y) * q.z);
}
static float flWeatherNoise(float3 p, float cells) {
  float3 a = floor(p * cells);
  float3 q = fract(p * cells);
  q = q * q * (3 - 2 * q);
  float4 h = mix(
      float4(flLattice(a, cells), flLattice(a + float3(0, 1, 0), cells),
             flLattice(a + float3(0, 0, 1), cells),
             flLattice(a + float3(0, 1, 1), cells)),
      float4(flLattice(a + float3(1, 0, 0), cells),
             flLattice(a + float3(1, 1, 0), cells),
             flLattice(a + float3(1, 0, 1), cells), flLattice(a + 1, cells)),
      q.x);
  return mix(mix(h.x, h.y, q.y), mix(h.z, h.w, q.y), q.z);
}
kernel void flightWeather(uint3 id [[thread_position_in_grid]],
                          texture3d<half, access::write> volume
                          [[texture(0)]]) {
  float3 uvw = (float3(id) + .5) / 64.f;
  float a = flWeatherNoise(uvw, 4);
  float b = flWeatherNoise(uvw + .27, 8);
  float c = flWeatherNoise(uvw - .38, 16);
  float d = flWeatherNoise(uvw + .44, 32);
  volume.write(half4(half(.48 * a + .28 * b + .16 * c + .08 * d),
                     half(.59 * b + .29 * c + .12 * d), half(c), half(d)),
               id);
}
static float4 flCurl(texture3d<half> volume, float3 p) {
  constexpr sampler s(coord::normalized, address::repeat, filter::linear);
  return float4(volume.sample(s, p, level(0)));
}
static float3 flAir(float3 ray, float3 sun) {
  float a = saturate(dot(ray, sun));
  float3 amber = float3(1, .61, .24);
  float3 haze =
      mix(float3(.327, .689, .901), float3(1, .713, .42), .52 * powr(a, 6.f));
  float3 blue = mix(float3(.021, .37, .78), float3(.009, .095, .395),
                    saturate(ray.y * 1.26));
  float3 air = mix(haze, blue, smoothstep(-.057f, .323f, ray.y));
  return air + amber * (.35 * powr(a, 17.f) + .78 * powr(a, 128.f)) +
         float3(1, .96, .81) * smoothstep(.9985f, .9992f, a);
}
static float3 flSky(float3 ray, constant FlightLens &f,
                    texture3d<half> volume) {
  float sun = saturate(dot(ray, f.sun.xyz));
  float3 sky = flAir(ray, f.sun.xyz);
  float2 p = ray.xz / max(.063f, ray.y + .037f);
  float2 wind = f.eye.xz - f.eye.w * float2(.028, .0065);
  float4 curl = flCurl(volume, float3(p * .072 + wind * .00055, .18));
  float4 haze =
      flCurl(volume,
             float3((p + curl.rg * .65) * float2(.14, .29) + wind * .002, .23));
  float icing = smoothstep(.53f, .76f, .70 * curl.x + .30 * haze.x) *
                (.68 + .32 * haze.y) * smoothstep(.032f, .24f, ray.y);
  float rampart =
      smoothstep(.46f, .52f, curl.x + .29 * (haze.x - .5) - ray.y * 1.35) *
      smoothstep(.015f, .067f, ray.y) * (1 - smoothstep(.23f, .38f, ray.y));
  float3 milk =
      mix(float3(.70, .88, 1.04), float3(1.31, 1.05, .77), powr(sun, 5.f));
  return mix(sky, milk, saturate(.62 * icing + .84 * rampart));
}
static float3 flFog(float3 color, float3 p, constant FlightLens &f) {
  float3 d = p - f.eye.xyz;
  float fog = 1 - exp(-max(0.f, length(d) - 28) * .0021);
  float3 ray = normalize(d);
  return mix(color, flAir(ray, f.sun.xyz) * float3(.82, .9, .98), fog);
}

static float flSegment(float2 p, float2 a, float2 b) {
  float2 v = b - a;
  return length(p - a - v * saturate(dot(p - a, v) / max(.001f, dot(v, v))));
}

// The chart supplies the silhouette and the town centres. Irregular
// shorelines, raised ridges and coves are continuous across chart cells.
static float2 flMap(float2 x, texture2d<float> chart, constant FlightLens &f) {
  constexpr sampler s(coord::normalized, address::clamp_to_edge,
                      filter::linear);
  float2 uv = x / 32;
  float2 bend = float2(flNoise(x * .017), flNoise(x * .027 + 3.2)) - .5;
  uv += .44 * bend + .072 * float2(sin(uv.y * 5.2 + uv.x * 1.7),
                                   cos(uv.x * 4.6 - uv.y * 2.3));
  float2 cell = chart.sample(s, (uv + 1.5) / float2(30, 17), level(0)).rg;
  float shelf = smoothstep(.43f, .86f, flNoise(x * .039 + bend * .77));
  float edge =
      smoothstep(.025f, .14f, cell.x) * (1 - smoothstep(.33f, .48f, cell.x));
  cell.x += (.42 * shelf * shelf - .062) * edge;
  float channel = min(flSegment(x, f.route.xy, f.inlet.xy),
                      flSegment(x, f.inlet.xy, f.inlet.zw));
  cell.x *= smoothstep(9.f, 22.f, channel);
  return cell;
}
static float3 flRelief(float2 x, texture2d<float> chart,
                       constant FlightLens &f) {
  float2 field = flMap(x, chart, f);
  float swell = flNoise(x * .024);
  float rib = abs(2 * flNoise(x * .047 + .7 * swell) - 1);
  float rock = flNoise(x * .126 + rib * .45);
  float ridges = (1 - rib) * (.52 + rock * .48);
  float ground = (field.x - .43) * 11 + 1.4 * (rock - .5);
  ground += smoothstep(.31f, .88f, field.x) * (3 + 6 * swell) *
            (1.68 * ridges + .46 * (swell - .5) - .62);
  float terrace = 1.73 + .32 * swell + .14 * rock;
  ground =
      mix(ground, terrace,
          smoothstep(.34f, .67f, field.y) * smoothstep(.44f, .76f, field.x));
  return float3(ground, field);
}
static float flShade(float2 p, float t) {
  float2 curl = p * .014 - t * float2(.00052, .00016);
  float rough = .76 * flNoise(curl) + .24 * flNoise(curl * 2.81);
  return .61 + .39 * smoothstep(.31f, .59f, rough);
}
vertex FlightScreen flightHorizon(uint id [[vertex_id]],
                                  constant FlightLens &f [[buffer(0)]]) {
  if (id >= 3) {
    // A dense moving wave mesh close to the lens, increasingly
    // coarse offshore. Sample at fixed world positions as we pass.
    float2 g = flGrid(id - 3, 96) / 48 - 1;
    float2 x = f.eye.xz + g * (17 + 680 * g * g * g * g);
    float t = f.eye.w;
    float a = dot(x, float2(.96, .57)) + t * .092;
    float b = dot(x, float2(-1.64, 1.82)) - t * .126;
    float fade = 1 - smoothstep(12.f, 48.f, length(x - f.eye.xz));
    float h = fade * (.119 * sin(a) + .052 * sin(b));
    float2 slope = fade * (.119 * cos(a) * float2(.96, .57) +
                           .052 * cos(b) * float2(-1.64, 1.82));
    float3 q = float3(x.x, h, x.y);
    return {f.clip * float4(q, 1), q - f.eye.xyz, float3(slope, 1)};
  }
  float2 p = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
  return {float4(p, 1, 1), f.forward.xyz + p.x * f.right.xyz + p.y * f.up.xyz,
          float3(0)};
}
fragment half4 flightOcean(FlightScreen in [[stage_in]],
                           constant FlightLens &f [[buffer(0)]],
                           texture2d<float> chart [[texture(0)]],
                           texture3d<half> weather [[texture(2)]]) {
  float3 ray = normalize(in.ray), sun = f.sun.xyz;
  if (in.slope.z < .5)
    return half4(half3(flSky(ray, f, weather)), 1);
  float range = length(in.ray);
  float2 x = f.eye.xz + in.ray.xz;
  float t = f.eye.w;
  float coast = flMap(x, chart, f).x;
  float2 p = float2(x.x * .96 - x.y * .29, x.y * .96 + x.x * .29);
  float4 swell =
      flCurl(weather,
             float3(p * float2(.016, .041) + float2(.052, 0), .4 + .0009 * t));
  float4 chop =
      flCurl(weather, float3(p * float2(.137, .316) + float2(-.0019, .0032) * t,
                             .16 + .12 * swell.x));
  float4 reef =
      flCurl(weather, float3(p * float2(.031, .037) + .13 * swell.xy, .58));
  float shore = smoothstep(.035f, .46f, coast + .15 * (swell.x - .5));
  float shoal = smoothstep(.26f, .49f, coast + .042 * (reef.y - .45));
  float2 grad = (.36 * swell.xy + .34 * chop.xy - .35) * float2(.64, 1.4) -
                .79 * in.slope.xy;
  float3 n = normalize(float3(grad.x, 1, grad.y));
  float3 reflectRay = reflect(ray, n);
  float spec = saturate(dot(reflectRay, sun));
  float fresnel = .044 + .89 * powr(1 - saturate(dot(n, -ray)), 4.f);
  float3 deep = mix(float3(.002, .059, .194), float3(.005, .211, .4),
                    smoothstep(.16f, .81f, swell.x));
  float3 sea = mix(deep, float3(.009, .57, .62), shore);
  sea = mix(sea, float3(.21, .83, .66), shoal);
  float shoalShadow = smoothstep(.15f, .69f, reef.x + .27 * reef.z);
  sea *= .79 + .29 * swell.r + .24 * chop.g;
  sea *= 1 - shore * .56 * (1 - shoalShadow);
  // Lace over a shallow shelf, anchored to the sea bed.
  float net = abs(.82 * chop.r + .18 * chop.b - .51);
  sea += float3(.21, .32, .27) * (1 - smoothstep(.003f, .030f, net)) * shoal;
  float shade = flShade(x, t);
  sea *= mix(float3(.5, .72, .83), float3(1.08, 1, 1),
             saturate((shade - .6) * 2.5));
  float3 sky = flAir(reflectRay, sun);
  sea = mix(sea, sky, fresnel * .76);
  float glare = .22 * powr(spec, 36.f) + 1.4 * powr(spec, 480.f);
  float sparkle = 2.5 * smoothstep(.64f, .89f, chop.w) * powr(spec, 85.f);
  sea += float3(1, .87, .55) * (glare + sparkle) * shade;
  float edge = coast - .402 + .034 * sin(93 * coast + .103 * t + 6 * swell.y);
  float breakers =
      smoothstep(-.068f, -.023f, edge + .076 * (chop.x - .54)) *
      (.12 + .88 * smoothstep(.34f, .63f, chop.g + .18 * (reef.x - .5)));
  float crest = smoothstep(.69f, .82f, .43 * swell.y + .57 * chop.b);
  float2 delta = x - f.seat.xz;
  float2 local = float2(dot(delta, float2(f.course.y, -f.course.x)),
                        dot(delta, f.course.xy));
  float wake = abs(abs(local.x) - .3 + .216 * local.y + (chop.y - .5) * .43);
  float low = 1 - smoothstep(1.6f, 5.f, f.seat.y);
  float trail = low * (1 - smoothstep(.018f, .62f, wake)) *
                smoothstep(0.f, 1.f, -local.y) *
                (1 - smoothstep(4.f, 14.f, -local.y)) * (.4 + .88 * chop.b);
  sea *= 1 - .55 * low *
                 exp(-dot(local * float2(.98, .36), local * float2(.98, .36)));
  sea = mix(sea, float3(.87, 1, 1),
            saturate(crest * .79 + .91 * breakers + trail));
  float fog = 1 - exp(-max(0.f, range - 13) * .00255);
  return half4(half3(mix(sea, flAir(ray, sun), fog)), 1);
}

// The whole chart shares a two-unit height lattice. Central differences
// give neighbouring triangles the same normal at a common vertex, even
// at the cliff's shoulder. The sea margin is one section (32 units).
static float2 flPoint(uint2 ij) { return float2(ij) * 2.f - 32.f; }
kernel void flightContour(uint2 ij [[thread_position_in_grid]],
                          constant FlightLens &f [[buffer(0)]],
                          texture2d<float> chart [[texture(0)]],
                          texture2d<float, access::write> heights
                          [[texture(1)]]) {
  heights.write(float4(flRelief(flPoint(ij), chart, f), 1), ij);
}
vertex FlightOut flightRelief(uint id [[vertex_id]],
                              constant FlightLens &f [[buffer(0)]],
                              texture2d<float, access::read> heights
                              [[texture(1)]]) {
  uint width = heights.get_width();
  uint2 ij = uint2(id % width, id / width);
  float2 x = flPoint(ij);
  float3 r = heights.read(ij).xyz;
  uint2 edge = uint2(width, heights.get_height()) - 1;
  float dx = heights.read(max(ij, uint2(1, 0)) - uint2(1, 0)).x -
             heights.read(min(edge, ij + uint2(1, 0))).x;
  float dz = heights.read(max(ij, uint2(0, 1)) - uint2(0, 1)).x -
             heights.read(min(edge, ij + uint2(0, 1))).x;
  float3 p = float3(x.x, r.x, x.y);
  return {f.clip * float4(p, 1), p, normalize(float3(dx, 4, dz)), r.yz};
}
// Landmarks and paths share an irregular grid in local map space. Bend the
// lanes in two passes so sites can use the exact inverse, including shadows.
static float flRoadN(float y) {
  return .62 * sin(.77 * y) + .19 * sin(1.59 * y);
}
static float flRoadE(float x) {
  return .49 * sin(.53 * x) + .27 * sin(1.07 * x);
}
static float2 flTown(float2 x) {
  float2 q =
      float2(dot(x, float2(.95, .313)), dot(x, float2(-.313, .95))) / 3.56;
  q.x += flRoadN(q.y);
  q.y += flRoadE(q.x);
  return q;
}
static float2 flWorld(float2 q) {
  q.y -= flRoadE(q.x);
  q.x -= flRoadN(q.y);
  return float2(dot(q, float2(.95, -.313)), dot(q, float2(.313, .95))) *
         (3.56 / 1.000469);
}
static float2 flPlot(float2 x) {
  float2 cell = floor(x);
  return .5 + (float2(flHash(cell), flHash(cell + .157)) - .5) * .294;
}
static float flLot(float2 x) {
  float district = flNoise(floor(x) * .37 + .18);
  return step(.70f - .18f * district, flHash(floor(x) + .61));
}
static float2 flOak(float2 x) {
  float2 cell = floor(x);
  float2 h = float2(flHash(cell + 3.72), flHash(cell + .892));
  return mix(.21 + .54 * h, 1.08 - 1.14 * flPlot(x) + .18 * (h - .5), flLot(x));
}
static float flRoad(float2 lot) {
  float2 arc = abs(fract(lot / 3.f + .5f) - .5f) * 3;
  float seam = min(arc.x * 1.11, arc.y);
  float2 border = abs(fract(lot + .5f) - .5f);
  float spur = min(border.x, border.y);
  float foot = (1 - smoothstep(.012f, .067f, spur)) *
               smoothstep(.18f, .72f, flNoise(lot * .77));
  return max(.66 * foot, 1 - smoothstep(.054f, .127f, seam));
}
// World-space shade from the same plot transforms used for drawing. A
// projected canopy is rounder than a roof and softer along the sun axis.
struct FlightSite {
  float4 house;
  float4 tree;
  float4 plan;  // rotation and footprint radii
  float4 style; // eave height, pitch, wing arrangement, glaze
};
static float3 flCover(float3 p, constant FlightLens &f,
                      const device FlightSite *sites) {
  if (distance_squared(p.xz, f.route.zw) > 73 * 73)
    return float3(0);
  float2 sun = normalize(f.sun.xz);
  int2 start =
      int2(floor(flTown(p.xz + .83 * sun) - .5) - floor(flTown(f.route.zw))) +
      int2(24, 20);
  float cover = 0, walk = 0, bed = 0;
  for (int i = 0; i < 4; i++) {
    int2 at = start + int2(i & 1, i >> 1);
    if (any(at < 0) || any(at >= int2(48, 40)))
      continue;
    FlightSite site = sites[at.y * 48 + at.x];
    if (site.tree.w > .035) {
      float2 offset = (p.xz - site.tree.xz) / site.tree.w;
      float2 from = offset + sun * clamp(.93 + site.tree.y - p.y, .0f, 1.77f);
      from -= sun * dot(from, sun) * .261;
      float canopy = 1 - smoothstep(.69f, 1.4f, length(from));
      float contact = .85 * (1 - smoothstep(.21f, .84f, length(offset)));
      cover = max(cover, .86 * max(contact, canopy));
    }
    if (site.house.w > .035) {
      // A swept rectangle shades the ground. The front steps, path and
      // low hedge are measured from the front door, not the street grid.
      float2 axis = site.plan.xy;
      float2x2 basis = transpose(float2x2(axis, float2(-axis.y, axis.x)));
      float2 d = basis * (p.xz - site.house.xz) / site.house.w;
      float2 dir = basis * sun;
      float2 q =
          abs(d + dir * clamp(-dot(d, dir), 0.f, 1.7f * site.style.x + .38f)) -
          site.plan.zw;
      float roof = 1 - smoothstep(-.06f, .34f, max(q.x, q.y));
      float2 yard = abs(d) - site.plan.zw;
      float contact = 1 - smoothstep(.0f, .27f, max(yard.x, yard.y));
      cover = max(cover, max(.87 * roof, contact));
      if (d.y > 0) {
        float lead = d.y - site.plan.w;
        float path = (1 - smoothstep(.16f, .24f, abs(d.x))) *
                     (1 - smoothstep(.50f, 1.04f, lead));
        walk = max(walk, path);
        float fern = smoothstep(.18f, .33f, abs(d.x)) *
                     (1 - smoothstep(-.07f, .17f, yard.x));
        bed = max(bed, fern * (1 - smoothstep(.16f, .41f, lead)));
      }
    }
  }
  return float3(cover, walk, bed);
}
fragment half4 flightIsland(FlightOut in [[stage_in]],
                            const device FlightSite *sites [[buffer(1)]],
                            constant FlightLens &f [[buffer(0)]],
                            texture3d<half> weather [[texture(2)]]) {
  float3 p = in.p;
  float3 n = normalize(in.n);
  if (p.y < -.04)
    discard_fragment();
  float2 x = p.xz;
  float4 copse = flCurl(weather, float3(x * .062, p.y * .018));
  float4 leaf = flCurl(weather, float3(x * .197, .2 + copse.r * .09));
  float4 petal =
      flCurl(weather, float3(x * .73 + .085 * leaf.xy, .48 + .07 * leaf.w));
  float4 floorNoise = flCurl(weather, float3(x * .036 + .055 * copse.xy, .231));
  float town = smoothstep(.43f, .83f, in.uv.y);
  float2 lot = flTown(x);
  float road = flRoad(lot + (petal.rg - .5) * .061);
  // The sun catches the upper edges of compact crowns. Treat their
  // lower edges and the cliff foot as cool ambient occlusion.
  float clump = .53 * copse.r + .24 * leaf.g + .23 * floorNoise.r;
  float wood =
      smoothstep(.32f, .55f, clump + .17 * in.uv.x - .13) * (1 - town * .94);
  float3 grass =
      mix(float3(.106, .341, .064), float3(.525, .729, .122),
          smoothstep(.21f, .68f, floorNoise.x * .62 + copse.g * .38));
  float3 crown = mix(float3(.008, .094, .064), float3(.047, .274, .112),
                     smoothstep(.29f, .56f, .50 * leaf.r + .50 * copse.y));
  crown = mix(crown, float3(.274, .515, .061),
              smoothstep(.48f, .724f, clump + .112 * leaf.b));
  // Painted foliage continues into haze beyond the individually lit groves.
  float relief = smoothstep(.37f, .74f, copse.g * .45 + leaf.y * .55);
  crown *= .85 + .34 * relief;
  float3 land = mix(grass, crown, wood);
  float terrainLight =
      saturate(.35 + dot(n, f.sun.xyz) * .55 + (leaf.g - .42) * .53);
  land *= mix(float3(.64, .78, .94), float3(1.31, 1.15, .81), terrainLight);
  float strata = sin(p.y * 2.91 + .81 * copse.g + 1.56 * floorNoise.y);
  float stone = smoothstep(.085f, .38f, 1 - n.y + .14 * (leaf.z - .39)) +
                smoothstep(10.f, 17.f, p.y);
  float3 cliff = mix(float3(.065, .108, .132), float3(.63, .442, .272),
                     saturate(.21 + .32 * floorNoise.w +
                              .58 * dot(n, f.sun.xyz) + .055 * strata));
  land = mix(land, cliff, saturate(stone));
  float path =
      saturate(road + .23 * smoothstep(.49f, .65f, copse.y) * (1 - wood));
  float orchard = smoothstep(.43f, .65f, floorNoise.y + .11 * (copse.g - .5));
  float3 yard = mix(float3(.085, .314, .082), float3(.429, .583, .102),
                    .22 + .50 * copse.y + .18 * floorNoise.r + .10 * leaf.b);
  float3 gravel =
      mix(float3(.62, .399, .163), float3(.87, .683, .368),
          saturate(.37 * copse.x + .47 * leaf.b + .16 * floorNoise.w));
  // Narrow orchards and the warm halo of a frequently walked lane.
  float2 boundary = abs(fract(lot + .5) - .5);
  float edging =
      (1 - smoothstep(.012f, .094f, min(boundary.x, boundary.y))) * (1 - road);
  yard = mix(yard, float3(.031, .186, .083),
             edging * smoothstep(.38f, .65f, leaf.x));
  yard *= .88 + .27 * leaf.y;
  land = mix(land, mix(yard, gravel, path), town * (.61 + .31 * path));
  // Small terraced pastures and narrow hedgerows at the edge of a village.
  float2 farm = lot * .482;
  float2 hedge = abs(fract(farm + .5) - .5);
  float line = 1 - smoothstep(.005f, .038f, min(hedge.x, hedge.y));
  float crops = .30 + .41 * flHash(floor(farm)) + .05 * sin(lot.y * 46);
  float3 field = mix(float3(.067, .299, .097), float3(.777, .684, .155), crops);
  field = mix(field, float3(.027, .218, .083), .85 * line);
  land = mix(land, field,
             orchard * .68 * smoothstep(.14f, .48f, in.uv.y) * (1 - town));
  float3 garden = flCover(p, f, sites);
  land = mix(land, gravel, garden.y * .84);
  float3 hedgeTint =
      mix(float3(.017, .126, .06), float3(.216, .453, .063), petal.g);
  hedgeTint =
      mix(hedgeTint, float3(.942, .383, .133), smoothstep(.57f, .72f, petal.w));
  land = mix(land, hedgeTint, garden.z);
  land *= mix(float3(1), float3(.193, .315, .487), garden.x);
  float speckle = .35 * (petal.x - .50) + .18 * (leaf.z - .50);
  land *= 1 + speckle * (1 - smoothstep(42.f, 114.f, distance(p, f.eye.xyz)));
  float strand = smoothstep(.04f, .7f, p.y + .085 * copse.g);
  float3 sand = mix(float3(.73, .94, .75), float3(1.0, .726, .35), strand);
  float surf = (1 - smoothstep(.019f, .37f, p.y)) * (.46 + .40 * leaf.b);
  sand = mix(sand, float3(.88, 1.05, 1.01), surf);
  land = mix(sand, land, smoothstep(.33f, 1.42f, p.y + .47 * (leaf.y - .35)));
  float shade = flShade(x, f.eye.w);
  land *= mix(float3(.38, .58, .82), float3(1.03, 1.01, .97),
              saturate((shade - .6) * 2.5));
  land *= .9 + .19 * copse.z;
  return half4(half3(flFog(land, p, f)), 1);
}

// Every lot has a fixed position and footprint relative to its destination.
// A gradual thinning of the woods leaves villages in sheltered clearings.
kernel void flightSites(uint id [[thread_position_in_grid]],
                        constant FlightLens &f [[buffer(0)]],
                        device FlightSite *sites [[buffer(1)]],
                        texture2d<float> chart [[texture(0)]]) {
  float2 coord =
      floor(flTown(f.route.zw)) + float2(id % 48, id / 48) - float2(24, 20);
  float2 plot = flPlot(coord);
  float2 site = flWorld(coord + plot);
  float3 r = flRelief(site, chart, f);
  float dist = length(site - f.route.zw);
  float moisture = flNoise(coord * .29 + .22);
  float outskirts = 1 - smoothstep(24.f, 64.f,
                                   dist + 19 * (.48 - moisture) +
                                       9 * (flHash(coord + .414) - .5));
  float built =
      step(.60f, r.z) * flLot(coord) * step(.25f, outskirts) * step(.96f, r.x);
  float glaze = flHash(coord + .317);
  float style = flHash(coord + 1.17);
  float bend = .32 + .23 * sin(coord.x * .73 + coord.y * .28) +
               step(.72f, glaze) * 1.570796;
  float2 size =
      float2(.51 + .28 * flHash(coord + .7), .56 + .49 * flHash(coord + .315));
  float height = .46 + .55 * flHash(coord + .18);
  float pitch = (.49 + .48 * style) * size.x;
  sites[id].house =
      float4(site.x, r.x, site.y, built * (.82 + .27 * flHash(coord + .28)));
  sites[id].plan = float4(cos(bend), sin(bend), size);
  sites[id].style = float4(height, pitch, style, glaze);
  float2 v = flOak(coord);
  if (built > .01 && length(v - plot) < .40) {
    v = float2(v.x < .5 ? .12 : .88, v.y < .5 ? .12 : .88);
  }
  float2 tree = flWorld(coord + v);
  float3 green = flRelief(tree, chart, f);
  float scale =
      (.42 + .62 * flHash(coord + .391) + .71 * moisture) * (1 - .36 * built);
  float grove = outskirts * smoothstep(.41f, 1.49f, green.x) *
                (1 - smoothstep(10.f, 15.f, green.x));
  scale *= grove * smoothstep(.31f, .5f, moisture + .18 * green.z);
  sites[id].tree = float4(tree.x, green.x, tree.y, scale);
}

struct FlightHome {
  float4 position [[position]];
  float3 p, n;
  float2 uv;
  float2 material [[flat]];
};

// A mix of broad hipped roofs, steep gables and low, cross-gabled additions.
// All overhangs meet the same wall plate, including on the small extensions.
vertex FlightHome flightVillage(uint id [[vertex_id]],
                                uint instance [[instance_id]],
                                constant FlightLens &f [[buffer(0)]],
                                const device FlightSite *sites [[buffer(1)]]) {
  FlightSite site = sites[instance];
  float4 house = site.house;
  uint face = id / 6;
  float style = site.style.z, glaze = site.style.w;
  bool wing = face >= 7 && face < 14;
  bool chimney = face >= 14;
  if (house.w < .04 || (wing && style < .27) ||
      (chimney && fract(glaze * 4.76) < .41))
    return {float4(-2, -2, -2, 1), float3(0), float3(0), float2(0), float2(0)};
  float2 q = flGrid(id % 6, 1);
  float3 d, n;
  float surface = 0;
  float2 size = site.plan.zw;
  float top = site.style.x, pitch = site.style.y;
  float hand = glaze > .61 ? 1.f : -1.f;
  if (chimney) {
    float2 xz = float2(-hand * .42 * size.x, -.46 * size.y);
    float rise = top + pitch + .19;
    if (face == 18) {
      d = float3((2 * q.x - 1) * .112, rise, (2 * q.y - 1) * .142);
      n = float3(0, 1, 0);
      surface = 5;
    } else {
      float bias = face % 2 ? 1 : -1;
      d = float3(.112 * bias, mix(top, rise, q.y), .142 * (2 * q.x - 1));
      n = float3(bias, 0, 0);
      if (face >= 16) {
        d.xz = float2(.112 * (2 * q.x - 1), .142 * bias);
        n.xz = n.zx;
      }
      surface = 4;
    }
    d.xz += xz;
  } else {
    uint side = face % 7;
    float2 offset = float2(0);
    if (wing) {
      // Attach a smaller gable at one side or carry a porch across the front.
      offset = float2(hand * size.x * .83, size.y * (style > .61 ? .44 : -.39));
      size = float2(size.y * .55, .44 + size.x * .22);
      top *= style > .61 ? .89 : .64;
      pitch *= style > .61 ? .77 : .48;
    }
    float hip = style < .40 ? .64 : style < .71 ? .26 : 0;
    float ridge = max(.04f, size.y - .79f * hip);
    float bias = side % 2 ? 1 : -1;
    if (side < 4) {
      d = float3(bias * size.x, mix(-.32f, top, q.y), (q.x * 2 - 1) * size.y);
      n = float3(bias, 0, 0);
      if (side >= 2) {
        d.xz = float2((q.x * 2 - 1) * size.x, bias * size.y);
        n.xz = n.zx;
        if (side == 3 && !wing)
          surface = .5;
      }
      q.y = d.y / top;
    } else if (side < 6) {
      float reach = mix(ridge, size.y + .12, q.x);
      d = float3(bias * q.x * (size.x + .11), top + pitch * (1 - q.x),
                 (q.y * 2 - 1) * reach);
      n = normalize(float3(bias * pitch, size.x + .11, 0));
      surface = wing ? 3 : 2;
    } else {
      uint k = id % 3;
      float end = id % 6 < 3 ? 1 : -1;
      d = float3((float(k) - 1) * (size.x + .11), top + (k == 1 ? pitch : 0),
                 end * (k == 1 ? ridge : size.y + .12));
      n = normalize(float3(0, size.y + .12 - ridge, end * pitch));
      q = float2(k == 1 ? 0 : 1, float(k) * .5);
      surface = hip > .1 ? 2 : 1;
    }
    if (wing) {
      d.xz = d.zx + offset;
      n.xz = n.zx;
    }
  }
  float2 axis = site.plan.xy;
  float2x2 rotation = float2x2(axis, float2(-axis.y, axis.x));
  d.xz = rotation * d.xz;
  n.xz = rotation * n.xz;
  float3 p = house.xyz + d * house.w;
  return {f.clip * float4(p, 1), p, n, q, float2(surface, glaze)};
}
fragment half4 flightTile(FlightHome in [[stage_in]],
                          constant FlightLens &f [[buffer(0)]]) {
  float2 q = in.uv;
  float kind = in.material.x, seed = in.material.y;
  float3 clay = seed < .18   ? float3(.033, .257, .279)
                : seed < .37 ? float3(.081, .164, .207)
                : seed < .58 ? float3(.708, .227, .056)
                : seed < .81 ? float3(.568, .078, .046)
                             : float3(.39, .039, .052);
  float3 plaster = mix(float3(.78, .584, .316), float3(1, .897, .664), seed);
  float3 wood = float3(.205, .088, .052);
  float3 c = plaster;
  if (kind < 1) {
    float2 pane = abs(float2(fract(3 * q.x) - .5, q.y - .47));
    float glazing = 1 - smoothstep(.165f, .23f, max(pane.x, pane.y));
    float3 glass = mix(float3(.025, .084, .118), float3(.267, .559, .614),
                       saturate(.2 + q.y));
    c = mix(plaster, glass, glazing);
    if (kind > .1) {
      float door = (1 - smoothstep(.101f, .149f, abs(q.x - .5))) *
                   (1 - smoothstep(.72f, .79f, q.y));
      c = mix(c, mix(wood, clay, .39), door);
    }
    c = mix(c, wood, saturate(1 - smoothstep(.02f, .064f, min(q.x, 1 - q.x))));
    c *= .46 + .54 * smoothstep(.01f, .19f, q.y);
    c *= 1 - .59 * smoothstep(.66f, .95f, q.y);
  } else if (kind == 1) {
    c = mix(wood, plaster, .63);
  } else if (kind < 4) {
    float2 tiles = q * float2(7, 13);
    float2 fade = saturate(1 - 1.22 * fwidth(tiles));
    float edge = min(q.y, 1 - q.y);
    float rake = 1 - smoothstep(.011f, .052f, edge);
    float rows = fract(tiles.x);
    float glint = .5 + .5 * cos(tiles.y * 6.283185);
    clay *= 1 + fade.x * (.145 - .31 * rows) + fade.y * (glint - .5) * .19;
    clay *= kind == 3 ? .85 : 1;
    c = mix(clay, wood, .59 * rake);
    c *= 1 - .39 * smoothstep(.915f, .997f, q.x);
    c = mix(c, clay * 1.24 + .076, 1 - smoothstep(.025f, .096f, q.x));
  } else {
    c = mix(wood, plaster, .18 + .26 * smoothstep(.81f, .96f, q.y));
    if (kind == 5)
      c *=
          .29 + .87 * smoothstep(.29f, .48f, max(abs(q.x - .5), abs(q.y - .5)));
  }
  float light = saturate(.23 + dot(in.n, f.sun.xyz));
  c *= mix(float3(.54, .64, .74), float3(1.48, 1.29, 1.04), light);
  return half4(half3(flFog(c * flShade(in.p.xz, f.eye.w), in.p, f)), 1);
}

// The garden canopy remains in world space on the way down. Build
// asymmetrical crowns on the same parcels as the roof and garden shadows.
vertex FlightOut flightOrchard(uint id [[vertex_id]],
                               uint instance [[instance_id]],
                               constant FlightLens &f [[buffer(0)]],
                               const device FlightSite *sites [[buffer(1)]]) {
  float4 tree = sites[instance / 2].tree;
  if (tree.w < .03)
    return {float4(-2, -2, -2, 1), float3(0), float3(0), float2(0)};
  float2 uv = flGrid(id, 7);
  float u = uv.x * (6.283185 / 7), step = uv.y;
  float seed = flHash(floor(flTown(tree.xz)) + .785);
  float vane = flHash(floor(flTown(tree.xz)) + .96);
  float3 center = tree.xyz;
  if (instance % 2 != 0) {
    float2 offset = float2(sin(vane * 6.28), cos(vane * 6.28));
    center.xz += offset * tree.w * .71;
    center.y += .018 * tree.w;
    tree.w *= .53 + .31 * vane;
    seed = fract(seed + .58);
  }
  float a = u + seed * 6.28 + .22 * step;
  float2 ring = float2(cos(a), sin(a));
  float radius = step < .5    ? .043
                 : step < 1.5 ? .70
                 : step < 2.5 ? .87
                 : step < 3.5 ? .58
                              : 0;
  float high = step < .5    ? -.38
               : step < 1.5 ? .48
               : step < 2.5 ? .95
               : step < 3.5 ? 1.39
                            : 1.70;
  float hue = sin(3 * a + seed * 3) + .7 * cos(2 * a + step);
  float2 foot = ring * radius * (1 + .16 * hue) *
                float2(.91 + .26 * seed, 1.15 - .26 * seed);
  float height = high * (.82 + .67 * seed) + hue * radius * .15;
  foot += float2(vane - .5, seed - .5) * height * .19;
  float3 p = center + float3(foot.x, height, foot.y) * tree.w;
  float3 n = normalize(float3(foot.x, high - .93, foot.y));
  return {f.clip * float4(p, 1), p, n, float2(high, seed)};
}
fragment half4 flightLeaves(FlightOut in [[stage_in]],
                            constant FlightLens &f [[buffer(0)]],
                            texture3d<half> weather [[texture(2)]]) {
  float3 n = normalize(in.n);
  float4 leaf = flCurl(weather, in.p * .29);
  float height = in.uv.x;
  float4 veil = flCurl(weather, in.p * .72 + .16 * leaf.rgb);
  float lit = dot(n, f.sun.xyz) * .47 + n.y * .23 + .15 +
              (leaf.r - .53) * 1.41 + (leaf.g - .44) * .77 +
              (veil.b - .46) * .68;
  float spring = smoothstep(.11f, .92f, in.uv.y);
  float3 evergreen =
      mix(float3(.012, .121, .093), float3(.168, .391, .061), spring);
  float3 c =
      mix(float3(.009, .066, .060), evergreen, smoothstep(-.25f, .28f, lit));
  float3 fresh = mix(float3(.063, .361, .13), float3(.354, .578, .064), spring);
  c = mix(c, fresh, smoothstep(.24f, .67f, lit));
  c = mix(c, float3(.593, .738, .096), smoothstep(.73f, 1.25f, lit));
  c = mix(float3(.083, .063, .043), c, smoothstep(.06f, .44f, height));
  c *= flShade(in.p.xz, f.eye.w) * (.71 + .37 * leaf.w + .17 * leaf.g);
  return half4(half3(flFog(c, in.p, f)), 1);
}

// Each bank has a world-space, ellipsoidal density field. Integrating a short
// ray through that field avoids billboard silhouettes and hard lobe seams.
struct FlightBank {
  float4 position [[position]];
  float3 p;
  float3 center [[flat]];
  float3 extent [[flat]];
  float3 seed [[flat]];
};
vertex FlightBank flightCloud(uint id [[vertex_id]],
                              uint instance [[instance_id]],
                              constant FlightLens &f [[buffer(0)]]) {
  float k = float(instance);
  float2 uv = 2 * flGrid(id, 1) - 1;
  float3 seed =
      float3(flHash(float2(k, 4)), flHash(float2(k, 5)), flHash(float2(k, 6)));
  float2 start = mix(f.route.xy, f.route.zw, flHash(float2(k, 11)));
  float2 place = start + (seed.xy - .5) * 452 + f.eye.w * float2(.028, .0065);
  float height = 21 + flHash(float2(k, 3)) * 69;
  float3 center = float3(place.x, height, place.y);
  float3 extent = (7.3 + 15.5 * seed.z) * float3(1.3, .39 + .21 * seed.x, .82);
  float3 p = center + extent.x * (uv.x * normalize(f.right.xyz) +
                                  uv.y * normalize(f.up.xyz));
  // Keep banks fixed instead of shrinking them as the player approaches.
  return {f.clip * float4(p, 1), p, center, extent, seed};
}
fragment half4 flightSilver(FlightBank in [[stage_in]],
                            constant FlightLens &f [[buffer(0)]],
                            texture3d<half> weather [[texture(2)]]) {
  float3 ray = normalize(in.p - f.eye.xyz);
  float3 eye = (f.eye.xyz - in.center) / in.extent;
  float3 d = ray / in.extent;
  float radius = 1.0 / length(d);
  d *= radius;
  float b = dot(eye, d);
  float h = 1 + b * b - dot(eye, eye);
  if (h <= 0)
    discard_fragment();
  h = sqrt(h);
  float first = max(-b - h, 0.f);
  float last = -b + h;
  if (last <= first)
    discard_fragment();
  float3 n = eye + d * first;
  float stepSize = (last - first) / 9;
  float3 coord = in.seed + float3(.067, .0, .0);
  float luminance = 0, opacity = 0;
  float3 light = normalize(f.sun.xyz + float3(0, .51, 0));
  float interference =
      smoothstep(.24f, 1.04f, length((in.center - f.seat.xyz) / in.extent));
  for (int i = 0; i < 9; i++) {
    float3 q = n + d * (float(i) + .5) * stepSize;
    float3 v = coord + q * float3(.53, .21, .32);
    float4 curl = flCurl(weather, v);
    float edge = .23 + .48 * curl.r + .25 * curl.g + .15 * curl.w;
    float bulge = length(q * float3(1, q.y < 0 ? 1.52 : 1, 1));
    float density = saturate((edge - bulge) * 7.3);
    density *= smoothstep(-.55f, -.26f, q.y + .08 * curl.z);
    float silver = flCurl(weather, v + .065 * light).r;
    float lit = saturate(.49 + .55 * q.y + .43 * dot(light, q) +
                         1.8 * (curl.r - silver));
    float coverage = (1 - opacity) * saturate(density * stepSize * 3.27);
    luminance += coverage * lit;
    opacity += coverage;
    if (opacity > .992)
      break;
  }
  if (opacity < .008)
    discard_fragment();
  float lightness = luminance / opacity;
  float3 blue = float3(.195, .354, .588);
  float3 body =
      mix(blue, float3(.796, .897, .984), smoothstep(.015f, .64f, lightness));
  body =
      mix(body, float3(1.22, 1.03, .818), smoothstep(.53f, .975f, lightness));
  float facing = saturate(dot(f.sun.xyz, ray));
  body += float3(.51, .311, .144) * powr(facing, 6.f) * (1 - opacity);
  body = flFog(body, in.center, f);
  opacity *= interference * smoothstep(1.2f, 14.f, first * radius);
  return half4(half3(body * opacity), half(opacity));
}
vertex FlightOut flightSpray(uint id [[vertex_id]],
                             uint instance [[instance_id]],
                             constant FlightLens &f [[buffer(0)]]) {
  float2 uv = flGrid(id, 8) / float2(8, 5);
  float a = uv.x * 6.283185, b = (uv.y - .5) * 3.141593;
  float3 n = float3(cos(a) * cos(b), sin(b), sin(a) * cos(b));
  float r = flHash(float2(instance, 4));
  float age = fract(f.eye.w * .043 + flHash(float2(instance, 7)));
  float2 side = float2(f.course.y, -f.course.x) * (instance % 2 ? 1.f : -1.f);
  float2 x = f.seat.xz - f.course.xy * (age * (3.5 + 4 * r) + .48) +
             side * (.21 + age * (.78 + r));
  float3 p = float3(x.x, age * (1 - age) * (1.6 + 3 * r), x.y);
  float size =
      (.008 + .036 * r) * (1 - age) * (1 - smoothstep(1.6f, 5.f, f.seat.y));
  p += n * size * float3(1, 1.72, 1);
  return {f.clip * float4(p, 1), p, n, uv};
}
fragment half4 flightMist(FlightOut in [[stage_in]]) {
  return half4(
      mix(half3(.35, .84, 1), half3(1, .99, .9), half(.55 + .45 * in.n.y)), 1);
}

struct FlightRider {
  float4 position [[position]];
  float3 p, n;
  float2 uv;
  half3 pigment;
};

static float3 flLean(float3 p, float t) {
  float lean = .32 + .055 * sin(t * .147) + .08 * sin(t * .043);
  float s = sin(lean), c = cos(lean);
  float2 yz = p.yz;
  p.yz = mix(yz, float2(c * yz.x - s * yz.y, s * yz.x + c * yz.y),
             smoothstep(0.f, .31f, p.y));
  return p;
}
vertex FlightRider flightActor(uint id [[vertex_id]],
                               constant FlightLens &f [[buffer(0)]],
                               const device geometry::Vertex *mesh
                               [[buffer(1)]],
                               const device geometry::Skin *skin [[buffer(2)]],
                               constant float4x4 &model [[buffer(3)]],
                               constant float4x4 *bones [[buffer(4)]],
                               const device geometry::Vertex *next
                               [[buffer(5)]],
                               constant uint &mode [[buffer(6)]]) {
  geometry::Vertex v = mesh[id];
  float3 p = geometry::position(v), n = geometry::normal(v);
  float t = f.eye.w;
  if (mode == 0) {
    geometry::deform(p, n, skin[id], bones);
  } else {
    if (mode == 1) {
      geometry::blend(p, n, next[id], fract(t * .144));
      // Seated surf loop has vertical hip travel baked in. Subtract
      // it here so the saddle stays planted through the wing stroke.
      p.y -= .696 + .014 * sin(t * .144 * 1.0472 - .45);
      float brace = smoothstep(.14f, .28f, p.z) * smoothstep(-.02f, .05f, p.y) *
                    (1 - smoothstep(.26f, .46f, p.y));
      p.x *= 1 - .47 * brace;
      p.y -= .11 * brace;
    } else {
      // Base trainers have a standing bind. Open the hips, fold
      // the knees forward and bring the boots back under the rider.
      float arm = smoothstep(.19f, .29f, abs(p.x)) *
                  smoothstep(.51f, .67f, p.y) *
                  (1 - smoothstep(.75f, 1.1f, p.y));
      p.z += .31 * arm;
      p.x *= 1 - .43 * arm;
      float leg = 1 - smoothstep(.39f, .68f, p.y);
      p.x += sign(p.x) * .208 * leg;
      p.z += .21 * leg * smoothstep(.0f, .31f, p.y);
      p.y += .32 * leg * (1 - .36 * smoothstep(.1f, .41f, p.y));
      p.y -= .59;
    }
    p = flLean(p, t);
  }
  float4 world = model * float4(p, 1);
  return {f.clip * world, world.xyz, (model * float4(n, 0)).xyz,
          float2(short2(v.uv)) / 1024.f, geometry::color(v)};
}
fragment half4 flightPaint(FlightRider in [[stage_in]],
                           constant FlightLens &f [[buffer(0)]],
                           texture2d<float> paint [[texture(1)]]) {
  constexpr sampler s(address::repeat, filter::linear, mip_filter::linear);
  // As in the field renderer, the palette may live entirely on the mesh.
  float4 albedo = paint.sample(s, in.uv, bias(-.45f));
  albedo.rgb *= float3(in.pigment);
  if (albedo.a < .38 || in.p.y < 0)
    discard_fragment();
  float3 v = normalize(f.eye.xyz - in.p), n = normalize(in.n);
  if (dot(n, v) < 0)
    n = -n;
  float rim = powr(1 - saturate(dot(n, v)), 3.f);
  float key = saturate(dot(n, f.sun.xyz));
  float top = saturate(.5 + .5 * n.y);
  float3 fill = mix(float3(.26, .46, .55), float3(.93, 1, 1.07), top);
  float3 c = albedo.rgb * (fill + float3(.77, .63, .36) * key);
  float3 delta = in.p - f.seat.xyz;
  c *= 1 - .46 * exp(-dot(delta, delta) * 8);
  c += float3(1, .79, .39) *
       (rim * (.11 + .54 * key) +
        .18 * powr(saturate(dot(n, normalize(v + f.sun.xyz))), 35.f));
  return half4(half3(c), 1);
}

vertex FlightOut flightCape(uint id [[vertex_id]],
                            constant FlightLens &f [[buffer(0)]],
                            constant float4x4 &model [[buffer(3)]],
                            constant uint &mode [[buffer(6)]]) {
  float2 uv = flGrid(id, 10) / float2(10, 24);
  float s = uv.x * 2 - 1, u = uv.y, t = f.eye.w;
  float wave = 9 * u - t * .26 + s * 1.3;
  float w = .16 + .15 * u;
  float3 p = float3(w * s + .14 * u * sin(4 * u - t * .13),
                    mode == 1 ? .49 : .57, -.115);
  p.y +=
      u * (-.18 + .092 * sin(wave) + .04 * cos(10 * s + u * 4)) - .06 * s * s;
  p.z -= u * (1.11 + .085 * cos(7 * s));
  float4 q = model * float4(flLean(p, t), 1);
  return {f.clip * q, q.xyz, float3(0, 1, 0), uv};
}
fragment half4 flightSilk(FlightOut in [[stage_in]],
                          constant FlightLens &f [[buffer(0)]]) {
  float3 n = normalize(cross(dfdx(in.p), dfdy(in.p)));
  float edge = min(min(in.uv.x, 1 - in.uv.x), 1 - in.uv.y);
  float3 c = mix(float3(.96, .54, .09), float3(.78, .028, .032),
                 smoothstep(.023f, .045f, edge));
  return half4(half3(c * (.55 + .68 * abs(dot(n, f.sun.xyz)))), 1);
}
