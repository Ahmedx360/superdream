#include "Wind.h"
using namespace metal;
struct WindIn {
    float4 now;      // time, step, steps, calm
    int4 base;       // first cell of the window now and one frame ago
    float4 cell;     // size, -, first frame, -
    float4 body[4];  // x z, speed x z of whoever wades, in the anchored plane
};
// Strength and sideways push. The same as Wind.at in Wind.swift.
static inline float2 gust(float2 p, float t) {
    float U = 3.6f, c = p.x*windWay.y-p.y*windWay.x, a = dot(p,windWay)+3.4f*(windNoise(float2(c*.21f,t*.05f+3.f),91)-.5f);
    float s = a-U*t, k = floor(s/18.f), g = 0;
    for (int i = -1; i < 2; ++i) {
        float j = k+i; int n = int(j);
        float w = mix(3.f,6.f,windLattice(n,1,92)), q = s-(j+.5f+.5f*(windLattice(n,2,92)-.5f))*18.f;
        float e = exp(-pow(q/((q > 0 ? .30f : .80f)*w),2.f));
        g = max(g,e*(.50f+.60f*windLattice(n,3,92))*mix(.35f,1.f,smoothstep(.25f,.60f,windNoise(float2(c*.17f+n*7.3f,n*3.1f),93))));
    }
    g *= .62f+.70f*windNoise(float2((a-U*.94f*t)*.62f,c*1.05f),94);
    float calm = .05f+.22f*windNoise(float2((a-1.3f*t)*.33f,c*.45f+t*.13f),95), side = windNoise(float2((a-2.2f*t)*.5f,c*.6f+t*.21f),96)-.5f;
    return float2(min(1.f,g+calm),side*(.22f+.75f*g));
}
// Every cell is a spring. Gusts pull on it, legs push it aside and let it go again.
kernel void windStep(texture2d_array<float,access::read> was [[texture(0)]], texture2d_array<float,access::write> now [[texture(1)]],
                     constant WindIn &u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    int n = now.get_width(); int2 c = u.base.xy+(((int2(id)-u.base.xy)%n)+n)%n;
    float2 p = (float2(c)+.5f)*u.cell.x, g = gust(p,u.now.x), force = (windWay*g.x+float2(-windWay.y,windWay.x)*g.y)*(1.f-.85f*u.now.w);
    float4 a = was.read(id,0), b = was.read(id,1), d = was.read(id,2);
    if (u.cell.z > 0 || any(c < u.base.zw) || any(c >= u.base.zw+n)) { a = b = float4(force,0,0); d = 0; }
    float h = u.now.y, w = 2.f*M_PI_F*1.25f, k = 2.f*M_PI_F*.42f;
    for (int i = 0; i < int(u.now.z); ++i) {
        a.zw += ((force-a.xy)*w*w-a.zw*2.f*.33f*w)*h; a.xy += a.zw*h;
        b.zw += ((force-b.xy)*k*k-b.zw*2.f*.24f*k)*h; b.xy += b.zw*h;
        d.y += (-d.x*46.f-d.y*4.4f)*h; d.x += d.y*h;
        for (int m = 0; m < 4; ++m) {
            float2 v = p-u.body[m].xy; float r = length(v); if (r >= .55f) continue;
            float near = 1.f-smoothstep(.16f,.55f,r), speed = length(u.body[m].zw);
            float2 to = (v/max(.1f,r)*.75f+u.body[m].zw*.22f)*mix(.5f,1.f,min(1.f,speed*.4f));
            a.xy += (to-a.xy)*near*min(1.f,h*22.f); a.zw *= 1.f-near; d.x = max(d.x,near); d.y *= 1.f-near;
        }
    }
    d.z = g.x; now.write(a,id,0); now.write(b,id,1); now.write(d,id,2);
}
