#include <metal_stdlib>
using namespace metal;

// A machine never changes type. Compiling both lighting models into a
// single fragment program can interrupt the on-device compiler service.
constant bool roulette [[function_constant(0)]];

// The Game Corner's machines. One unit is one pixel of the cartridge's screen.
// Everything here follows numbers read from the running game; nothing is timed
// on its own except lamps that only decorate.

struct ArcadeVertex {
  packed_float3 place, normal;
  float2 uv;
};
struct ArcadePart {
  float4x4 model;
  float4 tint, glow, look, spare;
};
struct ArcadeLamp {
  float4 place, color;
};
struct ArcadeFrame {
  float4x4 camera, shadow;
  float4 eye, key, flat, screen;
  float4 strips[9];
};
struct ArcadeInk {
  float4 clip [[position]];
  float3 place, normal, rest;
  float2 uv;
  uint part [[flat]];
};

enum {
  Plain,
  Face,
  Reel,
  Matrix,
  Digits,
  Bulb,
  Label,
  Coin,
  Wheel,
  Felt,
  Ball,
  Tile,
  Room,
  Body,
  Hub,
  Sprite
};

constant float PI = 3.14159265;

static float hash(float2 p) {
  return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

// How far this place has stood up out of the picture. It starts in the middle
// and runs outwards.
static float risen(float3 p, float4 flat) {
  if (flat.x >= 1)
    return 1;
  float far = flat.y < 0.5 ? length(p.xy / float2(150, 150))
                           : length(p.xz / float2(190, 150));
  return smoothstep(0.0, 1.0, saturate(flat.x * 1.75 - 0.75 * min(far, 1.0)));
}
static float3 stood(float3 p, float4 flat) {
  float t = risen(p, flat);
  float up = t + 0.16 * sin(t * PI) * (1 - t);
  if (flat.y < 0.5)
    p.z *= max(up, 0.002);
  else
    p.y *= max(up, 0.002);
  return p;
}
static float2 pictured(float3 p, float4 flat) {
  return flat.y < 0.5
             ? float2(p.x + 120, 80 - p.y) / float2(240, 160)
             : float2(p.x + 116 + flat.z, p.z + 80 + flat.w) / float2(240, 160);
}

vertex ArcadeInk arcadeVertex(uint id [[vertex_id]], uint who [[instance_id]],
                              device const ArcadeVertex *mesh [[buffer(0)]],
                              constant ArcadeFrame &f [[buffer(1)]],
                              device const ArcadePart *parts [[buffer(2)]]) {
  device const ArcadePart &part = parts[who];
  ArcadeInk o;
  float4 p = part.model * float4(float3(mesh[id].place), 1);
  o.rest = p.xyz;
  o.place = part.look.x == Room
                ? p.xyz
                : stood(p.xyz, f.flat); // The room was always there
  o.clip = f.camera * float4(o.place, 1);
  float3x3 turn =
      float3x3(part.model[0].xyz, part.model[1].xyz, part.model[2].xyz);
  // Right for turns and even scale; a squashed part keeps its cheap normal.
  o.normal = turn * float3(mesh[id].normal);
  o.uv = mesh[id].uv;
  o.part = who;
  return o;
}

// MARK: - Shapes on the machine's face

static float box(float2 p, float2 half_, float r) {
  float2 q = abs(p) - half_ + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
static float segment(float2 p, float2 a, float2 b) {
  float2 pa = p - a, ba = b - a;
  return length(pa - ba * saturate(dot(pa, ba) / dot(ba, ba)));
}
// Openings: three reels, the lit display, two counters. In cartridge pixels
// from the middle, y up.
static float openings(float2 p) {
  float d = 1e3;
  for (int i = 0; i < 3; i++)
    d = min(d, box(p - float2(-72 + 40 * i, 4), float2(16.6, 36.6), 3));
  d = min(d, box(p - float2(88, -4.4), float2(30.6, 51.4), 3));
  d = min(d, box(p - float2(72.6, 62), float2(14.6, 11.4), 2));
  return min(d, box(p - float2(103.8, 62), float2(14.6, 11.4), 2));
}

struct ArcadeCastInk {
  float4 clip [[position]];
  float3 rest, normal;
  uint part [[flat]];
};
vertex ArcadeCastInk arcadeCast(uint id [[vertex_id]], uint who [[instance_id]],
                                device const ArcadeVertex *mesh [[buffer(0)]],
                                constant ArcadeFrame &f [[buffer(1)]],
                                device const ArcadePart *parts [[buffer(2)]]) {
  device const ArcadePart &part = parts[who];
  float4 p = part.model * float4(float3(mesh[id].place), 1);
  ArcadeCastInk o;
  o.rest = p.xyz;
  o.normal = float3(mesh[id].normal);
  o.clip = f.shadow * float4(stood(p.xyz, f.flat), 1);
  o.part = who;
  return o;
}
static bool cut(int look, float3 local, float3 normal) {
  if (look == Face)
    return openings(local.xy) < 0;
  if (look == Body)
    return normal.z > 0.9 && local.z > -8 && abs(local.x) < 119 &&
           abs(local.y) < 79;
  return false;
}
fragment void arcadeCut(ArcadeCastInk in [[stage_in]],
                        device const ArcadePart *parts [[buffer(2)]]) {
  device const ArcadePart &part = parts[in.part];
  int look = int(part.look.x + 0.5);
  if (look == Room)
    discard_fragment();
  float3 local = in.rest - part.model[3].xyz;
  if (cut(look, local, in.normal))
    discard_fragment();
}

// MARK: - The room as polished things see it

static float panel(float3 d, float3 n, float3 right, float2 size, float soft) {
  float k = dot(d, n);
  if (k <= 0.02)
    return 0;
  float3 up = cross(n, right);
  float2 p = float2(dot(d, right), dot(d, up)) / k;
  float2 e = smoothstep(size + soft, max(size - soft, -soft), abs(p));
  float area = size.x * size.y;
  return e.x * e.y * area / (area + soft * soft * 0.7);
}
static float3 room(float3 d, float rough, bool table) {
  float s = 0.05 + rough * 0.95;
  float3 floor_ =
             table ? float3(0.13, 0.105, 0.085) : float3(0.17, 0.055, 0.035),
         ceiling = float3(0.13, 0.085, 0.075), wall = float3(0.02, 0.10, 0.12);
  float h = d.y;
  float3 c = mix(floor_, ceiling, smoothstep(-0.12 - s, 0.12 + s, h));
  c = mix(c, wall, exp(-h * h / (0.04 + s * s * 0.3)) * 0.8 / (1 + s));
  // A long light above, two warm columns, a small row of bulbs further off.
  c += float3(1.0, 0.93, 0.82) * 6.5 *
       panel(d, normalize(float3(-0.22, 0.86, 0.46)),
             normalize(float3(0.9, 0.23, 0)), float2(0.62, 0.17), s * 0.8);
  c += float3(1.0, 0.70, 0.40) * 3.0 *
       panel(d, normalize(float3(-0.94, 0.16, 0.32)), float3(0.32, 0, 0.94),
             float2(0.09, 0.72), s * 0.8);
  c += float3(0.45, 0.80, 1.0) * 1.7 *
       panel(d, normalize(float3(0.93, 0.22, 0.28)), float3(-0.28, 0, 0.93),
             float2(0.13, 0.62), s * 0.8);
  if (table)
    c += float3(1.0, 0.86, 0.66) * 2.5 *
         panel(d, normalize(float3(0.18, 0.93, -0.30)), float3(1, 0, 0),
               float2(0.20, 0.20), s * 0.8);
  return c;
}
static float3 ambient(float3 n, bool table) {
  float up = n.y * 0.5 + 0.5;
  float3 c = mix(float3(0.17, 0.05, 0.045), float3(0.34, 0.29, 0.26), up);
  return c + float3(0.10, 0.085, 0.07) * saturate(table ? n.y : n.z);
}

// MARK: - Light

struct Skin {
  float3 color, glow, normal;
  float rough, metal, coat, glint,
      shut; // shut: how much of the room is hidden from it
};

static float shadowed(float3 p, constant ArcadeFrame &f, depth2d<float> map) {
  constexpr sampler s(compare_func::less_equal, filter::linear,
                      address::clamp_to_edge);
  float4 q = f.shadow * float4(p, 1);
  float2 uv = float2(q.x, -q.y) * 0.5 + 0.5;
  if (any(uv < 0) || any(uv > 1))
    return 1;
  float sum = 0, step = (!roulette ? 1.04 : 1.5) / 2048;
  float a = hash(floor(uv * 4096)) * 6.283;
  float2x2 turn = float2x2(cos(a), sin(a), -sin(a), cos(a));
  const float2 taps[8] = {{-0.7, -0.7}, {0.7, -0.6}, {-0.6, 0.8}, {0.8, 0.7},
                          {0, -1.5},    {1.5, 0.1},  {-1.6, 0},   {0.1, 1.6}};
  for (int i = 0; i < 8; i++)
    sum += map.sample_compare(s, uv + turn * taps[i] * step,
                              q.z - (!roulette ? 0.00029 : .0012));
  return sum / 8;
}
static float ggx(float nh, float a) {
  float d = nh * nh * (a * a - 1) + 1;
  return a * a / (PI * d * d);
}
static float3 beam(Skin k, float3 v, float3 l, float3 light) {
  float nl = saturate(dot(k.normal, l));
  if (nl <= 0)
    return 0;
  float3 h = normalize(l + v), f0 = mix(float3(0.04), k.color, k.metal);
  float nv = saturate(dot(k.normal, v)) + 1e-3, nh = saturate(dot(k.normal, h)),
        vh = saturate(dot(v, h));
  float a = max(0.045, k.rough * k.rough);
  float3 fresnel = f0 + (1 - f0) * pow(1 - vh, 5);
  float vis = 0.5 / mix(2 * nl * nv, nl + nv, a);
  float3 diffuse = k.color * (1 - k.metal) / PI * (1 - fresnel);
  float3 spec = fresnel * ggx(nh, a) * vis;
  if (k.coat > 0)
    spec += k.coat * (0.04 + 0.96 * pow(1 - vh, 5)) * ggx(nh, 0.075) * 0.25;
  // A lamp has a finite area. Tame subpixel pinpricks without limiting the
  // broad windows reflected from the room.
  spec /= 1 + 0.56 * max(spec.r, max(spec.g, spec.b));
  return (diffuse + spec) * light * nl;
}
// The cabinet belongs to the same daylight palette as the field. Use broad
// painted values for the upper planes and a cool bounce below the shelf.
// Brass gets two hard reflection bands rather than a mirror of the room.
static float3 arcadeDaylight(Skin k, float3 p, constant ArcadeFrame &f,
                             constant ArcadeLamp *lamps, depth2d<float> map) {
  float3 v = normalize(f.eye.xyz - p), n = k.normal;
  float sun = shadowed(p + n * 0.095, f, map);
  float facing = dot(n, f.key.xyz);
  float turn = smoothstep(-.15, .17, facing);
  float top =
      smoothstep(.42, .53, facing) * .42 + smoothstep(.08, .97, facing) * .58;
  float sky = saturate(.5 + .5 * n.y);
  float clear = 1 - saturate(k.shut);
  float facingView = saturate(dot(v, n));
  float rim = smoothstep(.19, .46, 1 - facingView);
  float band = dot(reflect(-v, n), normalize(float3(-.52, .82, .32)));
  float sheen = smoothstep(.51, .57, band) * (1 - smoothstep(.73, .79, band));
  float strand = smoothstep(.89, .93, band);
  float3 base = k.color;
  float3 bounce = mix(float3(.30, .221, .368), float3(.43, .53, .66), sky);
  float key = (.18 * turn + .43 * top) * sun * saturate(f.key.w * .51);
  float3 diffuse = base * (bounce + float3(1.11, .97, .74) * key);
  float3 brass = base * (.54 + .24 * band + .36 * sky + .41 * top);
  brass *= mix(float3(.45, .31, .32), float3(1.0), sun);
  brass += (sheen * .32 + strand * .79) * mix(.24, 1.0, sun) *
           mix(base, float3(1, .86, .46), .58);
  float3 rgb = mix(diffuse, brass, k.metal);
  float glaze = saturate(.91 - k.rough);
  rgb += (1 - k.metal) * glaze * float3(1, .88, .59) *
         (.06 * sheen + .18 * strand) * sun;
  rgb += rim * (base + .029) * (.08 + .22 * sky);
  rgb *= clear * mix(float3(.55, .55, .68), float3(1), .25 + .75 * sun);
  rgb *= 1 - .26 * smoothstep(-75., -88., p.y) * smoothstep(-119., -93., p.y) *
                 smoothstep(13., -2., p.z);
  // Light bounces off the lacquer and rolls along the tray as the gate winds
  // up.
  float edge = saturate(1 - (abs(p.x) - 125) * .018);
  float3 shine =
      mix(lamps[0].color.rgb, lamps[1].color.rgb, saturate(.5 + p.x / 130));
  float hot = mix(lamps[0].color.w, lamps[1].color.w, saturate(.5 + p.x / 130));
  float2 crown = float2((p.x + 32) / 99, (p.y - 73) / 33);
  float2 under = float2(p.x / 116, (p.y + 134) / 32);
  rgb += clear * base * shine * hot * .15 * exp(-dot(crown, crown));
  rgb += (base + .013) * clear * float3(1, .65, .30) * exp(-dot(under, under)) *
         (.07 + .17 * f.flat.w);
  float3 c = rgb + k.glow + k.glint * float3(1, .74, .33) * sun * clear;
  float3 dim = c * float3(.14, .235, .29) + float3(.014, .021, .044);
  return mix(dim, c, .10 + .90 * edge);
}
static float3 light(Skin k, float3 p, constant ArcadeFrame &f,
                    constant ArcadeLamp *lamps, depth2d<float> map) {
  if (!roulette)
    return arcadeDaylight(k, p, f, lamps, map);
  bool table = roulette;
  float3 v = normalize(f.eye.xyz - p), r = reflect(-v, k.normal);
  float nv = saturate(dot(k.normal, v));
  float3 f0 = mix(float3(0.04), k.color, k.metal);
  float sun = shadowed(p + k.normal * 0.30, f, map);
  float open = (1 - k.shut) * mix(0.76, 1.0, sun);
  float3 sum = k.color * (1 - k.metal) * ambient(k.normal, table) * open;
  float2 ab = float2(-1, 1) * exp2(-9.28 * nv) *
                  min((1 - k.rough) * (1 - k.rough), 1.0) +
              float2(1.04 - 0.572 * k.rough, 0.022 * k.rough);
  float3 shine =
      f0 * saturate(ab.x * 0.9) + saturate(1 - k.rough) * pow(1 - nv, 5) * 0.6;
  sum += shine * room(r, k.rough, table) * open;
  if (k.coat > 0)
    sum += k.coat * (0.04 + 0.7 * pow(1 - nv, 5)) * room(r, 0.04, table) * open;
  sum += beam(k, v, f.key.xyz, float3(1.0, 0.93, 0.83) * f.key.w) * sun *
         mix(open, 1.0, 0.35);
  for (int i = 0; i < 8; i++) {
    if (lamps[i].color.w <= 0)
      continue;
    float3 to = lamps[i].place.xyz - p;
    float d = dot(to, to), reach = lamps[i].place.w;
    float fall = saturate(1 - d / (reach * reach));
    if (fall <= 0)
      continue;
    sum += beam(k, v, to / sqrt(d + 1e-3),
                lamps[i].color.rgb * lamps[i].color.w * fall * fall /
                    (1 + d / (reach * reach * 0.04))) *
           open;
  }
  return sum + k.glow +
         float3(1.0, 0.72, 0.31) * k.glint * open * mix(0.16, 1.0, sun);
}

// MARK: - Printed pictures

constexpr sampler smooth(filter::linear, mip_filter::linear,
                         address::clamp_to_edge, max_anisotropy(8));
constexpr sampler dots(filter::nearest, address::clamp_to_edge);

// Cells of the picture sheet, 8 x 4.
static float4 printed(texture2d<float> sheet, float2 uv, int cell, float2 dx,
                      float2 dy) {
  if (any(uv <= 0) || any(uv >= 1))
    return 0;
  float2 size = float2(8, 4), at = float2(cell % 8, cell / 8);
  uv = clamp(uv, 0.004, 0.996);
  return sheet.sample(smooth, (at + uv) / size,
                      gradient2d(dx / size, dy / size));
}

// One place on a reel's skin. `strip` holds symbols from low to high, 24 apart,
// and where the lowest is.
static float4 symbols(texture2d<float> art, constant float4 *strip, float2 p,
                      float2 dx, float2 dy) {
  float k = (p.y - strip[0].x) / 24;
  int near = int(floor(k + 0.5));
  float4 top = 0;
  for (int side = 0; side < 2; side++) {
    int i = side == 0 ? near : near + (fract(k + 0.5) > 0.5 ? 1 : -1);
    if (i < 0 || i > 4)
      continue;
    float id = i < 4 ? strip[1][i] : strip[2].x;
    if (id < 0)
      continue;
    float2 uv = float2(p.x, -(p.y - strip[0].x - i * 24)) / 32 + 0.5;
    float4 c = printed(art, uv, int(id + 0.5), dx / 32, dy / 32);
    top += c * (1 - top.a);
  }
  return top;
}

static float bolt(float2 p) {
  p.x += p.y * 0.12;
  float a = max(max(-p.y - 0.2, p.y - 3.4),
                abs(p.x - 0.8 + p.y * 0.25) - (0.4 + 0.28 * p.y));
  float b = max(max(p.y - 0.2, -p.y - 3.4),
                abs(p.x + 0.8 + p.y * 0.25) - (0.4 - 0.28 * p.y));
  return min(a, b);
}

static float digit(float2 p, int n) {
  const int on[11] = {0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D,
                      0x7D, 0x07, 0x7F, 0x6F, 0};
  int bits = on[clamp(n, 0, 10)];
  p.x -= p.y * 0.12;
  const float2 a[7] = {{-1, 2}, {1, 2},  {1, 0}, {-1, -2},
                       {-1, 0}, {-1, 2}, {-1, 0}};
  const float2 b[7] = {{1, 2},   {1, 0},  {1, -2}, {1, -2},
                       {-1, -2}, {-1, 0}, {1, 0}};
  float lit = 0, idle = 0;
  for (int i = 0; i < 7; i++) {
    float2 q = b[i] - a[i], m = normalize(q) * 0.24;
    float d = segment(p, a[i] + m, b[i] - m) - 0.24, w = fwidth(p.y) + 0.03;
    float c = smoothstep(w, -w, d);
    if (bits >> i & 1)
      lit = max(lit, c);
    else
      idle = max(idle, c);
  }
  return lit + idle * 0.035;
}

// MARK: - The wheel

// Clockwise order of the pockets, as the cartridge turns them. Row 1 gold, 2
// green, 3 pink.
constant int pockets[12] = {6, 12, 18, 9, 11, 17, 8, 14, 16, 7, 13, 19};
static float3 hue(int row) {
  return row == 1   ? float3(0.67, 0.285, 0.012)
         : row == 2 ? float3(0.004, 0.192, 0.124)
                    : float3(0.34, 0.009, 0.068);
}
// Colour of the wheel at a radius and an angle that turns with it. `lit` is a
// set of cells.
static float4 enamel(float r, float a, uint lit, texture2d<float> art,
                     float2 dx, float2 dy, thread float &glow,
                     thread float &rough, thread float &metal) {
  float turn = a / (2 * PI) * 12 + 0.5;
  int i = int(floor(turn)) % 12;
  if (i < 0)
    i += 12;
  float across = (fract(turn) - 0.5) * (2 * PI / 12) * r;
  float side = (2 * PI / 24) * r - abs(across);
  int cell = pockets[i];
  glow = 0;
  rough = 0.24;
  metal = 0;
  float3 gold = float3(0.95, 0.62, 0.22);
  float w = max(fwidth(r), 0.08);
  float3 c = hue(cell / 5);
  bool on = (lit >> uint(cell)) & 1;
  if (r > 37.4 && r < 58.2) {
    float glass = smoothstep(0, 3, min(side, min(r - 37.4, 58.2 - r)));
    c *= (0.62 + 0.54 * glass) * (0.90 + 0.11 * sin(a * 96));
    // A finer line inside each field, as in cloisonne.
    float edge = min(side - 1.3, min(r - 38.6, 57.2 - r));
    float line = smoothstep(w, -w, abs(edge - 0.6) - 0.22);
    c = mix(c, gold, line * 0.64);
    float2 uv = float2(across, -(r - 48.2)) / 16.5 + 0.5;
    float4 mark = printed(art, uv, 7 + cell % 5, dx / 16.5, dy / 16.5);
    c = c * (1 - mark.a) + mark.rgb;
    glow = on ? 1 : 0;
    float wire = smoothstep(w, -w, side - 0.55);
    c = mix(c, gold, wire);
    metal = max(line, wire);
    rough = mix(rough, 0.2, wire);
  } else if (r <= 37.4) {
    c = i % 2 == 0 ? float3(0.10, 0.035, 0.018) : float3(0.036, 0.014, 0.009);
    float rim = smoothstep(0.2 + w, 0.2 - w, abs(r - 32.5));
    float dart = abs(across) * 0.66 + abs(r - 28) * 0.28;
    float gilt = max(rim, smoothstep(w, -w, abs(dart - 0.90) - 0.23));
    c = mix(c, gold, gilt * 0.94);
    metal = gilt;
    c *= 0.55 + 0.45 * smoothstep(0.25, 2.5, side);
    c = mix(c, hue(cell / 5), smoothstep(33.4 - w, 33.4 + w, r));
    if (r > 35.8) {
      c = gold;
      metal = 1;
      rough = 0.2;
    }
    glow = on ? 0.5 : 0;
  }
  return float4(c, 1);
}

// MARK: - Surfaces

// Low-contrast, continuous grain in object space. Keep it still through
// the camera move, with the finest detail fading below one display pixel.
static float veil(float2 p) {
  float2 g = floor(p), u = fract(p);
  u = u * u * (3 - 2 * u);
  return mix(mix(hash(g), hash(g + float2(1, 0)), u.x),
             mix(hash(g + float2(0, 1)), hash(g + 1), u.x), u.y);
}
static float stroke(float d, float halfWidth, float aa) {
  return smoothstep(halfWidth + aa, halfWidth - aa, abs(d));
}
static float3 wood(float2 p) {
  float heart = veil(p * float2(0.12, 0.033));
  float s = p.x + heart * 1.14 + 2.12 * veil(p * float2(0.045, 0.015));
  float grain = veil(float2(s * 0.75, p.y * 0.037));
  float pores = veil(float2(s * 3.8, p.y * 0.13));
  float value = 0.16 + 0.31 * heart + 0.28 * grain + 0.16 * pores;
  return mix(float3(0.039, 0.007, 0.004), float3(0.19, 0.049, 0.014), value);
}
static float3 trimGold(float3 c, float g) {
  return mix(c, float3(0.80, 0.475, 0.17), saturate(g));
}

// What lies around the cartridge's picture in the original view: the picture
// itself, far out of focus.
static float3 surround(texture2d<float> screen, float2 uv) {
  constexpr sampler soft(filter::linear, address::clamp_to_edge);
  float3 sum = 0;
  float all = 0;
  for (int y = 0; y < 6; y++)
    for (int x = 0; x < 9; x++) {
      float2 at = float2((x + 0.5) / 9, (y + 0.5) / 6),
             d = (at - uv) * float2(1.5, 1);
      float w = exp(-dot(d, d) * 9);
      sum += screen.sample(soft, at).rgb * w;
      all += w;
    }
  return 0.040 + 0.125 * sum / all;
}

fragment float4 arcadeSurface(ArcadeInk in [[stage_in]],
                              bool front [[front_facing]],
                              constant ArcadeFrame &f [[buffer(1)]],
                              device const ArcadePart *parts [[buffer(2)]],
                              constant ArcadeLamp *lamps [[buffer(3)]],
                              texture2d<float> art [[texture(0)]],
                              texture2d<float> sheet [[texture(1)]],
                              texture2d<float> screen [[texture(2)]],
                              depth2d<float> map [[texture(3)]]) {
  device const ArcadePart &part = parts[in.part];
  int look = int(part.look.x + 0.5), print = int(round(part.look.y));
  float3 v = normalize(f.eye.xyz - in.place), n = normalize(in.normal);
  if (dot(n, v) < 0)
    n = -n;
  float3 local = in.rest - part.model[3].xyz;
  if (cut(look, local, n))
    discard_fragment();
  float2 dx = dfdx(in.uv), dy = dfdy(in.uv);
  Skin k;
  k.color = part.tint.rgb;
  k.rough = part.tint.a;
  k.metal = part.glow.a;
  k.glow = part.glow.rgb;
  k.normal = n;
  k.coat = 0;
  k.shut = 0;
  k.glint = 0;
  float3 hot = 0;

  if (look == Face) {
    float2 p = local.xy;
    float w = max(length(fwidth(p)) * 0.7, 0.05);
    // A sunlit, screen-printed tide behind the reels. The waves break into
    // larger shapes at the edges so the face reads at phone size.
    float2 fan = p - float2(-32, -64);
    float angle = atan2(fan.y, fan.x);
    float ray = smoothstep(-.04, .11, cos(angle * 22));
    float tide =
        .52 + .30 * cos(.048 * p.y - .78) + .11 * ray + .07 * veil(p * .064);
    k.color = mix(float3(.008, .083, .137), float3(.041, .41, .325), tide);
    float crest = p.y + 28 - 6 * sin(.076 * p.x + .033 * p.y);
    k.color *= 1.0 - .21 * smoothstep(2, -2, crest);
    float rim = abs(box(p - float2(-32, 3), float2(59.5, 57.5), 8));
    float surge = smoothstep(-.1, .98, cos(.052 * fan.x - .12 * f.eye.w)) *
                  smoothstep(-63., -55., p.y);
    k.glow += float3(.16, .097, .019) * f.flat.z * surge * ray;

    float border = stroke(rim, .50, w) * step(p.y, 54);
    k.color = trimGold(k.color, border);
    k.metal = .55 * border;
    k.rough = .68;
    float rail = min(abs(p.x + 108), abs(p.x - 44));
    float track = box(float2(rail, p.y - 4), float2(7.35, 54), 7);
    k.color = mix(k.color, float3(.008, .047, .078), smoothstep(w, -w, track));
    for (int i = 0; i < 3; ++i) {
      float x = p.x + 72 - 40 * i;
      float ring = length(float2(x, p.y + 48.5));
      float cut = box(float2(x, p.y - 4), float2(18.45, 38.6), 5.4);
      k.color *= 1 - .5 * exp(-max(0.f, ring - 11.0) * .59) -
                 .43 * exp(-max(0.f, cut) * .83);
      float chevron = abs(abs(x) * .68 + p.y - 50.35);
      float inlay = stroke(chevron, .84, w) * smoothstep(5.6, 4.6, abs(x));
      k.color = mix(k.color, float3(1, .93, .56), inlay);
    }
    // Lines of the wager, in inlaid colour. They light up when they pay.
    const float2 from[5] = {
        {-108, 4.5}, {-108, 28}, {-108, -20}, {-108, 47}, {-108, -39}};
    const float rows[5] = {4, 28, -20, 28, -20};
    const float ends[5] = {4, 28, -20, -20, 28};
    const float last[5] = {4.5, 28, -20, -39, 47};
    const float3 inks[5] = {{0.03, 0.30, 0.75},
                            {0.85, 0.62, 0.02},
                            {0.85, 0.62, 0.02},
                            {0.85, 0.09, 0.04},
                            {0.85, 0.09, 0.04}};
    float wins = f.strips[2].y;
    for (int i = 0; i < 5; i++) {
      float d = min(segment(p, float2(-90, rows[i]), float2(26, ends[i])),
                    min(segment(p, from[i], float2(-90, rows[i])),
                        segment(p, float2(26, ends[i]), float2(44, last[i]))));
      float c = smoothstep(w, -w, d - 0.75);
      bool on = (int(wins + 0.5) >> i) & 1, bet = i < int(f.strips[2].z + 0.5);
      k.color = mix(k.color, inks[i] * (bet ? 1.0 : 0.55), c);
      k.glow += inks[i] * c *
                (on    ? 5.0 * (0.6 + 0.4 * sin(f.eye.w * 0.35))
                 : bet ? 0.5
                       : 0.0);
    }
    // Four complete rows of perforations inside the enamel foot.
    float foot = smoothstep(-63.6 + w, -63.6 - w, p.y);
    float2 holes = (p - float2(-113, -67.5)) / 3;
    float2 cell = round(holes);
    float2 grid = (holes - cell) * 3;
    float hole = smoothstep(w, -w, length(grid) - 0.95) * step(0, cell.x) *
                 step(cell.x, 13 - abs(cell.y + 1.5)) * step(-3, cell.y) *
                 step(cell.y, 0);
    k.color = mix(k.color,
                  mix(float3(.015, .096, .145), float3(.004, .013, .022), hole),
                  foot);
    k.coat *= 1 - hole;
    float seam = abs(p.y + 63.6);
    float sliver =
        max(stroke(seam - 0.65, 0.32, w), stroke(seam - 1.6, 0.15, w));
    k.color = trimGold(k.color, sliver);
    k.metal = max(k.metal, sliver);
    float inset = stroke(track, .38, w);
    k.color = trimGold(k.color, inset * .93);
    k.metal = max(k.metal, inset);
    // Metal lip around every opening, and soft dirt-free darkness in the
    // corners.
    float d = openings(p);
    k.shut = 0.45 * exp(-d * 0.35);
    k.color *= 1 - 0.35 * exp(-d * 0.5);
  } else if (look == Reel) {
    int which = int(part.look.z + 0.5);
    constant float4 *strip = &f.strips[which * 3];
    float speed = strip[0].y, still = saturate(1 - abs(speed) / 3);
    float2 p = float2((in.uv.x - 0.5) * 34, in.uv.y);
    dx = float2(dfdx(in.uv.x) * 34, dfdx(in.uv.y));
    dy = float2(dfdy(in.uv.x) * 34, dfdy(in.uv.y));
    float4 ink = 0;
    if (abs(speed) < 0.3)
      ink = symbols(art, strip, p, dx, dy);
    else {
      // The shutter is open for most of a tick.
      float jitter = hash(in.clip.xy) - 0.5;
      for (int i = 0; i < 12; i++)
        ink += symbols(art, strip,
                       p + float2(0, speed * 0.86 *
                                         ((i + 0.5 + jitter) / 12 - 0.5)),
                       dx, dy) /
               12;
    }
    float fibre = veil(float2(p.x, p.y - strip[0].x) * 2.2);
    float3 paper = float3(1.12, 1.01, .76) * (0.98 + 0.04 * fibre);
    float seam = smoothstep(0.35, 0.15, abs(abs(p.x) - 16.1));
    k.color = paper * (1 - ink.a) + ink.rgb;
    k.color = mix(k.color, float3(0.27, 0.13, 0.055), seam * 0.8);
    k.color *= 1 - 0.35 * pow(abs(p.x) / 17, 5.0);
    k.rough = 0.36;
    k.coat = 0.8;
    // Lit from inside. The lamps behind a paying symbol flare.
    float inside = exp(-pow(abs(p.y) / 36, 3.0));
    float pay = 0;
    int marks = int(strip[2].w + 0.5);
    for (int i = 0; i < 3; i++)
      if ((marks >> i) & 1)
        pay = max(pay, smoothstep(14, 8, abs(p.y - (24 - 24 * i))));
    float beat = 0.55 + 0.45 * sin(f.eye.w * 0.35);
    k.glow = k.color * (0.30 * inside + pay * (0.35 + 0.95 * beat)) *
             (0.85 + 0.15 * still);
    k.color *= mix(1.0, 0.55, marks > 0 ? 1 - pay : 0);
    k.shut = saturate(0.035 + 0.83 * smoothstep(22, 39, abs(local.y)));
    float lip = smoothstep(11, 17, abs(p.x));
    k.color *= mix(float3(1), float3(.67, .53, .55), lip * .75);
    float highlight =
        exp(-pow(abs(p.x - 22 * sin(.10 * f.eye.w - .48 * which)) * .33, 2.));
    k.glow += pay * (float3(.91, .48, .048) * lip * beat +
                     float3(.76, .4, .03) * highlight * .49);

  } else if (look == Matrix) {
    // Each pixel of the cartridge's display is one small lamp behind smoked
    // glass.
    float2 p = float2(in.uv.x * 62, in.uv.y * 104);
    float2 cell = floor(p), in_ = fract(p) - 0.5;
    float3 c = screen
                   .read(uint2(177 + clamp(cell.x, 0.0, 61.0),
                               32 + clamp(cell.y, 0.0, 103.0)))
                   .rgb *
               part.look.z;
    float w = max(fwidth(p.x), 0.02),
          disc = smoothstep(0.42 + w * 0.5, 0.42 - w * 0.5, length(in_)),
          far = saturate(w * 1.3 - 0.35);
    disc = mix(disc, 0.55, far);
    k.color = float3(0.010, 0.010, 0.013) + float3(0.022, 0.019, 0.018) * disc;
    k.rough = 0.3;
    k.coat = 0;
    k.shut = 0.6;
    float strength = dot(c, float3(0.3, 0.6, 0.1));
    k.glow = c * (0.2 + disc * 2.0) * (1 + 1.2 * strength);
  } else if (look == Digits) {
    float2 p = (in.uv - 0.5) * float2(1, -1);
    int value = int(part.look.z + 0.5);
    k.color = float3(0.014, 0.010, 0.010);
    k.rough = 0.25;
    k.shut = 0.5;
    float sum = 0;
    float2 size = part.spare.xy;
    p *= size;
    const int tens[4] = {1000, 100, 10, 1};
    for (int i = 0; i < 4; i++)
      sum += digit((p - float2((i - 1.5) * size.x * 0.232, part.spare.z)) /
                       (size.x * 0.066),
                   value / tens[i] % 10);
    k.glow = float3(1.0, 0.35, 0.033) * sum * 1.86;
    if (print >= 0) {
      float2 uv = float2(in.uv.x, (in.uv.y - 0.045) / 0.26);
      float4 c = printed(
          sheet, float2((uv.x - 0.5) * 1.08 + 0.5, 0.5 + (uv.y - 0.5) * 0.27),
          print, dx * float2(1, 0.9), dy * float2(1, 0.9));
      k.glow += c.a * float3(0.9, 0.85, 0.75) * 0.8;
    }
  } else if (look == Bulb) {
    // A coloured lens over a lamp, with an enamelled numeral set into it.
    float4 c =
        print >= 0
            ? printed(sheet,
                      (in.uv - 0.5) * float2(1.05, 1.05 * part.look.w) + 0.5,
                      print, dx, dy * part.look.w)
            : 0;
    float lit = part.look.z;
    float3 tint = part.tint.rgb;
    float2 q = 2 * in.uv - 1;
    float aa = max(fwidth(q.x), .035);
    float slope = saturate(dot(n, v));
    if (print < 0 && part.look.w > 1.5) {
      // Small, individually switched, warm bulbs.
      k.color = tint * (.73 + .45 * slope);
      k.glow = float3(1, .53, .105) * lit * (.54 + 1.49 * slope);
      k.glow +=
          float3(1, .87, .57) * smoothstep(.5, .22, length(q + .23)) * .46;
    } else if (print < 0) {
      float radius = length(q);
      float ring = stroke(radius - .77, .043, aa);
      float dash = smoothstep(aa, -aa, box(q, float2(.27, .27), .065));
      float3 red = mix(float3(.42, .012, .04), float3(.64, .043, .053),
                       smoothstep(.51, .92, slope));
      k.color = mix(red, float3(1, .72, .29), ring * .65);
      k.color *= 1 - .2 * smoothstep(.74, .93, radius);
      k.glow = red * lit * 2.7 + float3(1, .91, .55) * dash * (.52 + lit);
    } else {
      float well = box(q * float2(9.1, 5.95), float2(8.48, 5.46), 3.2);
      float fill = smoothstep(.22, -.22, well);
      k.color = mix(tint * .17, tint * (.68 + .29 * lit), fill);
      k.glow = tint * fill * lit * .31;
      k.color = mix(k.color, float3(.9, .87, .66), c.a);
      k.glow = mix(k.glow, float3(1, .93, .76) * (.36 + .84 * lit), c.a);
    }
    k.rough = .55;
  } else if (look == Label && roulette) {
    float4 c = printed(sheet, in.uv * part.spare.xy + part.spare.zw, print,
                       dx * part.spare.xy, dy * part.spare.xy) *
               step(0.7, dot(normalize(part.model[2].xyz), n));
    float slope = saturate(dot(normalize(part.model[2].xyz), n));
    k.color *= (0.48 + 0.42 * slope) * (1.04 - 0.24 * in.uv.y);
    k.color = mix(k.color, float3(0.95, 0.86, 0.62), c.a);
    k.glow += (c.a * 0.62 + 0.16) * part.look.z *
              mix(part.tint.rgb, float3(1, 0.88, 0.72), c.a);
    k.coat = 1;
  } else if (look == Label) {
    float4 c = printed(sheet, in.uv * part.spare.xy + part.spare.zw, print,
                       dx * part.spare.xy, dy * part.spare.xy) *
               step(0.7, dot(normalize(part.model[2].xyz), n));
    float slope = saturate(dot(normalize(part.model[2].xyz), n));
    float2 q = in.uv;
    float3 base = k.color;
    float top = smoothstep(.76, .94, slope);
    float3 ink = float3(1.23, 1.07, .76);
    float stripe = smoothstep(.15, .10, abs(q.y - .2) + q.x * .088);
    k.color *= mix(.44, 1.0, top) * (.91 + .23 * (1 - q.y));
    k.color += base * stripe * .21 * top;
    k.glow = float3(.012, .016, .019);
    if (!roulette && print >= 7 && print <= 9) {
      float2 scale = float2(print == 9 ? 3.67 : 2.33, 1);
      float2 at = (q - .5) * scale;
      float aa = max(fwidth(at.y), .018);
      float frame = box(at, scale * .5 - float2(.153), .205);
      k.color += base * stroke(frame, .026, aa) * .64;
      k.color *= 1 - .40 * stroke(abs(at.y) - .46, .022, aa);
      if (print == 9) {
        float play = segment(float2(abs(at.x), abs(at.y)), float2(1.27, .125),
                             float2(1.42, 0));
        k.color = mix(k.color, ink, stroke(play, .038, aa));
      }
    }
    k.color = mix(k.color, ink, c.a);
    k.glow += c.a * (.12 + part.look.z * .43) * ink;
    // Print directly on the curved drawer inset.
    if (print == 4 && c.a < .08)
      discard_fragment();
    k.rough = .47;
  } else if (look == Coin && !roulette) {
    // A broad gold face, a narrow orange rim and a continuous dark bevel
    // distinguish stacked coins even when two nearly flat discs are flush.
    float2 p = 2 * in.uv - 1;
    float r = length(p), a = atan2(p.y, p.x);
    float aa = clamp(.66 * fwidth(r), .014, .071);
    float h = abs(dot(n, normalize(part.model[1].xyz)));
    float tilt = dot(normalize(part.model[0].xyz), v);
    float face = smoothstep(.26, .69, h);
    float side = smoothstep(.940 - aa, .968 + aa, r);
    float line = stroke(r - .74, .045, aa);
    float z = smoothstep(aa, -aa, bolt(p * 6.5) / 6.5);
    float sun = .62 + .38 * saturate(.74 + .45 * tilt - .32 * p.y);
    float window = stroke(p.x + p.y * .48 + tilt * .5 + .3, .11, aa) * .17;
    float3 edge = mix(float3(.072, .019, .017), float3(.29, .060, .014),
                      smoothstep(0., .5, cos(a * 28)));
    float3 gilt = mix(float3(.63, .227, .009), float3(.94, .570, .051), sun);
    gilt = mix(gilt, float3(.29, .066, .003), .88 * line + .93 * z);
    gilt += float3(1, .74, .42) * (window + .3 * stroke(r - .849, .048, aa));
    k.color = mix(gilt, edge, max(1 - face, side));
    k.metal = .74;
    k.rough = .55;
    k.shut = max(part.look.z, 0.15 * (1 - face));
    float flash = stroke(p.x + .46 * p.y - tilt * 2.8 + .2, .042, .065);
    k.glint = .38 * face * flash * (1 - line);
  } else if (look == Coin) {
    // Struck gold: a raised rim, reeded edge, a bolt in the middle.
    float2 p = (in.uv - 0.5) * 2;
    float3 bump = 0;
    if (part.look.w < 0.5) {
      float r = length(p);
      float ring = smoothstep(0.80, 0.76, r) * smoothstep(0.66, 0.72, r);
      float e = 0.03, b0 = smoothstep(0.1, -0.1, bolt(p * 6.6)),
            bx = smoothstep(0.1, -0.1, bolt((p + float2(e, 0)) * 6.6)),
            by = smoothstep(0.1, -0.1, bolt((p + float2(0, e)) * 6.6));
      bump = float3(b0 - bx, 0, b0 - by) * 1.3;
      float angle = atan2(p.y, p.x);
      float stamped = smoothstep(0.84, 0.87, r) * smoothstep(0.94, 0.90, r);
      float grooved = stamped * smoothstep(0.65, 1.0, cos(angle * 40));
      float reeds = smoothstep(0.945, 0.99, r) * sin(angle * 64);
      k.color *= 1 - 0.42 * ring - 0.26 * b0 - 0.27 * grooved + 0.14 * reeds;
      bump += float3(-p.y, 0, p.x) * (0.24 * reeds + 0.14 * grooved);
      k.rough = 0.21 + 0.14 * b0 + 0.050 * veil(p * 7.0);
      bump.x += 0.06 * sin(p.x * 3.4 + 0.8 * p.y);
      bump.z += 0.08 * p.y;
    }
    float3x3 turn =
        float3x3(normalize(part.model[0].xyz), normalize(part.model[1].xyz),
                 normalize(part.model[2].xyz));
    k.normal = normalize(n + turn * bump * 0.5);
    k.shut = part.look.z;
    // Long windows reflected in the stamped faces at grazing payout angles.
    float3 ray = reflect(-v, k.normal);
    float glint =
        panel(ray, normalize(float3(-0.26, 0.55, -0.82)),
              normalize(float3(0.96, 0, -0.30)), float2(0.31, 0.11), 0.09);
    // On a settled, level stack, the brushed die still reflects differently
    // as each face turns. Occlude this under the rim or a second coin.
    float brushed = dot(turn[0], ray);
    k.glint = (0.32 + 0.47 * brushed * brushed) * glint;
    k.glow = k.color * 0.018 *
             (1 - part.look.z); // Light passed on from coin to coin
  } else if (look == Wheel) {
    // Turned wood outside, enamel within. `spare.x` is the turn, `spare.y` the
    // lit cells.
    float r = length(local.xz), a = atan2(local.z, local.x);
    float turn = part.spare.x;
    float2 at = float2(cos(-turn) * local.x - sin(-turn) * local.z,
                       sin(-turn) * local.x + cos(-turn) * local.z);
    float w = max(fwidth(r), 0.05);
    if (r < 58.6) {
      float glow, rough, metal;
      float2 px = dfdx(in.rest.xz), py = dfdy(in.rest.xz);
      uint lit = as_type<uint>(part.spare.y);
      k.color =
          enamel(r, atan2(at.y, at.x), lit, art, px, py, glow, rough, metal)
              .rgb;
      k.rough = rough;
      k.metal = metal;
      k.coat = 1 - metal;
      k.glow = k.color * glow * part.spare.z;
      if (r < 37)
        k.shut = 0.35 * smoothstep(-1.0, -4.0, local.y);
    } else if (r < 60.2) {
      k.color = float3(0.95, 0.62, 0.22);
      k.metal = 1;
      k.rough = 0.18;
    } else {
      // Pale maple where the ball runs, dark walnut on the rim.
      float2 plank = local.xz * float2(0.64, 0.42);
      float grain = veil(plank * float2(3.2, 0.18));
      float3 maple =
          mix(float3(0.412, 0.202, 0.081), float3(0.55, 0.320, 0.135), grain);
      float rules = max(stroke(r - 61.1, 0.19, w), stroke(r - 70.6, 0.22, w));
      float radial =
          abs(fract(a * (96 / (2 * PI)) + 0.5) - 0.5) * r * (2 * PI / 96);
      float scale = stroke(radial, 0.14, w) * stroke(r - 69.3, 0.7, w);
      maple *= 1 - 0.62 * max(rules, scale);
      float3 walnut = wood(plank);
      float stitch =
          abs(fract(a * (16 / (2 * PI)) + 0.5) - 0.5) * r * (2 * PI / 16);
      walnut *= 1 - 0.32 * stroke(stitch, 0.18, w);
      k.color = mix(maple, walnut, smoothstep(72 - w, 72 + w, r));
      k.rough = 0.33;
      k.coat = 0.65;
      k.metal = 0;
      if (r > 72.3 && r < 73.4) {
        k.color = float3(0.95, 0.62, 0.22);
        k.metal = 1;
        k.coat = 0;
        k.rough = 0.2;
      }
      k.shut = 0.35 * smoothstep(66.0, 72.0, r) * step(r, 72.3);
    }
    // Analytic occlusion of the area below the ball. Fade smoothly when
    // airborne and let the directional shadow carry the longer cast.
    for (int i = 0; i < 6; i++) {
      float4 sphere = f.strips[i];
      if (sphere.w <= 0)
        continue;
      float3 delta = sphere.xyz - in.rest;
      float d2 = max(dot(delta, delta), sphere.w * sphere.w);
      float cover = sphere.w * sphere.w / d2;
      k.shut = max(k.shut, saturate(cover * cover * dot(n, delta) * rsqrt(d2)));
    }
  } else if (look == Felt) {
    float2 p = in.rest.xz;
    float fibre = hash(floor(p * 5)) * 0.5 + hash(floor(p * 11 + 3)) * 0.5,
          slow = sin(p.x * 0.031 + sin(p.y * 0.04)) * 0.5 + 0.5;
    k.color = part.tint.rgb * (0.80 + 0.22 * fibre + 0.10 * slow);
    float spread = max(length(fwidth(p)), 0.08);
    float2 nap = float2(p.x + p.y, p.x - p.y);
    float woven =
        sin(nap.x * 9) * sin(nap.y * 8.8) * smoothstep(0.49, 0.12, spread);
    k.color *= 0.85 + 0.23 * veil(p * 0.20) + 0.08 * woven;
    k.normal.xz += float2(fibre - 0.5, woven) * 0.18;
    float rail = length(p);
    float width = max(fwidth(rail), 0.07);
    float ink =
        max(stroke(rail - 88.5, 0.34, width), stroke(rail - 90, 0.21, width));
    float2 edge = abs(p - float2(154, 26)) - float2(55, 56);
    float path = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0) - 4;
    ink = max(ink, stroke(path, 0.3, width));
    k.color = mix(k.color, float3(0.38, 0.222, 0.076), ink * 0.65);
    k.rough = 0.95;
    k.metal = 0;
    k.color += part.tint.rgb * 0.5 * pow(1 - saturate(dot(n, v)), 3.0);
    // The wheel sits in the cloth and darkens it.
    float r = length(p);
    k.shut = 0.6 * exp(-max(r - 82, 0.0) * 0.10);
  } else if (look == Ball) {
    // Polished steel mirrors the enamel under it.
    float3 r = reflect(-v, n);
    float3 c = room(r, 0.06, true);
    if (r.y < 0.02) {
      float t = (in.rest.y + 1.5) / max(0.03, -r.y);
      float2 hit = in.rest.xz + r.xz * min(t, 60.0);
      float h = length(hit), a = atan2(hit.y, hit.x) - part.spare.x, glow,
            rough, metal;
      float3 under =
          h < 58.6 ? enamel(h, a, as_type<uint>(part.spare.y), art,
                            float2(0.3, 0), float2(0, 0.3), glow, rough, metal)
                             .rgb *
                         (0.65 + glow * 0.8)
                   : wood(hit) * 1.5;
      c = mix(under * 0.75, c, smoothstep(-0.05, 0.02, r.y));
      c *= 1 - 0.75 * smoothstep(-0.75, -1.0, r.y);
    }
    k.color = float3(0.93);
    k.rough = 0.06;
    k.metal = 1;
    k.shut = 1;
    hot = c * 0.92;
  } else if (look == Tile) {
    // A field of the wager board, enamel in a gold cell.
    float2 p = (in.uv - 0.5) * part.spare.xy;
    float d = box(p, part.spare.xy * 0.5 - 1.1, 2.2),
          w = max(fwidth(p.x), 0.05);
    float edge = smoothstep(-w, w, d) * step(0.5, n.y);
    float4 mark = print >= 0
                      ? printed(art, p / (part.spare.y * 0.92) + 0.5, print,
                                dx * part.spare.x / (part.spare.y * 0.92),
                                dy * part.spare.x / (part.spare.y * 0.92))
                      : 0;
    mark *= part.spare.z * step(0.5, n.y);
    float3 base = part.tint.rgb;
    if (part.look.w > 0.5) { // All four pockets in a row.
      // Fan of four lozenges corresponding to the four column motifs.
      float2 q = abs(p) - float2(3.3, 3.1);
      float line = abs(abs(q.x) + abs(q.y) - 2.42) - 0.54;
      base = mix(base, float3(0.95, 0.90, 0.80),
                 smoothstep(w, -w, line) * step(0.5, n.y));
    }
    k.color =
        mix(base * (1 - mark.a) + mark.rgb, float3(0.95, 0.62, 0.22), edge);
    k.metal = edge;
    k.rough = mix(0.3, 0.2, edge);
    k.coat = 1 - edge;
    k.glow = k.color * part.look.z * (1 - edge);
  } else if (look == Hub) {
    // A radial engine-turned medallion between two brass retaining rings.
    float r = length(local.xz);
    float a = atan2(local.z, local.x) - part.spare.x;
    float w = max(fwidth(r), 0.08);
    float petal = cos(12 * a + 0.10 * r);
    float edge = abs(r - (11.7 + 3.15 * petal)) - 0.22;
    float ring = min(abs(r - 7.4) - 0.35, abs(r - 17.8) - 0.47);
    float trim =
        smoothstep(w, -w, min(min(edge, ring), min(r - 5.1, 19.5 - r)));
    float3 enamel = float3(0.007, 0.045, 0.065) * (0.95 + 0.32 * petal);
    k.color = mix(enamel, float3(0.96, 0.64, 0.26), trim);
    k.rough = mix(0.26, 0.19, trim);
    k.coat = 1 - trim;
    k.metal = trim;
  } else if (look == Body) {
    float2 p = local.xy;
    k.coat = 1;
    if (roulette) {
      k.color = wood(float2(local.z + local.y * 0.47, local.x)) * 0.75;
      k.rough = 0.20 + 0.12 * veil(local.xz * 0.9);
    } else {
      float grain = veil(local.xz * float2(.07, .45) + local.y * .23);
      float value = .8 + .075 * grain + .21 * max(n.y, 0.f);
      k.color *= value;
      k.rough = .64;
      if (abs(p.x) > 122) {
        float veining = veil(float2(local.x + local.z, local.y * .15) * .27);
        k.color =
            mix(float3(.27, .058, .027), float3(.52, .171, .053), veining);
      }
      if (p.y < -136 && local.z > 84) {
        float seam = abs(p.y + 155);
        k.color *= 1 - .32 * smoothstep(7., 10., seam);
        float w = max(.1, fwidth(p.y));
        float g = stroke(seam - 4.75, .48, w) * smoothstep(42., 44., abs(p.x));
        k.color = trimGold(k.color, g);
        k.metal = g;
      }
    }
    // Fine gold pinstripes on lacquer.
    float stripe = min(abs(abs(p.x) - 127.0), 9.0);
    float w = max(fwidth(p.x), 0.04);
    if (!roulette && n.z > 0.9 && p.y < -82 && p.y > -146) {
      float d = abs(box(p - float2(0, -114), float2(121, 26), 6)) - 0.5;
      float g = smoothstep(w, -w, d);
      k.color = mix(k.color, float3(0.95, 0.62, 0.22), g);
      k.metal = g;
    }
    if (!roulette && n.z > 0.86) {
      float rail = stroke(stripe, 0.36, w);
      k.color = trimGold(k.color, rail);
      k.metal = max(k.metal, rail);
    }
  } else if (look == Plain && part.look.w > 1.5 && !roulette) {
    float2 p = local.xy;
    float ribs = smoothstep(-.5, .35, cos(p.y * 1.91));
    k.color = mix(float3(.014, .031, .042), float3(.075, .128, .156), ribs);
    float h = exp(-p.y * p.y * .24);
    float sweep = smoothstep(.23, .98, cos(abs(p.x) * .16 - f.eye.w * .31));
    k.glow = float3(.98, .46, .045) * f.flat.z * sweep * h;
  } else if (look == Plain && part.look.w > .5 && !roulette) {
    float2 p = local.xz;
    float deep = smoothstep(3, 32, p.y) * smoothstep(0, 13, 108 - abs(p.x)) *
                 smoothstep(0, 14, 88 - p.y);
    float nap = veil(.96 * p);
    k.color *= (.93 + .13 * nap) * (.59 + .41 * deep);
    k.shut = .24 * (1 - deep);
    k.rough = .94;
  } else if (look == Sprite) {
    float4 c = art.sample(dots, in.uv);
    if (c.a < 0.5)
      discard_fragment();
    k.color = c.rgb;
    k.rough = 0.7;
  } else if (look == Room) {
    // Out of focus behind the machines: tufted teal wall, gold rail, carpet,
    // warm lamps.
    float2 p = in.rest.xy;
    float3 c = mix(float3(0.16, 0.014, 0.012), float3(0.012, 0.055, 0.068),
                   smoothstep(-150, -60, p.y));
    c = mix(c, float3(0.42, 0.21, 0.05),
            exp(-pow((p.y + 100) / 16, 2.0)) * 0.6);
    c = mix(c, float3(0.05, 0.018, 0.022), smoothstep(150, 330, p.y));
    float x = p.x / 84, i = floor(x);
    float lamp = exp(
        -(pow((fract(x) - 0.5) * 84 / 21, 2.0) + pow((p.y - 168) / 21, 2.0)));
    c += float3(1.0, 0.50, 0.17) * lamp * (0.55 + 0.35 * hash(float2(i, 3)));
    c += float3(1.0, 0.55, 0.22) * 0.10 * exp(-pow((p.y - 150) / 90, 2.0));
    if (!roulette) {
      c = mix(float3(.061, .023, .047), float3(.018, .117, .129),
              smoothstep(-242, 180, p.y));
      c += float3(.17, .078, .02) * lamp;
    }
    if (f.flat.x >= 1)
      return float4(c, 0);
    float m = smoothstep(0.05, 0.62, f.flat.x);
    return float4(mix(surround(screen, in.clip.xy / f.screen.xy), c, m), 1 - m);
  }
  k.normal = normalize(k.normal);
  float3 c = hot + light(k, in.place, f, lamps, map);
  if (f.flat.x >= 1)
    return float4(c, 0);

  // Standing up: the picture's own pixels first, then paint, metal and
  // lamplight.
  float t = risen(in.rest, f.flat);
  float2 uv = pictured(in.rest, f.flat);
  bool inside = all(uv >= 0) && all(uv <= 1);
  float3 pixel = inside ? screen.sample(dots, uv).rgb : float3(0);
  float real;
  if (!roulette) {
    // Sweep across the screen once, keeping text and symbols legible
    // on either side of a narrow stripe of light in the glass.
    float blade = .11 + .49 * (1 - saturate(uv.y)) + .19 * saturate(uv.x);
    float phase = smoothstep(.09, .93, f.flat.x) - blade;
    real = smoothstep(-.045, .063, phase);
    if (inside)
      c += float3(.51, .31, .112) * smoothstep(.048, .001, abs(phase));
  } else {
    float turn = hash(floor(uv * float2(240, 160))) * .34;
    real = smoothstep(turn, turn + .62, t);
  }
  if (!inside) {
    float m = smoothstep(0.10, 0.70, f.flat.x);
    return float4(mix(surround(screen, in.clip.xy / f.screen.xy), c, m), 1 - m);
  }
  return float4(mix(pixel, c, real), 1 - real);
}

fragment float4 arcadeGlass(ArcadeInk in [[stage_in]],
                            constant ArcadeFrame &f [[buffer(1)]],
                            device const ArcadePart *parts [[buffer(2)]]) {
  if (f.flat.y < .5 && parts[in.part].look.w > 3.5) {
    float2 p = abs(2 * in.uv - 1);
    float r = sqrt(p.x * 1.15) + sqrt(p.y * .999);
    float a = parts[in.part].look.z;
    float shine = smoothstep(1.07, .85, r);
    float halo = exp(-dot(p, p) * 6);
    return float4(
        (float3(2.3, 1.99, 1.45) * shine + float3(.61, .29, .028) * halo) * a,
        0);
  }
  if (f.flat.y < .5 && parts[in.part].look.w > 2.5) {
    float d = length(2 * in.uv - 1);
    float weight = parts[in.part].look.z * smoothstep(1, .58, d);
    return float4(float3(.003, .008, .024) * weight, weight);
  }
  float3 v = normalize(f.eye.xyz - in.place), n = normalize(in.normal);
  if (dot(n, v) < 0)
    n = -n;
  float3 r = reflect(-v, n);
  float fresnel = 0.04 + 0.96 * pow(1 - saturate(dot(n, v)), 5);
  float3 c = room(r, 0.02, f.flat.y > 0.5) * fresnel * parts[in.part].tint.rgb;
  float q = in.uv.x * 0.75 + in.uv.y + r.x * 0.6;
  float sweep =
      stroke(q - 0.62, 0.075, 0.03) + 0.65 * stroke(q - 0.80, 0.021, 0.008);
  float rim = pow(2 * abs(in.uv.x - 0.5), 12.0);
  c += float3(0.66, 0.82, 0.96) * (0.052 * sweep + 0.11 * rim);
  float t = risen(in.rest, f.flat);
  if (f.flat.y < .5) {
    float blade =
        stroke(q - .53, .07, .018) + .49 * stroke(q - .66, .019, .006);
    c = float3(.55, .88, 1.0) * (.048 * blade + .035 * rim);
  }
  return float4(c * t, fresnel * 0.6 * t);
}

// MARK: - Lens

struct ArcadeSheet {
  float4 clip [[position]];
  float2 uv;
};
vertex ArcadeSheet arcadeScreen(uint id [[vertex_id]]) {
  float2 p = float2((id << 1) & 2, id & 2);
  return {float4(p * float2(2, -2) + float2(-1, 1), 0, 1), p};
}
constexpr sampler film(filter::linear, address::clamp_to_edge);
fragment float4 arcadeBright(ArcadeSheet in [[stage_in]],
                             texture2d<float> image [[texture(0)]],
                             constant float4 &s [[buffer(0)]]) {
  float3 sum = 0;
  float weight = 0;
  for (int y = -1; y <= 1; y += 2)
    for (int x = -1; x <= 1; x += 2) {
      float4 c = image.sample(film, in.uv + float2(x, y) * s.xy * 0.25);
      float3 hot = max(min(c.rgb, 12.0) - 0.85, 0.0) * (1 - c.a);
      float w =
          1 / (1 + max(hot.r, max(hot.g, hot.b))); // One glint must not flicker
      sum += hot * w;
      weight += w;
    }
  return float4(sum / weight, 1);
}
fragment float4 arcadeBlur(ArcadeSheet in [[stage_in]],
                           texture2d<float> image [[texture(0)]],
                           constant float4 &s [[buffer(0)]]) {
  float3 c = image.sample(film, in.uv).rgb * 0.196;
  const float at[3] = {1.41, 3.29, 5.18}, w[3] = {0.297, 0.0945, 0.0104};
  for (int i = 0; i < 3; i++)
    c += (image.sample(film, in.uv + s.xy * at[i]).rgb +
          image.sample(film, in.uv - s.xy * at[i]).rgb) *
         w[i];
  return float4(c, 1);
}
static float3 filmed(float3 c) {
  // Bright lamps wash towards white late, so colours stay clean.
  c *= 1.12;
  float3 a = c * (2.43 * c + 0.03), b = c * (2.43 * c + 0.59) + 0.14;
  return saturate(a / b);
}
fragment float4 arcadeLens(ArcadeSheet in [[stage_in]],
                           texture2d<float> image [[texture(0)]],
                           texture2d<float> near [[texture(1)]],
                           texture2d<float> wide [[texture(2)]],
                           constant float4 &s [[buffer(0)]]) {
  float4 c = image.sample(film, in.uv);
  float3 lit = c.rgb + near.sample(film, in.uv).rgb * 0.16 +
               wide.sample(film, in.uv).rgb * 0.10;
  float2 q = in.uv - 0.5;
  lit *= 1 - 0.42 * smoothstep(0.30, 0.78, length(q)) * s.x;
  float3 out_ = mix(filmed(lit), c.rgb, saturate(c.a));
  out_ += (hash(in.clip.xy + fract(s.y * 0.37) * 91) - 0.5) / 255;
  return float4(out_, 1);
}
