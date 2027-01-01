#pragma once
#include <metal_stdlib>
using namespace metal;

// Fixed-size, optional surface artwork. The same block is bound for ordinary
// rendering and for the view turning into the cartridge. See Markings.swift.
namespace marks {
struct Coat {
  float4 base, spot, normal, stripe, limits, start, pigment, box, stroke, print;
};
struct Inlay {
  float4 fill, rim, positive, negative;
};
struct Marquetry {
  float4 edge, rings, trim, pin;
};
struct Sheet {
  Coat coats[3];
  Inlay canopy, turbine;
  Marquetry balance;
  float4 vertices[8]; // xy position, z count in the first row
};
static_assert(sizeof(Sheet) == 50 * 16, "Marking layout mismatch");
} // namespace marks
