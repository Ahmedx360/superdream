#include <metal_stdlib>
using namespace metal;

struct TradeLens {
  float4 area;  // centre and radius in clip space
  float4 flow;  // rotation, aperture, direction, light
  float4 place; // centre, scale, yaw
  float4 origin;
};
struct TradePoint {
  float4 clip [[position]];
  float2 xy;
};
vertex TradePoint tradePaper(uint i [[vertex_id]],
                             constant TradeLens &f [[buffer(1)]]) {
  float2 p = float2(i == 1 ? 3 : -1, i == 2 ? 3 : -1);
  return {float4(p, .99, 1), (p - f.area.xy) / f.area.zw};
}

// Two broken ink strokes, with flecks travelling down their inner edges.
fragment half4 tradeGate(TradePoint v [[stage_in]],
                         constant TradeLens &f [[buffer(1)]]) {
  float2 p = v.xy;
  float r = length(p), a = atan2(p.y, p.x) * f.flow.z + f.flow.x;
  float ink = .5 + .5 * sin(3 * a + sin(7 * a + r * 6));
  float d = r - f.flow.y + .018 * sin(5 * a) + .007 * sin(19 * a);
  float stroke = 1 - smoothstep(.004f, .009f + .045f * ink, abs(d));
  float hair = (1 - smoothstep(.002f, .009f, abs(d - .066f))) *
               smoothstep(.1f, .6f, ink);
  float trail =
      pow(max(0.f, cos(13 * a + 18 * r)), 18.f) * exp(-16 * abs(d + .12f));
  float glow = exp(-10 * abs(d));
  float3 color = mix(float3(.04, .84, .81), float3(1, .55, .08),
                     smoothstep(-.6f, .6f, p.x * f.flow.z));
  float depth =
      fract(r * 2.6f - f.flow.x * .54f + f.place.y + .04 * sin(6 * a));
  float filament = pow(abs(depth * 2 - 1), 6.f) * smoothstep(.12f, .6f, r);
  float shaft = f.place.x * (1 - smoothstep(.5f, 1.4f, r)) *
                (filament * .48f + ink * .13f);
  float light = (shaft + stroke + hair + trail + glow * .38) * f.flow.w;
  return half4(half3(color * (1 + ink) + stroke * stroke * .52),
               half(saturate(light)));
}

struct TradeVertex {
  packed_short3 position;
  packed_short2 uv;
  uchar nx, ny, nz, wind, r, g, b, tree;
  ushort pad;
};
struct TradeSkin {
  uchar4 joints, weights;
};
struct TradeSurface {
  float4 clip [[position]];
  float2 uv;
  float3 normal, tint;
};
vertex TradeSurface tradeModel(uint i [[vertex_id]],
                               device const TradeVertex *mesh [[buffer(0)]],
                               constant TradeLens &f [[buffer(1)]],
                               device const TradeSkin *skin [[buffer(2)]],
                               constant float4x4 *bones [[buffer(3)]]) {
  TradeVertex v = mesh[i];
  float3 p = float3(short3(v.position)) / 768;
  float3 n = float3(v.nx, v.ny, v.nz) - 128;
  if (f.origin.w > 0) {
    uchar4 j = skin[i].joints;
    float4 w = float4(skin[i].weights);
    w /= max(1.f, dot(w, float4(1)));
    float4x4 m = w.x * bones[j.x] + w.y * bones[j.y] + w.z * bones[j.z] +
                 w.w * bones[j.w];
    p = (m * float4(p, 1)).xyz;
    n = (m * float4(n, 0)).xyz;
  }
  p = (p - f.origin.xyz) * f.place.z;
  float c = cos(f.place.w), s = sin(f.place.w);
  float2x2 yaw = float2x2(float2(c, -s), float2(s, c));
  p.xz = yaw * p.xz;
  n.xz = yaw * n.xz;
  float2 xy = f.area.xy + (f.place.xy + p.xy) * f.area.zw;
  float3 tint = float3(v.r, v.g, v.b) / 160;
  return {float4(xy, .5 - p.z * .45, 1), float2(short2(v.uv)) / 1024,
          normalize(n + .0001), tint * tint};
}
fragment half4 tradePigment(TradeSurface v [[stage_in]],
                            texture2d<half> atlas [[texture(0)]]) {
  constexpr sampler paint(filter::linear, mip_filter::linear, address::repeat);
  half4 texel = atlas.sample(paint, v.uv);
  if (texel.a < .45h)
    discard_fragment();
  float3 n = normalize(v.normal);
  float key = dot(n, float3(-.43, .61, .66));
  float3 color =
      float3(texel.rgb) * v.tint * (.44 + .82 * smoothstep(-.16f, .14f, key));
  color += float3(1, .83, .52) * pow(saturate(key), 34.f) * .42;
  color += float3(.12, .65, .77) * pow(1 - abs(n.z), 4.f);
  return half4(half3(color), 1);
}
