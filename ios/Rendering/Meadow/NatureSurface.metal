// Sea, sky, shore, rock and leaves for any outdoor scene.
// Materials 41...47 use time zero for Reduce Motion. Every motion here is
// a displacement from a composed still at time zero.
#include "Meadow.h"
#include "MeadowNature.h"

namespace outdoors {
constant uint skyDome = 41, farLand = 42, shore = 43, rock = 44, leaf = 45, dryGround = 47;

// ---- light ----------------------------------------------------------------
float sunlight(float3 p, float3 n, constant float4x4 &sun, depth2d<float> depth) {
    constexpr sampler cmp(coord::normalized, filter::linear, compare_func::less_equal, address::clamp_to_edge);
    float3 q = (sun*float4(p+n*.022f+float3(0,.012f,0),1)).xyz;
    float2 st = q.xy*float2(.5f,-.5f)+.5f;
    if (any(st < 0.f) || any(st > 1.f)) return 1.f;
    float2 o = float2(.00074f,.00031f);
    float s = depth.sample_compare(cmp,st,q.z-.0005f)
            + depth.sample_compare(cmp,st+o,q.z-.0005f)
            + depth.sample_compare(cmp,st-o,q.z-.0005f)
            + depth.sample_compare(cmp,st+float2(-o.y,o.x),q.z-.0005f)
            + depth.sample_compare(cmp,st-float2(-o.y,o.x),q.z-.0005f);
    // The shadow map ends inside the set. Ease out instead of drawing its border.
    float2 edge = min(st,1.f-st);
    return mix(1.f,.2f*s,smoothstep(0.f,.05f,min(edge.x,edge.y)));
}
float standing(float2 p, constant float4 *contacts) {
    float o = 0.f;
    for (int i = 0; i < 4; ++i) {
        float2 d = p-contacts[i].xy;
        o = max(o,contacts[i].w*exp(-dot(d,d)*contacts[i].z));
    }
    return o;
}

// ---- sky ------------------------------------------------------------------
float3 skyGradient(float3 ray) {
    float h = max(ray.y,0.f);
    float3 c = mix(float3(.40f,.74f,.95f),float3(.13f,.47f,.93f),smoothstep(0.f,.20f,h));
    c = mix(c,float3(.055f,.27f,.80f),smoothstep(.14f,.80f,h));
    float side = .5f+.5f*ray.x;
    return c+float3(.30f,.16f,.03f)*exp2(-26.f*h)*(.35f+.65f*side);
}
// Air between the lens and a point. `extra` stands in for miles of distance
// that a compact set cannot really have.
float3 airLight(float3 c, float3 ray, float range, float extra) {
    // Clear air: nothing on the set is veiled. Only land and sea that stand for
    // miles away turn bluer, without going pale or grey.
    float k = max(1.f-exp2(-.0045f*max(range-28.f,0.f)),.42f*extra);
    float3 haze = float3(.17f,.47f,.86f)+float3(.05f,.03f,0.f)*(.5f+.5f*ray.x);
    return mix(c,haze,k);
}

// ---- sea ------------------------------------------------------------------
// One wave: a steep face toward the beach and a long back.
static inline float crest(float f) {
    return smoothstep(.16f,.42f,f)*(1.f-smoothstep(.42f,.98f,f));
}
static inline Swell swellAt(float2 q, float s, float t) {
    float bend = softNoise(q*.29f)+.42f*softNoise(q*.81f+3.7f);
    float phase = s/2.7f+.58f*bend+t*.19f;
    float n = floor(phase);
    Swell w;
    w.f = phase-n;
    w.set = softNoise(float2(q.x*.33f-q.y*.07f+n*7.31f,n*3.17f));
    float strong = smoothstep(.22f,.74f,w.set);
    w.height = crest(w.f)*smoothstep(10.f,3.4f,s)*smoothstep(-.15f,1.2f,s)*(.28f+.72f*strong);
    w.breaking = smoothstep(.30f,.62f,w.set)*smoothstep(5.2f,2.4f,s)*smoothstep(-.1f,.5f,s);
    return w;
}
// ---- grains, cells and relief ----------------------------------------------
// Everything here is evaluated at the pixel, so it stays sharp at any size.
float2 scatter(float2 cell) {
    uint2 u = uint2(int2(cell)+65536)*1664525u+1013904223u;
    u.x += u.y*1664525u; u.y += u.x*1664525u;
    u ^= u>>16;
    u.x += u.y*1664525u; u.y += u.x*1664525u;
    u ^= u>>16;
    return float2(u&0xffffffu)/16777216.f;
}
float3 scatter(float3 cell) {
    uint3 u = uint3(int3(cell)+65536)*1664525u+1013904223u;
    u.x += u.y*u.z; u.y += u.z*u.x; u.z += u.x*u.y;
    u ^= u>>16;
    u.x += u.y*u.z; u.y += u.z*u.x; u.z += u.x*u.y;
    return float3(u&0xffffffu)/16777216.f;
}
// Light bent through a rippled surface: thin bright walls between slow cells.
float causticNet(float2 p, float t) {
    p += .16f*float2(sin(p.y*2.1f+t*.8f),sin(p.x*2.6f-t*.7f));
    float2 cell = floor(p), f = p-cell;
    float a = 9.f, b = 9.f;
    for (int y = -1; y <= 1; ++y) for (int x = -1; x <= 1; ++x) {
        float2 o = float2(x,y), h = scatter(cell+o);
        float2 d = o+.5f+.40f*sin(t+6.2832f*h)-f;
        float e = dot(d,d);
        if (e < a) { b = a; a = e; } else b = min(b,e);
    }
    float wall = sqrt(b)-sqrt(a);
    return exp2(-13.f*wall)+.42f*exp2(-3.6f*wall);
}
// Small stones lying in cells of a grid. rgb is their lit colour over the
// sand; a is coverage. `shade` returns the soft shadow they leave beside them.
float4 stones(float2 p, float scale, float crowd, float sun, float soft, thread float &shade) {
    float2 q = p*scale, cell = floor(q), f = q-cell;
    float2 h = scatter(cell), k = scatter(cell+71.f);
    if (h.x > crowd) return 0.f;
    float r = mix(.10f,.25f,k.x*k.x);
    float2 d = f-mix(float2(.32f),float2(.68f),scatter(cell+19.f));
    float turn = 6.2832f*h.y;
    float2 e = float2(d.x*cos(turn)+d.y*sin(turn),(d.y*cos(turn)-d.x*sin(turn))*(1.25f+.5f*k.y));
    float rough = r*(1.f+.13f*sin(3.f*atan2(e.y,e.x)+9.f*k.x));
    float l = length(e), edge = max(soft*scale,.012f);
    float2 cast = d+float2(.67f,-.74f)*r*.55f;
    shade *= 1.f-.50f*sun*(1.f-smoothstep(r*.55f,r*1.25f,length(cast)));
    float cover = 1.f-smoothstep(rough-edge,rough+edge,l);
    float2 out = d/max(length(d),1e-4f)*min(l/rough,1.f);
    float3 n = normalize(float3(out.x,1.1f-.85f*saturate(l/rough),out.y));
    float3 c = mix(mix(float3(.30f,.25f,.27f),float3(.62f,.50f,.40f),k.x),float3(.90f,.84f,.72f),step(.72f,k.y));
    float light = .42f+.85f*sun*saturate(dot(n,key));
    return float4(c*mix(float3(.62f,.74f,1.f),float3(1.08f,1.f,.86f),sun)*light,cover);
}
// Height of wind or water ripples, in scene units. They follow the shoreline,
// fork, and die away in patches. The short face looks inland.
static inline float rippleHeight(float2 p, float s, float pitch) {
    float drift = .62f*softNoise(p*float2(.42f,.62f))+.34f*softNoise(p*float2(1.3f,1.9f)+5.f)+.13f*softNoise(p*float2(4.1f,5.3f)+2.f);
    float w = fract(s*pitch+2.4f*drift);
    return smoothstep(0.f,.34f,w)*(1.f-smoothstep(.34f,1.f,w));
}
float ripplePatch(float2 p) {
    return smoothstep(.40f,.74f,softNoise(p*float2(.50f,.72f)+2.6f))*smoothstep(.20f,.76f,softNoise(p*float2(2.3f,3.4f)+9.f));
}
// The slope of that relief, and the soft shade its crests throw behind them.
float3 rippleRelief(float2 p, float s, float2 seaward, float pitch, float rise) {
    const float e = .012f;
    float h = rippleHeight(p,s,pitch);
    float2 g = float2(rippleHeight(p+float2(e,0),s+seaward.x*e,pitch),rippleHeight(p+float2(0,e),s+seaward.y*e,pitch))-h;
    float2 to = float2(.67f,-.74f)*.25f/pitch;
    float high = rippleHeight(p+to,s+dot(to,seaward),pitch);
    return float3(g*rise/e,1.f-.21f*smoothstep(.10f,.75f,high-h));
}

// ---- water --------------------------------------------------------------------
// The surface above a point: where the ray crosses it and how it tips there.
SeaPoint seaSkin(float2 q, float3 V, float range, float depth, float s, float2 seaward, float t, texture2d<half> tile) {
    SeaPoint k;
    float2 lean = V.xz/max(V.y,.12f), q0 = q;
    float s0 = s;
    k.w = swellAt(q,s,t);
    if (s < 11.f) {
        // Meet the raised face of the wave, rather than painting it flat.
        for (int i = 0; i < 2; ++i) {
            float2 shift = lean*(k.w.height*.13f);
            q = q0+shift;
            s = s0+dot(shift,seaward);
            k.w = swellAt(q,s,t);
        }
    }
    k.s = s;
    k.q = q = q0;
    k.seaward = seaward;
    k.near = 1.f-smoothstep(16.f,46.f,range);
    k.a = float4(tile.sample(tiling,q*.155f+t*float2(.0060f,.0105f)));
    k.b = float4(tile.sample(tiling,q.yx*.37f+t*float2(.0150f,-.0090f)));
    k.fine = float4(tile.sample(tiling,q*.93f+t*float2(-.021f,.027f)));
    float calm = mix(.30f,1.f,smoothstep(.02f,.55f,depth))*mix(.10f,1.f,exp2(-.0022f*max(range-12.f,0.f)*max(range-12.f,0.f)));
    k.chop = ((k.a.rg-.5f)*1.2f+(k.b.gr-.5f)*.95f+(k.fine.rg-.5f)*.55f*k.near)*calm;
    float face = (crest(k.w.f+.03f)-crest(k.w.f-.03f))*16.f;
    k.slope = -seaward*face*k.w.height*.55f+k.chop*.62f;
    k.broad = softNoise(q*float2(.13f,.21f)+5.1f);
    return k;
}
// Clean, thin lace. `cover` is how much of it survives.
float laceFoam(float2 q, float cover, float t, float soft, texture2d<half> tile, thread float &body) {
    float lace = .58f*float(tile.sample(tiling,q*.30f+t*float2(.004f,.010f)).b)
               + .42f*float(tile.sample(tiling,q.yx*.86f-t*float2(.006f,.002f)).b);
    float k = 1.04f-cover;
    body = saturate((lace+.10f-k)*3.f);
    return smoothstep(k,k+.10f+soft,lace+.10f)*smoothstep(.04f,.22f,cover);
}
// Everything between the lens and whatever lies under the surface.
//   under  lit colour of the sand or stone below, caustics not yet applied
//   depth  true depth of that point         lap  extra foam against solid things
float3 seaSurface(SeaPoint k, float3 V, float range, float depth, float3 under,
                         float lap, float sun, float t, texture2d<half> tile) {
    Swell w = k.w;
    float2 q = k.q;
    float3 N = normalize(float3(-k.slope.x,1.f,-k.slope.y));
    float far = smoothstep(20.f,60.f,range);
    float d = max(depth+w.height*.10f,0.f);
    // Red goes first, then green, so sand turns aqua, turquoise, then blue.
    float path = d*(1.f+.50f/max(V.y,.34f));
    float3 clear = exp(-float3(1.38f,.200f,.150f)*path);
    float veil = 1.f-exp(-.50f*path);
    float dab = d*(1.f+.55f*(k.broad-.5f)+.16f*(k.a.a-.5f)*(1.f-far));
    float3 water = mix(float3(.030f,.70f,.66f),float3(.004f,.44f,.66f),smoothstep(.35f,1.5f,dab));
    water = mix(water,float3(.003f,.190f,.50f),smoothstep(1.3f,3.4f,dab));
    float lit = clamp(1.f+1.15f*dot(N.xz,normalize(float2(.6f,.35f))),.55f,1.7f);
    float shade = mix(.66f,1.f,sun);
    float3 c = under*clear*(1.f-.86f*veil)+water*veil*shade*lit;
    // Sun passes through the thin top of a standing wave.
    float glow = w.height*smoothstep(.26f,.42f,w.f)*(1.f-smoothstep(.42f,.62f,w.f));
    c += float3(.02f,.40f,.32f)*glow*shade*.8f*smoothstep(.1f,.4f,d);
    c *= 1.f-.22f*smoothstep(.10f,.27f,w.f)*(1.f-smoothstep(.27f,.36f,w.f))*smoothstep(.05f,.5f,w.breaking+w.height);
    // Sky on the surface, only where the view is shallow enough to see it.
    float3 M = normalize(float3(-k.chop.x*.6f,1.f,-k.chop.y*.6f));
    float fresnel = (.02f+.62f*pow(1.f-saturate(dot(M,V)),5.f))*(1.f-.8f*saturate(w.height*1.6f));
    float3 R = reflect(-V,M);
    R.y = abs(R.y);
    c = mix(c,skyGradient(R)*float3(.62f,.90f,1.05f),fresnel);
    // Sun: small hard facets, twinkling as two copies of the chop slide past.
    float3 H = normalize(V+normalize(float3(.30f,.62f,-.72f)));
    float2 want = H.xz/H.y, miss = want-N.xz/N.y+(k.fine.gr-.5f)*1.5f;
    float2 path2 = want+k.chop*.5f;
    float road = exp2(-2.6f*dot(path2,path2))*smoothstep(.5f,3.f,k.s);
    float facet = float(tile.sample(tiling,q*1.27f-t*float2(.045f,.018f)).b)*float(tile.sample(tiling,q.yx*.71f+t*float2(.022f,.037f)).b);
    float glint = smoothstep(.79f,.84f,facet)*exp2(-2.8f*dot(miss,miss))*road*sun;
    c += float3(2.6f,2.45f,2.1f)*glint*mix(.5f,1.f,k.near);
    // Foam: closed on the breaking lip, opening into threads behind it.
    float ragged = .16f*(k.b.a-.5f)+.10f*(k.broad-.5f);
    float lip = smoothstep(.26f,.36f,w.f+ragged)*(1.f-smoothstep(.39f,.54f,w.f+ragged));
    float wake = smoothstep(.36f,.42f,w.f)*(1.f-smoothstep(.44f,.94f,w.f));
    float cover = w.breaking*(.74f*lip+.40f*wake*(1.f-lip));
    cover = max(cover,.34f*w.breaking*smoothstep(2.0f,.6f,k.s)*smoothstep(0.f,.2f,w.f)*(1.f-smoothstep(.7f,1.f,w.f)));
    cover = max(cover,lap*(.50f+.22f*sin(1.2f*t+6.f*k.broad)));
    float body, soft = saturate(range*.0016f);
    float foam = laceFoam(q+.5f*k.chop,cover,t,soft,tile,body);
    float3 white = mix(float3(.70f,.92f,.97f),float3(1.16f,1.16f,1.10f),saturate(body+.3f*(lit-1.f)));
    return mix(c,white*mix(float3(.46f,.68f,.88f),float3(1.f),sun),foam*.95f);
}

// The foot of anything standing in the sea: how much water lies over it, never
// more than the bed there has, and sand drifted up it until it is the bed.
static inline float footing(float drop, float s, thread float3 &c) {
    c = mix(c,float3(.98f,.82f,.50f),smoothstep(.06f,.42f,drop));
    return min(drop*(1.4f+6.f*drop),min(3.9f,.115f*s+.021f*s*s));
}

// ---- ground ---------------------------------------------------------------
// Two-tone meadow light: gold in the sun, blue in the shade.
float3 groundLight(float3 c, float3 n, float sun, float contact) {
    // Low relief reads as if the sun stood lower than its shadows say.
    float slant = clamp(1.f+2.1f*(n.x*key.x+n.z*key.z)/(max(n.y,.3f)*key.y),.42f,1.42f);
    float3 cool = c*float3(.41f,.455f,.51f)+c*c*float3(.05f,.04f,.02f);
    float3 gold = c*float3(1.12f,1.03f,.82f)+float3(.030f,.023f,.012f);
    c = mix(cool*mix(1.f,slant,.35f),gold*slant,sun);
    return c*(1.f-contact*float3(1.f,.93f,.76f));
}
// Sand darkens slowly toward the reach of the tide.
float3 dampSand(float3 c, float2 p, float s) {
    float damp = smoothstep(-2.7f,-1.0f,s+.34f*(softNoise(p*.8f)-.5f));
    return c*mix(float3(1.f),float3(.80f,.765f,.75f),damp);
}
// How far the last wave ran up, in units inland of the still waterline.
static inline float runUp(float2 p, float t, thread float &fresh) {
    float lobe = softNoise(float2(p.x*.42f,2.7f))+.35f*softNoise(float2(p.x*1.25f,9.2f));
    float beat = t*.19f+.30f*lobe+.30f;
    float n = floor(beat), f = beat-n;
    float power = .30f+.70f*softNoise(float2(p.x*.26f+n*5.3f,n*1.71f));
    float rise = smoothstep(0.f,.30f,f)*(1.f-smoothstep(.34f,1.f,f));
    fresh = smoothstep(0.f,.16f,f)*(1.f-smoothstep(.28f,.62f,f));
    return .05f+.62f*power*rise+.10f*(softNoise(p.xy*2.1f)-.5f);
}
static float3 shoreSurface(float3 p, float3 n, float3 pigment, float2 uv, float lap, float3 eye, float t,
                           constant float4x4 &sunView, constant float4 *contacts, depth2d<float> shadows, texture2d<half> tile) {
    float3 to = eye-p;
    float range = length(to);
    float3 V = to/range;
    float s = uv.x, depth = uv.y;
    // The bed falls away from the beach, so its normal leans out to sea.
    float2 seaward = normalize(n.xz+float2(0,-.06f));

    float fresh;
    float reach = runUp(p.xz,t,fresh);
    float inside = s+reach;
    float cover = smoothstep(0.f,.05f,inside);
    float foot = range*.00075f/max(V.y,.15f);

    // The mesh carries the bed where refraction lifts it to. The ray left the
    // water nearer the lens, and the ripples there push what is seen about.
    SeaPoint k;
    float film = max(depth,.050f*saturate(inside*1.4f));
    float2 at = p.xz;
    float swing = 0.f;
    if (cover > 0.f) {
        float2 shift = V.xz/max(V.y,.12f)*max(seaLevel-p.y,0.f);
        k = seaSkin(p.xz+shift,V,range,film,s+dot(shift,seaward),seaward,t,tile);
        float2 bend = -k.slope*min(film,.8f)*.42f;
        at += bend;
        swing = dot(bend,seaward);
    }
    float sun = sunlight(float3(at.x,p.y,at.y),n,sunView,shadows);
    float contact = standing(at,contacts);

    float3 c = 0.f;
    if (depth < 2.6f) {
        float here = s+swing, wetBed = smoothstep(-.4f,.8f,here);
        // Ripples: fine and dry above the tide, longer and rounder below it.
        float fine = 1.f-smoothstep(.05f,.13f,foot);
        float3 relief = float3(0,0,1);
        float strength = fine*mix(smoothstep(-.9f,-2.f,here)*ripplePatch(at),.9f,smoothstep(.15f,1.1f,here));
        if (strength > .02f) {
            relief = rippleRelief(at,here,seaward,mix(7.6f,4.6f,step(-.4f,here)),mix(.0052f,.012f,wetBed)*strength);
            relief.z = mix(1.f,relief.z,strength);
        }
        float3 m = normalize(n+float3(-relief.x,0,-relief.y));
        float tone = .6f*softNoise(at*float2(.36f,.52f)+4.f)+.4f*softNoise(at*float2(1.05f,1.5f));
        float grain = softNoise(at*83.f)-.5f;
        float3 sand = pigment*(1.f+.16f*(tone-.5f)+.045f*grain*(1.f-smoothstep(5.f,12.f,range)));
        // Damp sand holds its colour well above the current waterline, and
        // washed sand under the water is paler than the beach.
        float wet = smoothstep(-.98f,-.52f,s+.14f*(softNoise(p.xz*1.7f)-.5f))*(1.f-smoothstep(.1f,.9f,here));
        sand = mix(dampSand(sand,at,here),float3(.86f,.77f,.56f)*(1.f+.14f*(tone-.5f)),smoothstep(-.1f,.9f,here));
        sand *= mix(float3(1.f),float3(.72f,.64f,.57f),wet);
        float grit = 1.f;
        // Shingle gathers in drifts along the wash.
        float drift = softNoise(at*float2(.55f,1.1f)+13.f)*.7f+softNoise(at*2.3f)*.3f;
        float crowd = smoothstep(.50f,.78f,drift)*smoothstep(-.6f,.5f,here)*.42f+.05f*smoothstep(-.8f,0.f,here);
        float4 big = stones(at,5.2f,crowd*.7f,sun,foot,grit), small = stones(at+3.7f,11.f,crowd,sun,foot,grit);
        c = groundLight(sand*grit,m,sun,contact)*mix(1.f,relief.z,.35f+.65f*sun);
        float shiny = mix(.72f,1.f,smoothstep(.2f,.5f,here));
        c = mix(c,small.rgb*shiny,small.a);
        c = mix(c,big.rgb*shiny,big.a);
        if (inside < .02f || depth < .1f) {
            // The film left behind mirrors the sky until it sinks in.
            float shine = wet*smoothstep(-.34f,.0f,inside)*(.45f+.55f*fresh)*(1.f-cover);
            float3 R = reflect(-V,normalize(m+float3(.05f*(tone-.5f),0,0)));
            float f = .04f+.66f*pow(1.f-saturate(V.y),2.6f);
            c = mix(c,skyGradient(R)*mix(float3(.45f,.62f,.80f),float3(1.f),sun),saturate(shine*f+.30f*wet*f*(1.f-cover)));
        }
    }
    if (cover > 0.f) {
        // Light gathers in a moving net on the bed, sharpest a hand deep.
        float gather = smoothstep(.02f,.20f,film)*exp2(-.75f*film)*sun*(1.f-smoothstep(.06f,.2f,foot));
        float3 under = c;
        if (gather > .02f) {
            float2 floorAt = at+.10f*k.chop;
            float net = causticNet(floorAt*1.75f,t*.9f+.7f), wide = causticNet(floorAt.yx*1.05f+7.f,t*.7f);
            under *= 1.f+gather*(1.75f*net*(.45f+wide)-.26f);
        }
        float3 sea = seaSurface(k,V,range,film,under,lap,sun,t,tile);
        // The leading edge is a rolled line of bubbles that thins as it stalls.
        float edge = bump((inside-.045f)/.040f)*(.66f+.34f*fresh);
        float trail = smoothstep(.03f,.10f,inside)*exp2(-3.2f*max(inside,0.f))*(.16f+.40f*fresh)*smoothstep(.9f,0.f,s);
        float body;
        float foam = laceFoam(p.xz,max(edge,trail),t,.04f,tile,body);
        float3 white = mix(float3(.72f,.90f,.95f),float3(1.15f,1.14f,1.08f),body);
        sea = mix(sea,white*mix(float3(.44f,.66f,.88f),float3(1.f),sun),foam*.95f);
        // A thin shadow under the rolled edge seats it on the sand.
        c *= 1.f-.20f*smoothstep(-.06f,.012f,inside);
        c = mix(c,sea,cover);
    }
    return airLight(c,-V,range,0.f);
}

// ---- stone ------------------------------------------------------------------
// Rock breaks along planes. Each cell of a jittered lattice is one face with
// its own tilt; the seams between them are worn pale or cut dark. Beds run
// through all of it. Returns the colour factor; `n` leaves with the relief.
static float3 hewn(float3 p, thread float3 &n, float scale, float foot) {
    float3 base = n, tint = 1.f;
    float total = 0.f;
    for (int level = 0; level < 2; ++level) {
        float size = scale*(level ? 2.3f : .72f), keep = 1.f-smoothstep(.10f,.30f,foot*size);
        if (keep <= 0.f) break;
        float3 q = p*size*float3(1.f,1.35f,1.f);
        q += .22f*float3(softNoise(q.yz*1.3f),softNoise(q.zx*1.3f+4.f),softNoise(q.xy*1.3f+8.f));
        float3 cell = floor(q-.5f), id = 0.f, next = 0.f;
        float a = 9.f, b = 9.f;
        for (int i = 0; i < 8; ++i) {
            float3 o = cell+float3(i&1,(i>>1)&1,i>>2), d = o+.18f+.64f*scatter(o)-q;
            float e = dot(d,d);
            if (e < a) { b = a; next = id; a = e; id = o; } else if (e < b) { b = e; next = o; }
        }
        // Neighbours meet over about a pixel, so facet edges stay smooth.
        float seam = sqrt(b)-sqrt(a), wide = max(.030f,1.6f*foot*size);
        float3 own = scatter(id+31.f), h = mix(scatter(next+31.f),own,.5f+.5f*saturate(seam/max(.05f,2.4f*foot*size)));
        float3 tilt = h*2.f-1.f;
        tilt -= base*dot(tilt,base);
        n += tilt*(level ? .20f : .52f)*keep;
        float line = 1.f-smoothstep(.2f*wide,wide,seam);
        float split = step(.72f,own.z);
        tint *= 1.f+keep*((level ? .04f : .20f)*(h.y-.5f)*2.f+line*(split > 0.f ? -.26f : .13f*saturate(.4f+base.y))*(level ? .25f : 1.f));
        total += keep;
    }
    // Beds: thin hard ledges between softer, darker partings.
    float lift = (p.y+.16f*p.x+.05f*p.z+.05f*softNoise(p.xz*3.f))*scale*3.4f, bed = fract(lift);
    float fade = (1.f-smoothstep(.08f,.30f,foot*scale*3.4f))*(1.f-smoothstep(.55f,.9f,abs(base.y)));
    float hard = scatter(float2(floor(lift),3.f)).x;
    n.y += fade*(.34f*(1.f-smoothstep(0.f,.16f,bed))-.24f*smoothstep(.82f,.96f,bed));
    tint *= 1.f+fade*(.20f*(hard-.5f)-.34f*smoothstep(.86f,.95f,bed)*(1.f-smoothstep(.97f,1.f,bed)));
    n = normalize(n);
    return mix(tint,tint*float3(1.03f,1.f,.95f),hard);
}

} // namespace outdoors

