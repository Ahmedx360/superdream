#include <metal_stdlib>
using namespace metal;
// Units: millimetres, x right, y up, z toward the viewer.
struct PV{packed_float3 p;packed_half2 uv;char4 n;uchar4 c;};           // picture: n.w sun, c.a soft shade
struct Page {
  float4x4 clip;
  float4 eye, tilt, life;
};
struct Draw{uint kind,tex,a,b;};
constexpr sampler S(filter::linear,mip_filter::linear,address::clamp_to_edge,max_anisotropy(4));
constexpr sampler S0(filter::linear,address::clamp_to_edge);
static float holo_hash(float n){return fract(sin(n*12.9898f)*43758.5453f);}
static float holo_noise3(float3 p){float3 i=floor(p),f=fract(p);f=f*f*(3-2*f);float n=dot(i,float3(1,57,113));
  return mix(mix(mix(holo_hash(n),holo_hash(n+1),f.x),mix(holo_hash(n+57),holo_hash(n+58),f.x),f.y),mix(mix(holo_hash(n+113),holo_hash(n+114),f.x),mix(holo_hash(n+170),holo_hash(n+171),f.x),f.y),f.z);}
static float3 holo_spectrum(float t){float3 c=saturate(1-pow(abs((t-float3(.76,.50,.24))*float3(3.1,3.3,3.6)),2.f));return c*float3(1,.92,1.1);}
struct PF{float4 pos[[position]];float2 uv;half3 c;half3 n;half2 l;float3 m;};
vertex PF holo_picV(const device PV*v[[buffer(0)]],constant Page&g[[buffer(1)]],constant Draw&d[[buffer(2)]],uint id[[vertex_id]]){
  PV a=v[id];PF o;float3 s=float3(a.p),q=s;if(d.kind==2||d.kind==6||d.kind==5){ // leaves and grass move a little
    float w=(d.kind==6?.05f*saturate(q.y*6):.022f*saturate(q.y*.5f))*g.life.z;s.x+=w*(sin(g.life.x*1.25f+q.x*1.7f+q.z*.8f)+.5f*sin(g.life.x*2.9f+q.z*5+q.y*3));s.z+=w*.6f*sin(g.life.x*1.7f+q.x*2.3f+q.y);}
  o.m = s;
  o.pos = g.clip * float4(s, 1);
  o.uv = float2(half2(a.uv));
  half3 p = half3(a.c.rgb) * (1.h / 160.h);
  o.c = p * p;
  o.n = half3(half4(a.n).xyz);
  o.l = half2(half(max(int(a.n.w), 0)) / 127.h, half(a.c.a) / 255.h);
  return o;
}
static half3 holo_paintOf(PF in,uint kind,texture2d<half> t,thread half&a){
  half4 s=kind==0||(kind>5&&kind!=8)?half4(1):t.sample(S,in.uv);a=s.a;half3 c=in.c*s.rgb;
  if(kind==2)c=in.c*min(s.rgb/max(s.a,.2h),1.h);
  if(kind==3){half g=dot(s.rgb,half3(.32,.55,.13));float2 uv=in.uv;
    if(uv.x<.5&&uv.y>.5){half3 clay=in.c.b>1.4h?half3(.068,.28,.38):half3(.77,.135,.071);c=clay*(.693h+.29h*in.c.g)*(.68h+.66h*g);}
    else if(uv.y>.5)c=mix(half3(.113,.049,.058),half3(.41,.161,.084),smoothstep(.033h,.43h,in.c.g))*(.738h+1.4h*g);
    else if(uv.x<.5)c=half3(1,.873,.64)*in.c*(.71h+.42h*g);else c=mix(half3(.44,.316,.284),s.rgb,.55h)*in.c;}
  if(kind==5)c=in.c*.72h;
  return c;}
