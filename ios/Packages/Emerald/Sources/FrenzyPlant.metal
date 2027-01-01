#include <metal_stdlib>
using namespace metal;
// Frenzy Plant: roots, leaves and stone in flat painted tones. See FrenzyPlantSurface.swift.
struct FrenzyScene { float4x4 clip; float4 eye, sun, lamp, right, up, ahead, air, place; };
struct FrenzyRing { float4 at, side, up; };
struct FrenzyLeafIn { float4 at, along, face; };
struct FrenzyBlockIn { float4 at, turn, size; };
constant int fpSteps=56, fpSides=14;
static float fpHash(float2 p) { p=fract(p*float2(.1031f,.1030f)); p+=dot(p,p.yx+33.33f); return fract((p.x+p.y)*p.x*7.13f); }
static float fpNoise(float2 p, float wrap) {
    float2 i=floor(p), f=fract(p); f=f*f*(3-2*f);
    float x0=fmod(i.x+wrap*8,wrap), x1=fmod(i.x+1+wrap*8,wrap);
    return mix(mix(fpHash(float2(x0,i.y)),fpHash(float2(x1,i.y)),f.x),mix(fpHash(float2(x0,i.y+1)),fpHash(float2(x1,i.y+1)),f.x),f.y);
}
static float fpStep(float e, float x) { float w=fwidth(x)*1.2f+.004f; return saturate((x-e)/w+.5f); }

