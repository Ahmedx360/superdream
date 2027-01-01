#include <metal_stdlib>
using namespace metal;

namespace atmosphere {
struct Uniforms {
  float4x4 inverseClip;
  float4 eye;    // mode
  float4 source; // crown height
  float4 target; // crown height
  float4 focus;  // scale
  float4 axis;   // distance
  float4 time;   // relative frame, clock, amplitude, cartridge hit
};
struct Vertex {
  float4 position [[position]];
  float2 uv;
};
struct Layer {
  half4 light [[color(0)]]; // radiance and opacity
  half4 lens [[color(1)]];  // deflection vector, eye depth, unused
};
struct Sample {
  float3 radiance;
  float extinction;
  float2 bend;
};

constexpr sampler repeatLinear(coord::normalized, filter::linear,
                               address::repeat);
constexpr sampler clampLinear(coord::normalized, filter::linear,
                              address::clamp_to_edge);

inline float4 random(uint3 p, uint mask) {
  p &= mask;
  uint4 h = (p.x + p.y * 128u + p.z * 16384u) ^ uint4(11, 38193, 8437, 1907);
  h = (h ^ (h >> 16)) * 0x7feb352du;
  h = (h ^ (h >> 15)) * 0x846ca68bu;
  return float4(h ^ (h >> 16)) * (1.f / 4294967296.f);
}

float4 octave(float3 p, uint repeat) {
  p *= float(repeat);
  const uint3 q = uint3(floor(p));
  const uint m = repeat - 1;
  float3 f = fract(p);
  f = f * f * (3.f - 2.f * f);
  float4 a = mix(random(q, m), random(q + uint3(1, 0, 0), m), f.x);
  float4 b =
      mix(random(q + uint3(0, 1, 0), m), random(q + uint3(1, 1, 0), m), f.x);
  float4 c =
      mix(random(q + uint3(0, 0, 1), m), random(q + uint3(1, 0, 1), m), f.x);
  float4 d =
      mix(random(q + uint3(0, 1, 1), m), random(q + uint3(1, 1, 1), m), f.x);
  return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}
inline float4 curl(texture3d<half> field, float3 p) {
  return float4(field.sample(repeatLinear, p, level(0))) - .5f;
}
inline float largest(float3 x) { return max3(x.x, x.y, x.z); }
inline float smallest(float3 x) { return min3(x.x, x.y, x.z); }
inline float sq(float x) { return x * x; }
inline float bell(float a, float b, float c, float t) {
  return smoothstep(a, b, t) * (1.f - smoothstep(b, c, t));
}
inline float2 rotate(float2 p, float a) {
  const float c = cos(a), s = sin(a);
  return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}
inline float3 world(float2 uv, float z, constant Uniforms &u) {
  float4 w = u.inverseClip * float4(uv * float2(2, -2) + float2(-1, 1), z, 1);
  return w.xyz / max(.00001f, w.w);
}

// Material rises through the fissure. The expanding front rolls into
// eddies, leaving a slower, backlit bank of ash above the hot core.
inline Sample ash(float3 p, float3 root, float3 target, constant Uniforms &u,
                  texture3d<half> field) {
  float t = u.time.x;
  float stomp = bell(-195.f, -158.f, -127.f, t);
  float vents =
      smoothstep(-168.f, -148.f, t) * (1.f - smoothstep(-37.f, -5.f, t));
  float eruption = smoothstep(-5.f, 10.f, t);
  float cool = smoothstep(13.f, 61.f, t);
  float height = max(0.f, p.y + u.focus.y);
  float d = length(p.xz);
  float rim = length(target.xz - p.xz);
  // Transport in world space. Never reset the phase as a vent opens.
  float3 q = p - root;
  q.y = height * .76f - t * .083f;
  q.z += .13f * sin(t * .059f + .63f * p.x);
  float4 v = curl(field, q * .198f + float3(.004f * t, 0, .08f));
  float4 w =
      curl(field, q.zxy * .442f + v.xzy * .24f + float3(.51f, 0, .0041f * t));
  float4 c = curl(field, q.yzx * .846f + w.xyz * .173f + v.zxy * .072f);
  float grain = v.x * .87f + w.x * .47f + c.z * .26f;
  float detail = c.x * .32f + w.w * .69f + v.z * .78f;
  float3 flutter = v.ywz * .86f + w.zxy * .31f + c.xzy * .14f;
  float3 column = p + flutter;
  // Two vents throw glowing embers out towards either side of the foot.
  float3 foot = p - root;
  float2 flanks =
      float2(foot.x - .42f, abs(foot.z + .41f * flutter.z) - u.focus.w);
  float kindle =
      smoothstep(-232.f, -181.f, t) * (1.f - smoothstep(-158.f, -112.f, t));
  float ember =
      (.13f + .31f * stomp - length(flanks) + grain * .69f - .47f * height);
  float feet = smoothstep(-.06f, .08f, ember) * kindle;
  // The fire under the rushing wave splits and curls inwards. A slim
  // orange shear layer follows the white seam much closer to the floor.
  float along = column.x + height * .53f;
  float skirt = .15f + .31f * height;
  float split = length(float2(along * .57f, abs(column.z) - skirt));
  float jet = min(.27f - split + grain * .54f - height * .14f,
                  1.24f - height + detail * 1.09f);
  float racing = smoothstep(-.075f, .067f, jet) * vents;
  float exhaust =
      exp2(-sq(p.z) * 3.11f - height * 4.37f - sq(p.x + .38f) * .79f) * vents;
  float rising = 1.f - exp2(-.128f * max(t + 1.f, 0.f));
  float heightCap = .53f + 3.89f * rising + 1.54f * cool;
  float width = .48f + rising * .39f + .72f * cool;
  // A hollow, wind-bent column keeps the target's silhouette backlit.
  float2 a = column.xz - target.xz;
  a.y += .21f + .25f * height;
  a.x += .19f * sin(2.14f * height - .08f * t);
  float r = length(a);
  float lobe = abs(a.x) - .37f * height;
  float throat = max(width - r, .52f + .28f * detail -
                                    length(float2(lobe, a.y + .32f * height)));
  float trunk = min(throat + grain * .71f - .144f * height,
                    heightCap - height + detail * 1.16f);
  float blast = smoothstep(-.088f, .043f, trunk) * eruption * (1.f - cool);
  float crownHeight = height - heightCap;
  float billow = .53f + grain * .79f -
                 length(float2(r - 1.13f * rising, crownHeight * .76f));
  float wind = .34f -
               length(float2(rim - 2.79f * rising, height - .31f * rising)) +
               grain * .46f;
  float soot =
      (smoothstep(-.2f, .14f, billow) + .84f * smoothstep(-.22f, .07f, wind)) *
      eruption;
  soot *= 1.f - smoothstep(.24f, 1.09f, cool);
  float mist = exp2(-max(0.f, abs(trunk) - .048f) * 4.8f) * eruption;
  float bank = smoothstep(-58.f, -18.f, t) * (1.f - smoothstep(6.f, 43.f, t));
  float reservoir = exp2(-sq(rim) * 1.98f - height * 3.6f) * bank;
  // Superheated gas escapes along the edges of the vent before it
  // breaks open. The chimneys wind in opposite directions and collapse
  // toward the fissure, keeping the silhouette clear inside the ring.
  float wick = smoothstep(-51.f, -17.f, t) * (1.f - smoothstep(-7.f, 9.f, t));
  float2 local = p.xz - target.xz;
  float2 eddy = local + .61f * flutter.xz;
  float angle = .04f * t - .89f * height;
  float2 helix = float2(cos(angle), sin(angle));
  float2 left = eddy - (1.05f + .18f * grain) * helix;
  float2 right = eddy + (.89f + .11f * detail) * helix;
  float flank = min(length(left), length(right));
  float jets = .33f - flank + .39f * grain - .17f * height;
  float chimney = min(jets, 1.6f * wick - height + .57f * detail);
  float bed = .135f - height + .44f * grain - .41f * max(0.f, rim - .89f);
  float primer = smoothstep(-.13f, .13f, max(chimney, bed)) * wick;
  float fire = saturate(max(max(feet, primer), max(racing, blast)));
  // Ash separates the yellow-white heart from the cooler outer tongues.
  // The temperature bands travel with the density field, so the front
  // is sharp but its silhouette and the shadows are never static.
  float energy = .43f + .64f * grain - .51f * detail + .41f * abs(c.x) -
                 height * .095f - .66f * cool;
  float inside = max(ember * kindle, max(vents * jet, eruption * trunk));
  energy += .46f * saturate(inside) + .23f * reservoir;
  energy += (.18f + max(jets, 0.f)) * primer + .083f * blast;
  float3 temperature = mix(float3(.23, .004, .001), float3(1.27, .052, .002),
                           smoothstep(.15f, .28f, energy));
  temperature =
      mix(temperature, float3(1.85, .46, .017), smoothstep(.41f, .52f, energy));
  temperature =
      mix(temperature, float3(2.58, 1.72, .21), smoothstep(.66f, .73f, energy));
  temperature += float3(.51, .67, .39) * smoothstep(.87f, 1.f, energy);
  float shade = saturate(.51f + v.z - .53f * w.w + .26f * c.y);
  float3 carbon = mix(float3(.014, .006, .019), float3(.16, .081, .109), shade);
  carbon += float3(.92, .14, .008) * sq(shade) * saturate(-crownHeight + .2f) *
            (.83f - cool * .68f);
  float fuel = fire * (3.43f + 4.91f * eruption);
  float smoke = soot * 3.47f + mist * 1.34f * cool;
  smoke += wick * exp2(-sq(rim - .81f) * 4.8f - 2.8f * height) * .93f;
  float density = fuel + smoke;
  float3 light = temperature * fuel + carbon * smoke;
  float halo = exp2(-d * 2.35f - .73f * height) * (vents + stomp) * .29f;
  light +=
      float3(.99, .12, .002) *
      (reservoir * 1.89f + halo + exhaust * 1.87f + mist * .43f * (1.f - cool));
  float2 wave = (w.xz + .61f * v.zx) * (fire * .066f + soot * .014f +
                                        reservoir * .034f + exhaust * .047f);
  return {light, density, wave};
}

// Rotate the fall plane around two world axes. The near side crosses
// the event horizon and the far side passes behind it as the camera moves.
inline float3 planeSpace(float3 p, float t) {
  p.xy = rotate(p.xy, .23f + .47f * sin(t * .039f + 1.63f));
  p.zy = rotate(p.zy, .29f + .14f * cos(t * .046f));
  return p;
}

inline float3 plasmaBelt(float3 ro, float3 rd, float limit, float t,
                         float scale, texture3d<half> field,
                         thread float &opacity) {
  float3 eye = planeSpace(ro, t);
  float3 step = planeSpace(rd, t);
  float len = max(abs(step.y), .0001f);
  float reach = -eye.y * sign(step.y) / len;
  if (reach <= 0.f || reach > limit)
    return 0;
  float3 plane = (eye + step * reach) / scale;
  float r = length(plane.xz);
  if (r > 2.76f || r < .63f)
    return 0;
  float facing = dot(eye, step);
  float d2 = dot(eye, eye) - facing * facing;
  float approach = -facing - sqrt(max(0.f, sq(.699f * scale) - d2));
  float cut = smoothstep(.46f, .511f, d2 / sq(scale));
  float visible = max(1.f - smoothstep(approach - .02f, approach, reach), cut);
  float angle = atan2(plane.z, plane.x);
  float w = angle - .055f * t + 3.7f / r;
  float2 p = rotate(plane.xz, w - angle);
  float4 v = curl(field, float3(p * .21f, .006f * t));
  float4 h = curl(field, float3(p * .43f, t * .0014f) + v.xyz * .091f);
  float twist = r + .089f * v.y + .041f * h.z;
  float shear = w + v.z * 1.4f + .11f * h.x;
  float band = .5f + .5f * cos(twist * 38.f + shear * 2.f);
  float hair = .5f + .5f * cos(twist * 59.f + shear * 3.f + h.y * 2.31f);
  float fine = .5f + .5f * cos(twist * 88.f + shear * 3.f + v.z);
  float breakUp =
      saturate(.54f + .49f * cos(shear * 3.f) + 1.07f * v.y + .55f * h.z);
  float spun = .32f * sq(band) + .39f * hair + .29f * fine;
  float envelope = (1.f - smoothstep(1.01f, 2.17f, twist + .44f * v.w)) *
                   smoothstep(.66f, .82f, r);
  envelope *= smoothstep(.017f, .19f, len) * visible;
  float flame = exp2(-abs(twist - .89f) * 4.67f);
  float3 blue = float3(.025, .068, 1.21);
  float3 rose = float3(1.77, .023, .42);
  float3 white = float3(2.67, 1.45, 3.9);
  float tint = .5f + .48f * sin(w + .8f * r) + .41f * v.z;
  float3 spectral = mix(blue, rose, smoothstep(.17f, .93f, tint));
  float filaments =
      saturate(1.48f * spun + .31f * flame - .29f) * (.2f + .94f * breakUp);
  opacity = envelope * (.16f + .59f * filaments + .13f * flame);
  return envelope * (spectral * (filaments * 1.27f + .18f * flame) +
                     white * sq(filaments) * (.21f + flame));
}

// Wisps and concentrations of charge above and below that thin disc.
inline Sample gravity(float3 p, constant Uniforms &u, texture3d<half> field) {
  float t = u.time.x;
  float snap = smoothstep(-12.f, 1.f, t);
  float radius = u.focus.w * (1.f - .44f * snap);
  float on = 1.f - smoothstep(-1.f, 7.f, t);
  float3 q = planeSpace(p, t) / radius;
  float r = max(.0001f, length(q));
  float s = length(q.xz);
  float angle = -.058f * t + 3.77f / max(.65f, s);
  float2 orbit = rotate(q.xz, angle);
  float3 spun = float3(orbit.x, q.y, orbit.y);
  float4 curl1 = curl(field, spun * .152f + float3(0, .006f * t, 0));
  float4 curl2 =
      curl(field, spun * .35f + curl1.xyz * .17f + float3(.002f * t, 0, 0));
  float4 edge = curl(field, spun.zxy * .697f + curl2.yxz * .13f);
  float f = curl1.z * .72f + curl2.y * .37f + edge.w * .22f;
  float v = curl1.y * .42f + curl2.z * .57f + edge.x * .23f;
  float twist = length(float2(q.x + .22f * q.z, q.y - .37f * q.z)) - .77f;
  float shell = r - .74f - curl1.x * .11f;
  float dark = 1.f - smoothstep(-.16f, -.058f, shell);
  float rim = exp2(-abs(shell) * 26.f);
  float haze = exp2(-abs(shell - .21f - v * .41f) * 6.1f);
  float temp = saturate(.44f + 1.9f * f + .3f * curl1.x);
  float plane = q.y + .17f * curl1.x + .054f * curl2.y;
  float torus = exp2(-abs(plane) * 9.6f - abs(s - 1.16f + .47f * v) * 3.21f);
  float corona = exp2(-abs(twist + f * .39f) * 14.f - abs(r - 1.11f) * 3.4f);
  float3 blue = float3(.035, .012, .83);
  float3 pink = float3(1.42, .004, .36);
  float3 lilac = float3(1.83, .64, 3.46);
  float3 hot = mix(blue, pink, saturate(.29f + curl1.w * 2.57f + .17f * q.x));
  float density = on * (dark * 73.f + rim * 3.1f + haze * .61f + torus * 1.1f +
                        corona * .75f);
  float3 light =
      on * (hot * (haze * .53f + torus * 1.61f + corona * 2.27f) * temp +
            lilac * (rim * (.26f + .68f * temp) + torus * .38f * sq(temp)));
  float wake = smoothstep(-47.f, -20.f, t) * (1.f - smoothstep(-2.f, 11.f, t));
  float2 hair = rotate(p.yz, 4.4f * p.x + .14f * t);
  float along = exp2(-sq(length(hair) - .37f - .21f * f) * 31.f -
                     abs(p.x + .94f) * 1.76f);
  float cord = exp2(-abs(hair.x - hair.y + v * .47f) * 12.f);
  light += hot * along * (.64f + 3.24f * cord) * temp * wake;
  // The collapsed core sheds a ragged shell of violet smoke and narrow
  // cusps of light. The middle clears for the recoil of the target.
  float d = length(p);
  float3 dir = p / max(.001f, d);
  float shock = smoothstep(-2.f, 9.f, t) * (1.f - smoothstep(19.f, 53.f, t));
  float spread = 1.f - exp2(-.114f * max(0.f, t + 2.f));
  float4 knot = curl(field, dir * .37f + (p - dir * 2.33f * spread) * .12f +
                                float3(0, t * .005f, .03f));
  float4 fleck =
      curl(field, dir * .74f + float3(0, t * .006f, .17f) + knot.zyx * .19f);
  float power = saturate(.18f + knot.w * 2.98f + fleck.x * 1.67f);
  float peak = 1.21f + .55f * knot.z + 1.55f * power * power;
  float wave = d - spread * peak - v * .26f;
  float smoke = shock * exp2(-abs(wave) * 7.96f) * (.053f + 1.08f * power);
  float sparks =
      shock * exp2(-abs(wave) * 14.7f) * smoothstep(.48f, .88f, power);
  density += smoke * 2.49f + sparks * 1.54f;
  float heat = 1.f - smoothstep(3.f, 19.f, t);
  float3 fog = mix(float3(.011, .002, .048), hot * .66f, sq(power) * heat);
  light += fog * smoke * 2.54f +
           (1.23f * hot + .33f * lilac) * sparks * (1.2f + 2.49f * heat);
  light += hot * shock * exp2(-sq(d) * 3.1f) * heat * .24f;
  float2 bend =
      (curl1.xw + .41f * curl2.yx) * (.034f * haze * on + .051f * smoke);
  return {light / max(.43f, radius), density / max(.43f, radius), bend};
}

// A venturi throat at the animated jaw feeds two soft, braided strata
// of frozen vapour. Their leading edge spills around the feet and the last
// coherent roll of wind lifts snow from the shattered bank.
inline Sample frost(float3 p, float3 root, float3 target, constant Uniforms &u,
                    texture3d<half> field) {
  float t = u.time.x;
  float height = max(0.f, p.y + u.focus.y);
  float blast =
      smoothstep(-172.f, -137.f, t) * (1.f - smoothstep(-84.f, -24.f, t));
  float inhale = bell(-287.f, -171.f, -91.f, t);
  float contact = smoothstep(-96.f, -29.f, t);
  float release = smoothstep(-2.f, 25.f, t);
  float3 s = p - root;
  float v = saturate(s.x / max(.05f, target.x - root.x));
  float slope = mix(root.y, target.y, v) + .31f * sin(4.63f * v);
  float3 q = float3(s.x, p.y - slope, s.z);
  float radius = .13f + v * .66f + .18f * smoothstep(-143.f, -78.f, t);
  float2 spin = rotate(q.yz, u.time.y * .097f - 5.76f * v);
  float4 wind = curl(field, float3((q.x - t * .091f) * .134f, spin * .269f));
  float3 wake = float3(q.x * .218f - t * .035f, spin * .56f) + wind.xzy * .179f;
  float4 tip = curl(field, wake);
  float4 detail = curl(field, wake.yzx * 1.96f + tip.yzx * .124f);
  float grain = wind.z * .89f + tip.x * .41f + detail.y * .24f;
  float2 axis = spin + .24f * wind.xy + .093f * tip.zx;
  float d = length(axis);
  float envelope =
      smoothstep(-.19f, .16f, s.x) * (1.f - smoothstep(-.24f, .76f, p.x));
  float jet = blast * envelope;
  float swirl = d / radius;
  float2 eddy = axis / max(.11f, radius);
  float path =
      min(length(eddy - float2(.68, .12)), length(eddy + float2(.71, .09)));
  float sheet = exp2(-abs(path - .18f + grain * .87f) * 9.84f) * jet;
  float core = jet * exp2(-swirl * 4.11f);
  float spray = saturate(.51f + tip.y * 1.13f + detail.w * .74f + wind.x);
  float froth = exp2(-abs(swirl - .97f - grain * .78f) * 12.1f) * jet * spray;
  float mist = smoothstep(.22f, .75f, 1.18f - swirl + .91f * grain) * jet *
               smoothstep(.11f, .71f, swirl);
  float3 front = s - float3(.19, .052, 0);
  float well = length(front + .13f * wind.xyz);
  float halo = length(front.yz + .091f * tip.wy);
  float freeze =
      inhale *
      (exp2(-well * 4.26f) * 1.81f +
       exp2(-abs(halo - .57f - grain * .49f) * 12.f - sq(front.x) * 6.f) *
           .71f);
  float3 enemy = p - target;
  float stage = length(enemy.xz);
  float radial =
      length(float2(height * .96f - .21f, stage - .78f - release * 1.31f));
  float spilling =
      exp2(-max(.0f, radial - .15f - grain * .77f) * 4.3f) * contact;
  float gush = smoothstep(-6.f, 9.f, t) * (1.f - smoothstep(13.f, 38.f, t));
  float sheen =
      exp2(-abs(length(enemy) - 2.16f * release + grain * .66f) * 7.13f) * gush;
  float lift = exp2(-sq(height - .22f) * 7.61f - stage * .65f) * contact;
  float scatter =
      saturate(.47f + .29f * q.y + wind.w + tip.w * .76f + detail.x * .41f);
  float density = mist * 2.11f + sheet * 2.76f + spilling * 1.17f +
                  freeze * .19f + sheen * .42f + lift * .17f;
  float iceEdge = smoothstep(-.039f, .148f, grain + detail.y * .32f);
  density *= .91f * iceEdge + .11f;
  float3 cobalt = float3(.009, .043, .24);
  float3 blue = mix(cobalt, float3(.13, .56, 1.27), scatter);
  float3 white = float3(.91, 1.31, 1.52);
  float3 lit = mix(blue, white, smoothstep(.67f, .93f, scatter + .19f * spray));
  float3 light = lit * density * (.29f + .32f * scatter);
  float3 fire = float3(.11, .76, 1.94);
  light += fire * (core * 2.72f + freeze * .41f + sheet * .96f + sheen * .22f);
  light += white * (sq(core) * 3.97f + sq(freeze) * .57f + sq(spilling) * .14f +
                    3.82f * froth);
  light +=
      (blue * .55f + white * (.44f + tip.z)) * (mist * iceEdge * spray * 1.11f);
  float2 wave =
      (wind.zw + tip.xz * .44f) * (mist + freeze + sheen + spilling) * .017f;
  return {light * (.127f + .14f * iceEdge), density * .64f, wave};
}

// Solve for both intersections with a charging shell. It stretches out
// behind the attacker as it accelerates. The hottest conducting filaments
// are thinner than a marching step and need an exact surface crossing.
inline float3 discharge(float3 ro, float3 rd, float limit, float radius,
                        float t, texture3d<half> field) {
  float leap = smoothstep(-49.f, -27.f, t);
  float live = smoothstep(-159.f, -79.f, t) * (1.f - smoothstep(-2.f, 5.f, t));
  if (live <= 0.f)
    return 0;
  float3 eye = ro / radius;
  float3 form = float3(1.f - .989f * leap, 1, 1);
  float bias = leap * .491f;
  float a = dot(form * rd, rd);
  float b = dot(form * rd, eye) + bias * rd.x;
  float c = dot(form * eye, eye) + 2.f * bias * eye.x - 1.21f;
  float3 bend = eye - rd * (b / max(.02f, a));
  float2 swept = rotate(bend.yz, .059f * t - .34f * bend.x);
  float step = min(t + 49.f, 0.f) * -.027f + max(t + 49.f, 0.f) * .191f;
  float3 roll = float3(.093f * (bend.x + step), .27f * swept);
  float4 fold = curl(field, roll);
  float4 fray = curl(field, roll * 2.46f + fold.xyz * .14f);
  float jitter = .41f * fold.w + .19f * fray.z;
  float h = b * b - a * (c + jitter);
  if (h <= 0.f)
    return 0;
  float d = sqrt(h);
  float3 energy = 0;
  for (int i = 0; i < 2; ++i) {
    float distance = (-b + (i ? d : -d)) / a;
    if (distance < 0.f || distance * radius >= limit)
      continue;
    float3 q = eye + rd * distance;
    if (q.x < -4.71f)
      continue;
    float3 n = normalize(form * q + float3(bias, 0, 0));
    float f = abs(dot(n, rd));
    float v = q.x + step;
    float2 twist = rotate(q.yz, .059f * t - .34f * q.x);
    float4 streamer = curl(field, float3(.071f * v, twist * .21f));
    float4 wind =
        curl(field, float3(.17f * v, twist * .47f) + streamer.yxw * .18f);
    float4 fine =
        curl(field, float3(.37f * v, twist * 1.21f) + wind.zwx * .14f);
    float colorBand = streamer.x + .44f * wind.y + .37f * fine.x;
    float fog = .61f * wind.z + .43f * streamer.w + .22f * fine.w;
    float vein = abs(streamer.z + .24f * wind.x + .13f * fine.z);
    float stripe = abs(wind.y + .39f * fine.z);
    float white = exp2(-vein * 92.f);
    float outer = exp2(-vein * 23.43f);
    float gate = smoothstep(-.24f, .27f, fog);
    float filaments =
        outer * .72f + white * 1.32f + exp2(-stripe * 83.f) * gate * .53f;
    float active = (i ? .81f : .18f) + .93f * sq(1.f - f);
    float fall = smoothstep(-4.12f, -1.67f, q.x + 1.04f * colorBand);
    float breakUp = smoothstep(
        -.14f, .23f, fold.x + .69f * fray.w + .53f * streamer.y + leap * .19f);
    fall *= .11f + .29f * leap + .89f * breakUp;
    float gold = smoothstep(-.31f, .084f, colorBand + .07f * leap);
    float edge =
        exp2(-8.21f * f) * smoothstep(-.11f, .21f, wind.z + .51f * fine.w);
    float3 tint = mix(float3(.026, .48, 2.53), float3(2.76, 1.04, .033), gold);
    float3 hot = float3(1.64, 1.74, 1.39);
    float value = filaments * (.11f + .91f * gate);
    energy += fall * active *
              ((value + edge * .56f) * tint + white * gate * hot * .57f);
  }
  return energy * live * (.41f + .85f * leap);
}

// The corona sits just off the moving body, with streamers peeling off
// backwards into the cooler wake. On contact the leading edge turns into
// a shell of compressed air. Sparks and the following dust move slower.
inline Sample plasma(float3 p, float3 rd, float3 root, float3 target,
                     constant Uniforms &u, texture3d<half> field) {
  float t = u.time.x;
  float charge = smoothstep(-153.f, -71.f, t);
  float launch = smoothstep(-51.f, -24.f, t);
  float on = 1.f - smoothstep(-3.f, 8.f, t);
  float release = max(0.f, t);
  float strike = smoothstep(-2.f, 5.f, t) * (1.f - smoothstep(9.f, 26.f, t));
  float radius = u.focus.w;
  float3 q = p / radius;
  float height = max(0.f, p.y + u.focus.y);
  float3 gust = q;
  gust.x += t * .052f + max(t + 48.f, 0.f) * .189f;
  gust.y -= min(t + 38.f, 0.f) * .022f;
  gust.yz = rotate(gust.yz, .047f * t + .35f * q.x);
  float4 air = curl(field, gust * float3(.057, .22, .22));
  float4 current = curl(field, gust * float3(.153, .51, .51) + air.xyz * .24f);
  float4 band =
      curl(field, gust.yzx * float3(.94, .94, .32) + current.zxy * .11f);
  float swirl = air.z * .66f + current.y * .34f + band.w * .19f;
  float chargeNoise = current.w + .63f * air.x + .41f * band.x;
  float striation = exp2(-34.f * abs(chargeNoise));
  // Distinct bands of white hot charge travel around the bow. The light
  // wraps the silhouette, leaving a clear window over the attacker's face.
  float3 v = q;
  v.yz += .29f * air.yz;
  float fall = max(0.f, -q.x);
  v.x = q.x < 0.f ? q.x * (1.f - launch) : q.x * .84f;
  float reach = length(v);
  float aperture = sq(saturate(1.f - abs(dot(v, rd)) / max(reach, .001f)));
  float cone = .95f + .16f * charge + .39f * fall * launch;
  float skin = reach - cone + 1.07f * swirl;
  float energy = saturate(.57f + air.w + .91f * current.x + .38f * band.z);
  float life = (.21f + .86f * charge) * on *
               (1.f - smoothstep(.51f, 1.64f + launch * 2.84f, fall));
  float rush = life * (.047f + .97f * aperture) *
               (.62f + .33f * sin(t * .38f) * cos(t * .21f) + .31f * launch);
  float flare = exp2(-abs(skin) * 5.86f) * rush;
  float filament = exp2(-abs(skin + .057f - .18f * band.x) * 19.f) * rush;
  float edge = exp2(-abs(skin - .09f) * 7.27f) * rush;
  float glow = exp2(-sq(skin) * 6.41f) * life * energy;
  float stripe =
      pow(saturate(.28f + current.y + air.z * .81f + .51f * band.z), 2.f);
  float trail = launch * on * smoothstep(.14f, 1.41f, fall) *
                (1.f - smoothstep(2.64f, 5.04f, fall));
  float wake = exp2(-sq(length(v.yz) - .97f + .74f * swirl) * 8.f) * trail;
  float wisps = wake * stripe;
  float3 gold = float3(2.39, .82, .008);
  float3 pearl = float3(1.62, 1.43, .59);
  float3 blue = float3(.021, .41, 2.02);
  float3 core =
      mix(gold, pearl, smoothstep(.35f, .78f, striation + .19f * current.z));
  float strength = .122f / max(radius, .37f);
  float3 light =
      core * (filament * (.51f + energy * 4.77f) + flare * striation * 6.31f) *
      strength * energy;
  light += blue * (edge * (.048f + stripe * 3.31f) + wisps * 2.53f) * strength;
  light += gold *
           (glow * .098f + flare * .81f * energy +
            wake * (.091f + striation * .62f)) *
           strength;
  float density = (.69f * flare + .63f * filament + .68f * wisps) * strength;

  // The charge travels up a crooked path over the target after contact.
  float3 hit = p - target;
  float2 path = hit.xz - float2(.14f, .28f) * hit.y;
  float4 ripple = curl(field, float3(path, hit.y * .48f) * .28f +
                                  float3(.012f * t, .3f, .1f));
  float distance = length(path + .63f * ripple.xy + .11f * band.xy);
  float pillar = exp2(-distance * 6.89f) * strike;
  float d = length(hit);
  float spread = 1.f - exp2(-.109f * release);
  float4 shell = curl(field, hit * .37f + float3(.12f, -.004f * t, .5f) +
                                 ripple.xyz * .11f);
  float front = d - (2.79f * spread + .1f) + shell.x * .59f + swirl * .18f;
  float shock = exp2(-abs(front) * 11.73f) * strike;
  float gaps = saturate(.13f + shell.y * 2.3f + .49f * band.x);
  float airburst = shock * gaps;
  float pulse = exp2(-abs(d - .59f) * 7.69f) * .48f * bell(-6.f, -.5f, 5.f, t);
  light += (pearl * .87f + gold * striation * 2.1f) * pulse;
  light += (blue * .67f + pearl * striation * 3.81f) * pillar;
  light +=
      (gold * (.48f + 1.43f * energy) + pearl * striation * 1.89f) * airburst;
  float dustFront =
      length(float2(length(hit.xz) - 2.17f * spread, 2.13f * height - .31f));
  float push = exp2(-max(0.f, dustFront - .3f - swirl) * 4.42f) *
               smoothstep(0.f, 14.f, t);
  float launchDust = exp2(
      -height * 5.76f - sq(length((p - root).xz) - .81f + .37f * air.x) * 9.f);
  float grit = push * (1.f - smoothstep(19.f, 47.f, t)) +
               launchDust * bell(-69.f, -43.f, -19.f, t);
  density += .77f * grit + .23f * airburst + .29f * pulse;
  light += mix(float3(.067, .081, .16), float3(.34, .43, .61), energy) * grit;
  float2 wave = (current.xy + air.xy * .57f) *
                (flare * .034f + wisps * .04f + shock * .069f + grit * .012f);
  return {light * .76f, density, wave};
}
} // namespace atmosphere