fragment half4 holo_picF(PF in [[stage_in]], constant Page &g [[buffer(1)]],
                         constant Draw &d [[buffer(2)]],
                         texture2d<half> t [[texture(0)]],
                         texture2d<half> gl [[texture(1)]]) {
  half a;half3 c=holo_paintOf(in,d.kind,t,a);if(d.kind==2&&a<.45h)discard_fragment();
  half2 l=d.tex==20?gl.sample(S0,in.uv).rg:in.l;
  float3 n = normalize(float3(in.n)), V = normalize(g.eye.xyz - in.m);
  if (dot(n, V) < 0)
    n = -n;
  half3 sky=half3(.34,.40,.62)*half(.62+.38*n.y)*(.25h+.75h*l.y),sun=half3(1.75,1.45,1.05)*half(saturate(dot(n,float3(-.573,.721,.388))*.8f+.2f))*l.x;
  if(d.kind==1||d.kind==6||d.kind==7){sky=half3(.30,.35,.52)*(.3h+.7h*l.y);sun=half3(1.40,1.22,.92)*l.x;}
  if(d.kind==8){float k=saturate(dot(n,float3(-.45,.72,.53))*.6f+.4f);sky=half3(.30,.32,.42)*(.25h+.75h*l.y);sun=half3(1.42,1.36,1.26)*half(k)*l.x;}
  half3 q=c*(sky+sun);
  half edge = half(pow(1.f - saturate(dot(n, V)), 3.f));
  q += half3(.015h, .022h, .045h) * edge;
  return half4(sqrt(saturate(q * 1.2h / (.88h + .34h * q))), 1);
}

// ---- a cartridge, drawn live. Six numbers of the photographer's lights, the same as in the still device.
struct CV{packed_float3 p;packed_float3 n;uint k;};
struct Cart{float4x4 m;float4 plastic;float4 label;float4 a;};           // label: middle y, half width, half height; a: seated, foil, height of the film, glow
struct CF{float4 pos[[position]];float3 w,n,q;half ao;uint k[[flat]];};
vertex CF holo_cartV(const device CV*v[[buffer(0)]],constant Page&g[[buffer(1)]],constant Cart&c[[buffer(2)]],uint id[[vertex_id]]){CV a=v[id];CF o;o.q=float3(a.p);float4 w=c.m*float4(o.q,1);o.w=w.xyz;o.n=(c.m*float4(float3(a.n),0)).xyz;o.pos=g.clip*w;o.ao=half((a.k>>8)&255)/255.h;o.k=a.k&255;return o;}
struct Lamp{float3 c,t,x;float2 s;float3 col;}; // centre, aimed at, size, radiance
constant Lamp lamps[6]={{{-120,230,-120},{0,5,-5},{1,0,0},{65,35},{1,.965,.92}},{{150,120,-170},{0,8,-10},{1,0,0},{15,85},{.90,.90,1}},{{-20,300,150},{0,0,10},{1,0,0},{120,45},{.97,.95,1}},{{0,70,-330},{0,5,20},{1,0,0},{130,30},{.95,.90,1}},{{0,26,170},{0,8,40},{1,0,0},{45,17},{.80,.70,1}},{{230,190,-330},{-30,0,-150},{1,0,0},{40,27},{.46,.18,1}}};
constant float power[6]={1500,1000,1150,260,160,2000};
static float3 holo_foil(float2 mm,constant Page&g,float3 d){
  float a=fract(sin(floor(mm.y*7.f)*127.1f)*43758.5453f);float ph=mm.x*.030f+mm.y*.046f+g.tilt.x*2.1f+g.tilt.y*1.3f+d.x*2.2f+(a-.5f)*.07f;
  float3 c=holo_spectrum(fract(ph))+.55f*holo_spectrum(fract(ph*1.9f+.3f));float glint=.55f+.45f*sin(6.2832f*(ph*.62f+.1f*a));c=mix(float3(dot(c,float3(.33))),c,.72f);return c*glint*(.88f+.24f*a);}
