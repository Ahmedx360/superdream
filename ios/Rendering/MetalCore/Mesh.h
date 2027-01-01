#pragma once
#include <metal_stdlib>
using namespace metal;

// Shared draw ABI. Positions and blade roots are in 1/768 world units,
// texture coordinates in 1/1024 UVs, and colors are square-root encoded.
namespace geometry {
struct Vertex {
    packed_short3 position;
    packed_short2 uv;
    uchar nx,ny,nz,wind;
    uchar r,g,b,tree;
    ushort base; // blades: height of the raised ground they stand on, else 0
};
static_assert(sizeof(Vertex)==20,"Mesh format mismatch");
struct Skin { uchar4 indices, weights; };
struct Draw {
    float4 pose; // x,z,yaw,pose blend
    uint4 flags; // material, textured, actor, shadow pass
    float4 motion;
    float4 action;
    float4 expression;
};
static_assert(sizeof(Skin)==8 && sizeof(Draw)==80,"Draw format mismatch");

static inline float3 position(Vertex a) { return float3(short3(a.position))*(1.f/768); }
static inline float3 normal(Vertex a) { return float3(a.nx,a.ny,a.nz)-128; }
static inline half3 color(Vertex a) {
    half3 pigment=half3(a.r,a.g,a.b)/160.h;
    return pigment*pigment;
}
static inline float2 uv(Vertex a,constant Draw &d) {
    float2 coord=float2(short2(a.uv))/1024+d.expression.xy;
    if(d.action.w>0)coord+=d.action.xy;
    return coord;
}

static inline void blend(thread float3 &p,thread float3 &n,Vertex b,float amount) {
    p=mix(p,position(b),amount);
    n=mix(n,normal(b),amount);
}
static inline void deform(thread float3 &p,thread float3 &n,Skin bind,constant float4x4 *palette) {
    float4 w=float4(bind.weights);
    w/=dot(w,float4(1));
    float4x4 m=palette[bind.indices.x]*w.x+palette[bind.indices.y]*w.y
        +palette[bind.indices.z]*w.z+palette[bind.indices.w]*w.w;
    p=(m*float4(p,1)).xyz;
    n=(m*float4(n,0)).xyz;
}

static inline void place(thread float3 &p,thread float3 &n,constant Draw &d) {
    p*=d.motion.y;
    float co=cos(d.motion.z),si=sin(d.motion.z);
    p.yz=float2x2(co,si,-si,co)*p.yz;
    n.yz=float2x2(co,si,-si,co)*n.yz;
    p.y+=d.motion.x;
    float c=cos(d.pose.z),s=sin(d.pose.z);
    float2x2 rotation=float2x2(c,-s,s,c);
    p.xz=rotation*p.xz+d.pose.xy;
    p.y+=.012;
    n.xz=rotation*n.xz;
}
} // namespace geometry