// Bake once per device. The low bands transport the denser high-frequency
// field without random per-frame reseeding or asset files.
kernel void atmosphereFlow(texture3d<half, access::write> target [[texture(0)]],
                           uint3 i [[thread_position_in_grid]]) {
  float3 p = (float3(i) + .5f) / float(target.get_width());
  float4 a = atmosphere::octave(p, 4);
  float4 b = atmosphere::octave(p, 8);
  float4 c = atmosphere::octave(p, 16);
  float4 d = atmosphere::octave(p, 32);
  float4 f = a * .45f + b * .31f + c * .16f + d * .08f;
  target.write(half4(saturate(.5f + (f - .5f) * 1.35f)), i);
}

vertex atmosphere::Vertex atmosphereTriangle(uint id [[vertex_id]]) {
  float2 uv = float2((id << 1) & 2u, id & 2u);
  return {float4(uv * float2(2, -2) + float2(-1, 1), 0, 1), uv};
}

fragment atmosphere::Layer atmosphereTrace(atmosphere::Vertex in [[stage_in]],
                                           constant atmosphere::Uniforms &u
                                           [[buffer(0)]],
                                           depth2d<float> depth [[texture(0)]],
                                           texture3d<half> field
                                           [[texture(1)]]) {
  using namespace atmosphere;
  uint2 size = uint2(depth.get_width(), depth.get_height());
  float z = depth.read(min(uint2(in.uv * float2(size)), size - 1));
  float3 surface = world(in.uv, z, u);
  float3 worldRay = surface - u.eye.xyz;
  float limit = length(worldRay);
  worldRay /= max(.0001f, limit);
  // x along the line of attack, y up from the deck, z across the lane.
  float3 x = normalize(float3(u.axis.x + .00001f, 0, u.axis.z));
  float3x3 basis =
      transpose(float3x3(x, float3(0, 1, 0), float3(-x.z, 0, x.x)));
  float3 ro = basis * (u.eye.xyz - u.focus.xyz);
  float3 rd = basis * worldRay;
  float3 a = basis * (u.source.xyz - u.focus.xyz);
  float3 b = basis * (u.target.xyz - u.focus.xyz);
  int mode = int(u.eye.w);
  float h = u.time.x;
  float r = u.focus.w;
  float3 low, high;
  float steps = 28;
  if (mode == 0) {
    float hit = smoothstep(-36.f, -5.f, h);
    float width = 2.51f + hit * 1.04f;
    float ceiling = 2.9f + hit * 3.99f;
    low = float3(-width - .61f, -u.focus.y, -width);
    high = float3(width, ceiling, width);
    steps = 35.f + hit * 9.f;
  } else if (mode == 1) {
    float burst = smoothstep(-82.f, -3.f, h);
    float reach = 1.75f + 1.29f * burst;
    low = float3(a.x - 1.39f, -u.focus.y, -reach);
    high = float3(reach, reach + .45f, reach);
    steps = 33.f;
  } else if (mode == 2) {
    float radius = mix(r * 3.12f, 3.28f, smoothstep(-9.f, 15.f, h));
    high = float3(radius);
    low = -high;
    low.x -= .97f * bell(-50.f, -11.f, 7.f, h);
    low.y = max(-u.focus.y, low.y);
    steps = 47.f;
  } else {
    float reach = max(r * 2.2f, 3.52f * smoothstep(-4.f, 14.f, h));
    low = float3(-max(reach, 5.34f * r * smoothstep(-56.f, -15.f, h)),
                 -u.focus.y, -reach);
    high = float3(reach, max(reach, 4.71f * smoothstep(-3.f, 2.f, h)), reach);
    steps = 34.f;
  }
  float3 inv = 1.f / select(rd, float3(.00001f), abs(rd) < .00001f);
  float3 near = (low - ro) * inv, far = (high - ro) * inv;
  float first = max(0.f, largest(min(near, far)));
  float last = min(limit, smallest(max(near, far)));
  if (last <= first)
    return {half4(0), half4(0, 0, half(limit), 0)};

  float grain = fract(52.982f * fract(dot(floor(in.position.xy),
                                          float2(.06711056, .00583715))));
  float dt = (last - first) / steps;
  float3 p = ro + rd * (first + dt * (.13f + .74f * grain));
  float3 delta = rd * dt;
  float3 total = 0;
  float2 bend = 0;
  float through = 1.f;
  for (int i = 0; i < int(steps); ++i, p += delta) {
    Sample s;
    if (mode == 0)
      s = ash(p, a, b, u, field);
    else if (mode == 1)
      s = frost(p, a, b, u, field);
    else if (mode == 2)
      s = gravity(p, u, field);
    else
      s = plasma(p, rd, a, b, u, field);
    float d = max(0.f, s.extinction);
    float transmit = exp2(-1.442695f * d * dt);
    float integrated = d > .012f ? (1.f - transmit) / d : dt;
    total += through * s.radiance * integrated;
    bend += through * s.bend * integrated;
    through *= transmit;
    if (through < .008f)
      break;
  }

  if (mode == 3)
    total += discharge(ro, rd, limit, r, h, field);
  float gain = u.time.z;
  if (mode == 2) {
    float contract = 1.f - .44f * smoothstep(-12.f, 1.f, h);
    float radius = r * contract;
    float approach = -dot(ro, rd);
    float reach = length(ro + rd * approach) / radius;
    float on = 1.f - smoothstep(-3.f, 7.f, h);
    float outskirt = exp2(-sq(reach - 1.02f) * 1.86f);
    float strength = outskirt * .034f * on;
    float entry = approach - radius * sqrt(max(0.f, .49f - sq(reach)));
    float visible = on * smoothstep(entry - .015f, entry + .015f, limit);
    float dark = (1.f - smoothstep(.68f, .71f, reach)) * visible;
    float ring = exp2(-abs(reach - .722f) * 71.f) * visible;
    float edge = exp2(-abs(reach - .73f) * 5.67f) * visible;
    // Integrate the thin plasma sheet at its actual crossing. Ray steps
    // alone would flicker when the sheet is thinner than a sample.
    float opacity = 0;
    float3 belt = plasmaBelt(ro, rd, limit, h, radius, field, opacity);
    float3 radialPoint = (ro + rd * approach) / radius;
    float4 surface = curl(field, planeSpace(radialPoint, h) * .41f +
                                     float3(h * .007f, .4, .6));
    float shadow = smoothstep(.53f, .83f, reach + .081f * surface.w);
    float3 eclipse =
        float3(.0007f, .00007f, .004f) + float3(.106f, .002f, .21f) * shadow;
    total = mix(total, eclipse + .028f * total, dark);
    total += ring * float3(1.47, .63, 2.34) + edge * float3(.066, .0006, .28);
    total = total * (1.f - opacity * on) + belt * on;
    through *= (1.f - dark) * (1.f - opacity * on);
    float3 right = normalize(u.inverseClip[0].xyz);
    float3 up = normalize(u.inverseClip[1].xyz);
    // The closest approach is orthogonal to the ray. Pull the visible
    // background toward it and kink it slightly along the rotating belt.
    float3 crossSection = u.eye.xyz - u.focus.xyz - worldRay * dot(ro, rd);
    float2 radial = float2(dot(crossSection, right), -dot(crossSection, up));
    bend -= (radial + .11f * float2(radial.y, -radial.x)) *
            (strength / max(.001f, length(radial)));
  }
  return {
      half4(half3(min(float3(8), total * gain)), half((1.f - through) * gain)),
      half4(half2(clamp(bend * gain, -.037f, .037f)), half(limit), 0)};
}

