#pragma once
#include "MeadowNoise.h"

// Water and outdoor lighting are also used by bespoke material stages.
// Their implementations are compiled once, in NatureSurface.metal.
namespace outdoors {
constant float seaLevel = -.105f;
// The shared field sun, high over the right shoulder of the scene.
constant float3 key = float3(.38630f, .81552f, -.42922f);
constexpr sampler tiling(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
static inline float bump(float x) { return exp2(-1.4427f*x*x); }

struct Swell { float f, height, breaking, set; };
struct SeaPoint { float2 q, seaward, chop, slope; float s; Swell w; float4 a, b, fine; float broad, near; };

float sunlight(float3 p, float3 n, constant float4x4 &sun, depth2d<float> depth);
float standing(float2 p, constant float4 *contacts);
float3 skyGradient(float3 ray);
float3 airLight(float3 c, float3 ray, float range, float extra);
float2 scatter(float2 cell);
float3 scatter(float3 cell);
float causticNet(float2 p, float t);
float4 stones(float2 p, float scale, float crowd, float sun, float soft, thread float &shade);
SeaPoint seaSkin(float2 q, float3 V, float range, float depth, float s, float2 seaward, float t, texture2d<half> tile);
float3 seaSurface(SeaPoint k, float3 V, float range, float depth, float3 under,
                         float lap, float sun, float t, texture2d<half> tile);
float3 groundLight(float3 c, float3 n, float sun, float contact);
float ripplePatch(float2 p);
float3 rippleRelief(float2 p, float s, float2 seaward, float pitch, float rise);
float laceFoam(float2 q, float cover, float t, float soft, texture2d<half> tile, thread float &body);
float3 dampSand(float3 c, float2 p, float s);
} // namespace outdoors
