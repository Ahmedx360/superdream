// A breaking wave and everything it leaves behind. SurfWater.swift draws it over the
// finished picture of the scene, so the water can bend what stands behind it.
//
// Space: s runs from the user to the target, v to the audience, y up, in tiles from the
// user's feet. The wave is one sheet: a profile of twelve points that changes with `key`
// (0 swell, 1 wall, 2 lip thrown, 3 plunging, 4 broken, 5 bore), drawn out along v.
#include "MeadowNature.h"
using namespace outdoors;

struct Surf {
    float4x4 clip, back, sun;
    float4 eye;     // w seconds
    float4 user;    // w radius of the floor
    float4 target;  // w seconds since the blow, negative before
    float4 fwd;     // w gap between the two
    float4 near;    // w aspect
    float4 wave;    // s of the crest, height, key, how much of it there is
    float4 wave2;   // throw of the lip, foam, light through it, half width
    float4 flood;   // kind: 1 gathers at the user, 2 spreads from the blow; front, level, dry
    float4 burst;   // seconds, strength, s, rainbow
    float4 grade;   // colour of the light, amount
    float4 glass;   // water over the lens, white, hanging drops, mist
    float4 size;    // pixels, 1/pixels
    float4 more;    // rain, steam off the target, reach of the wave's shadow, breath of the lip
    float4 glare;   // the sun behind the crest: place on screen, strength
    float4 jet;     // head and tail of the leaping water, how far the lens is under
};
struct SurfOut {
    float4 clip [[position]];
    float3 p;
    float3 n [[centroid_perspective]];
    float4 a;   // surface coordinates
    float4 b;
};
constexpr sampler smoothly(filter::linear, mip_filter::linear, address::clamp_to_edge);

static inline float3 place(constant Surf &f, float s, float y, float v) { return f.user.xyz+f.fwd.xyz*s+float3(0,y,0)+f.near.xyz*v; }
static inline float dice(float n) { return fract(sin(n*127.1f+3.7f)*43758.5453f); }
static inline float wobble(float x) { float i = floor(x), t = x-i; t = t*t*(3.f-2.f*t); return mix(dice(i),dice(i+1.f),t); }

// ---- the sheet of patterns, worked out once -------------------------------------
static float cellHash(int2 c, int n, float k) { c = ((c%n)+n)%n; return fract(sin(dot(float2(c),float2(127.1f,311.7f))+k*17.3f)*43758.5453f); }
static float wrapNoise(float2 p, int n, float k) {
    int2 c = int2(floor(p)); float2 t = p-floor(p); t = t*t*(3.f-2.f*t);
    return mix(mix(cellHash(c,n,k),cellHash(c+int2(1,0),n,k),t.x),mix(cellHash(c+int2(0,1),n,k),cellHash(c+int2(1,1),n,k),t.x),t.y);
}
static float wrapLace(float2 p, int n, float k) {
    int2 c = int2(floor(p)); float2 t = p-floor(p); float a = 9.f, b = 9.f;
    for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) {
        int2 o = int2(x,y); float2 h = float2(cellHash(c+o,n,k),cellHash(c+o,n,k+5.f));
        float d = length(float2(o)+.1f+.8f*h-t);
        if (d < a) { b = a; a = d; } else b = min(b,d);
    }
    return b-a;
}
// r broad noise, g fine noise, b bubbles' walls (1 on a wall), a small cells
kernel void surfSheet(texture2d<float,access::write> out [[texture(0)]], uint2 at [[thread_position_in_grid]]) {
    float2 u = (float2(at)+.5f)/float2(out.get_width(),out.get_height());
    float broad = 0.f, w = .5f;
    for (int i = 0, n = 6; i < 4; ++i, n *= 2, w *= .5f) broad += w*wrapNoise(u*n,n,float(i));
    float fine = .5f*wrapNoise(u*24.f,24,9.f)+.3f*wrapNoise(u*48.f,48,10.f)+.2f*wrapNoise(u*96.f,96,11.f);
    float2 bend = .11f*float2(wrapNoise(u*7.f,7,12.f),wrapNoise(u*7.f,7,13.f))+.045f*float2(wrapNoise(u*19.f,19,14.f),wrapNoise(u*19.f,19,15.f))+.018f*float2(wrapNoise(u*43.f,43,16.f),wrapNoise(u*43.f,43,17.f));
    float lace = 1.f-saturate(wrapLace((u+bend)*9.f,9,1.f)*1.6f), small = 1.f-saturate(wrapLace((u+bend*.6f)*22.f,22,2.f)*1.6f);
    out.write(float4(broad*1.07f,fine,lace,small),at);
}
constexpr sampler sheeted(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));

// ---- the scene behind ---------------------------------------------------------
struct SurfPane { float4 clip [[position]]; float2 uv; };
vertex SurfPane surfPane(uint id [[vertex_id]]) {
    float2 uv = float2((id<<1)&2,id&2);
    return {float4(uv*float2(2,-2)+float2(-1,1),0,1),uv};
}
struct SurfBase { float4 color [[color(0)]]; float depth [[depth(any)]]; };
static float3 worldAt(float2 uv, float z, constant Surf &f) { float4 q = f.back*float4(uv.x*2.f-1.f,1.f-uv.y*2.f,z,1.f); return q.xyz/q.w; }

static float wetAt(float2 q, constant Surf &f, texture2d<float> sheet);

// Under the surface: the scene sinks into blue, light comes down in shafts, and the
// surface itself is a bright moving ceiling.
static SurfBase drowned(float2 uv, constant Surf &f, texture2d<float> scene, depth2d<float> depth, texture2d<float> sheet) {
    float t = f.eye.w;
    float2 bend = float2(sheet.sample(sheeted,uv*.55f+float2(t*.21f,-t*.13f)).r-.5f,sheet.sample(sheeted,uv.yx*.55f-float2(t*.17f,t*.11f)).r-.5f);
    float2 u = clamp(uv+bend*.085f,.001f,.999f);
    float4 c = scene.sample(smoothly,u,level(0));
    float z = depth.read(uint2(u*f.size.xy));
    float3 p = worldAt(u,z,f), ray = p-f.eye.xyz; float len = min(length(ray),30.f); ray = normalize(ray);
    float3 light = float3(.03f,.52f,.60f), dark = float3(.001f,.045f,.13f);
    float3 water = mix(dark,light,pow(saturate(.5f+.55f*ray.y),2.2f));
    float roof = (3.6f-f.eye.y)/max(ray.y,.001f);
    float3 col = c.rgb; float body = c.a;
    if (ray.y > .02f && roof < len) {
        float3 h = f.eye.xyz+ray*roof; len = roof; body = 0.f;
        float a = sheet.sample(sheeted,h.xz*.11f+t*.10f).r+.5f*sheet.sample(sheeted,h.zx*.27f-t*.13f).r-.75f;
        float window = smoothstep(.62f,.86f,ray.y+.75f*a), net = causticNet(h.xz*.9f+a*2.f,t*2.2f);
        col = mix(float3(.006f,.22f,.36f),float3(.60f,1.15f,1.10f),window)+float3(.4f,.9f,.8f)*net*net*.5f;
        col = mix(col,float3(1.1f,1.2f,1.15f),smoothstep(.70f,.86f,sheet.sample(sheeted,h.xz*.16f+float2(t*.25f,0)).b+.4f*a)*.75f);
    } else {
        float net = causticNet(p.xz*1.25f+p.y*.8f+t*.3f,t*2.f);
        col = col*(.42f+.9f*net*saturate(1.3f-.25f*len))*float3(.75f,1.f,1.05f);
    }
    float3 q = (uv.x-f.glare.x)*float3(f.near.w,0,0)+float3(0,uv.y-f.glare.y,0);
    float a = atan2(q.x,q.y), g = length(q.xy);
    float shaft = smoothstep(.50f,.78f,.6f*sheet.sample(sheeted,float2(a*.55f+t*.03f,.2f+t*.02f)).r+.4f*sheet.sample(sheeted,float2(a*1.6f-t*.05f,.7f)).r);
    // The two bodies keep their colours, or nobody could tell them from the water.
    col = mix(col,(col+.10f*dot(col,float3(.3f,.6f,.1f)))*float3(1.75f,1.30f,1.25f),body);
    float murk = mix(1.f,.42f,body);
    col = col*exp(-float3(.55f,.085f,.055f)*len*murk)+water*(1.f-exp(-.17f*len*murk));
    col += float3(.35f,.95f,.85f)*shaft*(1.5f*exp2(-1.3f*g))*(1.f-.6f*body);
    col += float3(.6f,1.f,.9f)*exp2(-5.f*g)*.5f;
    return {float4(col,body),z};
}

