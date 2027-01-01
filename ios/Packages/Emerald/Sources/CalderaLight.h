#ifndef CALDERA_LIGHT_H
#define CALDERA_LIGHT_H
#ifdef __METAL_VERSION__
#include "LegendLight.h"

// Sight lines through a storm deck. The near and far layers shear in
// opposite directions around the column opened by Rayquaza.
static inline float3 calderaSky(float3 ray, float clock, float high, float sun, float strike) {
    float t = clock*.0023f;
    float2 q = ray.xy*float2(4.72f,6.61f);
    float broad = stoneGrain(q + float2(t,-t*.27f));
    float2 p = q*2.27f + broad*1.37f+float2(-.8f*t,.16f*t);
    float base = stoneGrain(p)+.53f*stoneGrain(p*2.14f+t*.39f);
    float shape = base*.42f+.58f*broad;
    float curl = .1f*stoneGrain(8.3f*p+float2(1.53f*t,t));
    float rim = smoothstep(.6f,.89f,shape+curl);
    float line = smoothstep(.39f,.88f,shape+curl);
    float3 storm = mix(float3(.018f,.029f,.113f),float3(.167f,.259f,.438f),high);
    float3 blue = mix(storm,float3(.184f,.52f,.826f),sun);
    float3 silver = float3(.524f,.662f,.78f);
    float3 light = mix(float3(.158f,.254f,.404f),silver,high);
    light = mix(light,float3(.903f,.97f,1.f),sun);
    float fog = exp2(-5.f*abs(ray.y+.09f));
    float3 cloud = mix(blue,light,line)+float3(.058f,.091f,.126f)*fog;
    float opening = exp2(-2.66f*dot(ray.xy,ray.xy));
    cloud += float3(.34f,.87f,.71f)*(1-line)*opening*high*.43f;
    cloud += silver*rim*(.14f+.24f*high);
    float flash = (1.f-line+.33f)*strike*.81f;
    return cloud + float3(.59f,.73f,1)*flash;
}

static inline float3 calderaLight(float3 c, float3 p, float3 n, float3 eye,
                                  float4 clock, float4 pulse, float4 serpent,
                                  float4 beam, bool actor) {
    if (beam.w>1.5f) return mix(legendTown(c,p,n,eye,clock,pulse,serpent),c,beam.y);
    float3 ray = normalize(p-eye);
    float haze = smoothstep(10.f,30.f,distance(eye,p));
    float3 sky = haze>0 ? calderaSky(ray,clock.x,pulse.z,serpent.w,pulse.x) : float3(0);
    float3 weather = mix(float3(1,.97f,.83f),float3(.39f,.52f,.83f),clock.y);
    float3 base = c*weather;
    float3 cold = float3(.26f,.77f,1.f), fire = float3(1.f,.32f,.062f);
    float3 rim = mix(fire,cold,smoothstep(30.f,32.f,p.x));
    float3 from = p-float3(31.f,1.19f,44.f);
    float3 direction = normalize(from+float3(0,.01f,0));
    float radiance = exp2(-.24f*dot(from,from));
    float3 gleam = (rim*.83f + .3f)*(pulse.x*2.38f+pulse.y*.45f)*radiance;
    base += gleam*(.17f+c)*(.56f+.78f*saturate(-dot(n,direction)));
    float3 verdant = float3(.16f,1,.61f);
    float2 axis = p.xz-serpent.xz;
    float light = exp2(-.092f*dot(axis,axis))*beam.x;
    base += verdant*light*(c+.15f)*(.7f+.44f*n.y);
    // Closest approach of this view ray to the column of sunlit vapour.
    // Evaluate on the near side of the actual surface, so the body masks
    // the backlit core and only the foreground spray veils the trainers.
    if (beam.x>0) {
        float len=distance(p,eye);
        float approach=dot(serpent.xz-eye.xz,ray.xz)/max(.04f,dot(ray.xz,ray.xz));
        float3 closest=eye+ray*clamp(approach,0.f,len);
        float2 v=closest.xz-serpent.xz;
        float shade=exp2(-.18f*dot(v,v));
        float curtain=smoothstep(-.42f,3.f,len-approach);
        float2 shear=v*float2(2.94f,2.44f)+float2(.0015f*clock.x,closest.y*.071f-clock.x*.005f);
        float shafts=stoneGrain(shear);
        float beams=shade*curtain*(.37f+.68f*shafts)*beam.x;
        float3 sunbeam=float3(.24f,.85f,.59f)+float3(.7f,.24f,.15f)*shafts;
        base+=sunbeam*beams*(.19f+pulse.w*.59f+.25f*pulse.z);
    }
    if(actor){
        float edge = 1.f-saturate(-dot(n,ray));
        float3 lip = mix(rim,verdant,saturate(p.y*.38f)*beam.x);
        base += c*(.43f*clock.y+.16f*pulse.x)+lip*(edge*edge)*(.22f+.44f*pulse.y+.42f*light);
        if (haze>0) haze*=.34f;
    } else if (abs(p.y)<.17f && n.y>.65f && c.b>c.r) {
        float2 s=p.xz*float2(4.3f,27.f)+float2(.007f,-.048f)*clock.x;
        float grain = stoneGrain(s);
        float highlight = smoothstep(.69f,.945f,grain);
        float churn=stoneGrain(p.xz*float2(2.74f,5.2f)+.008f*clock.x);
        float offset=3.f-.97f*pulse.y;
        float2 d=float2(abs(from.x)-offset,from.z);
        float basin=length(d*float2(p.x > 31.f ? .76f : .56f,.88f))+.27f*(churn-.5f);
        float surf=exp2(-2.62f*abs(basin-1.27f))*beam.y;
        float phase=basin*17.2f-clock.x*.243f;
        float wave=smoothstep(.42f,1.f,sin(phase+4.24f*churn+grain));
        base*=1.f-.77f*exp2(-1.1f*basin*basin)*beam.y;
        base+=cold*(.258f*highlight+.45f*wave*surf);
        float reflection=exp2(-1.12f*d.x*d.x-.124f*d.y*d.y);
        base+=rim*beam.y*(.19f*reflection+.33f*surf)*grain;
        base+=verdant*.33f*light*(.31f+highlight);
        float burst=length(from.xz)+.11f*churn;
        base+=float3(1.45f,1.59f,1.81f)*exp2(-4.54f*abs(burst-2.21f))*pulse.x*grain;
    }
    float3 normalFog = mix(c,float3(.55f,.75f,.89f),smoothstep(16.f,40.f,distance(eye,p)));
    return mix(normalFog,mix(base,sky,haze),beam.w);
}

#endif
#endif
