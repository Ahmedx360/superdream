// Joins the cartridge picture to the live scene. Transform.metal compiles
// Field.metal a second time with these hooks. The ordinary pipelines never
// see them, so nothing here costs anything once a transformation has ended.
struct Transform {
    float4x4 inverse;  // clip to world, for pixels no geometry covers
    float4x4 project;  // world to picture, battles only
    float4 cart;       // world tile at the picture's centre, artwork slope, battle
    float4 calm;       // land: paint, daylight; surround: arrival, focus
    float4 rect;       // where the finished picture sits on screen
    float4 clear;      // what lies behind the painted scene
    float4 state;      // progress, lens strength, size
    float4 view;       // rise of the land, strength of painted effects, windows, a room
    float4 board;      // picture to board pixels, its side, arrival of the surround
};
// One thing that turns over: a flat cutout first, then its model.
// 0 is the land, 1...238 stand on the map, 239 a stranger, 240...255 are sprites.
struct TransformPiece {
    float4 place;      // middle of the footprint x, z; front edge z; cut out.
                       // In battle: where the cutout sits on screen. A pop-up: scale and offset
                       // of its width on the page; front edge z; cut out
    float4 rect;       // its pixels in the picture
    float4 turn;       // hinge, spin, lift, depth. A pop-up: hinge, how far open, lift
    float4 tint;       // the plain colour of a pop-up's roof
    float4 form;       // height, 1 + paint of a pop-up (screen depth in battle), model showing,
                       // wholly painted. A pop-up: fit to its drawing, 1 + way of the paint, showing, 1 + ground height
};
struct TransformPlates {
    texture2d<half> ground [[texture(8)]];
    texture2d<half> cast [[texture(9)]];
    texture2d<half> sign [[texture(10)]];
    texture2d<half> glass [[texture(11)]];
    texture2d<half> board [[texture(12)]];
    texture2d<short> from [[texture(13)]];
};
constexpr sampler transformPixel(filter::nearest, address::clamp_to_edge);
constexpr sampler transformSoft(filter::linear, mip_filter::linear, address::clamp_to_edge);

