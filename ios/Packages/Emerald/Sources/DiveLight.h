#ifndef DIVE_LIGHT_H
#define DIVE_LIGHT_H
#ifdef __METAL_VERSION__
// Current, refraction and silhouettes all use coordinates relative to the
// original dive point. A streamed route changes the origin, never the time.
static inline float2 diveBend(float3 p, float2 delta, float2 velocity, float t) {
    float flow = sin(dot(p.xz, float2(.83f,1.67f)) + 1.47f*t);
    float eddy = cos(dot(p.zx, float2(-.54f,.61f)) + .76f*t);
    float depth = smoothstep(.025f, 1.3f, p.y)*(1.f+.45f*sin(.31f*t+.12f*(p.x+p.z)));
    float drag = exp2(-1.38f*dot(delta,delta));
    float2 curl = float2(.155f*flow+.10f*eddy,.07f*flow-.085f*eddy);
    return depth*(curl+drag*(.54f*delta+.21f*velocity));
}

// A shoal passing between the swimmer and the sun. Integrate their soft
// shadows into the caustics rather than drawing stamps over the player.
static inline float diveShoal(float2 light, float t) {
    float2 q = float2x2(.935f,.355f,-.355f,.935f)*light;
    q.x -= t*.83f;
    float2 period = float2(15,9);
    float2 cell = floor(q/period+.5f);
    q -= period*cell;
    float order = cell.x*4.3f + cell.y*1.88f;
    q -= float2(1.42f*sin(order),.97f*cos(order+1.35f)+.23f*sin(.88f*t+order));
    if (any(abs(q)>float2(3.5f,2.6f))) return 1.f;
    float shade = 0;
    for (int i=0; i<6; ++i) {
        float phase = order+float(i)*2.28f;
        float2 lane = float2(1.07f-.61f*abs(2.f-i), .46f*i-1.19f);
        lane.x += .69f*cos(phase)+.32f*sin(.97f*t-phase);
        lane.y += .25f*sin(phase+.71f*t);
        float2 d = (q-lane)*(.98f+.26f*cos(phase));
        d.y += .064f*sin(2.f*d.x+phase+6.1f*t)*smoothstep(.18f,.51f,-d.x);
        float2 body = (d-float2(.03f,0))*float2(2.48f,8.97f-2.5f*d.x);
        float fork = abs(d.y)-.082f+.75f*(d.x+.46f);
        float tail = max(abs(d.x+.46f)-.103f,max(fork,-fork-.092f));
        float fin = abs(d.x-.14f+1.17f*abs(d.y))+.42f*abs(d.y);
        float strength = 1.f-smoothstep(.15f,2.3f,dot(body,body));
        strength += .7f*(1.f-smoothstep(-.06f,.13f,tail));
        strength += .5f*(1.f-smoothstep(.0f,.20f,fin));
        shade = max(shade,strength);
    }
    return 1.f - .46f*saturate(shade);
}

// Light gathers where the surface bends like a lens: knots of light joined by
// threads that swell, thin out and break. x: the threads, y: their soft glow.
static inline float2 diveNet(float2 p, float t) {
    float2 q = p + .30f*sin(p.yx*1.31f+float2(.53f,-.47f)*t) + .13f*sin(p.yx*3.3f+float2(-.9f,.8f)*t);
    float2 w = q + .11f*sin(q.yx*5.1f+float2(1.3f,-1.1f)*t), k = floor(w);
    float3 near = 8.f;
    for (int j=-1; j<=1; ++j) for (int h=-1; h<=1; ++h) {
        float2 c = k+float2(h,j);
        float2 s = fract(sin(float2(dot(c,float2(127.1f,311.7f)),dot(c,float2(269.5f,183.3f))))*43758.5f);
        float2 d = c+.5f+.40f*sin(6.283f*s+.71f*t)-w;
        float e = dot(d,d);
        near = e<near.x ? float3(e,near.xy) : e<near.y ? float3(near.x,e,near.y) : float3(near.xy,min(near.z,e));
    }
    float3 far = sqrt(near);
    float seam = far.y-far.x, knot = exp2(-5.5f*(far.z-far.x));
    // Patches of the surface are smooth and focus hardly any light.
    float2 slow = p*.43f+float2(.21f,-.13f)*t;
    float swell = .5f+.5f*sin(slow.x+1.7f*sin(slow.y))*cos(1.3f*slow.y-.8f*slow.x);
    float width = mix(34.f,9.f,saturate(.15f+.45f*swell+.7f*knot));
    float strand = exp2(-width*seam)*(.10f+.42f*swell*swell+1.25f*knot);
    return float2(strand, exp2(-3.4f*seam)*(.25f+.75f*swell));
}

