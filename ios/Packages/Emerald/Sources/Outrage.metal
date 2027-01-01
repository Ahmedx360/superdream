#include <metal_stdlib>
using namespace metal;
// Outrage: a dragon of fire. Its head is a solid mask, black in its seams and lit from
// the throat; its body is a white core inside five torn shells of flame.
// See OutrageSurface.swift.
struct FuryScene {
    float4x4 clip;
    float4 eye;                    // w seconds
    float4 side, top, nose, skull; // skull.w tiles from the hinge to the snout
    float4 form;                   // gape, heat, size, cover
    float4 bite[3];                // place, frames since
    float4 hall;                   // middle of the hall, w how much drifts through it
    float4 count;                  // points of the spine, rain of embers 0..1
};
struct FuryJoint { float4 at, side; };  // w radius; w distance from the head
static float fuHash(float2 p) { p=fract(p*float2(.1031f,.1030f)); p+=dot(p,p.yx+33.33f); return fract((p.x+p.y)*p.x*7.13f); }
static float fuHash3(float3 p) { p=fract(p*float3(.1031f,.1030f,.0973f)); p+=dot(p,p.yxz+33.33f); return fract((p.x+p.y)*p.z); }
static float fuNoise(float3 p) {
    float3 i=floor(p), f=fract(p); f=f*f*(3-2*f);
    float4 a=float4(fuHash3(i),fuHash3(i+float3(1,0,0)),fuHash3(i+float3(0,1,0)),fuHash3(i+float3(1,1,0)));
    float4 b=float4(fuHash3(i+float3(0,0,1)),fuHash3(i+float3(1,0,1)),fuHash3(i+float3(0,1,1)),fuHash3(i+float3(1,1,1)));
    float4 c=mix(a,b,f.z); float2 d=mix(c.xz,c.yw,f.x); return mix(d.x,d.y,f.y);
}
static float fuStep(float e, float x, float w) { return saturate((x-e)/max(w,1e-4f)+.5f); }
// The inks of the simulated fire, so that everything that burns is one material.
static float3 fuFire(float f) {
    float w=fwidth(f)*1.2f+.004f;
    float3 c=float3(.011f,.0015f,.006f);
    c=mix(c,float3(.115f,.004f,.007f),fuStep(.10f,f,w));
    c=mix(c,float3(.62f,.018f,.002f),fuStep(.22f,f,w));
    c=mix(c,float3(1.f,.125f,.003f),fuStep(.37f,f,w));
    c=mix(c,float3(1.f,.42f,.012f),fuStep(.57f,f,w));
    c=mix(c,float3(1.f,.86f,.32f),fuStep(.84f,f,w));
    return mix(c,float3(1.f,.98f,.80f),fuStep(1.06f,f,w));
}

// MARK: Night
struct FuryNightOut { float4 clip [[position]]; };
vertex FuryNightOut furyNightVertex(uint id [[vertex_id]]) { return {float4(float2((id<<1)&2,id&2)*2-1,0,1)}; }
// The hall sinks into blue, so that fire is the only thing that burns in the picture.
// Creatures carry alpha 1 and keep their colours.
fragment half4 furyNight(FuryNightOut in [[stage_in]], half4 old [[color(0)]], constant float &amount [[buffer(0)]]) {
    half l=dot(old.rgb,half3(.30h,.55h,.15h));
    half3 blue=mix(old.rgb,l*half3(.62h,.60h,1.55h),.80h)*.42h+half3(.003h,.002h,.010h);
    return half4(mix(old.rgb,blue,half(amount)*(1-saturate(old.a))),old.a);
}

