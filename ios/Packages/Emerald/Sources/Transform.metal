// The live scene with the cartridge picture still attached. See TransformStage.h.
#define TRANSFORM
#define fieldVertex transformVertex
#define castShadow transformCast
#define shade transformShade
#define shadeShore transformShadeShore
#include "Field.metal"

// Whatever the scene leaves open: sky, cave dark, the void around a room.
fragment half4 transformOpen(Screen in [[stage_in]], constant Transform &x [[buffer(9)]],
                             constant TransformPiece *pieces [[buffer(12)]], TransformPlates plates) {
    float2 ndc = float2(in.uv.x*2-1, 1-in.uv.y*2);
    float4 a = x.inverse*float4(ndc,0,1), b = x.inverse*float4(ndc,1,1);
    float3 p = a.xyz/a.w, ray = b.xyz/b.w-p;
    float t = -p.y/(ray.y == 0 ? 1e-6f : ray.y);
    bool land = t >= 0 && t <= 1.5f;
    TransformCell cell;
    if (land || x.cart.w > 0) {
        cell = transformCell(transformCart(p+ray*(land ? t : .8f),x),in.clip.xy,x,pieces,plates);
    } else {
        cell.raw = transformGlass(in.uv,plates.glass,x.calm.w);
        cell.bloom = cell.light = x.calm.z;
    }
    return half4(half3(mix(cell.raw,x.clear.rgb,cell.bloom)), half(x.clear.a*cell.bloom));
}

