#ifndef LEGEND_LIGHT_H
#define LEGEND_LIGHT_H
#ifdef __METAL_VERSION__

// The sky of the whole passage (LegendStage.swift), in the same colours for the town,
// the sea and the air. above: seen from over the clouds. day: after the storm.
static inline float3 legendHeaven(float3 d, float above, float day, float flash, float4 sun) {
    float up=saturate(d.y);
    float3 storm=mix(float3(.060f,.128f,.158f),float3(.008f,.015f,.040f),smoothstep(-.02f,.34f,up));
    float3 high=mix(float3(.93f,.62f,.38f),float3(.10f,.27f,.42f),smoothstep(-.04f,.20f,up)); high=mix(high,float3(.012f,.055f,.17f),smoothstep(.12f,.62f,up));
    float3 clear=mix(float3(.86f,.93f,.90f),float3(.12f,.40f,.72f),smoothstep(-.02f,.60f,up));
    float3 c=mix(mix(storm,high,above),clear,day);
    float s=saturate(dot(d,sun.xyz));
    c+=float3(1,.86f,.55f)*sun.w*(.35f*pow(s,9.f)+1.6f*pow(s,420.f));
    return c+float3(.34f,.44f,.56f)*flash*(.55f+.45f*up)*(1-above);
}
static inline float3 legendDistance(float3 c, float3 p, float3 eye, float above, float day, float flash, float mist, float4 sun) {
    float3 d=p-eye; float r=length(d); d/=r;
    float a=1-exp(-max(0.f,r-6)*mix(mix(.017f,.010f,above),.006f,day)*(1+.6f*mist)*exp(-max(p.y,0.f)*.04f));
    return mix(c,legendHeaven(normalize(float3(d.x,max(d.y,0.f)*.5f+.015f,d.z)),above,day,flash,sun),saturate(a));
}
// The town in the passage. clock: seconds, day. pulse: flash, above, mist, light of the
// opening. serpent: the opening’s x, radius, z, and the fire of the rock.
static inline float3 legendTown(float3 c, float3 p, float3 n, float3 eye, float4 clock, float4 pulse, float4 hole) {
    float day=clock.y, key=dot(n,normalize(float3(-.35f,.8f,.45f)));
    float grey=dot(c,float3(.3f,.55f,.15f));
    float3 wet=mix(float3(grey),c,.72f)*mix(float3(.06f,.10f,.15f),float3(.22f,.30f,.34f),smoothstep(-.15f,.35f,key));
    wet*=1+2.2f*pulse.x;
    float2 d=p.xz-hole.xz; float in=1-smoothstep(hole.y*.8f,hole.y*2.6f,length(d));
    wet+=c*float3(.30f,.60f,.42f)*pulse.w*(.10f+.6f*in)*smoothstep(-.1f,.5f,n.y);
    float3 L=float3(25.6f,1.2f,45.2f)-p; float l=length(L);
    wet+=c*float3(1.5f,.36f,.05f)*hole.w*saturate(dot(n,L/l)+.2f)/(1+.12f*l*l);
    wet=mix(wet,c,day);
    return legendDistance(wet,p,eye,pulse.y,day,pulse.x,pulse.z,float4(0));
}

#endif
#endif