fragment SurfBase surfScene(SurfPane in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]],
                            depth2d<float> depth [[texture(1)]], texture2d<float> sheet [[texture(2)]]) {
    if (f.jet.z > 0.f) return drowned(in.uv,f,scene,depth,sheet);
    uint2 at = uint2(in.clip.xy);
    float4 c = scene.read(at);
    float z = depth.read(at);
    float3 p = worldAt(in.uv,z,f);
    float t = f.eye.w;
    float2 q = p.xz;
    float body = c.a;
    // What the water in the air does to the daylight.
    float3 cool = c.rgb*f.grade.rgb;
    float lum = dot(cool,float3(.3f,.6f,.1f));
    c.rgb = mix(c.rgb,mix(cool,lum*f.grade.rgb*1.15f,.25f),f.grade.w);
    float2 fromHeart = q-float2(10,15);
    float r = length(fromHeart);
    if (z < .99999f && f.wave.w > .01f) {
        // Light that has come through the wave dances on everything in front of it.
        float3 d = p-f.user.xyz;
        float ahead = dot(d,f.fwd.xyz)-f.wave.x;
        float reach = smoothstep(-.4f,.8f,ahead)*exp2(-.16f*max(ahead,0.f))*f.wave.w*saturate(f.wave.y*.3f)*f.wave2.z*smoothstep(15.f,10.f,length(d));
        float net = causticNet(q*1.1f+p.y*.7f+float2(t*.35f,-t*.2f),t*1.7f);
        c.rgb += c.rgb*float3(.15f,.95f,.85f)*net*reach*1.5f;
        // Its shadow runs ahead of it, over the stone and up the one who waits.
        float dark = f.wave.w*smoothstep(f.more.z+.25f,f.more.z-.25f,ahead+.35f*p.y+.12f*sin(dot(d,f.near.xyz)*2.1f+t))*step(.05f,f.more.z)*smoothstep(-.2f,.6f,ahead)*smoothstep(9.f,7.f,length(d.xz))*smoothstep(2.6f,1.7f,p.y);
        c.rgb *= mix(float3(1.f),float3(.30f,.52f,.66f),dark);
    }
    if (body < .5f && abs(p.y) < .07f && r < f.user.w && f.flood.w > 0.f) {
        // Wet stone after the water has run off: dark, and a mirror where it lies in hollows.
        float wet = wetAt(q,f,sheet)*f.flood.w;
        float deep = smoothstep(.45f,.52f,sheet.sample(sheeted,q*.085f+.31f).r+.10f*(sheet.sample(sheeted,q*.33f).r-.5f)+.10f*(wet-1.f))*wet;
        c.rgb *= mix(float3(1.f),float3(.70f,.64f,.58f),wet*.80f);
        float3 V = normalize(f.eye.xyz-p);
        float2 rip = (float2(sheet.sample(sheeted,q*.9f+t*.05f).g,sheet.sample(sheeted,q*.9f-t*.04f+.4f).g)-.5f)*.10f;
        float3 R = reflect(-V,normalize(float3(rip.x,1.f,rip.y)));
        float3 mirror = skyGradient(R)*float3(.85f,1.f,1.f);
        // Walk along the reflected ray through the picture itself.
        float far = 0.f;
        for (int i = 1; i <= 14; ++i) {
            float3 w = p+R*(.12f*i*(1.f+.16f*i));
            float4 h = f.clip*float4(w,1.f);
            float2 u = float2(.5f+.5f*h.x/h.w,.5f-.5f*h.y/h.w);
            if (h.w <= 0.f || any(u < 0.f) || any(u > 1.f)) break;
            float3 there = worldAt(u,depth.read(uint2(u*f.size.xy)),f);
            float gap = distance(f.eye.xyz,w)-distance(f.eye.xyz,there);
            if (gap > 0.f && gap < .5f+.1f*i) { mirror = scene.sample(smoothly,u,level(0)).rgb*float3(.86f,.96f,1.f); far = 1.f; break; }
        }
        float fres = .05f+.80f*pow(1.f-saturate(V.y),3.f);
        float edge = bump((deep-.35f)/.16f);
        c.rgb = mix(c.rgb,mirror,saturate(fres*(.22f*wet+.95f*deep)));
        c.rgb += edge*wet*float3(.20f,.30f,.30f)*.5f;
        float foam = smoothstep(.86f,.94f,sheet.sample(sheeted,q*.42f+.02f*t).b)*smoothstep(.45f,.62f,sheet.sample(sheeted,q*.13f+.6f).r)*wet*(1.f-smoothstep(.2f,1.2f,f.burst.x-1.6f));
        c.rgb = mix(c.rgb,float3(.90f,1.f,1.f),foam*.7f);
    }
    if (f.glare.z > 0.f) {
        float g = length((in.uv-f.glare.xy)*float2(f.near.w,1.f)), a = atan2(in.uv.y-f.glare.y,(in.uv.x-f.glare.x)*f.near.w);
        float rays = .55f+.45f*sheet.sample(sheeted,float2(a*.62f,t*.03f)).r*2.f*sheet.sample(sheeted,float2(a*1.7f+.3f,t*-.05f)).r;
        float sky = z >= .9999f ? 1.f : 1.f-body*.85f;
        c.rgb += sky*f.glare.z*(float3(1.f,.84f,.46f)*(1.25f*exp2(-g*9.f)*(.4f+rays))+float3(.20f,.30f,.22f)*exp2(-g*2.6f)*rays);
        c.rgb = mix(c.rgb,float3(1.6f,1.5f,1.2f),sky*f.glare.z*smoothstep(.075f,.066f,g));
    }
    // Mist and the bow of colours in it. It hangs over the far side of the floor.
    if (f.glass.w > 0.f || f.burst.w > 0.f) {
        float3 ray = p-f.eye.xyz; float len = min(length(ray),40.f);
        float haze = f.glass.w*(1.f-exp2(-.045f*max(len-2.f,0.f)))*(.65f+.7f*sheet.sample(sheeted,in.uv*float2(f.near.w,1.f)*.35f+float2(t*.012f,-t*.02f)).r)*(1.f-.55f*body);
        c.rgb = mix(c.rgb,float3(.72f,.95f,.97f),saturate(haze));
        if (f.burst.w > 0.f) {
            float2 k = (in.uv-float2(.50f,.98f))*float2(f.near.w,1.f);
            float a = (length(k)-.74f)/.075f, w = saturate(1.f-abs(a))*smoothstep(.1f,.5f,-k.y);
            float3 hue = saturate(1.5f-abs(float3(a-.55f,a-0.f,a+.55f))*2.2f);
            c.rgb += hue*w*f.burst.w*.38f*(1.f-body)*smoothstep(6.f,11.f,len);
        }
    }
    return {float4(c.rgb,body),z};
}