// Picture coordinate in cartridge pixels. The artwork draws height as distance
// up the screen, so every point of a slope has one pixel of its own.
static inline float3 transformCart(float3 p, constant Transform &x) {
    if (x.cart.w > 0) {
        float4 q = x.project*float4(p,1);
        return float3((.5f+.5f*q.x/q.w)*240.f*q.w, (.5f-.5f*q.y/q.w)*160.f*q.w, q.w);
    }
    return float3(120+16*(p.x-x.cart.x), 80+16*(p.z-x.cart.z*max(p.y,0.f)-x.cart.y), 1);
}
// The last 3D view, far out of focus. It sharpens as the world arrives, so the
// surround turns into the horizon instead of being covered by it.
static inline float3 transformGlass(float2 uv, texture2d<half> image, float near) {
    float lod = mix(5.8f,2.f,near);
    float2 r = exp2(lod)*.46f/float2(image.get_width(),image.get_height());
    half3 c = image.sample(transformSoft,uv,level(lod)).rgb;
    half3 s = image.sample(transformSoft,uv+r,level(lod)).rgb+image.sample(transformSoft,uv-r,level(lod)).rgb
        +image.sample(transformSoft,uv+float2(r.x,-r.y),level(lod)).rgb
        +image.sample(transformSoft,uv+float2(-r.x,r.y),level(lod)).rgb;
    c = mix(c,s*.25h,.74h);
    return float3(mix(mix(c,half3(.004,.022,.024),.79h),c,half(near)));
}
struct TransformCell { float3 raw; float bloom, light, seam; };
#define ROOM(x) (x.view.w > 0)
#define SPREAD(x) x.board.w
// How far the drawing has arrived. The picture's edge melts first, on both sides of
// where it was, into a ramp that widens and then drifts out past the screen.
static inline float transformSpread(float2 px, constant Transform &x) {
    float t = saturate(SPREAD(x)), away = saturate((t-.12f)/.88f);
    float2 q = abs(px-float2(119.5f,79.5f))-float2(120,80);
    float edge = length(max(q,0.f))+min(max(q.x,q.y),0.f);
    float wide = .01f+250*t*sqrt(t), out = 460*away*away;
    return max(smoothstep(-1.f,1.f,(out-edge)/wide),smoothstep(.45f,1.f,t));
}
// The walls of a room come up out of their own floor, solid, in front of the
// drawing they replace. Only then does the floor itself turn to paint.
static inline float transformSink(constant Transform &x) {
    return 4*(1-smoothstep(.16f,.58f,x.state.x));
}
// Buildings and other big things open like a page of a pop-up book: the drawing stands
// up whole on its front edge, then its depth pushes out behind it.
static inline bool transformPops(constant TransformPiece &k, constant Transform &x) {
    return x.cart.w == 0 && k.form.y > 0;
}
// The land turns from pixels to paint everywhere at once, quietly. Beyond the
// picture the same ground goes on, drawn from the cartridge's own map.
static inline TransformCell transformCell(float3 cart, float2 clip, constant Transform &x,
                                          constant TransformPiece *pieces, TransformPlates t) {
    TransformCell o;
    o.seam = 0;
    float2 px = floor(cart.xy/cart.z);
    bool inside = all(px >= 0) && all(px < float2(240,160));
    float2 at = px+x.board.xy, rim = min(at,x.board.z-1-at);
    float reach = x.board.z > 0 ? smoothstep(0.f,96.f,min(rim.x,rim.y)) : float(inside);
    // A battle has no map. Its plain backdrop simply carries on past the frame.
    if (x.cart.w > 0) reach = 1;
    if (reach <= 0) {
        o.raw = transformGlass(clip/x.state.zw,t.glass,x.calm.w);
        o.bloom = o.light = x.calm.z;
        return o;
    }
    int piece = 0;
    half4 far = 0;
    if (x.cart.w > 0) {
        // Platforms lie on a backdrop that is one colour across.
        uint2 q = uint2(clamp(px,0.f,float2(239,159)));
        half4 here = t.ground.read(q);
        piece = int(round(here.a*255));
        o.raw = float3((!inside || (piece > 0 && pieces[piece].form.w > 0) ? t.board.read(q) : here).rgb);
        o.bloom = x.calm.x;
        o.light = x.calm.y;
        float spread = transformSpread(cart.xy/cart.z,x);
        if (spread < 1) o.raw = mix(transformGlass(clip/x.state.zw,t.glass,x.calm.w),o.raw,spread);
        o.bloom *= spread;
        o.light *= spread;
        return o;
    }
    if (x.board.z > 0) {
        far = t.board.read(uint2(at));
        piece = int(round(far.a*255));
    }
    bool lifted = piece > 0 && pieces[piece].place.w > 0;
    o.raw = float3(inside ? t.ground.read(uint2(px)).rgb : far.rgb);
    if (x.board.z > 0 && (piece == 0 || lifted)) {
        // Crumbs of a drawing that no cutout took go too, as soon as the change is under way.
        int2 open = int2(t.from.read(uint2(at)/16).xy);
        if (any(open != 0)) o.raw = mix(o.raw,float3(t.board.read(uint2(int2(at)+16*open)).rgb),
                                        lifted ? 1.f : smoothstep(0.f,.2f,x.calm.x));
    }
    o.bloom = mix(x.calm.z,x.calm.x,reach);
    o.light = mix(x.calm.z,x.calm.y,reach);
    // Black around a room is absence, not a surface.
    bool empty = all(o.raw < .004f);
    float spread = reach*transformSpread(cart.xy/cart.z,x);
    if (empty && ROOM(x)) o.light = o.bloom;
    if (spread < 1 || empty) {
        float3 glass = transformGlass(clip/x.state.zw,t.glass,x.calm.w);
        // Nothing of the painted world shows before the drawing it belongs to.
        if (reach >= 1) o.bloom *= spread, o.light *= spread;
        if (!inside || !empty) o.raw = empty ? glass : mix(glass,o.raw,spread);
        else o.raw = mix(o.raw,glass,smoothstep(0.f,.2f,x.state.x));
    }
    return o;
}
// Turns a model about the middle of its footprint while it gains its depth.
static inline void transformTurn(thread float3 &p, thread float3 &n, float2 pivot,
                                 constant TransformPiece &k) {
    float c = cos(k.turn.y+3.14159265f), s = sin(k.turn.y+3.14159265f);
    float2x2 spin = float2x2(c,-s,s,c);
    p.xz = pivot+spin*((p.xz-pivot)*float2(1,k.turn.w));
    n.xz = spin*(n.xz/float2(1,max(.2f,k.turn.w)));
    p.y = p.y*k.form.x+k.turn.z;
}