// MARK: Body
constant uint fuRing=20;
struct FuryBodyOut { float4 clip [[position]]; float3 world, normal, flow; float along; float shell [[flat]]; };
vertex FuryBodyOut furyBodyVertex(uint id [[vertex_id]], uint shell [[instance_id]], constant FuryScene &u [[buffer(0)]],
                                  constant FuryJoint *spine [[buffer(1)]]) {
    uint cell=id/6, k=id%6, seg=cell/fuRing, ring=cell%fuRing, last=uint(u.count.x)-1;
    uint i=min(seg+(k==1||k==2||k==4 ? 1u : 0u),last), j=ring+(k==2||k==4||k==5 ? 1u : 0u);
    float3 at=spine[i].at.xyz, ahead=normalize(spine[max(i,1u)-1].at.xyz-spine[min(i+1,last)].at.xyz);
    float3 side=spine[i].side.xyz, top=cross(ahead,side);
    float a=float(j%fuRing)*6.28318f/float(fuRing), s=float(shell);
    float3 out=side*cos(a)+top*sin(a);
    float r=spine[i].at.w, l=spine[i].side.w/max(u.form.z,.1f), t=u.eye.w;
    float3 flow=float3(cos(a)*1.25f,sin(a)*1.25f,l*1.55f-t*4.2f);
    float lick=fuNoise(flow*float3(1.3f,1.3f,.9f)+s*3.1f);
    // Every shell stands further out and trails further behind.
    float wide=r*(1+s*(.13f+.30f*lick));
    float3 p=at+out*wide-ahead*(r*s*(.25f+.65f*lick));
    FuryBodyOut o;
    o.world=p; o.clip=u.clip*float4(p,1); o.normal=out; o.flow=flow; o.along=float(i)/float(last); o.shell=s;
    return o;
}
fragment half4 furyBody(FuryBodyOut in [[stage_in]], constant FuryScene &u [[buffer(0)]]) {
    // What has gone through the floor is gone.
    if(in.world.y<0)discard_fragment();
    float3 V=normalize(u.eye.xyz-in.world);
    float ndv=abs(dot(normalize(in.normal),V)), s=in.shell;
    float3 q=in.flow;
    float warp=fuNoise(q*float3(1.1f,1.1f,.7f)+7);
    float n=.62f*fuNoise(q*float3(2.1f,2.1f,1.1f)+warp*1.7f+s*2.3f)+.38f*fuNoise(q*float3(4.6f,4.6f,2.2f)-warp*2.f+s*5.1f);
    float tail=in.along*in.along;
    if(s<.5f){
        float heat=.20f+.80f*pow(ndv,1.25f)+(n-.5f)*1.25f-.30f*tail;
        return half4(half3(fuFire(heat*u.form.y+.06f)),0);
    }
    // Tongues: only the crests of the flow are left, fewer on every shell. They thin out
    // to dark points at the rim.
    float cut=.36f+.085f*s+.16f*tail;
    float crest=n-cut-.22f*(1-ndv)*step(4.5f,s);
    float w=fwidth(crest)*1.2f+.003f;
    float on=fuStep(0,crest,w)*u.form.w;
    if(on<=.003f)discard_fragment();
    float heat=.17f+crest*(4.3f-.42f*s)+.10f*ndv;
    // Over the core only the hot part of a tongue may lie, or the heart goes dull.
    on*=max(smoothstep(.75f,.45f,ndv),fuStep(.36f,heat,.05f));
    float3 c=fuFire(min(heat,1.f)*u.form.y);
    return half4(half3(c*on),half(on));
}