// ---- the wave -------------------------------------------------------------------
constant float2 keys[6][12] = {
    {{-3.0f,0},{-2.3f,.05f},{-1.6f,.22f},{-1.0f,.50f},{-.5f,.82f},{0,1.f},{.30f,.90f},{.55f,.68f},{.80f,.42f},{1.1f,.20f},{1.5f,.06f},{2.0f,0}},
    {{-2.4f,0},{-1.8f,.10f},{-1.2f,.32f},{-.75f,.62f},{-.36f,.88f},{0,1.f},{.16f,.985f},{.20f,.90f},{.08f,.70f},{.02f,.42f},{.16f,.14f},{.62f,0}},
    {{-2.2f,0},{-1.6f,.12f},{-1.05f,.36f},{-.60f,.66f},{-.20f,.91f},{.22f,1.f},{.62f,.95f},{.80f,.82f},{.34f,.80f},{.02f,.48f},{.12f,.14f},{.60f,0}},
    {{-1.9f,0},{-1.4f,.11f},{-.95f,.32f},{-.52f,.58f},{-.05f,.81f},{.46f,.92f},{1.0f,.80f},{1.30f,.50f},{.86f,.72f},{.14f,.50f},{.10f,.14f},{.70f,0}},
    {{-1.7f,0},{-1.25f,.09f},{-.85f,.25f},{-.42f,.44f},{.08f,.60f},{.62f,.66f},{1.14f,.50f},{1.46f,.04f},{1.30f,.30f},{.70f,.42f},{.90f,.12f},{1.9f,0}},
    {{-2.2f,0},{-1.7f,.05f},{-1.2f,.10f},{-.6f,.16f},{0,.21f},{.6f,.25f},{1.2f,.25f},{1.7f,.20f},{2.0f,.13f},{2.2f,.07f},{2.35f,.02f},{2.5f,0}} };