fragment half4 atmosphereBlend(atmosphere::Vertex in [[stage_in]],
                               constant atmosphere::Uniforms &u [[buffer(0)]],
                               texture2d<half> scene [[texture(0)]],
                               texture2d<half> media [[texture(1)]],
                               texture2d<half> lens [[texture(2)]],
                               depth2d<float> depth [[texture(3)]]) {
  using namespace atmosphere;
  const float2 uv = in.uv;
  uint2 index = uint2(in.position.xy);
  float z = depth.read(index);
  float d = distance(world(uv, z, u), u.eye.xyz);
  float2 size = float2(media.get_width(), media.get_height());
  float2 tap = uv * size - .5f;
  float2 f = fract(tap);
  int2 pixel = int2(floor(tap));
  float3 sum = 0;
  float coverage = 0, weight = 0;
  float2 offset = 0;
  // Bilateral resolve. Keep the actor on the correct side of the gas,
  // even where an antenna or whisker covers only a few output pixels.
  for (int i = 0; i < 4; i++) {
    int2 j = int2(i & 1, i >> 1);
    uint2 k = uint2(clamp(pixel + j, int2(0), int2(size) - 1));
    float4 deflection = float4(lens.read(k));
    float4 light = float4(media.read(k));
    float2 xy = 1.f - abs(float2(j) - f);
    float delta = abs(d - deflection.z) * min(16.f, 56.f / max(d, 1.f));
    float w = xy.x * xy.y / (1.f + delta * delta);
    weight += w;
    sum += light.rgb * w;
    coverage += light.a * w;
    offset += deflection.xy * w;
  }
  float scale = 1.f / max(.021f, weight);
  sum *= scale;
  offset *= scale;
  coverage = saturate(coverage * scale);
  half4 untouched = scene.read(index);
  if (coverage + largest(sum) + length(offset) < .0006f)
    return untouched;
  offset.x *= size.y / size.x;
  half4 c = scene.sample(clampLinear, uv + offset, level(0));
  float3 color = float3(c.rgb) * (1.f - coverage) + sum;
  // A soft shoulder keeps bright detail inside the volume even where
  // the stored game target is an 8-bit sRGB texture.
  float3 bright = max(float3(0), color - .64f);
  float3 mapped = min(color, .64f) + .36f * bright / (.36f + bright);
  color = mix(color, mapped, saturate(3.f * largest(sum) + coverage));
  return half4(half3(color), mix(c.a, .5h, half(coverage)));
}