// MARK: Head
struct FuryMesh { packed_float3 p, n; float ao, edge, jaw, neck, kind, pad; };
struct FuryHeadOut { float4 clip [[position]]; float3 world, normal, home; float ao, edge, neck, tooth, inside, eye; };
vertex FuryHeadOut furyHeadVertex(uint id [[vertex_id]], constant FuryScene &u [[buffer(0)]], const device FuryMesh *mesh [[buffer(1)]]) {
    FuryMesh v=mesh[id];
    float3 p=v.p, n=v.n;
    // It was sculpted with its mouth open. The lower jaw closes further than the skull drops.
    float shut=(1-u.form.x)*.70f*v.jaw, c=cos(shut), s=sin(shut);
    p=float3(p.x,p.y*c+p.z*s,p.z*c-p.y*s); n=float3(n.x,n.y*c+n.z*s,n.z*c-n.y*s);
    float lift=.20f*(u.form.x-.35f)*smoothstep(-.5f,.2f,v.p[2]); c=cos(lift); s=sin(lift);
    p=float3(p.x,p.y*c+p.z*s,p.z*c-p.y*s); n=float3(n.x,n.y*c+n.z*s,n.z*c-n.y*s);
    FuryHeadOut o;
    o.world=u.skull.xyz+(u.side.xyz*p.x+u.top.xyz*p.y+u.nose.xyz*p.z)*u.skull.w;
    o.normal=u.side.xyz*n.x+u.top.xyz*n.y+u.nose.xyz*n.z;
    o.clip=u.clip*float4(o.world,1); o.home=v.p;
    o.ao=v.ao; o.edge=v.edge; o.neck=v.neck;
    int kind=int(v.kind+.5f); o.tooth=kind==1; o.inside=kind==2; o.eye=kind==3;
    return o;
}
fragment half4 furyHead(FuryHeadOut in [[stage_in]], constant FuryScene &u [[buffer(0)]]) {
    if(in.world.y<0)discard_fragment();
    float3 N=normalize(in.normal), V=normalize(u.eye.xyz-in.world);
    float t=u.eye.w, ndv=saturate(dot(N,V));
    float3 q=in.home*float3(5,5,3.2f)+float3(0,0,t*2.5f);
    float n=.6f*fuNoise(q)+.4f*fuNoise(q*2.3f+3);
    // The neck burns away into the body.
    float gone=in.neck*1.15f+(n-.5f)*.9f;
    if(gone>.62f)discard_fragment();
    float hot=u.form.y, open=u.form.x;
    // Plates of cooling rock: big calm planes, one hard light from above, so that the face
    // can be read. Seams stay black, only the cut edges glow.
    float3 L=normalize(u.top.xyz*.85f+V*.45f+u.side.xyz*.25f);
    float lit=dot(N,L);
    float heat=.03f+.10f*fuStep(.05f,lit,.03f)+.13f*fuStep(.55f,lit,.03f)+.15f*fuStep(.88f,lit,.03f);
    heat*=.55f+.65f*saturate(in.ao*2.1f);
    float seam=smoothstep(-.10f,-.80f,in.edge);
    heat+=.44f*smoothstep(1.05f,1.5f,in.edge)*(.35f+1.3f*n);
    heat=mix(heat,.06f,seam);
    heat+=.22f*pow(1-ndv,4.f)*(1-seam);
    // Horns and spikes heat up towards their points.
    float horn=smoothstep(.62f,1.0f,in.home.y)*smoothstep(-.15f,-.55f,in.home.z)*(1-in.neck);
    float spike=smoothstep(-.45f,-.82f,in.home.z)*smoothstep(.30f,.42f,abs(in.home.x))*(1-in.neck);
    heat+=.85f*max(horn,.75f*spike)*(.8f+.4f*n);
    heat+=.34f*smoothstep(.20f,.55f,gone);
    // Light out of the throat, on the lips, the gums and the inside of the jaw.
    float mouth=exp(-7*dot(in.home.yz-float2(-.22f,.36f),in.home.yz-float2(-.22f,.36f)))*open;
    heat+=.50f*mouth*fuStep(.0f,-dot(N,normalize(in.home-float3(0,-.22f,.36f))),.25f);
    float3 c=fuFire(heat*hot);
    float3 throat=fuFire((.56f+.50f*n+.35f*smoothstep(.55f,.0f,in.home.z))*hot);
    c=mix(c,throat,step(.5f,in.inside));
    // Teeth of light: two tones.
    float3 tooth=mix(float3(1,.52f,.10f),float3(1,.93f,.66f),fuStep(.42f,lit+.35f*in.ao+.25f*(n-.5f),.04f));
    c=mix(c,tooth,step(.5f,in.tooth));
    c=mix(c,float3(1,.98f,.86f),step(.35f,in.eye)*step(.12f,ndv));
    return half4(half3(c),0);
}