static float2 profile(float key, float u) {
    float k = clamp(key,0.f,4.9999f); int a = int(k); k -= a; k = k*k*(3.f-2.f*k)*.5f+k*.5f;
    float x = clamp(u,0.f,.99999f)*11.f; int i = int(x); x -= i;
    float2 p[4];
    for (int j = 0; j < 4; ++j) { int n = clamp(i-1+j,0,11); p[j] = mix(keys[a][n],keys[a+1][n],k); }
    return .5f*((2.f*p[1])+(p[2]-p[0])*x+(2.f*p[0]-5.f*p[1]+4.f*p[2]-p[3])*x*x+(3.f*p[1]-p[0]-3.f*p[2]+p[3])*x*x*x);
}
static float3 crestAt(constant Surf &f, float u, float v) {
    float w = v/f.wave2.w, t = f.eye.w;
    float mid = 1.f-exp2(-.55f*v*v), along = (wobble(v*.42f+7.f)-.5f)*mid, quick = wobble(v*1.45f+t*.9f)-.5f;
    float key = f.wave.z+(.42f*along-.55f*w*w)*smoothstep(.5f,1.5f,f.wave.z);
    float high = f.wave.y*(1.f-.20f*w*w)*(1.f+.15f*along+.05f*quick+.10f*exp2(-.30f*v*v));
    float2 q = profile(key,u);
    // The lip leaves in tongues.
    float tip = bump((u*11.f-7.f)/1.3f);
    q.x += tip*(.20f*quick+.16f*(wobble(v*3.7f-t*1.1f)-.5f)+.07f*(wobble(v*9.f+t*2.f)-.5f))*smoothstep(1.f,2.2f,key);
    q.y += tip*.05f*(wobble(v*2.7f-t*1.3f)-.5f);
    float s = f.wave.x-1.1f*w*w+.35f*along+q.x*high*(q.x > 0.f ? f.wave2.x : 1.f);
    return float3(s,q.y*high-.12f,v);
}
vertex SurfOut surfWave(uint id [[vertex_id]], constant Surf &f [[buffer(0)]], constant uint2 &grid [[buffer(1)]]) {
    // More of the sheet is spent on the lip.
    float u = float(id%(grid.x+1))/grid.x, v = (float(id/(grid.x+1))/grid.y*2.f-1.f)*f.wave2.w;
    float3 c = crestAt(f,u,v), a = crestAt(f,min(u+.012f,1.f),v)-crestAt(f,max(u-.012f,0.f),v), b = crestAt(f,u,v+.09f)-crestAt(f,u,v-.09f);
    float3 n = cross(b,a);
    SurfOut o;
    o.p = place(f,c.x,c.y,c.z);
    o.clip = f.clip*float4(o.p,1.f);
    n = normalize(n+1e-6f);
    o.n = f.fwd.xyz*n.x+float3(0,n.y,0)+f.near.xyz*n.z;
    o.a = float4(u,v,c.y,c.x);
    o.b = 0.f;
    return o;
}
// The painted face: threads of water drawn up it, foam torn into veins between them.
fragment float4 surfWaveInk(SurfOut in [[stage_in]], bool front [[front_facing]], constant Surf &f [[buffer(0)]],
                            texture2d<float> scene [[texture(0)]], depth2d<float> depth [[texture(1)]], texture2d<float> sheet [[texture(2)]]) {
    float3 to = f.eye.xyz-in.p; float range = length(to); float3 V = to/range;
    float3 n = normalize(in.n); if (dot(n,V) < 0.f) n = -n;
    float t = f.eye.w, U = in.a.x*11.f, v = in.a.y, H = max(f.wave.y,.2f);
    // Along the face, in tiles. The water climbs it and goes over with the lip.
    float run = U < 7.f ? in.a.x*H*1.5f : H*1.96f-in.a.z, climb = run+t*4.2f;
    float toe = smoothstep(9.3f,10.9f,U)+smoothstep(1.8f,0.f,U);
    float bend = 1.5f*(sheet.sample(sheeted,float2(v*.035f,climb*.030f)).r-.5f)+.4f*(sheet.sample(sheeted,float2(v*.11f,climb*.085f)).r-.5f);
    float2 st = float2((v+bend)*.115f,climb*.042f);
    float thread1 = sheet.sample(sheeted,st).r, thread2 = sheet.sample(sheeted,st*float2(2.6f,2.1f)+.37f).r, fine = sheet.sample(sheeted,st*float2(5.5f,4.f)+.7f).g;
    float e = .010f, d1 = sheet.sample(sheeted,st+float2(e,0)).r-thread1, d2 = sheet.sample(sheeted,(st+float2(e*.4f,0))*float2(2.6f,2.1f)+.37f).r-thread2;
    float face = smoothstep(6.6f,7.6f,U);           // the hollow side
    float lip = bump((U-6.9f)/1.15f);
    float3 side = f.near.xyz;
    n = normalize(n-side*(d1*7.f+d2*5.f)+float3(0,1,0)*(fine-.5f)*.25f);
    // Wind on the skin of it, small and quick, fading out with distance.
    float2 rq = float2(v+bend*.4f,climb*.55f)*.62f; float close = exp2(-range*.09f);
    float4 r0 = sheet.sample(sheeted,rq), r1 = sheet.sample(sheeted,rq+float2(.004f,0)), r2 = sheet.sample(sheeted,rq+float2(0,.004f));
    float3 ripple = normalize(n+close*(side*(r1.g-r0.g+.5f*(r1.r-r0.r))+float3(0,1,0)*(r2.g-r0.g+.5f*(r2.r-r0.r)))*7.5f);
    float held0 = scene.read(uint2(in.clip.xy)).a;
    // How much water the eye looks through.
    float2 uv = in.clip.xy*f.size.zw;
    float3 behind = worldAt(uv,depth.read(uint2(in.clip.xy)),f);
    float thick = H*mix(.045f,.42f,smoothstep(.2f,1.7f,abs(U-6.8f)));
    thick = min(thick,max(distance(behind,f.eye.xyz)-range,0.f));
    float3 nv = (f.clip*float4(n,0.f)).xyz;
    float2 shift = float2(nv.x,-nv.y)*.035f*saturate(thick)*float2(1.f/f.near.w,1.f);
    float2 u2 = clamp(uv+shift,.001f,.999f);
    float3 through = scene.sample(smoothly,u2,level(0)).rgb;
    float3 clear = exp(-float3(2.2f,.55f,.34f)*thick*1.2f);
    float veil = 1.f-exp(-1.9f*thick);
    veil = mix(veil,1.f,mix(.95f,.62f,smoothstep(.5f,.95f,saturate(in.a.z/H)))*smoothstep(7.0f,7.7f,U)*(1.f-.5f*held0));
    float lift = saturate(in.a.z/H);
    float3 deep = mix(float3(.001f,.040f,.110f),float3(.004f,.24f,.42f),smoothstep(0.f,.62f,lift)), water = mix(deep,float3(.012f,.56f,.60f),smoothstep(.45f,.98f,lift)*.85f);
    float shape = saturate(.5f+.5f*dot(n,normalize(float3(.25f,.85f,.2f)+f.fwd.xyz*.5f)));
    water *= .62f+.62f*shape;
    // Broad painted bands of light and dark between the threads.
    float band = smoothstep(.40f,.62f,thread1+.25f*(thread2-.5f));
    water *= mix(.74f,1.26f,band);
    float3 c = through*clear*(1.f-veil)+water*veil;
    // The sun stands behind the crest: where the water is thin it burns turquoise.
    float thin = exp(-H*mix(.045f,.42f,smoothstep(.1f,1.3f,abs(U-6.8f)))*1.8f)*smoothstep(.25f,.95f,lift);
    float halo = f.glare.z*exp2(-3.2f*length((uv-f.glare.xy)*float2(f.near.w,1.f)));
    c += float3(.75f,1.f,.55f)*halo*(.25f+.9f*thin)*(.6f+.6f*band);
    c += float3(.06f,.85f,.66f)*thin*f.wave2.z*(.35f+.75f*band)*.70f;
    c += float3(1.f,.95f,.62f)*pow(thin,3.f)*f.wave2.z*.35f*lip;
    float fres = .02f+.75f*pow(1.f-saturate(dot(ripple,V)),4.f);
    float3 R = reflect(-V,ripple);
    // The hollow sees the wet floor below and the sky above.
    float3 seen = mix(float3(.10f,.36f,.42f),skyGradient(float3(R.x,abs(R.y),R.z)),smoothstep(-.12f,.12f,R.y));
    c = mix(c,seen,fres*(1.f-.35f*face*(1.f-lift)));
    c += float3(1.6f,1.5f,1.25f)*smoothstep(.30f,.62f,pow(saturate(dot(ripple,normalize(V+key))),110.f))*(.45f+.75f*lift);
    c *= 1.f+close*(.62f*(r0.g-.5f)+.30f*saturate(dot(ripple-n,normalize(V+key))*3.f));
    float glint = pow(saturate(dot(n,normalize(V+key))),60.f)+.6f*pow(saturate(dot(n,normalize(V-f.fwd.xyz*.6f+float3(0,.7f,0)))),90.f);
    c += float3(1.5f,1.45f,1.2f)*smoothstep(.35f,.6f,glint)*.8f*smoothstep(.45f,.75f,lift)*(1.f-.7f*face);
    // Foam: torn lace carried up the face, a ragged white lip, a boiling foot,
    // and a rim round whoever breaks the surface.
    float gap = distance(behind,f.eye.xyz)-range, held = scene.read(uint2(in.clip.xy)).a;
    float ring = held*(1.f-smoothstep(.03f,.65f,gap+.35f*(fine-.35f)));
    float2 w1 = float2((v+bend)*.17f,climb*.072f), w2 = float2((v-bend*.6f)*.36f,climb*.150f)+.4f, w3 = float2(v*.21f,(in.a.w-f.wave.x)*.30f-t*.55f);
    float4 l1 = mix(sheet.sample(sheeted,w1),sheet.sample(sheeted,w3),saturate(toe)), l2 = mix(sheet.sample(sheeted,w2),sheet.sample(sheeted,w3*2.1f+.3f),saturate(toe));
    float torn = smoothstep(.44f,.66f,sheet.sample(sheeted,float2((v+bend*.5f)*.075f+.2f,climb*.040f)).r+.18f*(thread2-.5f));
    float cover = saturate(f.wave2.y*(.52f*torn*face*smoothstep(.10f,.85f,lift)+.14f*torn)+1.05f*lip*smoothstep(1.0f,2.5f,f.wave.z)*(.40f+.95f*thread2)+.35f*lip*thread2+1.05f*toe*smoothstep(.2f,2.f,H)*(.7f+.5f*thread1)+.8f*smoothstep(3.6f,4.6f,f.wave.z)+1.35f*ring);
    // Lines of foam that swell and join where there is much of it, and thin to threads.
    float solid = saturate(cover*1.5f-.75f);
    float wide = cover*(.55f+.9f*(l2.r-.2f)), narrow = saturate(cover*1.15f-.18f)*(.4f+.9f*(l2.g-.1f));
    // Froth: bubbles eat into every edge and open holes in the sheets.
    float2 bq = mix(float2(v+bend*.5f,climb*.62f),float2(v,(in.a.w-f.wave.x)-t*1.8f),saturate(toe))*1.05f;
    float froth = mix(.45f,sheet.sample(sheeted,bq).a,close), tiny = mix(.45f,sheet.sample(sheeted,bq*2.7f+.3f).a,close*close);
    float e1 = l1.b+.34f*(froth-.45f)+.16f*(tiny-.45f), e2 = mix(l2.a,l2.b,.35f)+.24f*(tiny-.45f);
    float s1 = clamp(fwidth(e1)*1.3f,.02f,.25f), s2 = clamp(fwidth(e2)*1.3f,.03f,.3f);
    float foam = max(smoothstep(1.f-wide-s1*.5f,1.f-wide+s1*.5f,e1),smoothstep(1.f-narrow-s2*.5f,1.f-narrow+s2*.5f,e2)*.9f);
    float4 long1 = sheet.sample(sheeted,float2((v+bend)*.33f,climb*.085f)+.13f), long2 = sheet.sample(sheeted,float2((v+bend)*.80f,climb*.21f)+.57f);
    float tear = .62f*long1.r+.38f*long2.g, holes = smoothstep(.47f,.41f,tear+.10f*(tiny-.5f))*smoothstep(1.7f,.9f,cover);
    foam *= 1.f-.94f*holes;
    float body3 = smoothstep(.41f,.66f,tear);
    foam *= smoothstep(.05f,.24f,cover);
    float relief = saturate(.5f+1.6f*(l1.b-sheet.sample(sheeted,w1+float2(.006f,-.010f)).b)+.9f*(thread2-.5f));
    float3 white = mix(float3(.34f,.70f,.86f),float3(1.06f,1.10f,1.07f),saturate(.15f+solid*.45f+.65f*relief*shape+.15f*shape));
    white = mix(white*float3(.56f,.80f,.92f),white,.25f+.75f*body3);
    white *= 1.f+close*(.10f*(froth-.42f)+.16f*(tiny-.42f));
    c = mix(c,white,foam*.96f);
    c = mix(c,c*f.grade.rgb,f.grade.w*.35f);
    // The lip has no edge: it ends in fingers.
    float rim = saturate(1.f-abs(U-7.f)/.95f)*smoothstep(1.35f,2.1f,f.wave.z);
    float finger = .60f*sheet.sample(sheeted,float2(v*.42f+t*.05f,t*.16f)).g+.40f*sheet.sample(sheeted,float2(v*1.3f,t*.35f+U*.05f)).g;
    if (rim > .30f+1.05f*finger) discard_fragment();
    // It stands up out of nothing and goes back to it without a border.
    float a = f.wave.w*smoothstep(.0f,.10f,in.a.z+.10f)*smoothstep(1.f,.90f,abs(v)/f.wave2.w);
    a *= smoothstep(0.f,.05f,distance(behind,f.eye.xyz)-range+.02f);
    a *= smoothstep(10.95f,10.1f-.5f*thread2,U);   // the foot melts into the flood
    if (a < .01f) discard_fragment();
    return float4(c*a,a);
}

