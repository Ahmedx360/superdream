#include <metal_stdlib>
using namespace metal;
// The kept shadows of all that stands still, as the start of this frame's shadow map.
struct StillPoint { float4 at [[position]]; };
struct StillDepth { float depth [[depth(any)]]; };
vertex StillPoint stillVertex(uint id [[vertex_id]]) {
    return { float4(float2((id<<1)&2,id&2)*float2(2,-2)+float2(-1,1),0,1) };
}
fragment StillDepth stillShadow(StillPoint in [[stage_in]],depth2d<float> kept [[texture(0)]]) {
    return { kept.read(uint2(in.at.xy)) };
}

// One SIMD group checks a 32-by-32 square when the static map changes.
// Rows with no occluder already have the clear depth in the moving pass.
kernel void stillCoverage(depth2d<float, access::read> kept [[texture(0)]],
                          device uchar *tiles [[buffer(0)]],
                          uint2 tile [[threadgroup_position_in_grid]],
                          uint lane [[thread_index_in_threadgroup]]) {
  uint2 p = tile * 32u + uint2(lane, 0);
  bool covered = false;
  for (uint i = 0; i < 32; ++i) {
    covered = simd_any(kept.read(p + uint2(0, i)) < 1.f);
    if (covered)
      break;
  }
  if (!lane)
    tiles[tile.y * (kept.get_width() / 32u) + tile.x] = covered;
}

vertex StillPoint stillTileVertex(uint corner [[vertex_id]],
                                  uint tile [[instance_id]],
                                  const device uchar *tiles [[buffer(0)]],
                                  constant uint &side [[buffer(1)]]) {
  if (!tiles[tile])
    return {float4(-2.f, -2.f, 0.f, 1.f)};
  uint2 at = uint2(tile % side, tile / side) + uint2(corner & 1, corner >> 1);
  float2 position = float2(at) * (float2(2.f, -2.f) / float(side));
  return {float4(position + float2(-1.f, 1.f), 0.f, 1.f)};
}