// The net on the ground. Soft lines of uneven thickness that fade out along
// their length, and a finer sheet crossing them. Where both meet it glints.
static __attribute__((noinline)) float diveThreads(float2 p, float t) {
    float2 q = p + .24f*sin(p.yx*1.7f+float2(.61f,-.53f)*t) + .09f*sin(p.yx*4.3f+float2(-.9f,.8f)*t);
    float2 k = floor(q);
    float3 near = 8.f;
    for (int j=-1; j<=1; ++j) for (int h=-1; h<=1; ++h) {
        float2 c = k+float2(h,j);
        float3 s = fract(c.xyx*float3(.1031f,.1030f,.0973f));
        s += dot(s,s.yzx+33.33f);
        // Two parabolas in place of a sine.
        float2 way = 2.f*fract((s.xx+s.yz)*s.zy+.132f*t)-1.f;
        float2 d = c+.5f+1.68f*way*(1.f-abs(way))-q;
        float e = dot(d,d);
        near = e<near.x ? float3(e,near.xy) : e<near.y ? float3(near.x,e,near.y) : float3(near.xy,min(near.z,e));
    }
    float3 far = sqrt(near);
    float seam = far.y-far.x, knot = exp2(-6.f*(far.z-far.x));
    float swell = .5f+.5f*sin(1.1f*p.x+1.6f*sin(.9f*p.y-.4f*t))*cos(1.3f*p.y-.7f*p.x+.5f*t);
    float width = mix(150.f,22.f,saturate(.08f+.62f*swell*swell+.5f*knot));
    return exp2(-width*seam*seam)*(.14f+.62f*swell*swell+.55f*knot);
}
static inline float diveLace(float2 p, float t) {
    float a = diveThreads(p*2.05f+float2(.10f,-.06f)*t,t);
    // The sheet that crosses it: two families of bent lines, finer and faster.
    float2 q = float2x2(.80f,.60f,-.60f,.80f)*p*4.6f-float2(.41f,.23f)*t;
    float2 line = sin(q+1.5f*sin(.73f*q.yx+float2(.7f,-.9f)*t));
    float2 soft = .5f+.5f*sin(.47f*q.yx+float2(1.7f,.4f)-.3f*t);
    float2 thin = exp2(-mix(26.f,7.f,soft)*line*line)*soft;
    float b = thin.x+thin.y;
    return .52f*a+.27f*b+.62f*a*b;
}