using namespace outdoors;
// ---- entry points ---------------------------------------------------------
void natureVertex(thread float3 &p, uint kind, float2 uv, float wind, float t, bool casting) {
    if (casting && (kind <= shore || kind == dryGround)) {
        p = float3(0,-900,0);
        return;
    }
    float sunk = seaLevel-p.y;
    if (!casting && sunk > 0.f && ((kind == rock && uv.y > 0.f) || kind == farLand)) {
        // Refraction: whatever stands in the water shivers below the line.
        float w = min(sunk,.5f)*.085f;
        p.x += w*(sin(p.y*17.f+p.z*3.f+t*2.1f)+.5f*sin(p.y*29.f-t*3.3f));
        p.z += w*.6f*sin(p.y*21.f+p.x*3.f-t*1.7f);
    }
    if (kind == leaf) {
        // uv.x is how far this vertex may travel; wind is the plant's phase.
        float phase = wind*.024639942f;
        float a = sin(1.15f*t+phase)-sin(phase), b = sin(2.7f*t+2.3f*phase)-sin(2.3f*phase);
        p += uv.x*float3(a+.32f*b,-.22f*a,.55f*a-.28f*b);
    }
}

float3 natureSurface(uint kind, float3 p, float3 n, float3 pigment, float2 uv, float extra,
                     float3 eye, float t, constant float4x4 &sunView, constant float4 *contacts,
                     texture2d<half> tile, depth2d<float> depth) {
    float3 to = eye-p;
    float range = length(to);
    float3 V = to/range;
    extra /= 255.f;
    if (kind == skyDome) {
        float3 ray = -V;
        // Below the horizon the open sea runs on to its true distance.
        if (ray.y < -.0004f) {
            float far = (seaLevel-eye.y)/ray.y;
            float2 q = eye.xz+ray.xz*far;
            SeaPoint k = seaSkin(q,V,far,3.9f,31.f,float2(0,-1),t,tile);
            float3 c = seaSurface(k,V,far,3.9f,float3(0),0.f,1.f,t,tile);
            c = airLight(c,ray,min(far*.62f,72.f),0.f);
            return mix(c,skyGradient(ray),smoothstep(-.0030f,-.0004f,ray.y));
        }
        float3 c = skyGradient(ray);
        float2 at = float2(atan2(ray.x,-ray.z)*(2.f/M_PI_F)+t*.00042f,1.f-ray.y/.60f);
        // Fraying at a finer scale than the panorama holds.
        float2 fray = at*float2(150.f,56.f);
        float2 curl = float2(softNoise(fray),softNoise(fray+19.f))-.5f;
        curl += .5f*(float2(softNoise(fray*2.3f+7.f),softNoise(fray*2.3f+31.f))-.5f);
        at += curl*float2(.0022f,.0060f)+(float2(softNoise(fray*5.f+3.f),softNoise(fray*5.f+41.f))-.5f)*float2(.0014f,.0038f);
        half4 cloud = tile.sample(tiling,float2(at.x,clamp(at.y,.004f,.996f)));
        float thin = softNoise(fray*1.6f+curl*2.f)*.6f+softNoise(fray*4.1f)*.4f;
        float cover = smoothstep(.10f+.42f*thin,.62f+.38f*thin,float(cloud.a))*smoothstep(0.f,.05f,at.y);
        float low = exp2(-8.f*max(ray.y,0.f));
        float3 body = mix(float3(cloud.rgb)*1.5f,float3(.62f,.84f,.97f),.30f*low);
        return mix(c,body,cover);
    }
    if (kind == farLand) {
        // Light, occlusion and colour are baked. Add brushwork and air.
        float tone = float(tile.sample(tiling,float2(p.x+.6f*p.z,p.y*1.3f+.4f*p.z)*.23f).a)-.5f;
        float bite = float(tile.sample(tiling,float2(p.x-.4f*p.z,p.y*2.f)*.9f).a)-.5f;
        // Leaf masses break up the crowns; stone keeps its broad strokes.
        float green = saturate((pigment.g-pigment.r*1.04f)*9.f);
        float leaves = .55f*float(tile.sample(tiling,float2(p.x-.3f*p.z,p.y*1.1f-.5f*p.z)*.95f).a)
                     + .45f*float(tile.sample(tiling,float2(p.y-.6f*p.z,p.x+.4f*p.z)*2.1f).a)-.5f;
        float3 c = pigment*(1.f+.20f*tone+green*1.05f*leaves);
        float bare = 1.f-green;
        if (bare > .05f) {
            float3 m = normalize(n);
            float3 cut = hewn(p,m,1.7f,range*.00075f);
            const float3 from = float3(.7404f,.6203f,.2601f);
            float turn = (.34f+saturate(dot(m,from)))/(.34f+saturate(dot(n,from)));
            c *= mix(float3(1.f),cut*clamp(turn,.55f,1.7f)*(1.f+.16f*bite),bare);
        }
        if (p.y < seaLevel) {
            float drop = seaLevel-p.y;
            float deep = footing(drop,uv.x,c);
            SeaPoint k = seaSkin(p.xz+V.xz/max(V.y,.12f)*drop,V,range,deep,max(uv.x,.2f),float2(0,-1),t,tile);
            c = mix(c*.6f,seaSurface(k,V,range,deep,c,.9f*bump(drop/.07f),1.f,t,tile),smoothstep(0.f,.02f,drop));
        }
        return airLight(c,-V,range,extra);
    }
    if (kind == shore) return shoreSurface(p,n,pigment,uv,extra,eye,t,sunView,contacts,depth,tile);
    float sun = sunlight(p,n,sunView,depth);
    float contact = kind == leaf ? 0.f : standing(p.xz,contacts);
    if (kind == dryGround) {
        // uv.x is distance out from the beach. Detail eases into the damp
        // strip, which the shore mesh draws from the same functions.
        float foot = range*.00075f/max(V.y,.15f);
        float strength = uv.y*(1.f-smoothstep(.05f,.13f,foot))*ripplePatch(p.xz)*(1.f-smoothstep(-2.f,-.9f,uv.x));
        float3 relief = float3(0,0,1);
        if (strength > .02f) {
            relief = rippleRelief(p.xz,uv.x,float2(0,-1),7.6f,.0052f*strength);
            relief.z = mix(1.f,relief.z,strength);
        }
        n = normalize(n+float3(-relief.x,0,-relief.y));
        float tone = .6f*softNoise(p.xz*float2(.36f,.52f)+4.f)+.4f*softNoise(p.xz*float2(1.05f,1.5f));
        float grain = softNoise(p.xz*83.f)-.5f;
        float3 c = dampSand(pigment*(1.f+.16f*(tone-.5f)+.045f*grain*(1.f-smoothstep(5.f,12.f,range))),p.xz,uv.x);
        c = groundLight(c,n,sun,contact)*mix(.62f,1.f,extra)*mix(1.f,relief.z,.35f+.65f*sun);
        return airLight(c,-V,range,0.f);
    }
    if (kind == leaf) {
        // Blades and leaves are single sheets. Light either side, let the sun
        // through the thin ones and keep the stem ends in cool shade.
        float3 N = dot(n,V) < 0.f ? -n : n;
        float direct = saturate(.42f+.58f*dot(N,key));
        float through = saturate(dot(-N,key))*.55f;
        float3 cool = pigment*float3(.20f,.46f,.58f)*(.72f+.28f*n.y)+float3(.002f,.014f,.024f);
        float3 gold = pigment*(float3(1.46f,1.17f,.44f)*direct+float3(.95f,1.02f,.20f)*through);
        float gloss = pow(saturate(dot(N,normalize(V+key))),18.f)*uv.y;
        float3 c = (cool+gold*sun+float3(.30f,.32f,.22f)*gloss*sun)*mix(.42f,1.f,extra);
        return airLight(c,-V,range,0.f);
    }
    // Rock, wood, shell: warm bounce from the sand, the sky's blue above.
    float foot = range*.00075f;
    float3 c = pigment;
    if (kind == rock) {
        c *= hewn(p,n,3.4f,foot);
        c *= 1.f+.10f*(softNoise(p.xz*61.f+p.y*47.f)-.5f)*(1.f-smoothstep(5.f,11.f,range));
    } else if (uv.y > 0.f) {
        // uv: height up a trunk, and turns around it. Old frond scars.
        float around = uv.y*6.2832f, lift = uv.x*8.5f+.24f*sin(around*2.f+uv.x*3.f)+.5f*softNoise(float2(uv.x*2.3f,uv.y*7.f));
        float ring = fract(lift), deep = .55f+.75f*softNoise(float2(floor(lift)*3.7f,uv.y*5.f));
        float seen = 1.f-smoothstep(.12f,.45f,foot*8.5f);
        c *= 1.f-seen*deep*.42f*smoothstep(.70f,.86f,ring)*(1.f-smoothstep(.93f,1.f,ring))+seen*.08f*smoothstep(0.f,.1f,ring)*(1.f-smoothstep(.1f,.4f,ring));
        c *= 1.f+.20f*(softNoise(float2(uv.y*46.f,uv.x*2.1f))-.5f);
    }
    float direct = saturate(.10f+1.02f*dot(n,key));
    float3 sky = float3(.34f,.47f,.76f)*(.62f+.38f*n.y);
    float3 bounce = float3(.30f,.20f,.10f)*saturate(.5f-.6f*n.y);
    c = c*((sky+bounce)*mix(.35f,1.f,extra)+float3(1.42f,1.18f,.84f)*direct*sun);
    c *= 1.f-.6f*contact;
    if (p.y < seaLevel && kind == rock && uv.y > 0.f) {
        float drop = seaLevel-p.y;
        float deep = footing(drop,uv.x,c);
        SeaPoint k = seaSkin(p.xz+V.xz/max(V.y,.12f)*drop,V,range,deep,uv.x,float2(0,-1),t,tile);
        float net = causticNet(p.xz*1.75f+p.y,t*.9f+.7f)*exp2(-1.2f*drop)*sun*smoothstep(.02f,.2f,drop);
        c *= 1.f+1.3f*net;
        c = mix(c*.7f,seaSurface(k,V,range,deep,c,.8f*bump(drop/.05f),sun,t,tile),smoothstep(0.f,.015f,drop));
    }
    return airLight(c,-V,range,0.f);
}