struct FrenzyOut { float4 clip [[position]]; float3 world, normal; float2 uv; float sap; float thick; };
static FrenzyOut fpRoot(uint id, uint i, constant FrenzyScene &u, const device FrenzyRing *rings) {
    int face=int(id/6), n=face/fpSides, s=face%fpSides; uint q=id%6;
    int a=n+((q==1||q==2||q==4) ? 1 : 0), b=s+((q==2||q==4||q==5) ? 1 : 0);
    FrenzyRing r=rings[int(i)*fpSteps+a];
    float turn=float(b%fpSides)/fpSides*2*M_PI_F, long_=r.side.w;
    // Several fibres wound round each other, not a pipe.
    float wind=turn+long_*1.5f, rope=.5f+.5f*cos(wind*3), knot=sin(long_*5.3f+turn)*.05f;
    float rad=r.at.w*(.80f+.30f*sqrt(rope)+knot);
    float3 out=r.side.xyz*cos(turn)+r.up.xyz*sin(turn), round_=-r.side.xyz*sin(turn)+r.up.xyz*cos(turn);
    float slope=-.30f*.5f*3*sin(wind*3)*.5f/max(sqrt(rope),.25f);
    FrenzyOut o;
    o.world=r.at.xyz+out*rad; o.normal=normalize(out-round_*slope);
    o.clip=u.clip*float4(o.world,1); o.uv=float2(float(b)/fpSides,long_); o.sap=r.up.w; o.thick=r.at.w;
    return o;
}
vertex FrenzyOut frenzyRootVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]], const device FrenzyRing *rings [[buffer(1)]]) {
    return fpRoot(id,i,u,rings);
}
fragment half4 frenzyRoot(FrenzyOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float3 n=normalize(in.normal), V=normalize(u.eye.xyz-in.world);
    float a=in.uv.x+in.uv.y*.239f, y=in.uv.y, storm=u.air.x;
    // Furrows run the way it grew: long dark lines between lifted ridges.
    float wob=.16f*fpNoise(float2(a*4,y*1.7f),4);
    float n1=fpNoise(float2((a+wob*.25f)*11,y*.75f),11), n2=fpNoise(float2(a*27,y*1.9f+5),27), low=fpNoise(float2(a*3,y*.9f+3),3);
    float g1=smoothstep(.015f,.17f,abs(n1-.5f)), g2=smoothstep(.0f,.20f,abs(n2-.5f)), H=g1*(.62f+.38f*g2);
    float3 px=dfdx(in.world), py=dfdy(in.world), r1=cross(py,n), r2=cross(n,px); float det=dot(px,r1);
    float far_=saturate(1.4f-.13f*distance(in.world,u.eye.xyz));
    float3 grad=(dfdx(H)*r1+dfdy(H)*r2)*(det<0 ? -1.f : 1.f);
    float3 b=normalize(max(abs(det),1e-9f)*n-.030f*far_*grad);
    float3 ridge=mix(float3(.150f,.078f,.045f),float3(.375f,.225f,.130f),low*.7f+.3f*n2);
    float3 c=mix(float3(.018f,.010f,.012f),ridge,H);
    // Moss only on top, thickest on the ridges.
    float fine=fpNoise(float2(a*52,y*8),52), moss=smoothstep(.74f,.94f,n.y+.30f*(low-.5f)+.24f*(fine-.5f))*(.45f+.55f*H);
    c=mix(c,mix(float3(.030f,.080f,.014f),float3(.125f,.235f,.030f),fine),moss*.88f);
    float key=dot(b,u.sun.xyz), soft=smoothstep(-.12f,.62f,key), hard=fpStep(.16f,key);
    float3 fill=mix(float3(.40f,.46f,.66f),float3(.120f,.165f,.250f),storm)*(.72f+.28f*b.y);
    float3 o=c*(fill+mix(float3(1.18f,1.02f,.80f),float3(.86f,.70f,.42f),storm)*(.55f*soft+.55f*hard));
    // Sap that still runs, down in the furrows.
    o+=float3(.30f,.95f,.10f)*saturate(in.sap)*(1-g1)*(.55f+.5f*fine);
    o+=c*float3(1.1f,2.2f,.45f)*u.lamp.w/(1+.35f*distance_squared(in.world,u.lamp.xyz));
    float rim=1-saturate(dot(b,V));
    o+=mix(float3(.50f,.55f,.42f),float3(.42f,.74f,1.05f),storm)*smoothstep(.55f,.92f,rim)*mix(.22f,.42f,storm)*saturate(n.y+.75f)*(1-.85f*smoothstep(.25f,.75f,V.y));
    o*=.42f+.58f*smoothstep(-.02f,.32f,in.world.y);
    return half4(half3(o),0);
}
struct FrenzyShadeOut { float4 clip [[position]]; float high; };
vertex FrenzyShadeOut frenzyShadeVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]], const device FrenzyRing *rings [[buffer(1)]]) {
    FrenzyOut r=fpRoot(id,i,u,rings);
    float y=max(r.world.y,0.f);
    float3 p=r.world-u.sun.xyz*(y/u.sun.y); p.y=.012f;
    return {u.clip*float4(p,1),y};
}
fragment half4 frenzyShade(FrenzyShadeOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float a=.46f*u.sun.w*(1-.6f*smoothstep(1.f,5.f,in.high));
    return half4(half3(float3(.030f,.030f,.085f)*a),half(a));
}

