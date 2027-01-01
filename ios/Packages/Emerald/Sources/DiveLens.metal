// Underwater views add refraction and the surface above the swimmer. Keep
// those effects local to this title and reuse the ordinary Meadow composite.
#include "MeadowPost.h"
#include "DiveLight.h"

fragment half4 diveLens(Screen in [[stage_in]], texture2d<half> image [[texture(0)]], texture2d<half> crisp [[texture(1)]],
                       texture2d<half> far [[texture(2)]], texture2d<half> near [[texture(3)]], depth2d<float> depth [[texture(4)]],
                       constant float4 &field [[buffer(0)]], constant float4 &wave [[buffer(1)]], constant float4 *ripple [[buffer(2)]],
                       constant Focus &focus [[buffer(3)]]) {
    float aspect = float(image.get_width()) / image.get_height();
    float2 seen = in.uv;
    if (field.z == 0) in.uv = diveSway(seen, aspect, ripple[4]);
    half4 c = composite(in, image, crisp, far, near, depth, field, wave, ripple, focus, 1.f);
    if (field.z == 0) c.rgb = half3(diveCeiling(float3(c.rgb), seen, aspect, ripple[4]));
    return c;
}
