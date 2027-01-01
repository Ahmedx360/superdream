#include <metal_stdlib>
using namespace metal;

// One instanced stroke is 96 bytes. Paths and chip positions are in the
// arena's coordinates, so both the actors and the floor occlude the paint.
struct MoveStroke {
  float4 a, b, c, d, tint, style;
};
struct MoveBrushOut {
  float4 position [[position]];
  float2 uv;
  float4 tint [[flat]];
  float4 style [[flat]];
};

vertex MoveBrushOut moveBrushVertex(uint v [[vertex_id]],
                                    uint i [[instance_id]],
                                    constant float4x4 &clip [[buffer(0)]],
                                    constant MoveStroke *items [[buffer(1)]]) {
  MoveStroke s = items[i];
  float4 p = v == 0 || v == 5 ? s.a : (v == 1 ? s.b : (v == 4 ? s.d : s.c));
  float2 uv = float2(v == 1 || v == 2 || v == 3, v >= 2 && v <= 4);
  return {clip * p, uv, s.tint, s.style};
}

static float brushHash(float2 p) {
  float3 a = fract(float3(p.xyx) * float3(.1031f, .1030f, .0973f));
  a += dot(a, a.yzx + 33.33f);
  return fract((a.x + a.y) * a.z);
}
static float brushNoise(float2 p) {
  float2 t = fract(p), i = floor(p);
  t *= t * (3 - 2 * t);
  return mix(mix(brushHash(i), brushHash(i + float2(1, 0)), t.x),
             mix(brushHash(i + float2(0, 1)), brushHash(i + 1), t.x), t.y);
}
static float brushCloud(float2 p) {
  float2 q = float2(.8f * p.x - .6f * p.y, .6f * p.x + .8f * p.y) * 2.3f;
  return brushNoise(p) * .62f + brushNoise(q) * .27f +
         brushNoise(q * 2.09f + 4.1f) * .11f;
}
static float brushEdge(float w, float x, float sharp) {
  return 1 - smoothstep(w - sharp, w + sharp, x);
}

static float stoneFault(float2 q);

