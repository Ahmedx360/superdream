#include <metal_stdlib>
using namespace metal;
// Blast Burn: the opened floor, flying plates, and fire in flat bands of colour.
// See BlastBurnSurface.swift.
struct BlastScene {
    float4x4 clip;
    float4 eye, fist, target, ahead, near, right, up, crack, floor, time;
};
struct BlastSprite { float4 at, axis, look, extra; };
static float bbHash(float2 p) { p=fract(p*float2(.1031f,.1030f)); p+=dot(p,p.yx+33.33f); return fract((p.x+p.y)*p.x*7.13f); }
static float bbNoise(float2 p) {
    float2 i=floor(p), f=fract(p); f=f*f*(3-2*f);
    return mix(mix(bbHash(i),bbHash(i+float2(1,0)),f.x),mix(bbHash(i+float2(0,1)),bbHash(i+1),f.x),f.y);
}
static float bbStep(float e, float x, float w) { return saturate((x-e)/max(w,1e-4f)+.5f); }

// Six inks from soot to white heat. The steps are one pixel soft.
static float3 bbFire(float f) {
    float w=fwidth(f)*1.2f+.004f;
    float3 c=float3(.011f,.0015f,.006f);
    c=mix(c,float3(.115f,.004f,.007f),bbStep(.10f,f,w));
    c=mix(c,float3(.62f,.018f,.002f),bbStep(.22f,f,w));
    c=mix(c,float3(1.f,.125f,.003f),bbStep(.37f,f,w));
    c=mix(c,float3(1.f,.42f,.012f),bbStep(.57f,f,w));
    c=mix(c,float3(1.f,.86f,.32f),bbStep(.84f,f,w));
    c=mix(c,float3(1.f,.98f,.80f),bbStep(1.06f,f,w));
    return c;
}
static float bbLava(float2 q, float t) {
    float a=bbNoise(q*3.1f+float2(t*.35f,-t*.22f));
    float b=bbNoise(q*7.3f-float2(t*.5f,t*.3f)+a*2.2f);
    return .62f*a+.38f*b;
}