// ---- water on the floor ------------------------------------------------------------
static float ragged(float a, float t) { return wobble(a*2.3f+5.f)*.6f+wobble(a*5.1f-t*.7f)*.3f+wobble(a*11.f+t)*.1f; }
static float floodAt(float2 q, constant Surf &f, thread float &edge) {
    edge = 0.f;
    float t = f.eye.w, level = f.flood.z;
    if (f.flood.x < .5f || level <= 0.f) return 0.f;
    if (f.flood.x < 1.5f) {
        // Thin sheets race in from the rim, in tongues, and meet under the user.
        float2 d = q-f.user.xz; float r = length(d), a = atan2(d.y,d.x)*3.f;
        float front = f.flood.y+(ragged(a+20.f,t)-.5f)*2.6f*smoothstep(0.f,3.f,f.flood.y);
        float in = r-front;
        edge = bump((in-.10f)/.13f);
        return level*smoothstep(0.f,.35f,in)*(1.f+1.2f*edge);
    }
    float2 c = f.user.xz+f.fwd.xz*f.burst.z, d = q-c; float r = length(d), a = atan2(d.y,d.x)*3.f;
    float in = f.flood.y+(ragged(a+20.f,t*.3f)-.5f)*1.6f-r;
    edge = bump((in-.18f)/.22f);
    float swell = wobble(r*1.3f-t*5.f+wobble(a*2.f)*2.f)*.55f+softNoise(q*1.1f+t*1.3f)*.45f;
    // Running dry it parts into sheets and rivulets.
    float part = .16f*smoothstep(.34f,.60f,wobble(a*3.f+4.f)*.45f+softNoise(q*.55f+3.f)*.65f)*smoothstep(.30f,.05f,level);
    return max(level*smoothstep(0.f,.5f,in)*(.55f+.75f*swell)+edge*.22f*saturate(level*3.f)-part*smoothstep(0.f,.2f,part),0.f);
}
static float wetAt(float2 q, constant Surf &f, texture2d<float> sheet) {
    if (f.flood.x < 1.5f) { float e; return saturate(floodAt(q,f,e)*30.f); }
    return smoothstep(0.f,.8f,f.flood.y-distance(q,f.user.xz+f.fwd.xz*f.burst.z));
}
vertex SurfOut surfFlood(uint id [[vertex_id]], constant Surf &f [[buffer(0)]], constant uint2 &grid [[buffer(1)]]) {
    float2 u = float2(id%(grid.x+1),id/(grid.x+1))/float2(grid);
    float R = f.user.w, r = u.x*(R+1.5f), a = u.y*6.2831853f;
    float2 way = float2(cos(a),sin(a)), q = float2(10,15)+way*r;
    float e, h = floodAt(q,f,e), over = max(r-R,0.f);
    float e1, hx = floodAt(q+float2(.06f,0),f,e1)-h, hz = floodAt(q+float2(0,.06f),f,e1)-h;
    SurfOut o;
    // Past the rim it tips over and falls into the pool.
    o.p = float3(q.x,h+.004f-over*over*.95f-over*.12f,q.y);
    o.p.xz -= way*over*over*.35f/1.5f;
    o.n = normalize(float3(-hx/.06f,1.f,-hz/.06f)+float3(way.x,0,way.y)*over*1.4f);
    o.clip = f.clip*float4(o.p,1.f);
    o.a = float4(h,e,r,a);
    o.b = float4(q,over,0);
    return o;
}
fragment float4 surfFloodInk(SurfOut in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]],
                             depth2d<float> depth [[texture(1)]], texture2d<float> sheet [[texture(2)]]) {
    float edge = in.a.y, h = in.a.x, over = in.b.z, t = f.eye.w;
    if (h < .003f) discard_fragment();
    float3 to = f.eye.xyz-in.p; float range = length(to); float3 V = to/range;
    float2 q = in.b.xy, out;
    if (f.flood.x < 1.5f) out = normalize(f.user.xz-q+1e-4f); else out = normalize(q-(f.user.xz+f.fwd.xz*f.burst.z)+1e-4f);
    float2 side = float2(-out.y,out.x);
    // Stretched along the way it runs.
    float speed = f.flood.x < 1.5f ? 3.2f : 2.6f*saturate(1.4f-f.burst.x*.6f)+.25f;
    float phase = fract(t*.8f), other = fract(phase+.5f), w = abs(2.f*phase-1.f);
    float2 q1 = q-out*speed*(phase-.5f)*.8f, q2 = q-out*speed*(other-.5f)*.8f+3.1f;
    float4 a = mix(sheet.sample(sheeted,q1*.17f),sheet.sample(sheeted,q2*.17f),w), b = mix(sheet.sample(sheeted,q1*.46f),sheet.sample(sheeted,q2*.46f),w);
    float2 chop = float2(a.r-.5f,b.g-.5f);
    float3 n = normalize(in.n+float3(out.x*chop.x+side.x*chop.y,0,out.y*chop.x+side.y*chop.y)*.9f);
    float2 uv = in.clip.xy*f.size.zw;
    float3 behind = worldAt(uv,depth.read(uint2(in.clip.xy)),f);
    float thick = clamp(distance(behind,f.eye.xyz)-range,0.f,2.f);
    float3 nv = (f.clip*float4(n.x,0,n.z,0.f)).xyz;
    float3 under = scene.sample(smoothly,clamp(uv+float2(nv.x/f.near.w,-nv.y)*.05f*saturate(thick*2.f),.001f,.999f),level(0)).rgb;
    float path = max(thick,h*1.5f);
    float3 c = under*exp(-float3(2.4f,.50f,.34f)*path)+mix(float3(.012f,.50f,.56f),float3(.003f,.20f,.36f),smoothstep(.10f,.9f,path))*(1.f-exp(-4.6f*path))*(.70f+.6f*a.r);
    float net = causticNet(q*2.1f+chop,t*1.4f); c += under*net*.35f*exp(-3.f*path);
    float fres = .03f+.60f*pow(1.f-saturate(dot(n,V)),4.f);
    float3 R = reflect(-V,n); R.y = abs(R.y);
    // What it mirrors is the wave, when there is one, and the sky above that.
    float3 d = in.p-f.user.xyz;
    float ahead = dot(d,f.fwd.xyz)-f.wave.x, back = -dot(R,f.fwd.xyz);
    float under2 = f.wave.w*smoothstep(f.more.z+.25f,f.more.z-.25f,ahead)*step(.05f,f.more.z);
    float3 above = skyGradient(R);
    if (f.wave.w > 0.f && back > .02f && ahead > 0.f) {
        float y = R.y*ahead/back;
        above = mix(above,mix(float3(.004f,.14f,.26f),float3(.03f,.62f,.66f),saturate(y/max(f.wave.y,.1f)))*(1.f+.5f*(b.r-.5f)),f.wave.w*smoothstep(f.wave.y*1.05f,f.wave.y*.92f,y));
    }
    c = mix(c,above,saturate(fres*1.5f+.05f));
    float glint = pow(saturate(dot(n,normalize(V+key))),70.f); c += float3(1.6f,1.5f,1.3f)*smoothstep(.3f,.6f,glint);
    // Foam: the rolling front, streaks behind it, a rim round whatever stands in it.
    float touch = 1.f-smoothstep(0.f,.16f,thick);
    float young = f.flood.x < 1.5f ? .16f : .46f*exp2(-1.5f*f.burst.x)+.12f;
    float3 lay = in.p-f.user.xyz; float foot = f.wave.w*step(.01f,f.wave.w)*smoothstep(1.7f,.1f,dot(lay,f.fwd.xyz)-f.wave.x-.36f*f.wave.y)*smoothstep(.3f,2.f,f.wave.y);
    float cover = saturate(max(max(max(edge*.95f,foot*(.30f+.95f*smoothstep(.34f,.66f,a.g))),young*2.2f*smoothstep(.34f,.68f,a.r)),max(touch*.75f*smoothstep(.06f,.17f,h),smoothstep(0.f,.5f,over)*.45f)));
    cover *= mix(.35f,1.f,smoothstep(.02f,.14f,h+.3f*edge));
    float wide = cover*(.45f+.9f*(b.r-.1f)), thinner = saturate(cover*1.2f-.2f)*(.4f+.8f*a.g);
    // Froth again: near the lens every edge is bubbles.
    float near1 = exp2(-range*.16f);
    float froth = mix(.45f,mix(sheet.sample(sheeted,q1*1.1f).a,sheet.sample(sheeted,q2*1.1f).a,w),near1), tiny = mix(.45f,mix(sheet.sample(sheeted,q1*3.1f).a,sheet.sample(sheeted,q2*3.1f).a,w),near1*near1);
    float e1 = a.b+.42f*(froth-.45f)+.22f*(tiny-.45f), e2 = b.b+.30f*(tiny-.45f);
    float s1 = clamp(fwidth(e1)*1.3f,.03f,.25f), s2 = clamp(fwidth(e2)*1.3f,.04f,.3f);
    float foam = max(smoothstep(1.f-wide-s1*.5f,1.f-wide+s1*.5f,e1),.9f*smoothstep(1.f-thinner-s2*.5f,1.f-thinner+s2*.5f,e2));
    foam *= 1.f-.55f*near1*smoothstep(.40f,.24f,froth);
    c *= mix(float3(1.f),float3(.42f,.62f,.72f),under2);
    c = mix(c,mix(float3(.50f,.82f,.92f),float3(1.08f,1.12f,1.08f),saturate(cover*.6f+.5f*b.r+near1*(1.1f*(froth-.45f)+.5f*(tiny-.45f))))*mix(float3(1.f),float3(.42f,.70f,.84f),under2),foam*.95f);
    c = mix(c,c*f.grade.rgb,f.grade.w*.35f);
    float alpha = smoothstep(.003f,f.flood.x < 1.5f ? .020f : .085f,h)*smoothstep(1.5f,1.0f,over)*(over > 0.f ? mix(1.f,smoothstep(.42f,.56f,sheet.sample(sheeted,float2(in.a.w*1.9f,over*.35f-t*.55f)).r),saturate(over*2.f)) : 1.f);
    return float4(c*alpha,alpha);
}