fragment float4 holo_cartF(CF in [[stage_in]], constant Page &g [[buffer(1)]],
                           constant Cart &c [[buffer(2)]],
                           texture2d<half> art [[texture(0)]],
                           texture2d<half> ink [[texture(1)]],
                           texture2d<float> mould [[texture(2)]]) {
  float3 n = normalize(in.n), V = normalize(g.eye.xyz - in.w);
  float3 al=c.plastic.rgb;float rough=.40f,metal=0,pit=1;
  if(in.k==2){rough=.24f;float2 m=in.q.xy-float2(0,c.label.x);float2 u=float2(m.x,-m.y)/(2*c.label.yz)+.5f;al=float3(art.sample(S,u).rgb);half4 k=ink.sample(S,u);
    al=mix(al,.10f+holo_foil(m,g,-V)*.80f,float(k.r)*c.a.y);al=mix(al,float3(.012,.030,.026),smoothstep(.18f,.62f,float(k.g))*c.a.y);}
  else if(in.k==3){al=float3(.7);rough=.2f;metal=1;}else if(in.k==4){al=float3(.95,.68,.30);rough=.2f;metal=1;}else if(in.k==5)al=float3(.02,.16,.08);else if(in.k==6)al=float3(.02);
  else{float gr=holo_noise3(in.q*7.f)-.5f;n=normalize(n+.035f*float3(gr,holo_noise3(in.q*7.f+31)-.5f,0));
    float2 u=float2(in.q.x/30+.5f,.5f-(in.q.y-c.label.w)/6);if(in.q.z>2.6f&&abs(u.x-.5f)<.5f&&abs(u.y-.5f)<.5f){ // the console's name, sunk into the plastic with a soft wall
      float2 e=float2(.07f/30,.07f/6);float x1=mould.sample(S,u+float2(e.x,0)).a,x0=mould.sample(S,u-float2(e.x,0)).a,y1=mould.sample(S,u-float2(0,e.y)).a,y0=mould.sample(S,u+float2(0,e.y)).a,in0=mould.sample(S,u).a;
      float3 lean=(c.m*float4((x1-x0),(y1-y0),0,0)).xyz;n=normalize(n+lean*1.9f);pit=1-.50f*in0;}}
  float ao=float(in.ao)*pit;al*=mix(.62f,1.f,pit);float3 dif=float3(.55,.5,.7)*.035f*ao,spe=0;float3 r=reflect(-V,n);
  for(int i=0;i<6;i++){Lamp l=lamps[i];float3 z=normalize(l.t-l.c);float3 ax=normalize(cross(float3(0,1,0),z)),ay=cross(z,ax);float3 L0=l.col*power[i]*100.f/(3.1416f*4*l.s.x*l.s.y)*.25f*c.a.w; // radiance
    float e=0;for(int j=0;j<4;j++){float3 q=l.c+ax*l.s.x*((j&1)-.5f)+ay*l.s.y*((j>>1)-.5f)-in.w;float q2=dot(q,q);q*=rsqrt(q2);e+=saturate(dot(n,q))*saturate(-dot(z,q))/q2;}
    dif+=L0*e*l.s.x*l.s.y*mix(ao,1.f,.35f)/3.1416f;
    float dn=dot(r,z);float3 near;if(dn<-.02f){float t=dot(l.c-in.w,z)/dn;near=in.w+r*t;}else near=in.w+r*300;float2 k=clamp(float2(dot(near-l.c,ax),dot(near-l.c,ay)),-l.s,l.s);
    float3 q=l.c+ax*k.x+ay*k.y-in.w;float dist=length(q);q/=dist;float3 h=normalize(q+V);float a=rough*rough,nh=saturate(dot(n,h)),nl=saturate(dot(n,q)),nv=saturate(dot(n,V))+.02f;
    float wide=saturate(a+length(l.s)*.5f/dist);float D=a*a/pow(nh*nh*(a*a-1)+1,2.f)/3.1416f*(a*a)/(wide*wide);float G=1/(4*mix(nl,1.f,.5f)*mix(nv,1.f,.5f)+.05f);float F=.04f+.96f*pow(1-saturate(dot(h,V)),5.f);
    float solid=4*l.s.x*l.s.y*saturate(-dot(z,q))/(dist*dist);spe+=L0*mix(float3(F),al,metal)*D*G*nl*solid*ao;}
  float3 o=(al*(1-metal)*dif*(in.k==2?1+.22f*c.a.x:1.f)+spe)*c.a.z;
  return float4(o, 1);
}

#include <metal_stdlib>
using namespace metal;

