#include <metal_stdlib>
using namespace metal;
// The graphic side of a take: the streaking ground of a cut-in, and what the
// screen itself does over the finished picture. See Take.swift and TakeStage.swift.
struct TakePaint {
    float4 flash;      // rgb, amount
    float4 dark;       // ink of the impact frame, w its amount
    float4 light;      // paper of the impact frame, w wet glass
    float4 lines;      // tint, strength
    float4 origin;     // where the lines run from (uv), vignette, bars
    float4 tint;       // multiplied over the picture, w its amount
    float4 near, far;  // the cut-in's two colours, w slant and rush
    float4 streak;     // w time in seconds
    float4 view;       // aspect, backdrop, 0, 0
};
struct TakeOut { float4 clip [[position]]; float2 uv; };
static float takeHash(float2 p) { return fract(sin(dot(p,float2(127.1f,311.7f)))*43758.5453f); }

vertex TakeOut takeVertex(uint id [[vertex_id]]) {
    float2 uv=float2((id<<1)&2,id&2);
    return {float4(uv*float2(2,-2)+float2(-1,1),1,1),uv};
}

// Long tapered strokes on lanes of uneven speed, brushed glints, and a burst of
// thin rays low in the picture that ties the creature to the ground.
fragment half4 takeBackdrop(TakeOut in [[stage_in]], constant TakePaint &u [[buffer(0)]]) {
    float aspect=u.view.x, time=u.streak.w*u.far.w;
    float2 p=(in.uv-.5f)*float2(aspect,1);
    float s=sin(u.near.w), c=cos(u.near.w);
    float2 q=float2(c*p.x-s*p.y, s*p.x+c*p.y);
    float heart=exp2(-5.5f*q.y*q.y);
    float3 col=mix(u.far.rgb,u.near.rgb,heart*(.72f+.28f*smoothstep(-.7f,.5f,p.x)));
    // Broad soft bands underneath, crisp strokes above.
    float band=.5f+.5f*sin(q.y*23+2.1f*sin(q.y*7+1.3f));
    col*=.86f+.24f*band*heart;
    for(int layer=0;layer<3;layer++){
        float count=22+19*layer, y=q.y*count, lane=floor(y);
        float r=takeHash(float2(lane,layer*7+3));
        if(r<.36f)continue;
        float speed=1.5f+3.6f*takeHash(float2(lane,layer+11));
        float span=1.1f+2.2f*takeHash(float2(lane,layer+23));
        float x=(q.x-time*speed)/span+r*9;
        float cell=floor(x), f=fract(x);
        float on=step(.42f,takeHash(float2(cell,lane+layer*31)));
        float body=smoothstep(.0f,.62f,f)*(1-smoothstep(.96f,1.f,f));
        float wide=.09f+.24f*takeHash(float2(lane,layer+41));
        float w=fwidth(y);
        float edge=1-smoothstep(wide*body,wide*body+w,abs(fract(y)-.5f));
        float power=(.30f+.26f*layer)*(.35f+.65f*heart);
        col=mix(col,mix(u.streak.rgb,float3(1,.97f,.9f),.32f*layer),edge*on*power*step(.01f,body));
    }
    // Four-pointed glints that stream past slower than the strokes.
    float2 g=q*float2(5.2f,5.8f)-float2(time*1.35f,0);
    float2 id=floor(g), f=fract(g)-.5f;
    float seed=takeHash(id+7);
    if(seed>.68f){
        float2 o=f-(float2(takeHash(id+1),takeHash(id+2))-.5f)*.5f;
        float size=.10f+.15f*takeHash(id+5);
        float star=abs(o.x)*2.6f+abs(o.y);
        float a=1-smoothstep(size,size+.02f,star);
        col=mix(col,float3(1,.96f,.88f),a*.9f);
    }
    float2 d=(in.uv-float2(.5f,.66f))*float2(aspect,1);
    float angle=atan2(d.y,d.x)*30;
    float ray=step(.55f,takeHash(float2(floor(angle),floor(time*9))));
    float thin=1-smoothstep(.10f,.16f,abs(fract(angle)-.5f));
    col+=u.streak.rgb*(ray*thin*.24f*smoothstep(.22f,.75f,length(d)));
    col*=1-.55f*smoothstep(.55f,1.05f,length(p/float2(max(1.f,aspect),1)));
    return half4(half3(col),0);
}