// Water scatters the sun, so shadows are wide and never dark. The samples lie
// in the surface itself, which keeps a slope from shading itself.
static __attribute__((noinline, unused)) float diveShade(depth2d<float> depth, float3 p, float3 n, constant float4x4 &light) {
    constexpr sampler cmp(coord::normalized,filter::linear,compare_func::less_equal,address::clamp_to_edge);
    float3 T = normalize(cross(n,abs(n.y)<.9f ? float3(0,1,0) : float3(1,0,0))), B = cross(n,T);
    float3 at = (light*float4(p+.10f*n,1.f)).xyz;
    float3 dx = (light*float4(T,0.f)).xyz, dy = (light*float4(B,0.f)).xyz;
    // The same spiral everywhere: neighbours read the same part of the map,
    // which takes far less time than a pattern turned at every pixel.
    float lit = 0.f, all = 0.f;
    float2 way = float2(1,0);
    for (int i=0; i<12; ++i) {
        float r = sqrt((float(i)+.5f)/12.f), weight = 1.15f-r*r;
        float3 s = at+.95f*r*(dx*way.x+dy*way.y);
        way = float2(-.73737f*way.x-.67549f*way.y,.67549f*way.x-.73737f*way.y);
        float2 st = s.xy*float2(.5f,-.5f)+.5f;
        // Beyond the map there is no edge to be seen either.
        float rim = saturate(20.f*min(min(st.x,1.f-st.x),min(st.y,1.f-st.y)));
        lit += weight*mix(1.f,depth.sample_compare(cmp,st,s.z-.0006f),rim);
        all += weight;
    }
    return .52f+.48f*lit/all;
}

static inline float3 diveLight(float3 c, float3 p, float3 n, float3 eye, float2 player,
                               float4 water, float sun, bool actor) {
    float t = water.z;
    float2 world = p.xz+water.xy;
    float3 V = normalize(eye-p);
    // A refracted key sweeps over rocks, costumes and the seafloor on
    // the same plane. Distinct scales and velocities break up the cells.
    float2 plane = world + p.y*float2(-.52f,.27f);
    float clear = saturate((sun-.52f)/.48f);
    float lace = diveLace(plane,t)*(.22f+.78f*clear);
    float2 shafts = float2(dot(plane,float2(.77f,.49f)),dot(plane,float2(.41f,-.89f)));
    float window = .56f+.34f*sin(shafts.x*1.44f+.36f*t+.48f*cos(shafts.y));
    float beam = smoothstep(.51f,.9f,window)*(.67f+.33f*cos(shafts.x*8.6f-.41f*t));
    float exposure = actor ? .76f : mix(diveShoal(plane,t),1.f,smoothstep(1.1f,1.9f,p.y));  // none above the fish
    float key = saturate(.36f+.76f*dot(n,normalize(float3(.52f,1.f,-.27f))))*sun*exposure;
    float2 xy = p.xz - player;
    float range = length(xy);
    float away = max(0.f,player.y-p.z);
    float distanceFog = 1.f-exp2(-.0165f*pow(max(range-2.4f+.45f*away,0.f),1.75f));
    // Deeper down and further off the lines run together and fade.
    float net = mix(.62f,1.f,smoothstep(0.f,3.5f,p.y))*exp2(-.14f*max(range-2.5f,0.f))*(.45f+.55f*saturate(n.y));
    float shade = actor ? 1.f : 1.f-.39f*exp2(-2.39f*dot(xy,xy));
    float edge = pow(1.f-saturate(dot(V,n)),3.f);
    float3 blue = float3(.033f,.23f,.34f);
    float3 trans = actor ? float3(.71f,.88f,.91f) : float3(.28f,.56f,.74f);
    c *= trans*(.76f+(.39f+.44f*window)*key)*shade*(actor ? 1.f : .58f+.42f*exposure);
    float3 bounce = float3(.053f,.39f,.49f)*(.16f+.115f*max(0.f,-n.y));
    c += bounce + edge*float3(.09f,.31f,.36f)*(actor ? .76f : .32f);
    c += (c+.24f)*float3(.21f,.77f,.82f)*(.17f*beam+.08f+lace*(actor ? .40f : .92f)*net)*max(key,.10f*exposure);
    // Red goes first, then green. What is far keeps only the colour of the water.
    c *= mix(float3(1),float3(.42f,.86f,1.f),saturate(range*.085f));
    float3 abyss = mix(blue,float3(.008f,.085f,.205f),.45f+.4f*distanceFog+.1f*sin(.4f*shafts.y));
    c = mix(c, abyss, distanceFog*.94f);
    return c;
}