namespace hand {
enum Surface : uint {
  front,
  back,
  wall,
  screen,
  key,
  lens,
  rearDetail,
  pocket,
  cart,
  cartEdge,
  rib
};

struct Uniforms {
  float4 frame, turn, motion, present;
};

struct Vertex {
  float4 point, normal;
};

struct Pixel {
  float4 clip [[position]];
  float3 world;
  float3 point;
  float3 normal;
  half3 resin;
  uint material [[flat]];
};

constant float focal = 1650.0;
constexpr sampler filtered(coord::normalized, address::clamp_to_edge,
                           filter::linear, mip_filter::linear,
                           max_anisotropy(4));
constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge,
                              filter::linear);

inline float3 orient(float3 p, float4 turn) {
  float z = turn.x * p.z - turn.y * p.x;
  return float3(turn.x * p.x + turn.y * p.z, turn.z * p.y - turn.w * z,
                turn.w * p.y + turn.z * z);
}

inline float2 shift(float4 motion) {
  return float2(260.0 * motion.y, -195.0 * motion.x);
}

inline float bell(float x) { return exp2(-x * x); }

inline float dist(float2 q, float2 halfsize, float radius = 0.0) {
  float2 d = abs(q) - halfsize + radius;
  return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - radius;
}

// Large area lights reflected in the moulded plastic. Soft shoulders around
// the strips keep narrow curved highlights stable even on a small phone.
inline float3 studio(float3 reflected, float3 world, float time) {
  float2 ray = reflected.xy + world.xy * 0.00045;
  float a = ray.x - 0.19 * ray.y;
  float b = ray.y + 0.17 * ray.x;
  float glint = 0.024 * sin(time * 0.51);
  float left = bell((a + 0.68 + glint) * 11.0) + 0.37 * bell((a + 0.54) * 35.0);
  float right =
      bell((a - 0.73 + glint) * 12.0) + 0.52 * bell((a - 0.62) * 36.0);
  float top = bell((b + 0.58) * 13.0) + 0.26 * bell((b + 0.45) * 20.0);
  float bottom = bell((b - 0.77) * 10.0);
  return left * float3(1.0, 0.56, 0.83) + right * float3(0.48, 0.86, 1.0) +
         top * float3(0.91, 0.84, 1.0) + bottom * float3(0.27, 0.17, 0.53);
}

inline float3 side(float3 q, float3 n, float3 view, float3 gleam,
                   float3 artwork, float3 circuit) {
  float z = abs(q.z);
  bool upright = abs(q.x) > 217.0;
  float3 cool = float3(0.46, 0.81, 1.0);
  float3 warm = float3(1.0, 0.55, 0.78);
  float3 tint = mix(warm, cool, saturate(0.48 + (q.x + q.z * 7.5) / 540.0));
  // The edge transmits a slice of the same board and its stiffening webs.
  // The core is darkest directly below the split line between the moulds.
  float3 base = mix(float3(0.17, 0.048, 0.276), float3(0.40, 0.155, 0.62),
                    smoothstep(-340.0, 176.0, -q.y));
  base += float3(0.005, 0.045, 0.076) * smoothstep(-180.0, 180.0, q.x);
  base = mix(base, circuit * float3(0.77, 0.52, 0.92), 0.36);
  float light = saturate(dot(n, normalize(float3(-0.6, -0.72, 0.72))));
  float fresnel = powr(saturate(1.0 - dot(n, view)), 3.0);
  float wash = bell((q.y + 165 - 97 * q.z / 30.0) / 170.0);
  base *= (0.75 + 0.26 * light + 0.18 * wash + 0.24 * bell((z - 17.0) * 0.19));
  base += tint * (0.064 * bell((z - 13.6) * 0.56) + 0.08 * wash);
  base *= 1.0 - 0.74 * (1.0 - smoothstep(1.7, 2.74, z));
  base *= 1.0 - 0.56 * bell((z - 8.9) * 1.20);
  base += float3(0.28, 0.17, 0.33) *
          (bell((z - 3.4) * 2.1) + bell((z - 10.8) * 2.4));
  base += tint * (0.18 + 0.30 * wash) * bell((z - 21.1) * 1.64);
  base += float3(0.29, 0.19, 0.32) * fresnel;
  if (upright) {
    // Small circular ends of the through posts under the outer resin.
    float2 p = float2(z - 15.8, abs(q.y + 4.0) - 272.0);
    float r = length(p);
    float mask = 1.0 - smoothstep(4.2, 5.2, r);
    float3 boss =
        float3(0.21, 0.098, 0.33) + 0.35 * tint * bell((r - 3.35) * 1.9);
    boss += tint * (0.22 * bell(length(p + 0.65) * 0.88));
    base = mix(base, boss, mask);
    float grip = dist(float2(z - 15.7, q.y - 146.0), float2(5.1, 47.2), 4.5);
    base *= 1.0 - 0.30 * smoothstep(-3.0, 0.0, -grip);
  }
  float blend = smoothstep(21.2, 29.4, z);
  base = mix(base, artwork, blend);
  return base +
         gleam * (0.11 + 0.37 * fresnel) * (1.0 - smoothstep(28.0, 30.0, z));
}