// Below 0 for what is still under the floor.
static inline float transformSlit(float whole, float3 cart, constant Transform &x, constant TransformPiece *pieces) {
    return whole >= 2 && whole < 4-.002f ? -1.f : 1.f;
}
// The part of a point's height that makes it wholly painted.
static inline float transformWhole(float whole) {
    return whole < 2 ? whole : whole < 8 ? smoothstep(0.f,.006f,whole-4) : 1;
}
// How much of a page is still flat, and how deep it stands. It gathers way, runs a little
// past its depth and comes back.
static inline float transformFold(float open) { return cos(1.5707963f*smoothstep(0.f,.78f,open)); }
static inline float transformDepth(float open) {
    float r = open*open-1;
    return max(.02f,1+r*r*(2.9f*r+1.9f));
}
// The model folded flat onto its own drawing, and opened from there. The drawing shows
// depth and height one above the other, so every point knows its place on the page:
// the roof falls back from the top of it while the front stays where it stands.
static inline void transformPop(thread float3 &p, float3 n, thread float3 &cart, constant TransformPiece &k, constant Transform &x) {
    float ground = k.form.w-1, deep = k.place.z-p.z, high = p.y-ground;
    float page = (deep+x.cart.z*high)*k.form.x, wide = p.x*k.place.x+k.place.y;
    cart = float3(120+16*(wide-x.cart.x), 80+16*(k.place.z-page-x.cart.y), 1);
    // The drawing shows what faces its viewer. The far side of a roof has only its colour,
    // else a few rows of pixels would smear across all of it.
    cart.z += 1-smoothstep(-.2f,0.f,n.z/max(length(n),1e-3f));
    // The body goes first. Spires, boards and whatever juts out in front follow late.
    float late = k.turn.w > 1.5f ? 0.f : max(smoothstep(2.4f,4.2f,high),.7f*smoothstep(.1f,.5f,-deep));
    float open = saturate((k.turn.y-.2f*late)/.8f), fold = transformFold(open);
    p.x = mix(p.x,wide,fold);
    high = mix(high,page,fold);
    deep *= transformDepth(open);
    float c = cos(k.turn.x), s = sin(k.turn.x);
    p.y = k.turn.z+high*s-deep*c;
    p.z = k.place.z-high*c-deep*s;
}
// What a pixel of a pop-up still wears of the drawing. Both are solid: the paint takes
// over along an edge that runs from the doorstep outwards, in the drawing's own pixels.
// Sides and backs were never drawn. They have the roof's colour until then.
static inline TransformCell transformWear(float whole, float3 cart, constant Transform &x,
                                          float2 clip, constant TransformPiece *pieces, TransformPlates t) {
    TransformCell o;
    int piece = int(whole)-8;
    constant TransformPiece &k = pieces[piece];
    float2 px = floor(cart.xy), at = px+x.board.xy;
    half4 far = any(at < 0) || any(at >= x.board.z) ? 0.h : t.board.read(uint2(at));
    o.seam = 0;
    if (cart.z > 1.5f) {
        o.raw = k.tint.rgb;
        o.bloom = o.light = smoothstep(0.f,.3f,k.turn.y);
        return o;
    }
    float2 size = max(k.rect.zw-k.rect.xy,1.f), from = float2(.5f*(k.rect.x+k.rect.z),k.rect.w);
    float way = min(1.4f,length((px+.5f-from)*float2(.6f,1.f))/length(size*float2(.3f,1.f)));
    float grain = fract(52.9829189f*fract(dot(px,float2(.06711056f,.00583715f))));
    float edge = (k.form.y-1)*1.5f-.06f-way-.05f*grain;
    bool side = fract(whole) > .5f;
    o.bloom = edge > 0 ? 1.f : side || int(round(far.a*255)) == piece ? 0.f : -1.f;
    o.light = o.bloom;
    if (edge > 0) o.seam = exp(-34*edge)*saturate((2-k.form.y)*8);
    o.raw = side ? k.tint.rgb : float3(all(px >= 0) && all(px < float2(240,160)) ? t.ground.read(uint2(px)).rgb : far.rgb);
    return o;
}
// The land asks the picture, a pop-up its page, and what stands finished asks nobody.
static inline TransformCell transformLook(float whole, float3 cart, float2 clip, constant Transform &x,
                                          constant TransformPiece *pieces, TransformPlates t) {
    if (whole >= 8) return transformWear(whole,cart,x,clip,pieces,t);
    if (whole == 1) {
        TransformCell o;
        o.raw = 0;
        o.seam = 0;
        o.bloom = o.light = 1;
        return o;
    }
    TransformCell o = transformCell(cart,clip,x,pieces,t);
    o.bloom = max(o.bloom,transformWhole(whole));
    return o;
}
#define TRANSFORM_VARYINGS float3 cart; float whole;
#define TRANSFORM_BUFFER , constant Transform &x [[buffer(9)]]
#define TRANSFORM_MESH , constant Transform &x [[buffer(9)]], const device uchar *tags [[buffer(10)]], \
    constant int &tagged [[buffer(11)]], constant TransformPiece *pieces [[buffer(12)]]