// MARK: Leaves
struct FrenzyLeafOut { float4 clip [[position]]; float3 normal, world; float2 q; float hue [[flat]]; };
vertex FrenzyLeafOut frenzyLeafVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]], const device FrenzyLeafIn *list [[buffer(1)]], constant int &folds [[buffer(2)]]) {
    FrenzyLeafIn l=list[i];
    int cell=int(id/6), seg=cell/2, half_=cell%2; uint q=id%6;
    float x=(seg+((q==1||q==2||q==4) ? 1 : 0))/float(folds), w=((q==2||q==4||q==5) ? 1.f : 0.f), s=half_ ? 1 : -1;
    bool hair=l.along.w>1.5f; float wide=hair ? .030f*(1-x) : .37f*pow(sin(M_PI_F*pow(x,.62f)),.8f)*(1-.25f*x);
    float3 side=normalize(cross(l.face.xyz,l.along.xyz)), up=normalize(l.face.xyz);
    float bend=l.face.w;
    float3 p=l.at.xyz+l.at.w*(l.along.xyz*(x-.16f*bend*x*x*x)+side*(s*w*wide)+up*(w*wide*.42f-bend*x*x+.02f*w*sin(x*22)));
    FrenzyLeafOut o; o.world=p; o.clip=l.at.w>.001f ? u.clip*float4(p,1) : float4(0,0,-1,1);
    o.normal=normalize(up-side*(s*.45f)+l.along.xyz*(1.7f*bend*x)); o.q=float2(x,s*w); o.hue=l.along.w;
    return o;
}
fragment half4 frenzyLeaf(FrenzyLeafOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]], bool front [[front_facing]]) {
    float3 n=normalize(in.normal), V=normalize(u.eye.xyz-in.world); if(dot(n,V)<0)n=-n;
    float storm=u.air.x;
    if(in.hue>1.5f)return half4(half3(float3(.075f,.042f,.026f)*(.7f+.5f*n.y)*(1-.4f*storm)),0);
    float3 deep=float3(.022f,.105f,.030f), mid=float3(.075f,.265f,.040f), lit=float3(.270f,.500f,.075f), glow=float3(.42f,.72f,.06f);
    if(in.hue>.93f){ deep=float3(.38f,.07f,.17f); mid=float3(.72f,.20f,.32f); lit=float3(.98f,.52f,.55f); glow=float3(1,.36f,.36f); }
    else if(in.hue>.74f){ deep=float3(.09f,.17f,.020f); mid=float3(.25f,.38f,.035f); lit=float3(.62f,.66f,.12f); glow=float3(.80f,.80f,.08f); }
    float key=dot(n,u.sun.xyz), day=1-.45f*storm;
    float3 c=mix(deep,mid,smoothstep(-.25f,.35f,key)); c=mix(c,lit,fpStep(.52f,key)*.8f);
    // Veins: one down the middle, others out to the edge.
    float v=abs(in.q.y), rib=1-smoothstep(.02f,.065f,v), side=1-smoothstep(.0f,.16f,abs(fract(in.q.x*6.5f-v*1.6f)-.5f)), vein=max(rib,side*.30f*smoothstep(1.f,.3f,v));
    // The sun behind it.
    float through=smoothstep(.0f,.8f,dot(-V,u.sun.xyz)+.25f)*saturate(.35f-key);
    c+=glow*(through*.75f)*(1-.55f*vein);
    c=mix(c,lit*1.05f,vein*.42f*(1-.6f*through));
    c*=.80f+.20f*smoothstep(0.f,.35f,in.q.x);
    c*=mix(float3(1),float3(.48f,.58f,.52f),storm);
    c+=glow*u.lamp.w*.22f/(1+.4f*distance_squared(in.world,u.lamp.xyz));
    return half4(half3(c*mix(1.f,day,.3f)),0);
}