inline float3 monitor(float3 rgb, float2 q, float3 gleam, float turn,
                      texture2d<half> display) {
  float2 local = q - float2(17, 63);
  float2 uv = local / float2(432, 288);
  float2 margin = min(local, float2(432, 288) - local);
  float border = min(margin.x, margin.y);
  float3 pixel = float3(display.sample(linearClamp, uv).rgb);
  float edge = clamp(fwidth(border), 0.1, 6.0) * 0.5;
  float shade = 0.13 * bell(margin.x * 0.22) + 0.18 * bell(margin.y * 0.19);
  float3 panel =
      pixel * (1.0 - shade) * (1.0 - turn * 0.15) + gleam * (0.07 * turn);
  float3 spill = (pixel * pixel) * (0.19 * exp2(min(border, 0.0) * 0.30));
  return mix(rgb + spill, panel, smoothstep(-edge, edge, border));
}
} // namespace hand

vertex hand::Pixel handheldVertex(uint id [[vertex_id]],
                                  const device hand::Vertex *mesh [[buffer(0)]],
                                  constant hand::Uniforms &u [[buffer(1)]],
                                  texture2d<half> card [[texture(0)]]) {
  hand::Vertex v = mesh[id];
  hand::Pixel out;
  out.material = uint(v.normal.w);
  float3 p = v.point.xyz;
  p.yz += float2(3.6, -13) * (u.motion.z * v.point.w);
  out.resin = half3(0);
  if (out.material == hand::cartEdge) {
    // Trace from the opaque middle to the transparent border. This keeps
    // even a padded portrait attached to a solid, rounded cartridge edge.
    float2 ray = float2(-p.x / 260.0, (p.y + 243.0) / 176.0);
    float a = 0.0, b = 1.0;
    for (int i = 0; i < 9; ++i) {
      float m = (a + b) * 0.5;
      float2 uv = 0.5 + m * ray;
      if (card.sample(hand::linearClamp, uv, level(0.0)).a >= 0.50h)
        a = m;
      else
        b = m;
    }
    float2 hit = a * ray;
    half4 resin = card.sample(hand::linearClamp, 0.5 + hit * 0.946, level(0.0));
    half4 back = card.sample(hand::linearClamp, float2(0.5, 0.171), level(0.0));
    if (back.a > 0.50h) {
      resin =
          mix(resin, back, p.z > -36.25 || length(ray) < 0.1 ? 1.0h : 0.82h);
    }
    out.resin = resin.a > 0.25h ? resin.rgb : half3(0.12h, 0.095h, 0.16h);
    float bevel = 1.0 - (0.008 * max(0.0, abs(p.z + 42.0) - 4.4));
    p.xy = hit * float2(-260.0, u.present.z) * bevel +
           float2(0, -155.0 - u.present.z * 0.5);
  } else if (out.material == hand::cart) {
    p.y = -155.0 + (p.y + 155.0) * u.present.z / 176.0;
  }
  out.point = p;
  if (out.material == hand::cart || out.material == hand::cartEdge) {
    p.xy += hand::shift(u.motion) * float2(-1, 1);
  }
  // Reverse the end-on projection for each height. Every elevated switch
  // still samples its photographed position at yaw 0, as does the bay at pi.
  p.xy *= 1.0 + (30.0 - max(22.0, abs(p.z))) / hand::focal;
  out.world = hand::orient(p, u.turn);
  out.normal = hand::orient(v.normal.xyz, u.turn);
  float w = 1.0 + (30.0 - out.world.z) / hand::focal;
  out.clip = float4(u.frame.xy * w + u.frame.zw * out.world.xy,
                    0.5 * w - out.world.z / 2200.0, w);
  return out;
}

