#include "Mesh.h"

namespace personal {
struct Lens {
  float4 origin; // center of the idle motion and inverse half-span
  float4 turn;   // cos, sin of yaw, then cos, sin of elevation
  float4 scale; // orthographic x and y scales, half-height and footprint radius
};
struct Surface {
  float4 clip [[position]];
  float2 uv;
  float3 normal;
  half3 pigment;
  half contact;
};
struct Canvas {
  float4 clip [[position]];
  float2 point;
};

static float3 rotate(float3 p, float4 turn) {
  p.xz = float2x2(turn.x, -turn.y, turn.y, turn.x) * p.xz;
  p.yz = float2x2(turn.z, turn.w, -turn.w, turn.z) * p.yz;
  return p;
}
static constexpr sampler paint(filter::linear, mip_filter::linear,
                               address::repeat);
static constant float footprint = 0.60f;
} // namespace personal

vertex personal::Surface
personalVertex(uint i [[vertex_id]],
               device const geometry::Vertex *mesh [[buffer(0)]],
               constant personal::Lens &lens [[buffer(2)]],
               constant float4 &detail [[buffer(3)]],
               device const geometry::Skin *skin [[buffer(4)]],
               constant float4x4 *palette [[buffer(5)]]) {
  geometry::Vertex v = mesh[i];
  float3 p = geometry::position(v), n = geometry::normal(v);
  if (detail.z > 0)
    geometry::deform(p, n, skin[i], palette);
  p = (p - lens.origin.xyz) * lens.origin.w;
  float height = max(0.f, p.y + lens.scale.z);
  float3 q = personal::rotate(p, lens.turn);
  float4 clip = float4(q.xy * lens.scale.xy, 0.5f - 0.25f * q.z, 1);
  if (detail.w > 0) {
    float2 floor = float2(q.x, dot(p.xz, float2(-lens.turn.y, lens.turn.x)));
    floor += height * float2(0.19f, -0.17f);
    clip = float4(floor * float2(1, -1) * personal::footprint, 0.5f, 1);
  }
  return {clip, float2(short2(v.uv)) / 1024 + detail.xy,
          personal::rotate(n, lens.turn), geometry::color(v),
          half(0.36f + 0.64f * exp(-4.2f * height))};
}

fragment half personalShadow(personal::Surface v [[stage_in]],
                             texture2d<half> atlas [[texture(0)]]) {
  if (atlas.sample(personal::paint, v.uv).a < 0.42h)
    discard_fragment();
  return v.contact;
}

fragment half4 personalPaint(personal::Surface v [[stage_in]],
                             texture2d<half> atlas [[texture(0)]]) {
  half4 paint = atlas.sample(personal::paint, v.uv);
  if (paint.a < 0.42h)
    discard_fragment();
  float3 n = normalize(v.normal + float3(0, 0.001f, 0));
  float3 key = normalize(float3(-0.58f, 0.73f, 0.78f));
  float sun = smoothstep(-0.26f, 0.54f, dot(n, key));
  float3 fill = float3(0.42f, 0.48f, 0.65f) + 0.07f * n.y;
  float3 light = mix(fill, float3(1.08f, 1.04f, 0.96f), sun);
  float3 color = float3(paint.rgb * v.pigment) * light;
  float rim = pow(1.f - saturate(abs(n.z)), 3.f) *
              saturate(0.55f + 0.56f * n.y + 0.28f * n.x);
  color +=
      mix(float3(0.19f, 0.37f, 0.52f), float3(0.56f, 0.47f, 0.65f), sun) * rim;
  color +=
      0.076f * pow(saturate(dot(n, normalize(key + float3(0, 0, 1)))), 24.f);
  return half4(half3(color), 1);
}

vertex personal::Canvas personalCanvas(uint i [[vertex_id]]) {
  float2 p = float2((i << 1) & 2, i & 2) * 2 - 1;
  return {float4(p, 1, 1), p};
}

fragment half4 personalBackdrop(personal::Canvas canvas [[stage_in]],
                                constant personal::Lens &lens [[buffer(2)]],
                                texture2d<half> shade [[texture(0)]]) {
  float2 p = canvas.point;
  float2 q = p / lens.scale.xy;
  float2 pool = float2(q.x, (-q.y - lens.scale.z * lens.turn.z) / lens.turn.w);
  float2 uv = pool * (0.5f * personal::footprint) + 0.5f;
  float shadow = 0;
  if (all(abs(uv - 0.5f) < 0.57f)) {
    constexpr sampler blur(filter::linear, address::clamp_to_zero);
    // Two radii keep the contact edge and diffuse the higher limbs.
    shadow = shade.sample(blur, uv).r * 0.15f;
    for (int i = 0; i < 8; ++i) {
      float a = i * (M_PI_F / 4);
      float2 ray = float2(cos(a), sin(a));
      shadow += shade.sample(blur, uv + ray * 0.008f).r * 0.06f;
      shadow +=
          shade.sample(blur, uv + float2(ray.y, -ray.x) * 0.024f).r * 0.04625f;
    }
  }
  float2 glow = p * float2(lens.scale.y / lens.scale.x, 1);
  float3 sky = mix(float3(0.011f, 0.013f, 0.043f),
                   float3(0.06f, 0.112f, 0.177f), exp(-1.8f * dot(glow, glow)));
  float2 violet = glow - float2(0.67f, 0.54f);
  sky += float3(0.042f, 0.012f, 0.062f) * exp(-2.4f * dot(violet, violet));
  float ground = exp(-1.5f * dot(pool, pool));
  float3 floor =
      float3(0.027f, 0.035f, 0.081f) + float3(0.049f, 0.098f, 0.13f) * ground;
  float3 color = mix(sky, floor, smoothstep(-1.65f, -0.15f, pool.y));
  color *=
      1.f - min(0.9f, 0.77f * shadow + 0.23f * exp(-7.f * dot(pool, pool)));
  return half4(half3(color), 1);
}