// MARK: Floor
struct BlastFloorOut { float4 clip [[position]]; float3 world; float2 lane; };
vertex BlastFloorOut blastFloorVertex(uint id [[vertex_id]], constant BlastScene &u [[buffer(0)]]) {
    float2 q=float2(id&1 ? 7.2f : -3.2f, id&2 ? 6.f : -4.4f);
    float3 p=u.fist.xyz+(u.ahead.xyz*q.x+u.near.xyz*q.y)*u.fist.w;
    p.y=.006f;
    return {u.clip*float4(p,1),p,q};
}
constexpr sampler bbLinear(filter::linear,address::clamp_to_edge);
static float4 bbCracks(texture2d_array<float> m, float2 lane) {
    return m.sample(bbLinear,(lane-float2(-3.2f,-4.4f))/10.4f,0,level(0));
}
static float bbOpen(float4 m, constant BlastScene &u) {
    float open=smoothstep(m.g*25.43f-.2f,m.g*25.43f+2.2f,u.crack.x);
    float d=m.r*.28f-.08f-(1-open)*.24f;
    return max(d,mix(-1.f,.3f,u.crack.z*step(.5f,m.a)));
}
fragment half4 blastFloor(BlastFloorOut in [[stage_in]], constant BlastScene &u [[buffer(0)]],
                          texture2d_array<float> cracks [[texture(4)]]) {
    float t=u.eye.w;
    float3 V=normalize(u.eye.xyz-in.world);
    float2 slide=float2(dot(V,u.ahead.xyz),dot(V,u.near.xyz))/max(V.y,.22f)/u.fist.w;
    float4 m=bbCracks(cracks,in.lane);
    float d=bbOpen(m,u), heat=u.crack.y;
    float w=length(fwidth(in.lane))*.7f+.002f;
    float inside=bbStep(0,d,w);
    float3 c=0; float a=0;
    // Around every opening: light on the stone, and stone burnt dark near the pit.
    float reach=saturate(m.r/.2857f), open=smoothstep(m.g*25.43f-.2f,m.g*25.43f+2.2f,u.crack.x);
    c+=float3(1,.20f,.02f)*(reach*reach*open*.55f*heat);
    float2 away=in.lane-float2(3,0); float r=length(away);
    float burnt=u.crack.z*smoothstep(3.1f,1.2f,r+.5f*bbNoise(in.lane*3));
    a=.62f*burnt;
    // Lava seen down through the opening. What is not lava there is wall.
    if(inside>0){
        float2 deep=in.lane-slide*.13f, deeper=in.lane-slide*.045f;
        float dd=bbOpen(bbCracks(cracks,deep),u), d1=bbOpen(bbCracks(cracks,deeper),u);
        float n=bbLava(deep*1.0f,t);
        float hot=heat*(.02f+1.02f*n)+.16f*smoothstep(0,.10f,dd)*heat;
        // Cooling: a black skin closes from the edges and splits along thin veins.
        float skin=smoothstep(.75f,.25f,heat), vein=1-smoothstep(.0f,.10f,abs(n-.5f));
        hot=mix(hot,vein*(.25f+heat*1.1f),skin);
        float3 lava=bbFire(hot);
        float3 wall=mix(float3(.05f,.012f,.014f),float3(.95f,.16f,.01f),saturate(heat*(.25f+.75f*bbStep(0,d1,w))));
        float3 hole=mix(wall,lava,bbStep(0,dd,w));
        // The lip catches the light.
        hole+=float3(1,.55f,.12f)*heat*.8f*(1-smoothstep(0,.014f+w,d));
        c=mix(c,hole,inside); a=mix(a,1,inside);
    }
    // Before the fist lands: frost, and the edge of its melting.
    if(u.floor.y>0){
        float3 toUser=in.world-(u.fist.xyz-u.ahead.xyz*(1.1f*u.fist.w));
        float q=length(toUser.xz)+.35f*bbNoise(in.world.xz*2.3f)+.10f*bbNoise(in.world.xz*9);
        float2 g=in.world.xz*3.4f;
        float n=bbNoise(g+bbNoise(g*1.7f)*1.5f), fern=1-smoothstep(.0f,.10f,abs(n-.5f)), fine=1-smoothstep(0,.12f,abs(bbNoise(g*4.1f+n*3)-.5f));
        float cover=smoothstep(5.6f,3.2f,length(toUser.xz))*u.floor.y;
        float frozen=bbStep(u.floor.x,q,w*2);
        float ice=cover*frozen*(.16f+.42f*fern+.20f*fine*fern+.10f*n);
        c=c*(1-ice)+float3(.55f,.80f,1)*ice; a=max(a,ice*.8f);
        float edge=exp(-14*abs(q-u.floor.x)), wet=(1-frozen)*exp(-1.6f*(u.floor.x-q))*cover;
        c+=(float3(1,.42f,.06f)*edge*1.1f+float3(.55f,.13f,.02f)*wet*(.35f+.65f*step(.55f,n)))*cover*step(.05f,u.floor.x);
    }
    // The shock across the floor.
    if(u.floor.w>0){
        float3 from=u.crack.z>0 ? u.target.xyz : u.fist.xyz;
        float q=length((in.world-from).xz)-u.floor.z;
        float ring=smoothstep(-.55f*u.floor.w-.03f,-.02f,q)*bbStep(-q,0,.02f);
        c+=float3(1,.62f,.22f)*ring*u.floor.w*.75f;
    }
    float edge=smoothstep(0,.6f,min(min(in.lane.x+3.2f,7.2f-in.lane.x),min(in.lane.y+4.4f,6-in.lane.y)));
    return half4(half3(c),half(a))*half(u.crack.w*edge);
}