// ---- the splash: sheets thrown up where the lip comes down ----------------------------
vertex SurfOut surfCrown(uint id [[vertex_id]], uint layer [[instance_id]], constant Surf &f [[buffer(0)]], constant uint2 &grid [[buffer(1)]]) {
    float u = float(id%(grid.x+1))/grid.x, a = float(id/(grid.x+1))/grid.y*6.2831853f, k = float(layer);
    float T = max(f.burst.x-.03f*k,0.f), tongue = .55f+.60f*ragged(a*1.3f+k*9.f,0.f)+.25f*wobble(a*7.f+k*31.f);
    float hs = (6.6f-1.6f*k)*tongue, vs = (7.2f+2.6f*k)*tongue*f.burst.y;
    float g = 13.f, slow = 1.f/(1.f+.7f*T);
    SurfOut o;
    float3 c = place(f,f.burst.z,0.f,0.f);
    float2 way = float2(cos(a),sin(a));
    auto at = [&](float u, float a) { float2 way = float2(cos(a),sin(a)); return c+float3(way.x,0,way.y)*(.3f+hs*T*slow*(.25f+.75f*u))+float3(0,max(vs*T*u*slow-.5f*g*T*T*(.35f+.65f*u),-.3f),0); };
    o.p = at(u,a);
    float3 du = at(u+.03f,a)-at(u-.03f,a), da = at(u,a+.03f)-at(u,a-.03f);
    o.n = normalize(cross(da,du)+1e-6f);
    o.clip = f.clip*float4(o.p,1.f);
    o.a = float4(u,a,T,k);
    o.b = float4(way,tongue,0);
    return o;
}
fragment float4 surfCrownInk(SurfOut in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]], texture2d<float> sheet [[texture(2)]]) {
    float u = in.a.x, a = in.a.y, T = in.a.z, k = in.a.w;
    float4 s = sheet.sample(sheeted,float2(a*.75f+k*.3f,u*.5f-T*.35f)), m = sheet.sample(sheeted,float2(a*2.2f,u*1.1f-T*.6f)+k*.4f);
    float hold = .55f*s.r+.45f*m.r+.18f*(m.b-.5f);
    float tear = mix(.18f,.62f,saturate(T*1.25f))+.20f*smoothstep(.55f,1.f,u);
    float alpha = smoothstep(tear,tear+.035f,hold)*smoothstep(0.f,.05f,u);
    if (alpha < .02f) discard_fragment();
    float3 V = normalize(f.eye.xyz-in.p), n = normalize(in.n); if (dot(n,V) < 0.f) n = -n;
    float3 through = scene.sample(smoothly,clamp(in.clip.xy*f.size.zw+n.xy*.02f,0.f,1.f),level(0)).rgb;
    float rim = 1.f-smoothstep(tear,tear+.11f,hold);
    float shape = .5f+.5f*dot(n,key);
    float3 c = mix(through*float3(.45f,.95f,.95f),float3(.10f,.72f,.76f),.55f)*(.75f+.5f*shape)+float3(.08f,.5f,.4f)*.4f;
    c = mix(c,float3(1.08f,1.12f,1.10f),saturate(rim*.95f+smoothstep(.80f,.92f,m.b)*.75f+.35f*u));
    return float4(c*alpha,alpha);
}

// ---- water leaping in from the falls ---------------------------------------------------
vertex SurfOut surfJet(uint id [[vertex_id]], uint k [[instance_id]], constant Surf &f [[buffer(0)]], constant uint2 &grid [[buffer(1)]]) {
    float a = float(id%(grid.x+1))/grid.x*6.2831853f, u = float(id/(grid.x+1))/grid.y, n = float(k), h = dice(n+3.f);
    float late = .22f*dice(n*3.1f+1.f), head = saturate((f.jet.x-late)/(1.f-late)), tail = f.jet.y, w = mix(tail,head,u);
    float side = n/6.f*2.f-1.f;
    float3 from = float3(10.f+side*4.6f,2.2f+.9f*h,4.6f+.9f*h), to = place(f,-2.6f-1.6f*h,-.1f,side*3.4f-2.4f);
    float lift = 1.7f+1.3f*dice(n+9.f);
    auto path = [&](float w) { return mix(from,to,w)+float3(0,4.f*lift*w*(1.f-w),0)+.22f*float3(sin(w*9.f+n*2.f-f.eye.w*6.f),cos(w*8.f+n-f.eye.w*5.f),0); };
    float3 p = path(w), d = normalize(path(w+.01f)-path(w-.01f)+1e-5f), x = normalize(cross(d,float3(0,1,.01f))), y = cross(x,d);
    float r = (.17f+.12f*h)*(.75f+.55f*wobble(w*13.f+n*7.f-f.eye.w*8.f))*smoothstep(0.f,.06f,u)*smoothstep(1.f,.80f,u+.10f*wobble(a*1.9f+n*3.f+f.eye.w*4.f))*(1.f+.35f*bump((u-.80f)/.2f))*step(.001f,head-tail);
    r *= 1.f+.22f*sin(a*3.f+w*22.f-f.eye.w*9.f);
    SurfOut o;
    o.n = x*cos(a)+y*sin(a);
    o.p = p+o.n*r;
    o.clip = f.clip*float4(o.p,1.f);
    o.a = float4(w,a,n,r);
    o.b = float4(u,0,0,0);
    return o;
}
fragment float4 surfJetInk(SurfOut in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]], texture2d<float> sheet [[texture(2)]]) {
    if (in.a.w < .004f) discard_fragment();
    float3 V = normalize(f.eye.xyz-in.p), n = normalize(in.n); if (dot(n,V) < 0.f) n = -n;
    float2 q = float2(in.a.y*.16f+in.a.z*.3f,in.a.x*1.5f-f.eye.w*.9f);
    float4 s = sheet.sample(sheeted,q), m = sheet.sample(sheeted,q*float2(2.f,2.2f)+.3f);
    float3 nv = (f.clip*float4(n,0.f)).xyz;
    float3 c = scene.sample(smoothly,clamp(in.clip.xy*f.size.zw+float2(nv.x/f.near.w,-nv.y)*.05f,.001f,.999f),level(0)).rgb;
    float face = saturate(dot(n,V));
    c = mix(c*float3(.35f,.86f,.90f),float3(.01f,.50f,.60f),.35f+.35f*face)*(.65f+.6f*saturate(.5f+.5f*n.y)+.3f*(s.r-.5f));
    c = mix(c,skyGradient(float3(n.x,abs(n.y),n.z)),.45f*pow(1.f-face,3.f));
    c += float3(1.5f,1.45f,1.2f)*smoothstep(.55f,.8f,pow(saturate(dot(n,normalize(V+key))),40.f));
    float foam = smoothstep(.80f,.90f,max(s.b,m.b*.95f)+.5f*smoothstep(.72f,1.f,in.b.x)+.22f*(m.r-.6f));
    c = mix(c,float3(1.04f,1.10f,1.08f)*(.72f+.35f*saturate(n.y+.4f)),foam);
    return float4(c,1.f);
}

