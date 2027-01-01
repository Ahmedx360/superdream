#include <metal_stdlib>
using namespace metal;

// The controls are small machined solids, measured in points: x right, y down the
// screen, z toward the player, origin at the middle of the control. Each one is
// lit by the same room: overcast sky, a large window at upper left, a low card at
// the right. Keys and the resting stick are path traced once. The moving stick is
// lit directly, then corrected with what the traced picture says it missed.
struct ControlScene {
  float4 tile;   // size in points, points per unit, pixels per point
  float4 form;   // kind, half length or half width, half height, finish
  float4 pose;   // press 0...1 (the stick: lifted out), tilt x, tilt y, increased contrast
  float4 trace;  // samples this pass (live: a pixel), first sample, corrected, total samples
};
enum { heroKind = 0, pillKind = 1, plateKind = 2, stickKind = 3 };

namespace control {
enum { nothing = 0, housing, well, face, collar, grip, neck };
constant float pi = 3.14159265;
constant float pivot = -20;
constant float table = -2.5;

static float3 hex(uint h) {
  return pow(float3(h >> 16 & 255, h >> 8 & 255, h & 255) / 255.0, 2.2);
}
static uint pcg(thread uint &s) {
  s = s * 747796405u + 2891336453u;
  uint w = ((s >> ((s >> 28) + 4)) ^ s) * 277803737u;
  return (w >> 22) ^ w;
}
static float random(thread uint &s) { return float(pcg(s) >> 8) * 5.9604645e-8; }
static float hash(float2 p) {
  p = fract(p * float2(0.1031, 0.1030));
  p += dot(p, p.yx + 33.33);
  return fract((p.x + p.y) * p.x * 7.13);
}
static float noise(float2 p) {
  p += 200;
  float2 i = floor(p), f = fract(p);
  f = f * f * (3 - 2 * f);
  return mix(mix(hash(i), hash(i + float2(1, 0)), f.x),
             mix(hash(i + float2(0, 1)), hash(i + 1), f.x), f.y);
}

// MARK: Shape

static float pill(float2 p, float h) { p.x -= clamp(p.x, -h, h); return length(p); }
static float box(float2 p, float2 h, float r) {
  float2 q = abs(p) - h + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
static float rolled(float o, float z, float r) {
  float2 w = float2(o, z) + r;
  return min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - r;
}
/// A cap edge laid back far enough to throw the window at the player.
static float bevel(float o, float z, float c) { return max(max(o, z), o * 0.5 + z * 0.866 + c); }
static float cut(float o, float z, float c) { return max(max(o, z), (o + z + c) * 0.70711); }

struct Hit { float d; int m; };
static void add(thread Hit &h, float d, int m) { if (d < h.d) { h.d = d; h.m = m; } }

static float ink(texture2d<float> t, float2 p, constant ControlScene &u) {
  constexpr sampler s(filter::linear, address::clamp_to_zero);
  return t.sample(s, p * u.tile.z / u.tile.xy + 0.5).r;
}
/// How the cap leans, worked out once per picture.
struct Lean { float2 way; float c, s; };
static Lean lean(constant ControlScene &u) {
  float a = length(u.pose.yz);
  if (a < 1e-3) return {float2(1, 0), 1, 0};
  return {u.pose.yz / a, cos(a * 0.38), sin(a * 0.38)};
}
static float3 local(float3 p, Lean l) {
  p.z -= pivot;
  float q = dot(p.xy, l.way);
  p = float3(p.xy + l.way * (q * l.c - p.z * l.s - q), q * l.s + p.z * l.c);
  p.z += pivot;
  return p;
}
static void stick(thread Hit &h, float3 p, Lean l) {
  const float R = 29, top = 17;
  float3 q = local(p, l);
  float s = length(q.xy);
  add(h, length(q - float3(0, 0, pivot - 2)) - 17, neck);
  add(h, max(rolled(s - 11, q.z - top + 7, 1), -(q.z + 8)), neck);
  // Knurled ring, then the rubber pad let into it.
  float body = max(cut(s - R, q.z - top, 1.2), -(q.z - top + 9));
  if (body - 1 > h.d) return;
  if (body < 1.5) {
    float teeth = 0.6 * smoothstep(-0.5, 0.7, cos(atan2(q.y, q.x) * 84));
    body = max(cut(s - R + teeth * smoothstep(top - 0.9, top - 2.0, q.z), q.z - top, 1.2),
               -(q.z - top + 9));
  }
  add(h, max(body, -max(s - R + 3.4, -(q.z - top + 5))) * 0.85, collar);
  float t = min(1.0, s / (R - 3.6));
  float ridge = 0.17 * cos(s * 2 * pi / 1.45) * smoothstep(3.0, 6.5, s);
  add(h, max(rolled(s - R + 3.7, q.z - top + 0.1 + 2.7 * (1 - t * t) + ridge, 0.7),
             -(q.z - top + 6)) * 0.8, grip);
}
static Hit map(float3 p, constant ControlScene &u, Lean l, texture2d<float> t) {
  Hit h = {1e3, nothing};
  int kind = int(u.form.x);
  float press = u.pose.x;
  if (kind == stickKind) {
    // A turned dish: flat rim, inner bevel, sloping wall, floor.
    float s = length(p.xy);
    float wall = 46.5 + min(0.0, p.z - 4) * 0.62;
    // The wall runs into the floor in one curve.
    float side = (wall - s) * 0.85, base = p.z + 19, k = max(9 - abs(side - base), 0.0) / 9;
    float b = max(cut(s - 56.5, p.z - 7, 1.2), min(side, base) - k * k * 2.25);
    add(h, max(b, (48.6 - s + p.z - 7) * 0.70711) * 0.95, p.z < 4.5 && s < 48 ? well : housing);
    if (s < 60 && press < 0.5) stick(h, p, l);
    return h;
  }
  float engraved = p.z > -2 && p.z < 20 ? 0.6 * ink(t, p.xy, u) : 0.0;
  if (kind == heroKind) {
    float s = length(p.xy);
    float b = max(cut(s - 31.4, p.z - 7.2, 1.1), 28.0 - s);
    add(h, max(b, (29.2 - s + p.z - 7.2) * 0.70711), housing);
    add(h, max(s - 30, p.z + 2), well);
    float top = mix(17.0, 1.6, press), k = min(1.0, s / 25.0);
    add(h, bevel(s - 26.7 - 0.05 * clamp(top - p.z, 0.0, 14.0),
               p.z - top + engraved + 2.5 * (1 - k * k), 1.0) * 0.92, face);
  } else if (kind == pillKind) {
    float s = pill(p.xy, u.form.y);
    float b = max(cut(s - 15.6, p.z - 5, 0.9), 12.9 - s);
    add(h, max(b, (13.8 - s + p.z - 5) * 0.70711), housing);
    add(h, max(s - 14.5, p.z + 2), well);
    float top = mix(10.5, 0.9, press), k = min(1.0, s / 11.0);
    add(h, bevel(s - 11.8 - 0.05 * clamp(top - p.z, 0.0, 14.0),
               p.z - top + engraved * 0.8 + 0.9 * (1 - k * k), 0.72) * 0.92, face);
  } else {
    float2 e = u.form.yz;
    float s = box(p.xy, e, 5.2);
    float b = max(cut(s, p.z - 5, 0.9), -2.7 - s);
    add(h, max(b, (-1.8 - s + p.z - 5) * 0.70711), housing);
    add(h, max(s + 1, p.z + 2), well);
    float top = mix(9.0, 1.2, press);
    add(h, bevel(box(p.xy, e - 3.8, 2.4) - 0.05 * clamp(top - p.z, 0.0, 14.0),
               p.z - top + engraved * 0.8, 0.62) * 0.92, face);
  }
  return h;
}
static float3 normal(float3 p, constant ControlScene &u, Lean l, texture2d<float> t) {
  float2 e = float2(0.05, -0.05);
  return normalize(e.xyy * map(p + e.xyy, u, l, t).d + e.yyx * map(p + e.yyx, u, l, t).d +
                   e.yxy * map(p + e.yxy, u, l, t).d + e.xxx * map(p + e.xxx, u, l, t).d);
}

// MARK: Surface

struct Finish { float3 color; float rough, metal, grain; };
static Finish finish(int m, float3 p, float3 n, constant ControlScene &u, texture2d<float> t) {
  Finish f = {hex(0x3A3C3E), 0.34, 1, 0.10};
  bool strong = u.pose.w > 0.5;
  int kind = int(u.form.x), tint = int(u.form.w);
  if (m == housing && strong && p.z > 1) f = {hex(0xF2EFE8), 0.5, 0, 0.03};
  if (m == well) {
    // Anodised matte, so the inside of the dish catches light instead of only mirroring dark.
    f = {hex(0x5A5E62), 0.52, 0.2, 0.03};
    if (kind != stickKind) f.color *= 0.35;
  }
  if (m == face) {
    float k = n.z > 0 ? smoothstep(0.35, 0.65, ink(t, p.xy, u)) : 0;
    // The satin purple plastic of the moulded keys. The two flat plates are a shade darker.
    f = {tint == 3 ? hex(0x44287A) : hex(0x5A329C), 0.44, 0, 0.02};
    if (strong) f.color *= 0.62;
    Finish paint = {hex(0xD9CDE8), 0.55, 0, 0.02};
    if (k > 0) f = {mix(f.color, paint.color, k), mix(f.rough, paint.rough, k), 0, f.grain};
  }
  if (m == collar) f = {hex(0x44287A), 0.46, 0, 0.02};
  if (m == grip) f = {hex(0x2E3132), 0.46, 0, 0.05};
  if (m == neck) f = {hex(0x141516), 0.6, 0, 0};
  return f;
}
static float3 textured(float3 n, float3 p, float grain) {
  if (grain <= 0) return n;
  float2 e = p.xy * 7.6;
  float c = noise(e);
  return normalize(n + grain * 3 * float3(c - noise(e + float2(0.35, 0)), c - noise(e + float2(0, 0.35)), 0));
}
// `blur` widens every edge, standing in for a rough surface.
constant float3 window = float3(-0.5312, -0.5988, 0.5988);
static float3 room(float3 d, float blur) {
  float3 c = mix(float3(0.20, 0.17, 0.13), float3(0.62, 0.70, 0.80),
                 smoothstep(0.35 - blur * 0.4, 1.0 + blur * 0.2, d.z * 0.5 + 0.5)) * 0.78;
  float3 a = normalize(cross(window, float3(0, 0, 1))), b = cross(a, window);
  float f = 0.10 + blur, k = dot(d, window);
  if (k > 0) {
    float2 q = float2(dot(d, a), dot(d, b)) / k, e = abs(q) - float2(0.62, 0.42);
    c += float3(1.0, 0.955, 0.88) * 5.9 * smoothstep(f, -f, e.x) * smoothstep(f, -f, e.y)
      * mix(0.72, 1.15, smoothstep(-0.42, 0.42, q.y));
  }
  float3 r = float3(0.8936, 0.1039, 0.4364);
  k = dot(d, r);
  if (k > 0) {
    float2 q = float2(d.y * r.x - d.x * r.y, d.z - r.z) / k;
    c += float3(0.75, 0.86, 1.0) * 1.1 * smoothstep(0.55 + blur, 0.35 - blur, abs(q.x))
      * smoothstep(0.22 + blur, 0.08 - blur, abs(q.y));
  }
  return c;
}

// MARK: Light

static bool march(thread float3 &p, float3 d, float far, constant ControlScene &u, Lean l,
                  texture2d<float> t, thread int &m, int steps) {
  float s = 0;
  for (int i = 0; i < steps; i++) {
    Hit h = map(p + d * s, u, l, t);
    if (h.d < 0.008) {
      p += d * s;
      m = h.m;
      return true;
    }
    s += h.d;
    if (s > far || (d.z > 0 && p.z + d.z * s > 28)) break;
  }
  p += d * min(s, far);
  m = nothing;
  return false;
}
static float3 cosine(float3 n, float2 x) {
  float z = 1 - 2 * x.x, a = x.y * 2 * pi, r = sqrt(max(0.0, 1 - z * z));
  return normalize(n + 0.999 * float3(r * cos(a), r * sin(a), z));
}
static float3 facet(float3 n, float rough, float2 x) {
  float a = rough * rough, c = sqrt((1 - x.x) / (1 + (a * a - 1) * x.x)), q = sqrt(max(0.0, 1 - c * c));
  float3 t = normalize(cross(n, abs(n.z) < 0.9 ? float3(0, 0, 1) : float3(1, 0, 0))), b = cross(n, t);
  return normalize(t * q * cos(x.y * 2 * pi) + b * q * sin(x.y * 2 * pi) + n * c);
}
static float shade(float c, float a) { return c / (c * (1 - a * 0.5) + a * 0.5); }

/// The eye sits above each control, close enough that a pressed cap draws away.
constant float3 eye = float3(0, 28, 250);
static float outline(float2 p, constant ControlScene &u) {
  int kind = int(u.form.x);
  if (kind == plateKind) return box(p, u.form.yz, 5.2);
  if (kind == pillKind) return pill(p, u.form.y) - 15.6;
  return length(p) - (kind == stickKind ? 56.5 : 31.4);
}
/// Radiance along one path. On bare screen only alpha: the light a control takes away.
static float4 path(float2 q, constant ControlScene &u, Lean l, texture2d<float> t, uint index,
                   thread uint &seed, float4 shift) {
  float3 d = normalize(float3(q, 0) - eye), p = eye + d * ((30 - eye.z) / d.z);
  float3 through = 1, light = 0;
  float4 low = fract(shift + float(index) * float4(0.8566749, 0.7338919, 0.6287067, 0.5385973));
  for (int b = 0; b < 4; b++) {
    int m;
    float3 from = p;
    bool hit = march(p, d, 300, u, l, t, m, 110);
    if (d.z < 0 && (!hit || p.z < table)) {
      float3 g = from + d * ((table - from.z) / d.z);
      if (outline(g.xy, u) > 0) {
        if (b > 0) {
          light += through * 0.30;
          break;
        }
        float3 w = cosine(float3(0, 0, 1), low.xy);
        // Let the shadow run out before the picture does.
        float2 rim = u.tile.xy * 0.5 - abs(g.xy) * u.tile.z;
        float fade = smoothstep(0.0, 12.0, min(rim.x, rim.y));
        bool hidden = march(g, w, 90, u, l, t, m, 60);
        return float4(0, 0, 0, hidden ? fade * dot(room(w, 0), float3(0.3, 0.6, 0.1)) * 0.80 : 0);
      }
    }
    if (!hit) {
      light += through * min(room(d, 0), 8);
      break;
    }
    float3 n = normal(p, u, l, t);
    bool turning = m == collar || m == grip || m == neck;
    float3 at = turning ? local(p, l) : p;
    Finish f = finish(m, at, n, u, t);
    float3 g = textured(n, at, f.grain), v = -d;
    if (dot(g, v) < 0.01) g = n;
    float nv = max(dot(g, v), 0.02);
    p += n * 0.03;
    float3 base = mix(float3(0.045), f.color, f.metal);
    float edge = base.y + (1 - base.y) * pow(1 - nv, 5.0) * (1 - f.rough * 0.6);
    float mirror = f.metal >= 0.999 ? 1 : clamp(max(edge, f.metal), 0.12, 0.9);
    float3 x = b == 0 ? low.xyz : float3(random(seed), random(seed), random(seed));
    if (x.z < mirror) {
      float3 h = facet(g, f.rough, x.xy);
      float vh = dot(v, h);
      if (vh <= 0) break;
      d = reflect(-v, h);
      float nl = dot(g, d), a = f.rough * f.rough;
      if (nl <= 0 || dot(d, n) <= 0) break;
      through *= (base + (1 - base) * pow(1 - vh, 5.0)) * shade(nl, a) * shade(nv, a) * vh
        / (nv * max(dot(g, h), 1e-3)) / mirror;
    } else {
      through *= f.color * (1 - f.metal) * (1 - edge) / (1 - mirror);
      d = cosine(g, x.xy);
      if (dot(d, n) <= 0) break;
    }
  }
  return float4(min(light, 9), 1);
}

// The same scene without random paths, for a stick that has to move this frame.
static float cone(float3 p, float3 d, float width, constant ControlScene &u, Lean l, texture2d<float> t) {
  float s = 0.6, open = 1;
  for (int i = 0; i < 14 && s < 60; i++) {
    float h = map(p + d * s, u, l, t).d;
    open = min(open, 0.5 + 0.5 * h / (width * s));
    if (open <= 0) return 0;
    s += clamp(abs(h), 0.6, 7.0);
    if (p.z + d.z * s > 20) break;
  }
  return smoothstep(0.0, 1.0, open);
}
struct Sample { float4 c; float3 at; bool cap; };
static Sample direct(float2 q, constant ControlScene &u, Lean l, texture2d<float> t) {
  float3 d = normalize(float3(q, 0) - eye), p = eye + d * ((30 - eye.z) / d.z);
  int m;
  if (outline(q, u) > 3 || !march(p, d, 300, u, l, t, m, 64) || (p.z < table && outline(p.xy, u) > 0)) {
    float far = outline(q - float2(2, 4), u);
    return {float4(0, 0, 0, 0.45 * exp(-max(far + 2, 0.0) / 5) * smoothstep(17.0, 9.0, far)), p, false};
  }
  float3 n = normal(p, u, l, t);
  bool turning = m == collar || m == grip || m == neck;
  float3 at = turning ? local(p, l) : p;
  Finish f = finish(m, at, n, u, t);
  float3 g = textured(n, at, f.grain), v = -d;
  float nv = max(dot(g, v), 0.02);
  float3 s = p + n * 0.1, r = reflect(-v, g);
  if (dot(r, n) < 0.05) r = normalize(r + n * 0.1);
  float sun = cone(s, window, 0.42, u, l, t), sky = cone(s, normalize(n + float3(0, 0, 0.8)), 0.85, u, l, t);
  float clear = cone(s, r, 0.10 + f.rough * 0.55, u, l, t);
  float3 base = mix(float3(0.045), f.color, f.metal);
  float3 spec = base + (1 - base) * pow(1 - nv, 5.0) * (1 - f.rough * 0.6);
  float3 c = spec * mix(float3(0.10) * (0.4 + sky), room(r, f.rough * f.rough * 2.4), clear)
    * mix(0.25, 1.0, smoothstep(-0.35, 0.25, r.z));
  float3 diffuse = float3(1.0, 0.955, 0.88) * 1.45 * max(dot(g, window), 0.0) * sun
    + mix(float3(0.16, 0.14, 0.11), float3(0.45, 0.50, 0.56), n.z * 0.5 + 0.5) * sky;
  c += f.color * (1 - f.metal) * diffuse;
  return {float4(c, 1), at, m == collar || m == grip};
}
static float3 develop(float3 c) {
  c = max(c, 0) * 0.66;
  c = saturate(c * (2.51 * c + 0.03) / (c * (2.43 * c + 0.59) + 0.14));
  return pow(c, 1 / 2.2);
}
static float2 place(float2 px, constant ControlScene &u) {
  return (px / u.tile.w - u.tile.xy * 0.5) / u.tile.z;
}
/// Where a point on the resting cap falls in the resting picture.
static float2 seen(float3 p, constant ControlScene &u) {
  float2 q = eye.xy + (p.xy - eye.xy) * (eye.z / (eye.z - p.z));
  return q * u.tile.z / u.tile.xy + 0.5;
}
/// Beyond this the cap never reaches, so the traced picture is used as it is.
constant float still = 49;
static float4 moving(float2 px, constant ControlScene &u, texture2d<float> t, texture2d<float> lost,
                     texture2d<float> bare, bool correct, thread float &cap) {
  constexpr sampler s(filter::linear, address::clamp_to_edge);
  Lean l = lean(u);
  float2 size = u.tile.xy * u.tile.w;
  if (correct && length(place(px + 0.5, u)) > still) return lost.read(uint2(px));
  int count = correct && u.trace.x > 0 ? int(u.trace.x) : 4;
  // Near rest the dish wears the correction measured with the cap in place. Further
  // out it takes the one measured with the cap lifted out, which has no hole in it.
  float away = smoothstep(0.02, 0.3, length(u.pose.yz));
  float4 sum = 0;
  cap = 0;
  for (int i = 0; i < count; i++) {
    float2 at = px + (count == 2 ? float2(i, 1 - i) : float2(i & 1, i >> 1)) * 0.5 + 0.25;
    Sample x = direct(place(at, u), u, l, t);
    float4 c = float4(develop(x.c.rgb) * x.c.a, x.c.a);
    cap += x.cap ? 1.0 / count : 0;
    if (correct) {
      if (x.cap) {
        float2 uv = seen(x.at, u);
        float4 k = lost.sample(s, uv);
        if (k.a < 0.98) k = lost.sample(s, uv - normalize(uv - 0.5) * 2 / size);
        if (k.a > 0.98) c.rgb = saturate(c.rgb + k.rgb);
      } else {
        float4 k = lost.read(uint2(at)), b = bare.read(uint2(at));
        c.rgb = saturate(c.rgb + mix(k.a == 0 ? k.rgb : b.rgb, b.rgb, away));
      }
    }
    sum += c / count;
  }
  return sum;
}
}

struct ControlVertex { float4 position [[position]]; };
vertex ControlVertex controlVertex(uint i [[vertex_id]]) {
  float2 p = float2((i << 1) & 2, i & 2);
  return {float4(p * float2(2, -2) + float2(-1, 1), 0, 1)};
}
/// Adds one batch of paths to a running total.
fragment float4 controlTrace(ControlVertex in [[stage_in]], constant ControlScene &u [[buffer(0)]],
                             texture2d<float> t [[texture(0)]]) {
  using namespace control;
  uint2 id = uint2(in.position.xy);
  uint seed = id.x * 1973u + id.y * 9277u * 4099u + uint(u.trace.y) * 26699u;
  uint pixel = id.x * 7919u + id.y * 104729u + 17u;
  pcg(seed);
  pcg(pixel);
  float4 shift = float4(random(pixel), random(pixel), random(pixel), random(pixel));
  Lean l = lean(u);
  float4 sum = 0;
  for (int i = 0; i < int(u.trace.x); i++) {
    uint n = uint(u.trace.y) + i;
    float2 j = fract(shift.wx + float(n) * float2(0.7548777, 0.5698403));
    sum += path(place(in.position.xy - 0.5 + j, u), u, l, t, n, seed, shift);
  }
  return sum / u.trace.w;
}
fragment float4 controlDevelop(ControlVertex in [[stage_in]], texture2d<float> total [[texture(0)]]) {
  float4 c = total.read(uint2(in.position.xy));
  float a = saturate(c.a);
  return float4(control::develop(c.rgb / max(a, 1e-3)) * a, a);
}
fragment float4 controlLive(ControlVertex in [[stage_in]], constant ControlScene &u [[buffer(0)]],
                            texture2d<float> t [[texture(0)]], texture2d<float> lost [[texture(1)]],
                            texture2d<float> bare [[texture(2)]]) {
  float cap;
  return control::moving(in.position.xy - 0.5, u, t, lost, bare, u.trace.z > 0.5, cap);
}
/// What the live picture of the resting stick lacks. Alpha tells the cap from the dish.
fragment float4 controlLost(ControlVertex in [[stage_in]], constant ControlScene &u [[buffer(0)]],
                            texture2d<float> t [[texture(0)]], texture2d<float> traced [[texture(1)]]) {
  float4 real = traced.read(uint2(in.position.xy));
  if (length(control::place(in.position.xy, u)) > control::still) return real;
  float cap;
  float4 live = control::moving(in.position.xy - 0.5, u, t, t, t, false, cap);
  return float4(real.rgb - live.rgb, cap > 0.5 ? 1 : 0);
}