// MARK: Particles
struct FuryBitOut { float4 clip [[position]]; float2 q; float hot [[flat]]; float seed [[flat]]; float kind [[flat]]; float cover [[flat]]; };
vertex FuryBitOut furyBitVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FuryScene &u [[buffer(0)]],
                                constant FuryJoint *spine [[buffer(1)]]) {
    float a=fuHash(float2(i,3)), b=fuHash(float2(i,17)), c=fuHash(float2(i,41)), d=fuHash(float2(i,77)), e=fuHash(float2(i,113));
    float t=u.eye.w, size=0, hot=0, kind=0, cover=1; float3 at=0, v=0;
    float ang=a*6.2832f;
    if(i<260){
        // Torn off the body: flames that lose their hold, sparks, and flakes of ash.
        if(u.form.w>0 && u.count.x>3){
            kind=e<.30f ? 0 : e<.62f ? 1 : 2;
            float life=kind<.5f ? .34f+.3f*b : .55f+.5f*b, s=fract(t/life+c), age=s*life;
            uint last=uint(u.count.x)-2, j=min(uint((.04f+.96f*d*d)*float(last)),last);
            float3 ahead=normalize(spine[j].at.xyz-spine[j+1].at.xyz), side=spine[j].side.xyz, top=cross(ahead,side);
            float3 out=side*cos(ang)+top*sin(ang);
            float r=spine[j].at.w, push=kind<.5f ? 3.6f : 1.6f;
            v=out*(push*(.4f+b))-ahead*(kind<.5f ? 5.5f : 2.4f)+float3(0,.9f,0);
            at=spine[j].at.xyz+out*r*1.1f+v*age*(1-.35f*s)+float3(.10f*sin(t*7+a*40),.08f*sin(t*5+b*40),.10f*cos(t*6+c*40))*s;
            hot=1.2f-.95f*s;
            size=(kind<.5f ? .020f+.022f*b*b : kind<1.5f ? .030f+.045f*b*b : .10f+.16f*b)*smoothstep(0,.12f,s)*(1-s*s);
            cover=u.form.w;
        }
    }else if(i<560){
        // Every contact throws its own fan.
        // The bite is dry: a few sparks. The crash gets them all.
        uint n=(i-260)/100; float f=u.bite[n].w;
        if(f>0 && f<96 && (n>0 || i%3==0)){
            kind=e<.76f ? 0 : e<.92f ? 1 : 2;
            float s=f/60, z=.25f+.75f*b, up=sin((c-.25f)*2.6f);
            float3 dir=normalize(float3(cos(ang),up,sin(ang)));
            float speed=(7+11*z)*(1+.35f*float(n)), drag=(1-exp(-3.4f*s))/3.4f;
            at=u.bite[n].xyz+dir*(.3f+speed*drag)-float3(0,3.6f*s*s,0); v=dir*speed*exp(-3.4f*s)-float3(0,7.2f*s,0);
            float life=.45f+.9f*d;
            hot=1.35f-s/life; at.y=max(at.y,.03f);
            size=(kind<.5f ? .022f+.030f*b*b : kind<1.5f ? .035f+.05f*b : .07f+.10f*b)*(1-smoothstep(.55f*life,life,s));
        }
    }else if(u.hall.w>0){
        // The air of the hall: ash that drifts, near and far, and embers that rain down later.
        float fall=u.count.y, pace=.05f+.09f*b;
        kind=e<.30f+.45f*fall ? 0 : 1;
        float3 o=float3(a,fract(c-t*pace*mix(-.6f,1.5f,fall)),d);
        at=u.hall.xyz+(o-float3(.5f,0,.5f))*float3(12,6,12)+float3(.3f*sin(t*.9f+b*40),0,.3f*cos(t*.8f+c*40));
        v=float3(.35f*cos(t*.9f+b*40),mix(.6f,-1.5f,fall),0);
        hot=.50f+.45f*sin(t*3+a*50)*fall+.2f*fall;
        size=(kind<.5f ? .013f+.013f*b : .022f+.035f*b*b)*smoothstep(0,.1f,o.y)*smoothstep(1,.85f,o.y);
        cover=u.hall.w;
    }
    if(at.y<0)size=0;
    float far=length(u.eye.xyz-at);
    size*=kind>1.5f ? smoothstep(1.2f,4.5f,far) : smoothstep(.5f,1.6f,far);
    float2 q=float2(id&1 ? 1 : -1, id&2 ? 1 : -1);
    float3 view=normalize(u.eye.xyz-at); float speed=length(v)+.001f; float3 dir=v/speed;
    dir=normalize(dir-view*dot(dir,view)+float3(.0003f,.0007f,0)); float3 side=cross(dir,view);
    float3 w;
    if(kind<.5f)w=at+(side*q.x+dir*(q.y*(1+min(speed*.60f,6.f))))*size;
    else if(kind<1.5f){
        // A flake tumbles: it turns over on an axis of its own.
        float r=t*(3+5*b)+a*30; float3 x=side*cos(r)+dir*sin(r), y=normalize(cross(view,x))*cos(r*1.7f)+view*sin(r*1.7f);
        w=at+(x*q.x+y*q.y*.7f)*size;
    }else w=at+(side*q.x+dir*q.y*(1.5f+min(speed*.10f,1.2f)))*size;
    FuryBitOut o; o.clip=size>0 ? u.clip*float4(w,1) : float4(0,0,-1,1);
    o.q=q; o.hot=hot; o.seed=a*37; o.kind=kind; o.cover=cover; return o;
}
fragment half4 furyBit(FuryBitOut in [[stage_in]], constant FuryScene &u [[buffer(0)]]) {
    float2 q=in.q; float3 c; float on;
    if(in.kind<.5f){
        // A spark: a needle with a hot head.
        float r=abs(q.x)*1.1f/max(.12f,.75f+.45f*q.y)+.45f*q.y*q.y+.2f*abs(q.y);
        on=1-smoothstep(.85f,1.f,r);
        c=mix(float3(1,.10f,.004f),float3(1,.62f,.14f),saturate(in.hot*1.3f-.3f));
        c=mix(c,float3(1,.97f,.78f),saturate(1.1f-r*1.7f)*saturate(in.hot));
    }else if(in.kind<1.5f){
        // Ash: charred and torn, still alight along one edge.
        float d=length(q)+(fuNoise(float3(q*2.2f,in.seed))-.5f)*1.1f, w=fwidth(d);
        on=1-fuStep(.62f,d,w*1.5f);
        float ember=fuStep(.34f+.5f*(1-saturate(in.hot)),d+.25f*q.x,w*2);
        c=mix(float3(.030f,.018f,.026f),float3(1,.24f,.02f),ember*saturate(in.hot*1.4f));
    }else{
        // A torn flame, eaten up from behind.
        float n=.6f*fuNoise(float3(q*float2(2.3f,1.5f)-float2(0,u.eye.w*5),in.seed))+.4f*fuNoise(float3(q*float2(5,3.2f)-float2(0,u.eye.w*8),in.seed));
        float body=1-length(q*float2(1.15f+.55f*(1-q.y),1)); float f=body*1.15f+(n-.5f)*1.5f-.75f*(1.15f-in.hot);
        on=fuStep(.10f,f,fwidth(f)*1.2f+.004f);
        c=fuFire(f*1.25f);
    }
    on*=in.cover;
    return half4(half3(c)*half(on),half(on));
}