fragment half4 moveBrushPaint(MoveBrushOut s [[stage_in]]) {
  int ink = int(s.style.w);
  float2 p = s.uv * 2 - 1;
  float3 col = s.tint.rgb;
  float power = s.tint.a;
  float3 param = s.style.xyz;
  float r2 = dot(p, p);
  float gray = 0, cover = 0;
  float x = abs(p.x), y = abs(p.y);
  if (ink == 0) { // Small emitter and its wide reflected light
    float l = max(0.f, 1 - r2);
    gray = l * l / (1 + param.x * r2);
  } else if (ink == 1) { // Thin, pointed shard of light
    float r = x + .32f * y * y;
    gray = (1 - smoothstep(.1f, 1.f, r)) * min(1.f, (1 - y) * 6);
    cover = .6f * gray;
  } else if (ink == 2) { // Branching electrical discharge
    float core = brushEdge(.135f, x, .055f);
    float line = brushEdge(.34f, x, .085f);
    gray = .28f * max(0.f, 1 - x) * (1 - x) + .62f * line;
    col = mix(col, float3(1, .97f, .76f), core);
    gray += core * .73f;
    cover = .78f * line;
  } else if (ink == 3) { // Anamorphic glint
    float blade = max(0.f, 1 - x - y - 32 * x * y);
    gray = blade * blade + .36f * max(0.f, 1 - r2) / (1 + 18 * r2);
    cover = .42f * blade;
  } else if (ink == 4) { // Broken travelling shock edge
    float r = sqrt(r2);
    float f = r - param.x;
    float aa = max(.002f, fwidth(r));
    float width = max(aa, param.y);
    float edge = brushEdge(width, abs(f), aa);
    float mask = .72f + .28f * sin(atan2(p.y, p.x) * 7 + param.z);
    gray = (edge + .32f * exp2(-abs(f) * 32)) * mask;
    cover = edge * .7f;
  } else if (ink == 5) { // Dendrites branching around a spreading front
    if (r2 > 1)
      discard_fragment();
    float r = sqrt(r2);
    float2 q = p;
    float ridge = 1.f;
    for (int a = 0; a < 3; ++a) {
      float2 cell = abs(fract(q * float2(2.5f, 4.2f)) - .5f);
      ridge = min(ridge, min(abs(q.y), .2f * cell.x + .03f * cell.y));
      q = float2(.5f * q.x + .866025f * q.y, -.866025f * q.x + .5f * q.y);
    }
    float b = brushCloud(p * 3 + param.y);
    float ends = param.x - r - .36f * (b - .48f);
    float start =
        smoothstep(-.034f, .04f, ends) * (1 - smoothstep(.66f, 1.f, r));
    float ice = 1 - smoothstep(.002f, .013f, ridge);
    float shine = 1 - smoothstep(.0f, .14f, ends);
    col = mix(col, float3(.73f, 1, 1),
              saturate(.22f * ice + .58f * shine + .22f * b));
    gray = start * (.41f + .47f * ice + .34f * b + .43f * shine);
    cover = start * (.6f + .4f * ice);
  } else if (ink == 6) { // Swept, tapered ribbons
    float t = saturate(param.x + param.y * s.uv.y);
    float k = 4 * t * (1 - t);
    float bristle = .63f + .37f * cos(p.x * 25 + t * 9 + param.z);
    float shape = k * (.58f + .23f * bristle);
    float edge = 1 - smoothstep(shape * .59f, shape + .05f, x);
    gray = k * edge * (.74f + .5f * bristle);
    cover = gray * .70f;
  } else {
    // A single fracture field for the entire arena. The vein exists in
    // material coordinates before the first step and stays in place
    // while the hot front races along it and cools to glass behind it.
    float span = param.x, t = param.y;
    float2 q = p * float2(3.3f, span * .5f + 3.3f) + float2(0, span * .5f);
    float2 end = q - float2(0, span);
    float crater = length(end), origin = length(q);
    float side = brushNoise(float2(q.y * 2.41f, 15.83f)) - .5f;
    float warp = brushCloud(q * 1.81f + 1.27f) - .5f;
    float x = q.x - .39f * side - .34f * warp;
    float along = smoothstep(-159.f, -23.f, t);
    float delta = q.y - span * along;
    float running =
        smoothstep(-172.f, -147.f, t) * (1.f - smoothstep(-8.f, 65.f, t));
    float pass = (1.f - smoothstep(.12f, 1.18f, delta + warp)) *
                 smoothstep(-4.6f, -1.4f, delta);
    pass *= running * smoothstep(-.7f, .1f, q.y) *
            (1.f - smoothstep(span, span + .61f, q.y));
    float fissure = saturate(1.f - abs(x) * .73f) * pass;
    float cross =
        smoothstep(-65.f, -4.f, t) * (1.f - smoothstep(39.f, 89.f, t));
    float pressure =
        smoothstep(-416.f, -234.f, t) * (1.f - smoothstep(-123.f, -43.f, t));
    float stomp =
        smoothstep(-185.f, -157.f, t) * (1.f - smoothstep(-155.f, -109.f, t));
    float spread = .32f + .86f * smoothstep(-51.f, 9.f, t) +
                   1.34f * smoothstep(-1.f, 25.f, t);
    float source =
        pressure * (1.f - smoothstep(.49f, 1.46f + .52f * stomp,
                                     origin + .43f * warp - .38f * param.z));
    float dest =
        cross * (1.f - smoothstep(-.74f, .41f, crater - spread + .44f * warp));
    float mask = max(source, max(dest, fissure));
    if (mask < .002f)
      discard_fragment();
    float2 bed = q + .37f * float2(warp, side * .81f) +
                 .086f * float2(brushNoise(q * 7.f), brushNoise(q * 12.f));
    float planes = stoneFault(bed * float2(1.65f, 1.22f));
    float detail = brushCloud(q * 9.3f);
    float fiss = min(planes * .81f, abs(x) * .69f + .47f * (1.f - pass));
    float force = .43f * source + .48f * fissure + .22f * stomp + .61f * dest;
    float aa = clamp(fwidth(fiss), .003f, .026f);
    float size = max(.005f, .009f + .097f * force * force + .052f * warp +
                                .041f * (detail - .5f));
    float molten = (1.f - smoothstep(size - aa, size + aa, fiss)) *
                   smoothstep(.09f, .54f, mask);
    float edge = exp2(-fiss * 17.f);
    float cell =
        smoothstep(.37f, .82f,
                   force + .18f * warp + .23f * detail - .41f * crater) *
        dest;
    float light = saturate((.93f * molten + cell + .13f * edge) *
                           (.49f + detail * .58f + force * .64f));
    float3 stone =
        mix(float3(.011, .008, .019), float3(.086, .051, .044), detail);
    float3 crust = stone + float3(.49, .029, .001) * (edge + cell) * force;
    float3 magma =
        mix(float3(.95, .019, .001), float3(1.6, .61, .024), light * light);
    col = mix(crust, magma, saturate(molten + cell)) +
          float3(.5, .037, .001) * force * edge;
    cover = smoothstep(.0f, .68f, mask + .071f * warp) *
            smoothstep(.0f, .16f, mask);
    gray = cover;
  }
  return half4(half3(col * (power * gray)), half(saturate(cover * power)));
}