// MARK: Sky
// The room is open above. Its sky goes from day to a red dusk, with slow smoke lit from below.
struct BlastSkyOut { float4 clip [[position]]; float2 q; };
vertex BlastSkyOut blastSkyVertex(uint id [[vertex_id]]) {
    float2 q=float2((id<<1)&2,id&2)*2-1;
    return {float4(q,1,1),q};
}
fragment half4 blastSky(BlastSkyOut in [[stage_in]], constant BlastScene &u [[buffer(0)]]) {
    float3 V=normalize(cross(u.right.xyz,u.up.xyz));
    float3 d=normalize(-V+u.right.xyz*in.q.x*.75f+u.up.xyz*in.q.y*.5f);
    // Great soft clouds, slow, with the glow of the hall on their undersides. Quiet: a figure is in front of them.
    float t=u.eye.w, blaze=u.crack.z*u.crack.y, up=max(d.y,0.f), low=exp(-2.6f*up);
    float2 p=d.xz/(up+.45f)*1.9f+float2(t*.05f,t*.02f);
    p=float2(.82f*p.x+.57f*p.y,-.57f*p.x+.82f*p.y);
    float2 bend=float2(bbNoise(p*.8f+3),bbNoise(p*.8f+11));
    float n=.50f*bbNoise(p+bend*1.6f)+.34f*bbNoise(p*2.1f+bend*2.2f)+.16f*bbNoise(p*4.3f+bend*2);
    float mass=smoothstep(.30f,.72f,n), under=smoothstep(.32f,.52f,n)*(1-smoothstep(.52f,.78f,n));
    float3 c=mix(float3(.016f,.011f,.040f),float3(.110f,.026f,.036f),low);
    c*=1+.30f*mass;
    c+=float3(.105f,.026f,.012f)*under*(.35f+low)*(1+1.1f*blaze);
    c+=float3(.16f,.045f,.012f)*blaze*low;
    // Darkest in the middle of the picture.
    c*=.72f+.28f*smoothstep(.1f,1.1f,length(in.q*float2(.8f,1)));
    float on=smoothstep(.05f,.75f,u.time.z);
    return half4(half4(float4(c*on,on)));
}