fragment half4 handheldFragment(hand::Pixel in [[stage_in]],
                                constant hand::Uniforms &u [[buffer(1)]],
                                texture2d<half> front [[texture(0)]],
                                texture2d<half> rear [[texture(1)]],
                                texture2d<half> pocket [[texture(2)]],
                                texture2d<half> pressed [[texture(3)]],
                                texture2d<half> display [[texture(4)]],
                                texture2d<half> card [[texture(5)]]) {
  uint kind = in.material;
  bool back = in.point.z < 0.0;
  float2 q = in.point.xy * float2(back ? -1.0 : 1.0, 1.0) + float2(233, 339);
  float2 uv = q / float2(466, 678);
  float3 view = normalize(float3(0, 0, 30.0 + hand::focal) - in.world);
  float3 n = normalize(in.normal);
  float facing = saturate(dot(n, view));
  float turn = saturate(length(u.turn.yw));
  float3 gleam = hand::studio(reflect(-view, n), in.world, u.motion.w);
  if (kind == hand::rib) {
    float light = saturate(dot(n, normalize(float3(-0.38, -0.8, 0.72))));
    float3 tint =
        in.point.z > 0 ? float3(0.96, 0.55, 0.80) : float3(0.66, 0.63, 1.0);
    float3 plastic =
        float3(0.20, 0.064, 0.32) + tint * (0.26 * light) + gleam * 0.26;
    return half4(half3(plastic), 1);
  }
  if (kind == hand::cartEdge) {
    float z = -in.point.z;
    float seam = hand::bell((z - 41.5) * 1.65);
    float light = saturate(dot(n, normalize(float3(-0.55, -0.59, 0.76))));
    float3 resin = float3(in.resin) * (0.62 + 0.36 * light);
    resin = mix(resin, float3(0.015, 0.007, 0.022), 0.50 * seam);
    resin +=
        float3(0.028, 0.029, 0.044) + gleam * (0.14 + 0.11 * (1.0 - facing));
    if (z < 36.1) {
      float2 halfsize = float2(130, u.present.z * 0.5);
      float2 local = q - float2(233, 184 - halfsize.y);
      float border = hand::dist(local, halfsize * float2(0.72, 0.60), 7.0);
      resin *= 1.0 - 0.32 * hand::bell(border * 0.86);
      resin += 0.055 * hand::bell((border + 1.65) * 1.12);
      resin *= 1.0 - 0.20 * hand::bell((local.y + halfsize.y * 0.74) * 0.66);
    }
    return half4(half3(resin), 1.0h);
  }
  if (kind == hand::cart) {
    float2 st = (q - float2(103, 184 - u.present.z)) / float2(260, u.present.z);
    half4 printed = card.sample(hand::linearClamp, st);
    if (printed.a < 0.015h)
      discard_fragment();
    float3 rgb = float3(printed.rgb);
    float2 address = q + hand::shift(u.motion) - float2(233, 184);
    float notch = smoothstep(60.0, 84.0, abs(address.x)) * 13;
    float lip = hand::dist(address + float2(0, 1.5 + notch * 0.5),
                           float2(133, 27 + notch * 0.5), 6.0);
    rgb *= 1.0 - 0.42 * exp2(-0.20 * max(lip, 0.0));
    rgb += gleam * (turn * float(printed.a) * 0.067);
    return half4(half3(min(rgb, float(printed.a))), printed.a);
  }

  // Match the two photographed heights from the original angled camera.
  // In between them the letter rides on the physical key without doubling.
  float moving =
      !back ? 1.0 - smoothstep(31.0, 41.0, length(q - float2(390, 484))) : 0.0;
  uv.y -= 3.6 * moving * u.motion.z / 678.0;
  half4 plate =
      back ? rear.sample(hand::filtered, uv) : front.sample(hand::filtered, uv);
  float3 rgb = float3(plate.rgb);
  if (kind == hand::wall) {
    float inset = 7.0 + 0.8 * max(0.0, 22.0 - abs(in.point.z));
    float2 guide =
        clamp(q, float2(inset), float2(466, 678) - inset) / float2(466, 678);
    half3 through =
        back ? rear.sample(hand::linearClamp, guide, level(2.6)).rgb
             : front.sample(hand::linearClamp, guide, level(2.6)).rgb;
    return half4(
        half3(hand::side(in.point, n, view, gleam, rgb, float3(through))),
        1.0h);
  }
  if (kind == hand::pocket) {
    float2 st = (q - float2(96, 138)) / float2(274, 80);
    half4 cover = pocket.sample(hand::filtered, st);
    rgb = mix(float3(0.32, 0.09, 0.46), float3(cover.rgb),
              smoothstep(0.25, 0.93, float(cover.a)));
  } else if (back && u.present.y != 0.0) {
    float2 address =
        q - hand::shift(u.motion) - float2(235, 190 - u.present.z * 0.5);
    float d = hand::dist(address, float2(127, u.present.z * 0.5 - 1.0), 7.0);
    rgb *= 1.0 - 0.40 * exp2(-0.155 * max(0.0, d));
  }
  if (!back && u.motion.z > 0) {
    float2 local = q - float2(337, 433);
    local.y += 3.6 * moving * (1.0 - u.motion.z);
    if (all(local >= 1.0) && all(local <= float2(105, 111))) {
      half4 patch = pressed.sample(hand::linearClamp, local / float2(106, 112));
      rgb = mix(rgb, rgb * (1.0 - float(patch.a)) + float3(patch.rgb),
                u.motion.z);
    }
  }
  float depth = abs(in.point.z);
  float fresnel = powr(1.0 - facing, 3.0);
  float flatness = abs(dot(n, hand::orient(float3(0, 0, 1), u.turn)));
  float ao = 1.0 - (1 - flatness) *
                       (0.40 + 0.29 * exp2(-0.22 * max(depth - 30.0, 0.0)));
  float highlight = kind == hand::lens  ? 0.42
                    : kind == hand::key ? 0.24
                                        : 0.102;
  float3 color = rgb * (ao * (1.0 - 0.11 * (1.0 - facing)));
  color += gleam * (highlight + 0.21 * fresnel);
  color += float3(0.14, 0.095, 0.23) * fresnel;
  if (kind == hand::key || kind == hand::lens || kind == hand::pocket ||
      kind == hand::rearDetail) {
    // A photograph has no side view of the key. Shade its actual plunger
    // and bevel instead of stretching the tiny printed rim up the whole wall.
    float3 dye = float3(0.405, 0.151, 0.59);
    if (kind == hand::lens) {
      dye = q.x > 350 ? float3(0.074, 0.55, 0.58) : float3(0.75, 0.105, 0.37);
    }
    if (kind == hand::pocket)
      dye = float3(0.255, 0.075, 0.412);
    if (kind == hand::rearDetail)
      dye = float3(0.22, 0.079, 0.30);
    float l = saturate(dot(n, normalize(float3(-0.68, -0.62, 0.68))));
    float stem = smoothstep(32.0, 46.0, depth);
    float3 skirt = dye * (0.31 + 0.35 * stem + 0.31 * l);
    skirt += float3(0.06, 0.025, 0.10) + gleam * (0.17 + 0.07 * l);
    skirt += 0.067 * hand::bell((depth - 40.5) * 1.8);
    color = mix(color, skirt, 1.0 - smoothstep(0.0, 0.72, flatness));
  }
  color = mix(rgb, color, turn);
  if (kind == hand::screen && u.present.x != 0.0) {
    color = hand::monitor(color, q, gleam, turn, display);
  }
  return half4(half3(color), 1.0h);
}