struct ShardOut {
  float4 position [[position]];
  float3 normal;
  float3 view;
  float3 local;
  float4 style [[flat]]; // heat, edge, seed, size
  float2 bend [[flat]];
  float crystal [[flat]];
};

// Chamfer each corner of the hexagonal cross section. A shoulder, an
// inclined broken face and a cap share their vertices. Crystal and lava
// use different profiles even if their trajectories happen to coincide.
static float3 cutStone(MoveStroke s, uint id) {
  bool ice = s.style.y > 0;
  float seed = s.b.w;
  if (id == 36)
    return 0;
  if (s.style.y < 0) {
    if (id == 37)
      return float3(0, 0, 1);
    float a = float(id % 12) * .52359878f;
    float2 d = float2(cos(a), sin(a));
    if (id < 12)
      return float3(d * .51f, .085f);
    if (id < 24)
      return float3(d, .51f);
    return float3(d * .62f, .91f);
  }
  if (id == 37)
    return ice ? float3(.26f * cos(seed * 24.37f), -.32f * sin(seed * 15.1f),
                        1.f)
               : float3(.06f, .08f, .91f);
  float k = float((id % 12) / 2);
  float tilt = ((id & 1u) ? 1.f : -1.f) * (ice ? .019f + .016f * seed : .137f);
  float angle = k * 1.04719755f + tilt;
  float2 direction = float2(cos(angle), sin(angle));
  float bevel = .89f + .13f * cos(k * 2.33f + 7.f * seed);
  float chip = .88f + .2f * cos(k * 1.97f + 13.1f * seed);
  float bias = dot(direction, float2(cos(seed * 17), sin(seed * 17)));
  if (ice) {
    if (id < 12)
      return float3(direction * bevel * (.47f + .53f * chip), .003f);
    float shoulder =
        clamp(s.a.w - .04f + bias * (.06f + .24f * seed), .29f, .895f);
    if (id < 24)
      return float3(direction * bevel, shoulder);
    return float3(direction * bevel * .963f + float2(.011, .004),
                  shoulder + .012f);
  }
  if (id < 12)
    return float3(direction * chip * .68f, .006f);
  if (id < 24)
    return float3(direction * bevel, .42f + .22f * chip + .14f * bias);
  return float3(direction * (.51f + .32f * chip) + float2(-.11, .09),
                .84f + .14f * bias + .05f * bevel);
}

vertex ShardOut moveShardVertex(uint v [[vertex_id]], uint i [[instance_id]],
                                constant float4x4 &clip [[buffer(0)]],
                                constant MoveStroke *items [[buffer(1)]],
                                constant float4 &eye [[buffer(2)]]) {
  MoveStroke s = items[i];
  uint side = v / 18, next = (side + 1) % 12, face = (v / 3) % 6;
  uint a = side + 12 * (face / 2), b = next + 12 * (face / 2);
  uint3 ids = face == 4    ? uint3(side + 24, next + 24, 37)
              : face == 5  ? uint3(side, 36, next)
              : (face & 1) ? uint3(b, b + 12, a + 12)
                           : uint3(a, b, a + 12);
  float3 q = cutStone(s, ids.x), j = cutStone(s, ids.y), k = cutStone(s, ids.z);
  float3 local = v % 3 == 0 ? q : (v % 3 == 1 ? j : k);
  float3x3 shape = float3x3(s.c.xyz, s.d.xyz, s.b.xyz);
  float3 n = normalize(cross(shape * (j - q), shape * (k - q)));
  float3 point = s.a.xyz + shape * local;
  if (s.style.y < 0) {
    float3 at = normalize(local - float3(0, 0, .5));
    n = normalize(shape * float3(at.xy, at.z * .74f));
  }
  float size = length(s.c.xyz);
  float chamfer =
      s.style.y < 0
          ? -1.f
          : (((side % 2 == 0 && face < 4) || face == 2 || face == 3) ? 1.f
                                                                     : 0.f);
  float2 normal = (clip * float4(n, 0)).xy * float2(1, -1);
  return {clip * float4(point, 1),
          n,
          eye.xyz - point,
          local,
          float4(s.style.x, chamfer, s.b.w, size),
          normal,
          s.style.y};
}

