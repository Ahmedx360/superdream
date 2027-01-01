#pragma once
#include <metal_stdlib>
using namespace metal;

struct Screen {float4 clip [[position]];float2 uv;};

// Depth of field. Distances run along the ground, from everything in play
// towards the horizon, so tall things beside the hero stay as sharp as they are.
struct Focus {
    float4x4 back;  // picture to world
    float4 axis;    // level view direction, nearest and farthest subject along it
    float4 range;   // softening starts, is complete, share of the foreground, depth of the subject
    float4 lens;    // blur radius in points of the half picture, 1 when in use,
                    // fade, log2 of activity square width
};

half4 composite(Screen in, texture2d<half> image, texture2d<half> crisp,
                texture2d<half> far, texture2d<half> near, depth2d<float> depth,
                constant float4 &field, constant float4 &wave, constant float4 *ripple,
                constant Focus &focus, float edgeScale);