// MARK: Plates
struct BlastPlateOut { float4 clip [[position]]; float3 world, normal; float2 home; float kind [[flat]]; float seed [[flat]]; float under; };
struct BlastPlateIn { packed_float3 p, n; float cell, kind; };
struct BlastCell { float x, y, size, loose, a, b, c, d; };
static float3x3 bbTurn(float3 k, float a) {
    float c=cos(a), s=sin(a); float3 t=k*(1-c);
    return float3x3(float3(t.x*k.x+c,t.x*k.y+s*k.z,t.x*k.z-s*k.y),float3(t.y*k.x-s*k.z,t.y*k.y+c,t.y*k.z+s*k.x),float3(t.z*k.x+s*k.y,t.z*k.y-s*k.x,t.z*k.z+c));
}
vertex BlastPlateOut blastPlateVertex(uint id [[vertex_id]], constant BlastScene &u [[buffer(0)]],
                                      const device BlastPlateIn *mesh [[buffer(1)]], const device BlastCell *cells [[buffer(2)]]) {
    BlastPlateIn v=mesh[id]; BlastCell k=cells[uint(v.cell)];
    float2 mid=float2(k.x,k.y), out=mid-float2(3,0); float r=length(out)+.001f; out/=r;
    // Lane axes: x along, y up, z to the near side.
    float3 local=float3(v.p[0]-k.x,v.p[1],v.p[2]-k.y), n=float3(v.n[0],v.n[1],v.n[2]);
    float h=u.time.x, p=u.time.y;
    // Lifted when the cracks arrive, drawn back down in the held breath.
    float come=-30+3.2f*length(mid-float2(.3f,0)), wake=smoothstep(come,come+5,h);
    float hush=u.time.w, tilt=wake*(.10f+.20f*k.a)*saturate(1.35f-.36f*r)*(1-.35f*hush);
    float3 axis=normalize(float3(-out.y,0,out.x)+float3(0,0,.3f*(k.b-.5f)));
    float3 move=float3(0,wake*(.03f+.07f*k.b)*(1-.8f*hush)+.012f*wake*sin(h*1.9f+k.c*20)*(1-hush),0);
    // The floor swells round the target until it gives.
    float swell=smoothstep(-20.f,0.f,h); swell*=swell*(p>0 ? exp(-p/4) : 1);
    move.y+=.30f*swell*exp(-r*r*.42f); tilt+=.24f*swell*saturate(1.5f-.5f*r);
    float turn=-tilt;
    if(p>0){
        if(k.loose>.5f){
            // Thrown: up and out, one bounce, then it lies.
            float up=(4.2f+6.5f*k.a)*(1.25f-.32f*r), side=(1.2f+3.2f*k.b)*(.5f+.35f*r), g=13;
            float s=p/60, land=2*up/g, s1=min(s,land), s2=clamp(s-land,0.f,land*.32f);
            float run=side*(s1+.35f*s2);
            move=float3(out.x*run,up*s1-.5f*g*s1*s1+(s>land ? .32f*up*s2-.5f*g*s2*s2 : 0.f),out.y*run);
            float spin=(3+6*k.c)*(k.b>.5f ? 1 : -1), whole=round((spin*land*1.2f-turn)/M_PI_F)*M_PI_F;
            float settle=smoothstep(0,land*.32f,s-land);
            turn=mix(turn-spin*s1-spin*.5f*s2,-whole,settle);
            axis=normalize(axis+float3(.5f*(k.c-.5f),.35f*(k.a-.5f),0)*(1-settle));
            move.y+=.05f*settle;
        }else{
            float kick=exp(-p/20)*sin(min(p*.20f,3.14159f));
            turn-=.45f*kick; move.y+=.35f*kick*k.a;
        }
    }
    // Everything loose jumps when the target comes down.
    float hop=(p-108-1.6f*r)/(14+8*k.c);
    if(hop>0 && hop<1){ move.y+=(.20f+.45f*k.a)*exp(-.35f*r)*4*hop*(1-hop); turn+=.35f*(k.b-.5f)*sin(hop*3.14159f); }
    float sink=1-u.crack.w;
    move.y-=.5f*sink;
    // A loose block right at the lens would be a dark lump.
    if(k.loose>.5f && p>40){ float3 c=u.fist.xyz+(u.ahead.xyz*(mid.x+move.x)+u.near.xyz*(mid.y+move.z))*u.fist.w; local*=smoothstep(2.f,3.f,length(u.eye.xyz-c)); local.y*=1-.55f*smoothstep(50.f,90.f,p); }
    float3x3 R=bbTurn(axis,turn);
    float3 q=R*local+move; n=R*n;
    float2 lane=mid+q.xz;
    float3 world=u.fist.xyz+(u.ahead.xyz*lane.x+u.near.xyz*lane.y)*u.fist.w; world.y=q.y*u.fist.w+.008f;
    BlastPlateOut o;
    o.world=world; o.clip=u.clip*float4(world,1);
    o.normal=u.ahead.xyz*n.x+float3(0,1,0)*n.y+u.near.xyz*n.z;
    o.home=float2(v.p[0],v.p[2]); o.kind=v.kind; o.seed=k.a; o.under=saturate(-v.p[1]*7);
    if(wake<=0 || sink>.98f)o.clip=float4(0,0,-1,1);
    return o;
}
fragment half4 blastPlate(BlastPlateOut in [[stage_in]], constant BlastScene &u [[buffer(0)]],
                          texture2d_array<float> top [[texture(5)]]) {
    float3 n=normalize(in.normal), V=normalize(u.eye.xyz-in.world);
    float grain=bbNoise(in.home*9+in.seed*30), vein=1-smoothstep(0,.05f,abs(bbNoise(in.home*2.3f)-.5f));
    float3 stone=in.kind<.5f ? top.sample(bbLinear,(in.home-float2(-3.2f,-4.4f))/10.4f,0).rgb*mix(float3(1),float3(.95f,.62f,.52f),saturate(u.time.z))*(.80f+.14f*grain+.10f*vein)
               : in.kind<1.5f ? float3(.26f,.32f,.46f) : mix(float3(.030f,.022f,.036f),float3(.075f,.05f,.07f),grain);
    float key=step(.35f,dot(n,normalize(float3(-.4f,.85f,.45f))));
    float3 c=stone*(.55f+.75f*key);
    // The fire below and behind in one hard step, and glowing undersides that cool.
    float3 to=u.target.xyz+float3(0,.8f+.6f*u.crack.z,0)-in.world; float far=length(to); to/=far;
    float lit=dot(n,to), heat=u.crack.y;
    c+=(stone*(in.kind<.5f ? 1.6f : 3.f)+.05f)*float3(1,.30f,.05f)*heat*(step(.25f,lit)*.75f+.25f*saturate(lit+.3f))*1.5f/(1+.35f*far*far);
    if(in.kind>1.5f)c=mix(c,bbFire(heat*(.12f+.55f*in.under)+.30f*(grain-.5f)),saturate(heat*1.2f-.15f)*smoothstep(.1f,.8f,in.under+.3f*grain));
    float rim=pow(1-saturate(dot(n,V)),4.f);
    c+=float3(1,.4f,.08f)*rim*.35f*heat;
    return half4(half3(c),0);
}