// Distance to the fracture bisector in material space. Both adjacent
// rock planes sample the same point at the edge.
static float stoneFault(float2 q) {
  float2 cell = floor(q);
  float2 p = fract(q);
  float first = 9, second = 9;
  for (int j = -1; j <= 1; ++j) {
    for (int i = -1; i <= 1; ++i) {
      float2 delta = float2(i, j);
      float2 site =
          float2(brushHash(cell + delta), brushHash(15.71f - cell - delta));
      float2 gap = delta + .13f + site * .74f - p;
      float r = dot(gap, gap);
      second = min(second, max(first, r));
      first = min(first, r);
    }
  }
  return sqrt(second) - sqrt(first);
}

fragment half4 moveShardPaint(ShardOut s [[stage_in]]) {
  float3 V = normalize(s.view);
  float3 n = dot(s.normal, V) > 0 ? s.normal : -s.normal;
  float h = s.style.x, seed = s.style.z;
  float t = saturate(s.local.z);
  // During the first flurries and as the wind dies, the small loose
  // crystals still catch the light outside the interval of refraction.
  if (s.crystal > 0) {
    float fresnel = pow(1.f - saturate(dot(V, n)), 3.f);
    float key = saturate(dot(n, normalize(float3(-.31, .78, .53))));
    float3 body = mix(float3(.046, .22, .47), float3(.34, .73, .97), key);
    return half4(
        half3(body + float3(.60, .72, .97) * (fresnel + .17f * s.style.y)),
        1.h);
  }
  if (s.style.y < 0) {
    // Thicker molten ejecta retain a bright interior as a skin of
    // dark glass forms on the cooling upper side. Creamy edge and key
    // reflections move separately from that skin.
    n = normalize(n);
    float3 key = normalize(float3(.35, .91, .31));
    float hot = .62f * (h - .87f) + .21f - .32f * dot(n, key) + .14f * seed;
    float rind =
        brushCloud(2.43f * s.local.xy + float2(.71f, 3.31f) * t + 36.f * seed);
    hot += .81f * (rind - .51f);
    float rim = pow(1.f - saturate(abs(dot(V, n))), 3.f);
    float highlight = pow(saturate(dot(reflect(-V, n), key)), 18.f);
    float3 base = mix(float3(.066, .003, .009), float3(1.01, .047, .002),
                      smoothstep(.04f, .28f, hot));
    base = mix(base, float3(2.4, .61, .024), smoothstep(.19f, .76f, hot));
    base += float3(.37, .48, .28) * smoothstep(.69f, .98f, hot);
    base += float3(.98, .32, .02) * rim + float3(1.14, .89, .53) * highlight;
    return half4(half3(base), .5h);
  }
  float2 p =
      (s.local.xy * float2(.73, 1.02) + t * float2(.63, 1.82)) + seed * 63.7f;
  float grain = brushCloud(p * 7.2f);
  float bed = brushNoise(p * 3.5f);
  float fault = stoneFault(p * 1.23f + grain * .14f);
  float aa = clamp(fwidth(fault) * .61f, .002f, .11f);
  float trench = (1.f - smoothstep(.003f, .041f + aa, fault)) *
                 smoothstep(.16f, .62f, bed);
  float lit = saturate(dot(n, normalize(float3(-.43, .89, .37))));
  float occ = smoothstep(-.06f, .4f, t) * .77f + .23f;
  float3 rock = mix(float3(.014, .008, .018), float3(.12, .074, .095), grain);
  rock *= (.32f + .56f * lit + .37f * s.style.y) * occ;
  float rim = pow(1.f - saturate(dot(V, n)), 3.5f);
  float3 edge = float3(.33, .13, .074) * (rim * .65f + lit * .17f) *
                (.61f + .39f * grain);
  float slag = .52f * (1.f - t) + .52f * max(0.f, -n.y) + .43f * bed +
               .21f * grain + .27f * s.style.y;
  float melt = saturate(h * (slag + trench * .62f));
  float3 heat = mix(float3(.55, .019, .0004), float3(1.6, .44, .009),
                    smoothstep(.65f, .98f, melt));
  heat += float3(.61, .57, .18) * smoothstep(.941f, 1.f, melt) * grain;
  float3 color =
      rock + edge +
      heat * (.66f * pow(melt, 4.f) + melt * .067f + trench * .43f * h);
  return half4(half3(color), .5h);
}