#define TRANSFORM_PLATES , constant Transform &x [[buffer(9)]], \
    constant TransformPiece *pieces [[buffer(12)]], TransformPlates plates
#define TRANSFORM_PLACE { \
    int piece = tagged < 0 ? int(tags[id]) : tagged; \
    float3 q = p, worn = transformCart(p,x); \
    bool hidden = false; \
    o.whole = 0; \
    if (piece > 0 && pieces[piece].form.w > 0) { \
        o.whole = pieces[piece].form.w; \
        if (transformPops(pieces[piece],x)) { \
            transformPop(q,n,worn,pieces[piece],x); \
            o.whole = 8.1f+piece+.8f*smoothstep(.8f,.95f,abs(n.x)/max(length(n),1e-3f)); \
            if (pieces[piece].turn.w > 1.5f) o.whole = 1; \
        } else transformTurn(q,n,d.flags.z ? d.pose.xy : pieces[piece].place.xy,pieces[piece]); \
        hidden = pieces[piece].form.z < .5f; \
    } else if (piece == 0 && ROOM(x)) { \
        q.y -= p.y > .02f ? transformSink(x) : 0; \
        o.whole = 4+(p.y > .02f ? clamp(q.y,-1.9f,3.f) : 0.f); \
    } else if (piece == 0 && x.cart.w == 0 && p.y > 0) { \
        /* The land rises along the slope it was drawn with. */ \
        q.y *= max(sin(x.view.x),.004f); \
        q.z -= x.cart.z*p.y*cos(x.view.x); \
        /* No long shadows before there is something standing to cast them. */ \
        if (d.flags.w) q.y *= smoothstep(.42f,.62f,x.state.x); \
    } \
    o.clip = (d.flags.w ? f.sun : f.clip)*float4(q,1); \
    if (piece >= 239 && !d.flags.w && x.cart.w == 0) \
        o.clip.z -= pieces[piece].tint.x*length(float3(f.clip[0][2],f.clip[1][2],f.clip[2][2])); \
    if (hidden) o.clip = float4(0,0,-1,1); \
    o.cart = worn; }
// One shadow map serves everything, so shade gathers in strength as things stand up.
#define TRANSFORM_SUN sun = mix(1.f,sun,x.view.y); light = mix(float3(.91,.91,0),light,x.view.y);
#define TRANSFORM_FOOT foot *= x.view.y;
/* Footprints, wakes and sparks join once there is ground to hold them. */
#define TRANSFORM_INK v.color.a *= x.view.y;
#define TRANSFORM_PIGMENT \
    /* Still under the floor. */ \
    if (transformSlit(in.whole,in.cart,x,pieces) < 0) discard_fragment(); \
    TransformCell cell = transformLook(in.whole,in.cart,in.clip.xy,x,pieces,plates); \
    if (cell.bloom < 0) discard_fragment(); \
    c = mix(cell.raw,c,cell.bloom);
// The edge glows a little, like the last of a screen.
#define TRANSFORM_FINISH c = mix(cell.raw,c,max(cell.bloom,cell.light))+cell.seam*float3(.85f,.72f,.42f);
#define TRANSFORM_NATURE { \
    if (transformSlit(in.whole,in.cart,x,pieces) < 0) discard_fragment(); \
    TransformCell cell = transformLook(in.whole,in.cart,in.clip.xy,x,pieces,plates); \
    if (cell.bloom < 0) discard_fragment(); \
    c = mix(cell.raw,c,cell.bloom)+cell.seam*float3(.85f,.72f,.42f); }