// MARK: the finished picture, seen through the water

// The upper part of the picture bends with the swell. Below that all is still.
static inline float2 diveSway(float2 uv, float aspect, float4 sea) {
    float k = smoothstep(.46f,.02f,uv.y), t = sea.z;
    float2 q = float2(uv.x*aspect,uv.y)+.02f*sea.xy;
    float2 bend = float2(sin(19.f*q.y+2.1f*t+3.f*sin(4.3f*q.x+.6f*t)),
                         .6f*sin(15.f*q.x-1.7f*t+2.f*cos(6.f*q.y+.8f*t)));
    return uv+bend*(.0052f*k*k+.0009f*k)/float2(aspect,1.f);
}

// The surface from below, along the upper edge, and the light falling through it.
static inline float3 diveCeiling(float3 c, float2 uv, float aspect, float4 sea) {
    float t = sea.z;
    float2 q = float2((uv.x-.5f)*aspect,uv.y);
    // Shafts fan out from a sun above the picture and swing with the swell.
    float2 lamp = float2(.34f*aspect-.012f*sin(.3f*t),-.62f);
    float2 ray = q-lamp;
    float turn = ray.x/max(ray.y,.05f)+.011f*sea.x;
    float broad = sin(9.f*turn+.23f*t+1.3f*sin(3.7f*turn-.17f*t));
    float fine = sin(31.f*turn-.51f*t+2.f*sin(8.f*turn+.29f*t));
    float shaft = smoothstep(.15f,1.f,.72f*broad+.34f*fine);
    shaft *= .55f+.45f*sin(67.f*turn+.9f*t+3.f*broad);
    float reach = smoothstep(.92f,.05f,uv.y+.06f*sin(5.f*turn+.4f*t));
    float veil = shaft*reach*reach;
    c += (float3(.10f,.30f,.32f)+.32f*c)*veil;
    // Nearer the surface the water itself is brighter.
    float lift = smoothstep(.55f,0.f,uv.y);
    c = mix(c,float3(.10f,.47f,.56f),.34f*lift*lift);
    // The surface is a level sheet, near at the top and far at its lower edge.
    float edge = .185f+.012f*sin(3.1f*q.x+.05f*sea.x+.7f*t)+.007f*sin(8.3f*q.x-1.1f*t);
    float s = 1.f-uv.y/edge;
    if (s <= 0.f) return c;
    float far = .55f/(s+.13f);
    float2 sheet = float2(q.x*far*4.1f,far*3.3f)+float2(.45f,-.45f)*sea.xy;
    float2 swell = sheet+.27f*sin(sheet.yx*1.3f+float2(1.1f,-.9f)*t);
    float2 net = diveNet(swell,1.5f*t);
    // Straight up one looks out into the daylight, at a slant only the reef
    // is mirrored. The window breaks into flakes at its rim.
    float2 w = float2(q.x-.16f*aspect,(uv.y+.05f)*2.7f)/float2(.62f*aspect,.47f);
    float window = smoothstep(1.15f,.25f,length(w)+.35f*(net.y-.5f)+.12f*sin(3.f*swell.x+2.f*t));
    float3 deep = float3(.045f,.30f,.41f), day = float3(.27f,.80f,.86f);
    float3 sky = mix(deep,day,saturate(.08f+.46f*window+.50f*net.y*(.35f+.65f*window)));
    // Broad facets of the swell, then the seams. Far away they run together.
    sky += float3(.16f,.22f,.20f)*window*sin(1.9f*swell.y+1.1f*sin(1.3f*swell.x-.8f*t)+1.2f*t);
    sky += float3(.70f,.80f,.74f)*net.x*(.30f+.80f*window)*smoothstep(.05f,.55f,s);
    float cover = smoothstep(0.f,.62f,s)*(.72f+.28f*window);
    return mix(c,sky,cover);
}
#endif
#endif