// ---- drops ---------------------------------------------------------------------------
struct DropOut { float4 clip [[position]]; float2 q; float4 c; float kind; };
vertex DropOut surfDrop(uint id [[vertex_id]], uint n [[instance_id]], constant Surf &f [[buffer(0)]], constant float4 &set [[buffer(1)]]) {
    // set: kind, amount, count
    int kind = int(set.x); float x = float(n)+set.x*997.f, h1 = dice(x), h2 = dice(x+.31f), h3 = dice(x+.67f), h4 = dice(x+.89f);
    float t = f.eye.w, size = .03f, alpha = 1.f, stretch = 1.f; float3 p = 0.f, v = 0.f;
    if (kind == 0) {            // torn off the lip
        float life = .55f+.5f*h1, age = fract(t/life+h2)*life, side = (h3*2.f-1.f)*f.wave2.w*.8f;
        float3 c = crestAt(f,mix(.52f,.66f,h4),side);
        float3 out = float3(h2 < .6f ? mix(-3.8f,-.4f,h4) : 1.5f+f.wave.z,1.0f+3.2f*h2*h1,(h4-.5f)*1.6f);
        p = place(f,c.x+out.x*age,c.y+out.y*age-4.5f*age*age,c.z+out.z*age);
        v = f.fwd.xyz*out.x+float3(0,out.y-9.f*age,0)+f.near.xyz*out.z;
        size = mix(.005f,.042f,h1*h1*h1*h1*h1*h1)*smoothstep(0.f,.08f,age)*smoothstep(life,life*.6f,age)*sqrt(f.wave.y*.3f);
        alpha = f.wave.w*smoothstep(1.f,1.8f,f.wave.z);
    } else if (kind == 1) {     // thrown up by the blow
        float T = f.burst.x-.05f*h4, a = h1*6.2831853f, up = mix(4.f,14.f,h2*h2)*f.burst.y, out = mix(1.5f,8.f,h3);
        float drag = 1.f/(1.f+.6f*max(T,0.f));
        float2 way = float2(cos(a),sin(a));
        p = place(f,f.burst.z,.1f,0.f)+float3(way.x*out*T*drag,up*T*drag-6.f*T*T,way.y*out*T*drag);
        v = float3(way.x*out,up-12.f*T,way.y*out)*drag;
        size = T < 0.f || p.y < -.2f ? 0.f : mix(.012f,.085f,h4*h4*h4*h4);
    } else if (kind == 2) {     // clouds of spray
        float T = f.burst.x, a = h1*6.2831853f; float2 way = float2(cos(a),sin(a));
        float go = 1.f-exp2(-3.f*max(T,0.f));
        p = place(f,f.burst.z,0.f,0.f)+float3(way.x*(1.f+5.f*h3)*go,(.4f+4.2f*h2*(1.f-.5f*h3))*go-.35f*T,way.y*(1.f+5.f*h3)*go);
        size = mix(.6f,1.7f,h4)*(.35f+go*.9f); alpha = .50f*exp2(-6.f*max(T-.15f,0.f))*step(0.f,T);
    } else if (kind == 5) {     // smoke of spray blown back off the lip
        float life = .9f+.5f*h1, age = fract(t/life+h2)*life; float3 c = crestAt(f,.60f,(h3*2.f-1.f)*f.wave2.w*.85f);
        p = place(f,c.x-(1.2f+2.2f*h4)*age,c.y+.1f+(.5f+.6f*h1)*age-.3f*age*age,c.z);
        size = (.16f+.75f*age)*mix(.6f,1.3f,h4); alpha = .34f*smoothstep(0.f,.15f,age)*smoothstep(life,life*.3f,age);
    } else if (kind == 8) {     // air dragged under
        float life = .75f+.5f*h1, age = fract(t/life+h2)*life, a = h3*6.2831853f, r = .25f+2.6f*h4*h4;
        p = f.target.xyz+float3(cos(a)*r,-.6f+2.2f*dice(x+.13f)+1.9f*age,sin(a)*r)+.09f*float3(sin(t*9.f+h1*9.f),0,cos(t*8.f+h2*9.f));
        size = mix(.012f,.115f,h1*h1*h4*h4)*smoothstep(0.f,.1f,age)*smoothstep(life,life*.8f,age); stretch = 0.f;
    } else if (kind == 7) {     // shed by the leaping water
        float n7 = floor(h1*7.f), hh = dice(n7+3.f), late = .22f*dice(n7*3.1f+1.f), head = saturate((f.jet.x-late)/(1.f-late));
        float life = .5f, age = fract(t/life+h2)*life, w = mix(f.jet.y,head,sqrt(h3)), side = n7/6.f*2.f-1.f;
        float3 a0 = float3(10.f+side*4.6f,2.2f+.9f*hh,4.6f+.9f*hh), b0 = place(f,-2.6f-1.6f*hh,-.1f,side*3.4f-2.4f);
        v = (b0-a0)*.9f+float3(0,4.f*(1.7f+1.3f*dice(n7+9.f))*(1.f-2.f*w),0)+(float3(h4,dice(x+.11f),h2)-.5f)*2.4f;
        p = mix(a0,b0,w)+float3(0,4.f*(1.7f+1.3f*dice(n7+9.f))*w*(1.f-w),0)+v*age*.35f-float3(0,3.5f*age*age,0)+(float3(h2,h4,h1)-.5f)*.4f;
        size = mix(.012f,.055f,h4*h4*h4)*smoothstep(0.f,.05f,age)*smoothstep(life,life*.5f,age)*step(.02f,head-f.jet.y);
    } else if (kind == 6) {     // steam where the water met something hot
        float life = 1.5f+.6f*h1, age = fract(t/life+h2)*life, a = h3*6.2831853f;
        p = f.target.xyz+float3(cos(a)*.42f*h4,.75f+.95f*age,sin(a)*.42f*h4)+.10f*age*float3(sin(t*1.3f+h1*6.f),0,cos(t+h2*6.f));
        size = (.10f+.34f*age)*mix(.7f,1.3f,h1); alpha = .30f*smoothstep(0.f,.2f,age)*smoothstep(life,life*.35f,age);
    } else if (kind == 9 || kind == 10) {   // where the user's tail runs into the wall
        float life = kind == 9 ? .30f+.22f*h1 : .42f, age = fract(t/life+h2)*life;
        float3 c = crestAt(f,.66f,f.glare.x); float best = 99.f;
        for (int i = 0; i < 12; ++i) { float3 q = crestAt(f,.66f+.026f*i,f.glare.x); if (abs(q.y-f.glare.y) < best) { best = abs(q.y-f.glare.y); c = q; } }
        float a = h3*6.2831853f, r = (kind == 9 ? .24f : .17f)*sqrt(h4);
        float3 out = float3(.5f+1.6f*h1,1.7f*sin(a)+.5f,1.7f*cos(a))*(kind == 9 ? 1.f : .45f);
        p = place(f,c.x+.03f+out.x*age,c.y+r*sin(a)+out.y*age-3.f*age*age,c.z+r*cos(a)+out.z*age);
        v = f.fwd.xyz*out.x+float3(0,out.y-6.f*age,0)+f.near.xyz*out.z;
        size = (kind == 9 ? mix(.007f,.040f,h4*h4*h1) : .14f+.40f*age)*smoothstep(0.f,.04f,age)*smoothstep(life,life*.4f,age);
        alpha = (kind == 9 ? 1.f : .55f)*f.glare.w;
    } else if (kind == 3) {     // hanging in the still moment
        float life = 2.6f, age = fract(t/life+h2)*life;
        p = place(f,f.wave.x+f.wave.y*(-.1f+1.1f*h1),f.wave.y*(1.25f-1.0f*h3)-.55f*age*age*.5f,(h4*2.f-1.f)*f.wave2.w*.6f);
        v = float3(0,-1.f,0); size = mix(.010f,.062f,h1*h1*h2*h2)*smoothstep(0.f,.2f,age)*smoothstep(life,life-.5f,age); stretch = .25f; alpha = f.glass.z;
    } else {                    // rain out of the spray
        float life = .62f, age = fract(t/life+h2)*life; p = float3(10.f+(h1*2.f-1.f)*8.f,6.f*(1.f-age/life)-.1f,15.f+(h3*2.f-1.f)*8.f);
        v = float3(.3f,-10.f,0); size = mix(.010f,.026f,h4); alpha = f.glass.z*.8f; stretch = 1.4f;
    }
    bool cloud = kind == 2 || kind == 5 || kind == 6 || kind == 10;
    float2 k = float2((id == 1 || id == 2 || id == 4) ? 1.f : -1.f,(id == 2 || id == 4 || id == 5) ? 1.f : -1.f);
    DropOut o; o.q = k; o.kind = cloud ? 2.f : set.x; o.c = float4(h1,h2,h4,alpha*set.y);
    float3 to = f.eye.xyz-p; float range = length(to); float3 V = to/max(range,.01f);
    float3 along, across;
    if (kind != 3 && fract(h2*37.f) < .45f) stretch *= .22f;
    if (cloud) { along = normalize(cross(V,float3(1,0,.2f))); across = cross(V,along); }
    else {
        float3 fly = v-V*dot(v,V); float speed = length(fly);
        along = speed > .05f ? fly/speed : float3(0,1,0); across = normalize(cross(along,V));
        along *= 1.f+min(speed*.42f*stretch,kind == 7 ? 3.f : 9.f);
    }
    // Close to the lens a drop would be a wall.
    if (!cloud) size = min(size,range*.011f); else o.c.w *= smoothstep(1.f,3.f,range);
    p += (across*k.x+along*k.y)*size;
    o.clip = size > 0.f && o.c.w > .004f ? f.clip*float4(p,1.f) : float4(2,2,2,1);
    return o;
}
fragment float4 surfDropInk(DropOut in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]], texture2d<float> sheet [[texture(2)]], depth2d<float> depth [[texture(1)]]) {
    if (in.kind == 8.f) {
        float r = length(in.q); if (r > 1.f) discard_fragment();
        float rim = smoothstep(.62f,.96f,r), a = (.16f+.8f*rim+smoothstep(.30f,.12f,length(in.q-float2(-.35f,.42f))))*smoothstep(1.f,.92f,r);
        return float4(float3(.72f,1.08f,1.05f)*a,a);
    }
    if (in.kind != 2.f) in.q.x /= mix(1.f,.55f+.45f*in.q.y+.001f,step(.45f,fract(in.c.y*37.f)));  // the quick ones are heavy in front
    float r = length(in.q);
    if (r > 1.f || r != r) discard_fragment();
    if (in.kind == 2.f) {
        float2 q = in.q*.23f+in.c.xy;
        float puff = sheet.sample(sheeted,q).r*.7f+sheet.sample(sheeted,q*2.3f).r*.3f;
        float a = smoothstep(.0f,.32f,(1.f-r)*.85f-(1.f-puff)*.42f)*in.c.w;
        float3 c = mix(float3(.55f,.84f,.92f),float3(1.06f,1.08f,1.06f),smoothstep(.35f,.70f,puff+.25f*in.q.y));
        return float4(c*a,a);
    }
    float a = smoothstep(1.f,.75f,r)*saturate(in.c.w);
    float2 g = in.q-float2(-.25f,.35f);
    float3 c = mix(float3(.36f,.86f,.92f),float3(1.12f,1.14f,1.12f),saturate(smoothstep(.55f,.95f,r)+smoothstep(.45f,.15f,length(g))+step(.75f,in.c.x)));
    // A big one near the lens is a bead of glass: the picture upside down in it.
    float big = saturate(1.f-fwidth(in.q.y)*7.f);
    if (big > 0.f) {
        float2 u = in.clip.xy*f.size.zw+in.q*float2(-.05f,.07f)*(1.f+r*r);
        float3 bead = scene.sample(smoothly,clamp(u,.001f,.999f),level(0)).rgb*float3(.72f,1.f,1.02f)*(1.15f-.55f*smoothstep(.45f,.95f,r));
        bead = mix(bead,float3(1.25f),smoothstep(.34f,.16f,length(g))+.55f*bump((r-.86f)/.12f)*step(in.q.y,-.1f));
        c = mix(c,bead,big);
    }
    return float4(c*a,a);
}