// MARK: Stone
struct FrenzyBlockOut { float4 clip [[position]]; float3 normal, world; float3 q; float dark [[flat]]; };
static float3 fpTurn(float4 q, float3 v) { return v+2*cross(q.xyz,cross(q.xyz,v)+q.w*v); }
vertex FrenzyBlockOut frenzyBlockVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]], const device FrenzyBlockIn *list [[buffer(1)]]) {
    FrenzyBlockIn b=list[i]; int face=int(id/6); uint q=id%6;
    float x=(q==1||q==2||q==4) ? 1.f : -1.f, y=(q==2||q==4||q==5) ? 1.f : -1.f, s=face&1 ? 1.f : -1.f;
    float3 p=face<2 ? float3(s,x,y) : face<4 ? float3(x,s,y) : float3(x,y,s);
    float3 n=face<2 ? float3(s,0,0) : face<4 ? float3(0,s,0) : float3(0,0,s);
    // No two corners alike.
    float3 k=p; k.xz*=.78f+.34f*fpHash(float2(i*3+(p.x>0 ? 1 : 0),p.z>0 ? 5 : 9));
    FrenzyBlockOut o; o.world=b.at.xyz+fpTurn(b.turn,k*b.size.xyz); o.clip=u.clip*float4(o.world,1);
    o.normal=fpTurn(b.turn,n); o.q=float3(p.xz,p.y); o.dark=b.at.w;
    return o;
}
fragment half4 frenzyBlock(FrenzyBlockOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float3 n=normalize(in.normal);
    float3 c=in.q.z>.99f ? float3(.80f,.62f,.42f) : mix(float3(.30f,.19f,.12f),float3(.46f,.31f,.20f),fpStep(.5f,fpNoise(in.world.xz*9+in.world.y*7,64)));
    c*=1-in.dark;
    float3 light=mix(float3(.40f,.42f,.62f),float3(1.12f,1.02f,.86f),fpStep(.12f,dot(n,u.sun.xyz)));
    c*=mix(1.f,.62f,u.air.x);
    return half4(half3(c*light),0);
}