fragment half4 moveIcePaint(ShardOut s [[stage_in]],
                            texture2d<half> scene [[texture(0)]]) {
  constexpr sampler linear(filter::linear, address::clamp_to_edge);
  float3 V = normalize(s.view);
  float3 n = dot(s.normal, V) > 0 ? s.normal : -s.normal;
  float rim = pow(1.f - saturate(dot(V, n)), 3.f);
  float t = saturate(s.local.z), seed = s.style.z;
  float2 p = s.local.xy + float2(.84, 1.47) * t + seed * 19.f;
  float grain = brushCloud(p * 6.7f);
  float frost = brushCloud(s.local.xy * float2(14, 1.61) +
                           t * float2(2.87, 5.3) + seed * 35.4f);
  float fracture = stoneFault(p * 1.46f + grain * .08f);
  float crack =
      (1.f -
       smoothstep(.002f, .015f + min(.023f, fwidth(fracture)), fracture)) *
      smoothstep(.46f, .77f, frost) * (1.f - smoothstep(.44f, .92f, t));
  float2 uv = s.position.xy / float2(scene.get_width(), scene.get_height());
  float facing = saturate(dot(n, V));
  float thick = s.style.w * (.51f + facing * .75f) * (1.24f - .81f * t);
  float2 ray = s.bend * min(.048f, thick * .41f * s.position.w);
  ray *= .74f + grain * .21f + crack * .33f;
  float3 background = float3(scene.sample(linear, uv - ray, level(0)).rgb);
  float3 internal = float3(scene.sample(linear, uv + ray * .57f, level(0)).rgb);
  // Offset the colour channels on the internal ray. The trapped seams
  // are sampled on two planes within the glass so they show parallax.
  float2 prism = ray * (.071f + .084f * rim);
  float3 separation = float3(
      scene.sample(linear, uv - ray - prism, level(0)).r, half(background.g),
      scene.sample(linear, uv - ray + prism, level(0)).b);
  float3 filtered = mix(separation, internal, .21f + .32f * rim);
  float haze = brushCloud(p * 2.84f + ray * 18.f + seed);
  float2 layer = p + 1.71f * ray + float2(haze * .19f, frost * .06f);
  float trace = stoneFault(layer * 1.38f + float2(3.84f, 1.46f));
  float seam =
      (1.f - smoothstep(.002f, .027f, trace)) * smoothstep(.51f, .66f, haze);
  float3 beam = normalize(float3(-.67, .71, -.27));
  float diffuse = .5f + .5f * dot(beam, n);
  float direct = pow(saturate(dot(n, normalize(beam + V))), 74.f);
  float caustic = pow(.5f + .5f * cos(8.f * t + 5.26f * grain +
                                      dot(n, V) * 14.f + seed * 17.5f),
                      7.f);
  float3 absorb = exp2(-thick * float3(11, 4.1, 1.67));
  float3 glacier =
      mix(float3(.001, .019, .092), float3(.041, .52, 1.44),
          saturate(.98f * diffuse * diffuse + .19f * t + .16f * seed - .082f));
  float3 color = .99f * filtered * absorb + glacier * (1.f - .83f * absorb);
  float glint =
      smoothstep(.63f, .85f, diffuse * .44f + frost * .37f + grain * .35f);
  color += float3(.06, .51, 1.31) *
           (.17f * caustic + .44f * rim + .053f * frost + .18f * seam);
  // Fresnel highlights vary with the angle of the narrow bevel. Do not
  // draw a white stripe around every tip regardless of light direction.
  float edge = s.style.y *
               (.09f + diffuse * .29f + glint * .51f + grain * .26f) *
               (.42f + .63f * rim);
  float frostCap = smoothstep(.51f, .67f, grain + .23f * diffuse) *
                   smoothstep(.69f, .984f, t);
  float reflected = .12f * glint + .24f * s.style.x * rim + direct * 2.14f;
  color += float3(.64, 1.14, 1.45) *
           (edge + crack * .78f + frostCap * .43f + reflected);
  color += float3(.56, .97, 1.28) * smoothstep(.46f, .69f, s.style.x) * seam;
  return half4(half3(color), .5h);
}