// ---- water against the lens --------------------------------------------------------------
fragment float4 surfGlass(SurfPane in [[stage_in]], constant Surf &f [[buffer(0)]], texture2d<float> scene [[texture(0)]], texture2d<float> sheet [[texture(2)]]) {
    float2 m = float2(f.near.w,1.f), q = (in.uv-float2(.5f,.36f))*m; float t = f.eye.w;
    // It rushes past the lens, outward, in two overlapping waves.
    float ph = fract(t*2.6f), po = fract(ph+.5f), k = abs(2.f*ph-1.f);
    float2 turn = .10f*float2(sheet.sample(sheeted,q*.3f+t*.3f).r-.5f,sheet.sample(sheeted,q*.3f-t*.2f+.5f).r-.5f)*3.f;
    float2 g1 = (q+turn)*.62f/(.45f+1.3f*ph), g2 = (q+turn)*.62f/(.45f+1.3f*po)+.37f;
    float4 s = mix(sheet.sample(sheeted,g1),sheet.sample(sheeted,g2),k), b = mix(sheet.sample(sheeted,g1*2.1f+.2f),sheet.sample(sheeted,g2*2.1f+.6f),k);
    // It closes in from above in tongues.
    float line = in.uv.y-f.glass.x*1.75f+.55f*(sheet.sample(sheeted,float2(in.uv.x*m.x*.22f,.3f+t*.1f)).r-.35f);
    float cover = f.glass.x <= 0.f ? 0.f : smoothstep(.02f,-.02f,line), rim = bump((line+.03f)/.035f)*step(.001f,f.glass.x);
    float2 bend = float2(s.r-.5f,b.r-.5f)*.16f;
    float3 through = scene.sample(smoothly,clamp(in.uv+bend,0.f,1.f),level(0)).rgb;
    float3 c = mix(through*float3(.16f,.66f,.72f),mix(float3(.002f,.12f,.26f),float3(.02f,.60f,.66f),smoothstep(.25f,.75f,s.r+.3f*(.5f-in.uv.y))),.72f);
    float web = .55f*s.b+.45f*b.b; float foam = smoothstep(.74f,.84f,max(s.b,b.b*.93f)+.30f*(s.r-.5f));
    c = mix(c,float3(1.02f,1.10f,1.08f),max(foam*.9f,rim));
    float3 white = float3(.94f,1.f,1.f);
    float w = f.glass.y; float cloud = smoothstep(1.f-w*1.25f,1.35f-w*1.25f,.55f*b.r+.45f*s.r+.10f);
    w = w >= 1.f ? 1.f : w <= 0.f ? 0.f : max(cloud,w*w);
    c = mix(c,white,w); float alpha = max(max(cover,rim*step(0.f,line+.1f)),w);
    return float4(c*alpha,alpha);
}