struct TransformCardOut {
    float4 clip [[position]];
    float2 px;
    float shade, still;  // how much of the page is left
    int piece [[flat]];
};
// A cutout of cartridge pixels. It lies exactly where the picture drew it, stands
// up on its front edge and turns; its model comes round on the other side.
// A cutout that still lies in the picture lies on top of it, whatever the land under
// it is growing. Once it stands, the world in front may cover it. Not for shadows.
static inline float transformOver(constant float4x4 &clip, float hinge) {
    bool eye = any(float3(clip[0][3],clip[1][3],clip[2][3]) != 0);
    return .3f+(eye ? 3.2f*(1-smoothstep(.15f,1.3f,hinge)) : 0);
}
vertex TransformCardOut transformCard(uint id [[vertex_id]], uint piece [[instance_id]],
                                      constant float4x4 &clip [[buffer(2)]],
                                      constant Transform &x [[buffer(9)]],
                                      constant TransformPiece *pieces [[buffer(12)]]) {
    constant TransformPiece &k = pieces[piece];
    TransformCardOut o;
    o.clip = float4(0,0,-1,1);
    o.piece = piece;
    o.px = 0;
    o.shade = o.still = 1;
    float c = cos(k.turn.y), s = sin(k.turn.y);
    bool pops = transformPops(k,x);
    // The page gives way to its model, which lies folded in the same place in the same colours.
    if (pops) o.still = transformDepth(saturate(k.turn.y/.8f)) < .035f ? 1.f : 0.f;
    if (piece == 0 || k.rect.z <= k.rect.x || (pops ? o.still <= 0 : k.form.z > .5f)) return o;
    float2 corner = float2(id == 1 || id == 2 || id == 4, id == 2 || id == 4 || id == 5);
    o.px = mix(k.rect.xy,k.rect.zw,corner);
    // The face falls out of the light as it turns away.
    o.shade = mix(1.f,.62f+.38f*c,saturate(k.turn.x));
    if (x.cart.w > 0) {
        float2 at = mix(k.place.xy,k.place.zw,corner);
        if (piece < 240) {
            // A platform rolls over its long axis into the arena floor.
            float mid = .5f*(k.place.y+k.place.w), roll = k.turn.x;
            at.x += (at.x-.5f*(k.place.x+k.place.z))*(corner.y < .5f ? -1.f : 1.f)*.12f*sin(roll);
            at.y = mid+(at.y-mid)*cos(roll)+k.turn.z;
            o.shade = .7f+.3f*cos(roll);
            o.clip = float4(at,k.form.y,1);
            return o;
        }
        float middle = .5f*(k.place.x+k.place.z), high = k.place.y-k.place.w;
        // Nearer edge taller, so the turn has depth on a flat screen.
        float side = (corner.x*2-1)*s;
        at.x = middle+(at.x-middle)*c;
        at.y += (corner.y < .5f ? 1.f : -.3f)*.06f*side*high+k.turn.z*high;
        o.clip = float4(at,k.form.y,1);
        return o;
    }
    // What has no model of its own stays part of the ground.
    if (k.place.w == 0) return o;
    if (pops) c = 1, s = 0, o.shade = 1;
    float height = (80+16*(k.place.z-x.cart.y)-o.px.y)/16;
    float middle = pops ? 0 : k.place.x;
    float2 r = float2(x.cart.x+(o.px.x-120)/16-middle, -height*cos(k.turn.x));
    float pivot = pops ? k.place.z : mix(k.place.z,k.place.y,smoothstep(0.f,1.5707963f,k.turn.y));
    float3 p = float3(middle+r.x*c+r.y*s, height*sin(k.turn.x)+k.turn.z, pivot-r.x*s+r.y*c);
    o.clip = clip*float4(p,1);
    o.clip.z -= max(transformOver(clip,k.turn.x),piece >= 239 ? k.tint.x : 0.f)*length(float3(clip[0][2],clip[1][2],clip[2][2]));
    return o;
}
static inline half4 transformPaper(TransformCardOut in, constant Transform &x, TransformPlates t) {
    int2 px = int2(floor(in.px));
    bool inside = all(px >= 0) && all(px < int2(240,160));
    if (in.piece >= 240) {
        half4 c = inside ? t.cast.read(uint2(px)) : 0.h;
        return half4(c.rgb,int(round(c.a*255)) == in.piece-239);
    }
    if (x.cart.w > 0) {
        half4 c = inside ? t.ground.read(uint2(px)) : 0.h;
        return half4(c.rgb,int(round(c.a*255)) == in.piece);
    }
    half4 c = t.board.read(uint2(px+int2(x.board.xy)));
    // A figure standing in front was cut out separately.
    return half4(inside ? t.ground.read(uint2(px)).rgb : c.rgb,int(round(c.a*255)) == in.piece);
}
fragment half4 transformSprite(TransformCardOut in [[stage_in]], constant Transform &x [[buffer(9)]],
                               TransformPlates plates) {
    half4 c = transformPaper(in,x,plates);
    if (c.a < .5h) discard_fragment();
    // What reaches past the picture arrives with the ground around it.
    float spread = transformSpread(in.px,x);
    if (spread < 1) c.rgb = mix(half3(transformGlass(in.clip.xy/x.state.zw,plates.glass,x.calm.w)),c.rgb,half(spread));
    return half4(c.rgb*half(in.shade),half(in.still));
}
fragment void transformSilhouette(TransformCardOut in [[stage_in]], constant Transform &x [[buffer(9)]],
                                  TransformPlates plates) {
    if (in.still < .5f || transformPaper(in,x,plates).a < .5h) discard_fragment();
}
// Text windows never belonged to the ground. They leave first and return last.
fragment half4 transformSign(Screen in [[stage_in]], constant Transform &x [[buffer(9)]],
                             TransformPlates plates) {
    half4 c = plates.sign.sample(transformPixel,(floor(in.uv*float2(240,160))+.5f)/float2(240,160));
    half a = c.a < .5h ? 0.h : half(x.view.z);
    return half4(c.rgb*a,a);
}
// Reduce Motion: the finished cartridge screen, laid over the scene and faded.
fragment half4 transformFade(Screen in [[stage_in]], constant Transform &x [[buffer(9)]],
                             TransformPlates plates) {
    float2 uv = (in.uv-x.rect.xy)/x.rect.zw;
    float a = 1-x.state.x, light = 0;
    if (x.view.w > 0) {
        // Never both at once: a slanting light passes, and the other picture is behind it.
        float way = in.uv.x*.8f+in.uv.y*.2f-(1.3f*x.state.x-.15f);
        a = way > 0 ? 1.f : 0.f;
        light = exp(-180*way*way)*smoothstep(0.f,.1f,x.state.x)*(1-smoothstep(.9f,1.f,x.state.x));
    }
    float3 c = all(uv >= 0 && uv < 1) ? float3(plates.ground.sample(transformPixel,uv).rgb)
                                      : transformGlass(in.uv,plates.glass,0);
    return half4(half3(c*a*(1-light)+light*float3(1,.96,.86)),half(max(a,light)));
}

fragment half4 transformLens(Screen in [[stage_in]], texture2d<half> image [[texture(0)]], texture2d<half> crisp [[texture(1)]],
                    texture2d<half> far [[texture(2)]], texture2d<half> near [[texture(3)]], depth2d<float> depth [[texture(4)]],
                    constant float4 &field [[buffer(0)]],constant float4 &wave [[buffer(1)]], constant float4 *ripple [[buffer(2)]],
                    constant Focus &focus [[buffer(3)]] TRANSFORM_BUFFER) {
    return composite(in,image,crisp,far,near,depth,field,wave,ripple,focus,x.state.y);
}

vertex InkOut transformInkVertex(const device InkVertex *vertices [[buffer(0)]],
                        constant meadow::Frame &f [[buffer(2)]],uint id [[vertex_id]] TRANSFORM_BUFFER) {
    InkVertex v=vertices[id];
    TRANSFORM_INK
    return {f.clip*float4(v.position,1),half4(v.color),v.brush};
}