// MARK: Fire and steam
struct BlastSpriteOut { float4 clip [[position]]; float2 uv; float4 look [[flat]]; float4 extra [[flat]]; float height; };
vertex BlastSpriteOut blastSpriteVertex(uint id [[vertex_id]], uint i [[instance_id]], constant BlastScene &u [[buffer(0)]],
                                        const device BlastSprite *list [[buffer(1)]]) {
    BlastSprite s=list[i];
    float2 q=float2(id&1 ? .5f : -.5f, id&2 ? .5f : -.5f);
    float3 view=normalize(u.eye.xyz-s.at.xyz), side=normalize(cross(s.axis.xyz,view));
    // A column comes in two parts that meet at the floor.
    if(s.extra.y<.5f && s.extra.w>.5f){ float line=(.03f-s.at.y)/(s.at.w*s.axis.w*s.axis.y); q.y=s.extra.w<1.5f ? max(q.y,line) : min(q.y,line); }
    float3 p=s.at.xyz+side*(q.x*s.at.w)+s.axis.xyz*(q.y*s.at.w*s.axis.w);
    // What would be under the floor is drawn on it, at the same place in the picture.
    if(p.y<.03f && u.eye.y>.2f)p=u.eye.xyz+(p-u.eye.xyz)*((u.eye.y-.03f)/(u.eye.y-p.y));
    float2 uv=float2(q.x+.5f,.5f-q.y); if(s.extra.x>.5f)uv.x=1-uv.x;
    return {u.clip*float4(p,1),uv,s.look,s.extra,p.y};
}
fragment half4 blastSprite(BlastSpriteOut in [[stage_in]], constant BlastScene &u [[buffer(0)]],
                           texture2d_array<float> column [[texture(0)]], texture2d_array<float> above [[texture(1)]],
                           texture2d_array<float> lick [[texture(2)]], texture2d_array<float> puff [[texture(3)]]) {
    int sheet=int(in.look.x); float f=floor(in.look.y), k=in.look.y-f;
    uint a=uint(f), b=a+1;
    float4 m;
    if(sheet==0)m=mix(column.sample(bbLinear,in.uv,a),column.sample(bbLinear,in.uv,b),k);
    else if(sheet==1)m=mix(above.sample(bbLinear,in.uv,a),above.sample(bbLinear,in.uv,b),k);
    else if(sheet==2)m=mix(lick.sample(bbLinear,in.uv,a),lick.sample(bbLinear,in.uv,b==24 ? 0 : b),k);
    else m=mix(puff.sample(bbLinear,in.uv,a),puff.sample(bbLinear,in.uv,min(b,24u)),k);
    float cover=m.g, w=fwidth(cover)*1.2f+.004f;
    if(in.extra.y>.5f){
        // Steam: three flat tones, the lowest warmed by the floor.
        // Torn by a drifting noise, more and more as it thins out.
        float tear=.62f*bbNoise(in.uv*float2(5,9)+in.extra.w*3.7f-float2(0,u.eye.w*.6f))+.38f*bbNoise(in.uv*float2(13,21)+in.extra.w);
        float on=smoothstep(.18f,.75f,cover)*smoothstep(.22f+.42f*in.extra.z,.62f+.36f*in.extra.z,tear)*in.look.z;
        float lw=fwidth(m.b)*1.2f+.01f;
        float3 cold=mix(mix(float3(.17f,.21f,.34f),float3(.40f,.48f,.66f),bbStep(.45f,m.b,lw)),float3(.80f,.87f,1),bbStep(.66f,m.b,lw));
        float3 warm=mix(mix(float3(.10f,.085f,.10f),float3(.42f,.23f,.11f),bbStep(.45f,m.b,lw)),float3(1,.66f,.32f),bbStep(.66f,m.b,lw));
        return half4(half4(float4(mix(cold,warm,in.look.w)*on,on)));
    }
    float heat=m.r*1.5f+(m.b-.5f)*.30f+in.look.w;
    // More between its heart and its edge.
    if(sheet<2)heat=(heat-.50f)*1.16f+.51f;
    float on=bbStep(sheet==2 ? .34f : .40f,cover,w);
    // A front layer, and a flame on its own, keep only what burns.
    if(in.extra.z>0)on*=bbStep(in.extra.z,heat,fwidth(heat)*1.2f+.004f);
    float3 c=bbFire(heat);
    if(sheet<2){
        // What has burnt out is smoke: soft, thin at the rim, lit from the floor.
        float smoke=1-smoothstep(.13f,.27f,heat), glow=u.crack.y*exp(-max(in.height,0.f)*.42f);
        float thick=smoothstep(.12f,.95f,cover);
        float3 grey=mix(float3(.020f,.013f,.026f),float3(.095f,.060f,.075f),smoothstep(.35f,.70f,m.b));
        grey+=float3(1,.24f,.03f)*glow*(.10f+.45f*smoothstep(.45f,.75f,m.b));
        c=mix(c,grey,smoke);
        on=mix(on,in.extra.z>0 ? 0.f : thick*thick*(.74f-.46f*smoothstep(54.f,86.f,u.time.y))*(1-smoothstep(92.f,140.f,u.time.y)),smoke);
    }
    if(sheet<2)on*=smoothstep(0,.07f,min(in.uv.x,1-in.uv.x))*smoothstep(0,.12f,in.uv.y);
    on*=in.look.z;
    return half4(half3(c)*half(on),half(on));
}

