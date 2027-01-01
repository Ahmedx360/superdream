// One wind for everything out of doors. Wind.swift moves it, anything may read it.
// windAt: how far things lean here. windCloud: the sun that a slow cloud leaves.
#pragma once
#include <metal_stdlib>
struct Air { metal::float4 at, sky; };  // anchor x z, 1/span, on    time, calm, cloud, -
static constant metal::float2 windWay = metal::float2(.885f,-.465f);
struct Lean { metal::float2 low, late, crown; float trod, gust; };

static inline float windLattice(int i, int j, int k) {
    uint h = uint(i)*73856093u ^ uint(j)*19349663u ^ uint(k)*83492791u;
    h ^= h>>15; h *= 0x2c1b3c6du; h ^= h>>12; h *= 0x297a2d39u; h ^= h>>15;
    return float(h>>8)/16777216.f;
}
static inline float windNoise(metal::float2 p, int k) {
    metal::float2 c = metal::floor(p), u = p-c; u = u*u*(3.f-2.f*u); int i = int(c.x), j = int(c.y);
    return metal::mix(metal::mix(windLattice(i,j,k),windLattice(i+1,j,k),u.x),metal::mix(windLattice(i,j+1,k),windLattice(i+1,j+1,k),u.x),u.y);
}
// late is where the lean was a moment ago: what is long follows what is short.
static inline Lean windAt(metal::texture2d_array<float> wind, metal::float2 w, constant Air &air) {
    constexpr metal::sampler s(metal::filter::linear, metal::address::repeat);
    metal::float2 uv = (w+air.at.xy)*air.at.z;
    metal::float4 a = wind.sample(s,uv,0,metal::level(0))*air.at.w, b = wind.sample(s,uv,1,metal::level(0))*air.at.w, c = wind.sample(s,uv,2,metal::level(0))*air.at.w;
    return { a.xy, a.xy-.09f*a.zw, b.xy, c.x, c.z };
}
// Fetch the four exact lattice values together. Distant scenery outside
// the cache uses the same integer hash directly.
static inline float cloudValue(metal::float2 p, int k, const device metal::float4 *grid) {
    metal::float2 c = metal::floor(p), offset = c - (k == 61 ? grid[0].xy : grid[0].zw);
    if (metal::any(offset < 0.f) || metal::any(offset >= 32.f)) return windNoise(p,k);
    metal::float4 v = grid[1 + (k-61)*1024 + int(offset.y)*32 + int(offset.x)];
    metal::float2 u = p-c; u = u*u*(3.f-2.f*u);
    return metal::mix(metal::mix(v.x,v.y,u.x),metal::mix(v.z,v.w,u.x),u.y);
}
static inline float windCloud(metal::float2 w, constant Air &air, const device metal::float4 *grid) {
    if (air.at.w <= 0.f) return 1.f;
    metal::float2 q = w+air.at.xy-windWay*air.sky.x*.55f;
    float n = .68f*cloudValue(q*.115f,61,grid)+.32f*cloudValue(q*.29f,62,grid);
    return 1.f-air.sky.z*metal::smoothstep(.42f,.70f,n);
}