struct TakeWave { float4 at, face, tint, form; };
struct TakeAir { float4x4 back, clip; float4 eye; TakeWave wave[8]; };

// Where the picture at uv really comes from, and the light on the rims.
static float2 takeBend(float2 uv, float aspect, constant TakeAir &a, depth2d<float> depth, thread float3 &light, thread float &fringe, thread float &shade) {
    constexpr sampler near(filter::nearest,address::clamp_to_edge);
    float2 ndc=float2(uv.x*2-1,1-uv.y*2);
    float4 far=a.back*float4(ndc,1,1);
    float3 eye=a.eye.xyz, dir=normalize(far.xyz/far.w-eye);
    float z=depth.sample(near,uv);
    float4 solid=a.back*float4(ndc,z,1);
    float wall=length(solid.xyz/solid.w-eye);
    float2 shift=0;
    float3 ground=solid.xyz/solid.w;
    for(int i=0;i<int(a.eye.w);i++){
        TakeWave w=a.wave[i];
        float3 c=w.at.xyz, n=w.face.xyz, q; float s;
        bool dome=dot(n,n)<.5f;
        if(dome){
            s=dot(c-eye,dir);
            if(s<=0)continue;
            q=eye+dir*s;
        }else{
            float slope=dot(dir,n);
            if(abs(slope)<.01f)continue;
            s=dot(c-eye,n)/slope;
            if(s<=.05f)continue;
            q=eye+dir*s;
        }
        float3 out=q-c; float r=length(out); out/=max(r,.001f);
        float pixel=max(fwidth(r),.0005f), wide=w.face.w;
        // Bodies and walls in front of the wave stay whole.
        float open=smoothstep(-.35f,.05f,wall-s);
        float angle=dome ? atan2(dot(out,float3(a.clip[0].y,a.clip[1].y,a.clip[2].y)),dot(out,float3(a.clip[0].x,a.clip[1].x,a.clip[2].x))) : atan2(dot(out,abs(n.y)>.9f?float3(0,0,1):float3(0,1,0)),dot(out,normalize(cross(n,abs(n.y)>.9f?float3(0,0,1):float3(0,1,0)))));
        for(int j=0;j<int(w.form.x);j++){
            float R=w.at.w-j*w.form.y;
            if(R<=.02f)continue;
            // Born soft: right at its source a ring would only be a small bright disc.
            float fall=(1.f-.28f*j)*smoothstep(.8f*wide,2.8f*wide,R);
            // Air is torn, not blown like glass: the front is a few open arcs, never a circle.
            fall*=smoothstep(.34f,.70f,.5f+.34f*sin(angle+w.at.x*3+i*2.4f+j*1.9f)+.24f*sin(angle*3-i*1.7f+R*.5f));
            float d=(r-R)/wide;           // 0 on the rim, negative behind it
            // Compressed ahead, thin behind: a lens with a hard front.
            float push=d>0 ? exp(-7*d*d) : exp(-1.1f*d*d)*cos(1.9f*d);
            float2 to=0;
            float4 p0=a.clip*float4(q,1), p1=a.clip*float4(q+out*(wide*.95f),1);
            if(p0.w>.05f && p1.w>.05f)to=(p1.xy/p1.w-p0.xy/p0.w)*float2(.5f,-.5f);
            float len=length(to*float2(aspect,1));
            if(len>.15f)to*=.15f/len;
            shift-=to*push*w.form.z*fall*open;
            fringe=max(fringe,abs(push*w.form.z)*fall*open);
            // A rim line that swells and thins round the ring, and a soft skirt behind it.
            // Glass shows by its light: bright where the front turns to it, dark behind.
            shade+=(push*smoothstep(-.9f,.1f,d)*.30f-.26f*exp(-5*(d+.75f)*(d+.75f)))*saturate(abs(w.form.z))*fall*open;
            // A brush line: heavy on one side, thin on the other, broken here and there.
            float beat=.5f+.30f*sin(angle*2+R*.9f+j*2.1f)+.20f*sin(angle*5-R*1.3f+i);
            float line=wide*.075f*max(0.f,beat*1.9f-1.0f);
            float edge=(1-smoothstep(line,line+pixel*1.2f,abs(r-R+line*.8f)))*step(.01f,line);
            float hair=(1-smoothstep(pixel*.6f,pixel*1.8f,abs(r-R+wide*.42f)))*step(.72f,beat)*.6f;
            float skirt=d<0 ? exp(3.5f*d)*.07f*(.4f+.6f*beat) : 0;
            light+=(w.tint.rgb*max(edge*.22f,hair*.35f)+w.tint.rgb*skirt)*(w.tint.w*fall*open);
        }
        // Dust jumps off the floor where the front runs over it.
        if(ground.y<.35f && w.at.y-w.at.w<.3f){
            float R=sqrt(max(0.f,w.at.w*w.at.w-(dome ? w.at.y*w.at.y : 0.f))), rf=length(ground.xz-c.xz), df=(rf-R)/min(wide,.8f);
            if(R>.3f && (dome || abs(n.y)>.5f) && abs(df+.3f)<1.6f){
                float2 g=ground.xz*2.1f; float k=0, m=.55f;
                for(int o=0;o<4;o++){ float2 b=floor(g), f=fract(g); f=f*f*(3-2*f);
                    k+=m*mix(mix(takeHash(b),takeHash(b+float2(1,0)),f.x),mix(takeHash(b+float2(0,1)),takeHash(b+1),f.x),f.y); g=g*2.1f+3.7f; m*=.5f; }
                float dust=smoothstep(.0f,.10f,k*1.1f-.42f-.55f*abs(df+.3f));
                light+=(w.tint.rgb*.13f+.03f)*(dust*saturate(abs(w.form.z)));
            }
        }
    }
    return uv+shift;
}