// MARK: Embers
struct BlastEmberOut { float4 clip [[position]]; float2 q; float hot [[flat]]; };
vertex BlastEmberOut blastEmberVertex(uint id [[vertex_id]], uint i [[instance_id]], constant BlastScene &u [[buffer(0)]]) {
    float a=bbHash(float2(i,3)), b=bbHash(float2(i,17)), c=bbHash(float2(i,41)), d=bbHash(float2(i,77));
    float h=u.time.x, p=u.time.y, size=0, hot=0; float3 at=0, v=0;
    float angle=a*6.2832f; float3 out=u.ahead.xyz*cos(angle)+u.near.xyz*sin(angle);
    if(p<=0){
        // Sparks from the fist, then all of them drawn into the target's floor.
        float s=(h+34)/60, life=.35f+.3f*b;
        if(i<150){
            float up=2.5f+5*c, side=1+5*d;
            at=u.fist.xyz+out*(side*s*(1-.5f*s))+float3(0,.1f+up*s-7*s*s,0); v=out*side+float3(0,up-14*s,0);
            hot=1.15f-.8f*s/life; size=.017f*(.35f+1.5f*b*b*b)*step(s,life)*step(0.f,at.y)*step(-34.f,h);
        }else{
            float k=smoothstep(-16-6*b,-2+0*b,h); float r=(1-k)*(1.6f+3.2f*c);
            at=u.target.xyz+out*r+float3(0,.1f+1.5f*d*(1-k)*k*4,0); v=-out*(3+6*k); hot=.9f; size=.022f*k*(1-step(.995f,k));
            // Before that they drift up through the hall.
            if(h<-34){ float q=fract(b+h*.0035f*(1+c)); at=u.fist.xyz+out*(.8f+5*sqrt(d))+float3(.2f*sin(h*.05f+a*40),.2f+8*q,0); v=float3(.4f*sin(h*.05f+c*30),2.6f,0); hot=1; size=(.014f+.022f*c*c)*smoothstep(0,.1f,q)*smoothstep(1,.8f,q)*smoothstep(-126.f,-100.f,h); }
        }
    }else{
        float s=p/60;
        if(i<130){
            // Thrown out by the column.
            float up=6+9*c, side=1.5f+6*d, drag=(1-exp(-1.3f*s))/1.3f;
            at=u.target.xyz+out*(.5f+side*drag)+float3(0,.3f+up*drag-2.6f*s*s,0); v=out*side*exp(-1.3f*s)+float3(0,up*exp(-1.3f*s)-5.2f*s,0);
            hot=1.25f-.35f*s; size=(.030f+.03f*b)*step(0.f,at.y)*step(s,3.f);
        }else{
            // Rain, slow and wavering, for as long as the scene lasts.
            float start=.5f+1.3f*b, fall=s-start, turn=2.6f+c;
            if(fall>0){
                float q=fract(fall/turn);
                float r=.4f+5.2f*sqrt(d);
                at=u.target.xyz+out*r+float3(.16f*sin(fall*2.1f+a*40),5.2f*(1-q),.14f*cos(fall*1.7f+b*30)); v=float3(.3f*cos(fall*2.1f+a*40),-1.6f,0);
                hot=.95f-.45f*q; size=(.008f+.016f*a*a)*smoothstep(0,.1f,q)*smoothstep(1,.9f,q)*(.6f+.4f*sin(fall*9+a*50));
            }
        }
    }
    size*=u.crack.w*smoothstep(.9f,3.2f,length(u.eye.xyz-at));
    float2 q=float2(id&1 ? 1 : -1, id&2 ? 1 : -1);
    float3 view=normalize(u.eye.xyz-at); float speed=length(v)+.001f; float3 dir=v/speed;
    dir=normalize(dir-view*dot(dir,view)+u.up.xyz*.001f);
    float3 side=cross(dir,view);
    float3 w=at+(side*q.x+dir*(q.y*(1+min(speed*.42f,4.f))))*size;
    BlastEmberOut o; o.clip=size>0 ? u.clip*float4(w,1) : float4(0,0,-1,1); o.q=q; o.hot=hot;
    return o;
}
fragment half4 blastEmber(BlastEmberOut in [[stage_in]]) {
    float r=abs(in.q.x)+.55f*abs(in.q.y)*abs(in.q.y)+.45f*abs(in.q.y);
    float on=1-smoothstep(.85f,1.f,r);
    float3 c=mix(float3(1,.13f,.004f),float3(1,.75f,.2f),saturate(in.hot*1.4f-.5f));
    c=mix(c,float3(1,.97f,.78f),saturate(1-r*1.8f)*saturate(in.hot));
    return half4(half3(c)*half(on),half(on));
}