// The hot free surface moves on the same trajectory as its droplets.
// A circle perpendicular to the velocity narrows into the tip. Its radius
// and surface features travel along the stream at the speed of the fluid.
struct LavaOut {
  float4 position [[position]];
  float3 normal;
  float3 view;
  float3 coordinate;
  float2 flow;
};
vertex LavaOut moveLavaVertex(uint v [[vertex_id]], uint i [[instance_id]],
                              constant float4x4 &clip [[buffer(0)]],
                              constant MoveStroke *items [[buffer(1)]],
                              constant float4 &eye [[buffer(2)]]) {
  MoveStroke s = items[i];
  uint corner = v % 6;
  float u = float(v / 60 + (corner == 2 || corner == 3 || corner == 4)) / 18.f;
  float j = float(((v / 6) % 10 + (corner >= 1 && corner <= 3)) % 10);
  float phase = s.c.z, seed = s.c.w;
  float k = mix(s.c.x, s.c.y, u);
  float3 up = float3(0, 1, 0);
  float3 side = normalize(cross(s.b.xyz, up));
  float3 tangent = normalize(s.b.xyz + up * (s.b.w * 4.f * (1.f - 2.f * k)));
  float3 across = cross(tangent, side);
  float a = .62831853f * j + 4.f * seed + 3.7f * k;
  float2 cs = float2(cos(a), sin(a));
  float3 normal = side * cs.x + across * cs.y;
  float rel = k - phase;
  float ripple = sin(rel * 37.f + seed * 11.f);
  float beads = .72f + .31f * ripple + .21f * cos(rel * 71.f + seed * 3.79f);
  float neck =
      (.79f + .19f * ripple + .14f * cos(rel * 53.f + 3.f * a)) *
      mix(1.f, smoothstep(.43f, .94f, beads), smoothstep(.15f, .57f, k));
  neck *= 1.f - smoothstep(.36f, .85f, k);
  float head = smoothstep(0.f, .18f, u) * (1.f - smoothstep(.82f, 1.f, u));
  float w = s.a.w * neck * (1.04f - .76f * k) * head *
            smoothstep(0.f, .12f, s.c.y - s.c.x);
  float3 path = s.a.xyz + k * s.b.xyz + up * (4.f * s.b.w * k * (1.f - k));
  path += side * (k * (1.f - k) * s.a.w * 1.31f * sin(k * 14.f + seed * 31.f) +
                  w * .28f * sin(rel * 27.f));
  float3 p = path + normal * w;
  return {clip * float4(p, 1), normal, eye.xyz - p, float3(cs, rel * 4.73f),
          float2(seed, k)};
}

fragment half4 moveLavaPaint(LavaOut s [[stage_in]]) {
  float3 n = normalize(s.normal), v = normalize(s.view);
  float2 p =
      s.coordinate.xy + float2(.45f, 1.86f) * s.coordinate.z + s.flow.x * 54.f;
  float grit = brushCloud(p * 3.31f);
  float cool = brushCloud(p * float2(2.91f, .77f) + grit * .39f);
  float edge = 1.f - saturate(abs(dot(n, v)));
  float veining = stoneFault(p * 1.7f + float2(grit, cool) * .18f);
  float crust = smoothstep(.59f, .71f, cool + grit * .17f + .32f * s.flow.y);
  float seam = 1.f - smoothstep(.021f, .067f, veining);
  float path = saturate(.93f - .58f * edge + .55f * grit - .43f * cool -
                        .57f * s.flow.y);
  float3 color = mix(float3(.89f, .019f, 0), float3(1.24f, .39f, .001f),
                     smoothstep(.27f, .48f, path));
  color = mix(color, float3(1.72f, .99f, .23f),
              smoothstep(.68f, .79f, path + .18f * seam));
  color = mix(color, float3(.23f, .006f, .001f), crust * (1.f - seam) * .89f);
  color += pow(edge, 4.f) * float3(.67f, .33f, .01f);
  return half4(half3(color), .5h);
}
