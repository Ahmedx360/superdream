#ifndef LITTLEROOT_STONE_LIGHT
#define LITTLEROOT_STONE_LIGHT
#ifdef __METAL_VERSION__
#include "MeadowNoise.h"

static inline float3 stoneLight(float3 c, float3 base, float3 p, float3 n,
                               float3 eye, uint kind, float sun) {
    float3 view = normalize(eye - p);
    // Glazed transoms and warm lanterns retain their local pigment in shade.
    if (kind == 14) return base * 1.58f + float3(.11f, .073f, .024f);
    float3 key = normalize(float3(9, 19, -10));
    float3 h = normalize(view + key);
    float spec = saturate(dot(h,n));
    // The twin windows of the hall sit beside the badge. Their colour
    // falls away up the plaster and picks out the facets of the geodes.
    float3 toArch = float3(abs(p.x-10.f)-3.02f,p.y-1.73f,p.z-10.55f);
    float arch = exp2(-.72f*dot(toArch,toArch));
    if (kind == 6) {
        float2 uv = p.xz - float2(10,15);
        float2 mineral = float2(uv.x * 1.8f + uv.y * 2.67f, uv.y - uv.x * .6f);
        float strata = stoneGrain(mineral * .61f);
        float flecks = stoneGrain(mineral * 6.7f);
        float pores = stoneGrain(uv * 94.f);
        float veins = 1 - smoothstep(.0f, .052f, abs(strata + .13f*flecks - .56f));
        float brass = saturate((base.r - base.b) * 1.75f) * saturate(2.1f*(base.g-.31f));
        float brushed = .893f + .084f*flecks + .117f*pores + .077f*strata;
        float3 stone = c * (brushed + .052f*veins - .028f);

        // Angular pools of skylight, with the outline of the transoms broken
        // by a brass mullion. Keep the middle of the court warm and readable.
        float2 shaft = float2(uv.x*.85f + uv.y*.527f, uv.y*.85f - uv.x*.527f);
        float2 opening = float2(abs(shaft.x)-2.18f, shaft.y*.47f);
        float pool = 1-smoothstep(.59f,1.43f,dot(opening,opening));
        pool *= .67f + .33f*smoothstep(.05f,.163f,abs(opening.x));
        float edge = smoothstep(2.65f,5.17f,length(uv));
        float3 diffuse = stone * mix(float3(.95f,1.01f,1.14f),float3(.54f,.66f,.91f),edge);
        float3 bounce = float3(.205f,.139f,.065f) * pool * (.16f + .84f*sun);
        // Baked footprint of the raised stone cheeks and the rail.
        float2 box = abs(float2(abs(uv.x)-1.82f,uv.y+3.2f))-float2(.416f,.84f);
        float ao = 1.f-.54f*exp2(-8.f*length(max(box,0.f)));
        ao *= 1.f-.49f*smoothstep(4.11f,4.46f,-uv.y);
        ao *= 1.f-.35f*smoothstep(4.52f,5.11f,abs(uv.x));
        float ray = abs(shaft.x)-2.15f;
        float glint = exp2(-1.9f*ray*ray);
        bounce += float3(.031f,.043f,.055f)*glint*edge;
        float gloss = pow(spec, 26.f + 97.f*brass) * (.045f + .164f*brass);
        return (diffuse + bounce + gloss * (.64f+.47f*pores)*sun * float3(1,.85f,.52f))*ao;
    }
    float edge = pow(1.f - saturate(dot(view,n)), 3.f);
    float warm = saturate(2.f*(base.r-base.b));
    float patina = stoneGrain(p.xy*35.f+p.z*10.f);
    float detail = .96f + .08f*patina;
    float3 tint = mix(float3(.91f,.98f,1.09f),float3(1,.91f,.76f),warm);
    float3 body = c * detail * tint;
    body += base * (.10f + .082f*warm) + float3(.069f,.072f,.05f)*edge*sun;
    body += float3(.34f,.21f,.074f) * sun*warm*pow(spec,47.f);
    float height = smoothstep(.35f,2.4f,p.y);
    float band = smoothstep(.1f,.73f,sin(p.x*2.47f+p.y*2.26f+p.z*.13f));
    body *= .86f + .16f*height;
    body += base * float3(.24f,.153f,.066f) * band * height;
    body += (base+.135f)*float3(.14f,.29f,.28f)*arch;
    body += float3(.22f,.095f,.028f)*warm*pow(spec,.85f)*(1.f-sun);
    return mix(body,float3(.147f,.225f,.278f),.49f*smoothstep(3.9f,9.f,15-p.z));
}
#endif
#endif