// MARK: Storm light
struct FrenzyFlatOut { float4 clip [[position]]; float2 q; float3 world; float k [[flat]]; };
static float fpCloud(float2 p) { return .52f*fpNoise(p,64)+.31f*fpNoise(p*2.1f+7,64)+.17f*fpNoise(p*4.3f+3,64); }
vertex FrenzyFlatOut frenzySkyVertex(uint id [[vertex_id]], constant FrenzyScene &u [[buffer(0)]]) {
    float2 q=float2((id<<1)&2,id&2)*2-1; float4 far=u.clip*float4(u.eye.xyz-normalize(cross(u.right.xyz,u.up.xyz))*u.ahead.w,1);
    return {float4(q,min(far.z/far.w,1.f),1),q,float3(0),0};
}
fragment half4 frenzySky(FrenzyFlatOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float3 V=normalize(cross(u.right.xyz,u.up.xyz)), d=normalize(-V+u.right.xyz*in.q.x*.75f+u.up.xyz*in.q.y*.5f);
    float up=max(d.y,0.f), low=exp(-3.2f*up), t=u.eye.w;
    float2 p=d.xz/(up+.42f)*1.7f+32+float2(t*.10f,t*.05f); p=float2(.82f*p.x+.57f*p.y,-.57f*p.x+.82f*p.y)+20;
    float n=fpCloud(p+1.3f*fpNoise(p*.8f,64)), mass=smoothstep(.34f,.68f,n), edge=smoothstep(.26f,.48f,n)*(1-smoothstep(.48f,.78f,n));
    float3 c=mix(float3(.006f,.020f,.034f),float3(.022f,.066f,.078f),low);
    c=mix(c,c*.50f,mass); c+=float3(.026f,.054f,.046f)*edge*(.30f+low);
    // Where the light still gets through.
    float hole=pow(saturate(dot(d,normalize(u.sun.xyz*float3(1,.7f,1)))),9.f); c+=float3(.20f,.21f,.12f)*hole*(1-.8f*mass);
    // Below the horizon only mist over dark water.
    c=mix(c,float3(.012f,.044f,.056f),smoothstep(.03f,-.22f,d.y));
    float on=smoothstep(0.f,.70f,u.air.x);
    return half4(half4(float4(c*on,on)));
}
vertex FrenzyFlatOut frenzyFloorVertex(uint id [[vertex_id]], constant FrenzyScene &u [[buffer(0)]]) {
    float2 q=float2((id==1||id==2||id==4) ? 1 : -1,(id==2||id==4||id==5) ? 1 : -1);
    float3 p=u.place.xyz+float3(q.x,0,q.y)*9; p.y=.010f; return {u.clip*float4(p,1),q,p,0};
}
fragment half4 frenzyFloor(FrenzyFlatOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float t=u.eye.w, r=length(in.q);
    float2 p=in.world.xz*1.15f+40;
    // Shade of a canopy that is moving, with holes of sun in it.
    float n=.6f*fpNoise(p+float2(t*.35f,.25f*sin(t*1.3f)),64)+.4f*fpNoise(p*2.3f+float2(-t*.5f,t*.2f),64);
    float hole=smoothstep(.56f,.66f,n), a=u.air.x*(1-smoothstep(.72f,1.f,r));
    float dark=.56f*a*(1-hole*.92f);
    return half4(half4(float4(float3(.010f,.050f,.040f)*dark+float3(.20f,.22f,.07f)*hole*a*.55f,dark)));
}
vertex FrenzyFlatOut frenzyShaftVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]]) {
    float2 q=float2((id==1||id==2||id==4) ? 1 : -1,(id==2||id==4||id==5) ? 1 : 0);
    float a=i*2.4f+.7f, r=1.2f+3.2f*fpHash(float2(i,3)), w=.22f+.42f*fpHash(float2(i,8));
    float3 foot=u.place.xyz+float3(cos(a)*r,0,sin(a)*r), way=normalize(u.sun.xyz+float3(0,.4f,0)), c=foot+way*(q.y*13);
    float3 side=normalize(cross(way,u.eye.xyz-c)); c+=side*q.x*w*(1+.5f*q.y);
    return {u.clip*float4(c,1),q,c,float(i)};
}
fragment half4 frenzyShaft(FrenzyFlatOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float x=1-in.q.x*in.q.x, t=u.eye.w, live=.55f+.45f*sin(t*(.6f+.13f*in.k)+in.k*1.9f);
    float streak=.65f+.35f*fpNoise(float2(in.q.x*4+in.k*7+8,t*.4f),64), near=smoothstep(.8f,2.6f,distance(in.world,u.eye.xyz));
    float a=x*x*live*streak*near*u.air.z*(.35f+.65f*in.q.y)*(1-smoothstep(.80f,1.f,in.q.y))*.13f;
    return half4(half4(float4(float3(1,.90f,.48f)*a,0)));
}
// Leaves right in front of the lens, out of focus.
vertex FrenzyFlatOut frenzyBlurVertex(uint id [[vertex_id]], uint i [[instance_id]], constant FrenzyScene &u [[buffer(0)]]) {
    float2 q=float2((id==1||id==2||id==4) ? 1 : -1,(id==2||id==4||id==5) ? 1 : -1);
    float h=u.air.y, s=fpHash(float2(i,5)), life=fract(h*.011f*(1+.5f*s)+s*3.1f), a=i*1.7f+h*.05f*(s-.4f);
    float2 mid=float2(((i&1) ? 1 : -1)*(.72f+.35f*s)+.25f*sin(h*.03f+i),1.5f-3.0f*life), size=float2(.17f,.42f)*(.7f+.8f*s);
    float2 p=q*size; p=float2(p.x*cos(a)-p.y*sin(a),p.x*sin(a)+p.y*cos(a)); p.x/=1.42f;
    return {float4(mid+p,.0005f,1),q,float3(0),float(i)};
}
fragment half4 frenzyBlur(FrenzyFlatOut in [[stage_in]], constant FrenzyScene &u [[buffer(0)]]) {
    float y=in.q.y, wide=.92f*sqrt(saturate(1-y*y))*(1-.25f*y), d=wide-abs(in.q.x), a=smoothstep(.0f,.62f,d)*u.air.w*.88f;
    float3 c=fmod(in.k,3.f)>1.5f ? float3(.42f,.12f,.18f) : mix(float3(.045f,.15f,.030f),float3(.16f,.33f,.05f),saturate(.5f+.5f*in.q.x));
    return half4(half4(float4(c*(1-.35f*u.air.x)*a,a)));
}