struct TakeInk { half4 add [[color(0),index(0)]]; half4 keep [[color(0),index(1)]]; };
fragment TakeInk takeScreen(TakeOut in [[stage_in]], texture2d<half> picture [[texture(0)]],
                            depth2d<float> depth [[texture(1)]],
                            constant TakePaint &u [[buffer(0)]], constant TakeAir &air [[buffer(1)]]) {
    constexpr sampler s(filter::linear,address::clamp_to_edge);
    float2 uv=in.uv; float aspect=u.view.x;
    float3 add=0, keep=1;
    if(air.eye.w>0){
        float3 light=0; float fringe=0, shade=0;
        float2 from=takeBend(uv,aspect,air,depth,light,fringe,shade);
        if(fringe>.004f){
            // The colours part a little, most at the rim.
            float2 d=(from-uv)*.03f;
            add=float3(picture.sample(s,from+d,level(0)).r,picture.sample(s,from,level(0)).g,picture.sample(s,from-d,level(0)).b);
            add*=1+shade; keep=0; uv=from;
        }
        add+=light*1.15f;
    }
    if(u.light.w>0){
        // Drops cling to the glass and run. Each is a small lens on the picture.
        float2 g=uv*float2(9*aspect,6);
        float2 id=floor(g); float r=takeHash(id+3);
        float slide=fract(r*7+u.streak.w*(.10f+.35f*r));
        float2 o=fract(g)-float2(.3f+.4f*takeHash(id+9),.12f+.76f*slide);
        o.y*=.72f;
        float rad=.05f+.20f*r*r, d=length(o)/rad;
        if(d<1 && takeHash(id+17)<u.light.w){
            float dome=sqrt(1-d*d);
            float2 bent=uv-o*float2(1/(9*aspect),1/6.f)*(2.2f*dome);
            float3 c=float3(picture.sample(s,bent,level(0)).rgb);
            c+=.55f*smoothstep(.55f,.9f,dot(normalize(float3(o/rad,dome)),normalize(float3(-.4f,-.7f,.5f))));
            float a=1-smoothstep(.86f,1.f,d);
            add=mix(add,c,a); keep*=1-a;
        }
    }
    if(u.tint.w>0){ float3 m=mix(float3(1),u.tint.rgb,u.tint.w); add*=m; keep*=m; }
    if(u.dark.w>0){
        // Two inks. Creatures (alpha 1) go to the dark one and keep only their
        // brightest planes and a cut edge. The rest breaks into planes.
        float2 px=1.6f/float2(picture.get_width(),picture.get_height());
        float4 a=float4(picture.sample(s,uv,level(0)));
        float body=step(.9f,a.a);
        float l=dot(a.rgb,float3(.3f,.55f,.15f));
        float rim=0;
        for(int i=0;i<4;i++){
            float2 o=float2(i==0?px.x:i==1?-px.x:0, i==2?px.y:i==3?-px.y:0)*1.6f;
            rim=max(rim,1-float(picture.sample(s,uv+o,level(0)).a));
        }
        float cut=mix(.20f,.52f,body);
        float v=smoothstep(cut-.02f,cut+.02f,l);
        v=mix(v,1.f,body*smoothstep(.4f,.8f,rim));
        float2 d=(uv-u.origin.xy)*float2(aspect,1);
        float ang=atan2(d.y,d.x)*21, k=takeHash(float2(floor(ang),5));
        float ray=smoothstep(.16f+.5f*k,.2f+.9f*k,length(d))*step(abs(fract(ang)-.5f),.12f+.32f*k);
        v=mix(v,1-v,ray*(1-body));
        float3 c=mix(u.dark.rgb,u.light.rgb,v);
        add=mix(add,c,u.dark.w); keep*=1-u.dark.w;
    }
    if(u.lines.w>0){
        // Wedges from the rim. They thin out to nothing before they reach the subject.
        float2 d=(in.uv-u.origin.xy)*float2(aspect,1);
        float r=length(d), ang=atan2(d.y,d.x), beat=floor(u.streak.w*24);
        float a=0;
        for(int i=0;i<2;i++){
            float n=ang*(34+27*i)*2/M_PI_F, id=floor(n);
            float h=takeHash(float2(id,beat+i*17));
            float inner=.30f+.42f*takeHash(float2(id,beat+5));
            float wide=smoothstep(inner,1.15f,r)*.46f;
            float soft=(34+27*i)*2/M_PI_F*fwidth(r)/max(r,.05f);
            a=max(a,step(.48f,h)*(1-smoothstep(wide,wide+soft,abs(fract(n)-.5f)))*smoothstep(inner,inner+.12f,r));
        }
        a*=u.lines.w;
        add=add*(1-a)+u.lines.rgb*a; keep*=1-a;
    }
    if(u.origin.z>0){
        float2 d=(in.uv-.5f)*float2(1.05f,1.15f);
        float v=1-u.origin.z*smoothstep(.30f,.80f,length(d));
        add*=v; keep*=v;
    }
    if(u.flash.w>0){ add=mix(add,u.flash.rgb,u.flash.w); keep*=1-u.flash.w; }
    if(u.origin.w>0){
        float b=step(u.origin.w,in.uv.y)*step(in.uv.y,1-u.origin.w);
        add*=b; keep*=b;
    }
    TakeInk o;
    o.add=half4(half3(add),1); o.keep=half4(half3(keep),0);
    return o;
}
