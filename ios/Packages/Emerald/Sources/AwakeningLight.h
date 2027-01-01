#ifndef AWAKENING_LIGHT_H
#define AWAKENING_LIGHT_H
#ifdef __METAL_VERSION__

// The scales and markings should stay readable even at the brightest
// point of the cry. A narrow back light catches the silhouette, with
// warm or cool bounce on downward-facing planes beside the pool.
static inline float3 fieldLegend(float3 paint, float3 n, float3 toEye,
                                 float sun, float theater, float power) {
  float3 v = normalize(toEye);
  float3 dir = normalize(float3(-.52f, .79f, .44f));
  float wrap = smoothstep(-.32f, .64f, dot(n, dir));
  float rim = pow(saturate(1.f - dot(n, v)), 3.5f);
  float gleam = pow(saturate(dot(n, normalize(v + dir))), 48.f);
  float3 sky = float3(.18f, .28f, .43f);
  float3 warm = float3(1.f, .23f, .022f);
  float3 cool = float3(.09f, .54f, .91f);
  float3 up = theater < 0.f ? sky : (theater > .5f ? cool : warm);
  float3 bounce = up * (.14f + .62f * saturate(-n.y)) * (.74f + .29f * power);
  float3 key = float3(1.25f, 1.07f, .91f) * (.46f + .54f * sun);
  float3 ink = paint * (sky * .66f + key * wrap + bounce);
  ink += gleam * (.12f + .14f * paint);
  ink += (up + .22f) * rim * (.28f + .19f * power);
  return ink;
}

// The summit opens to the sky. Lift the azurite shadows with the green
// return from the coil, and break the penumbra along the mosaic grooves.
static inline float3 pillarLight(float3 c, float3 p, float3 n, float3 eye,
                                 float4 marker, float4 root, float4 head,
                                 float4 pulse, bool actor, bool legend) {
  float3 view = normalize(eye - p);
  float3 light = float3(.16f, 1, .64f);
  float3 solar = float3(1, .84f, .39f);
  float power = head.w;
  float3 front = head.xyz - p;
  float2 offset = p.xz - root.xz;
  float d = length(offset);
  float radial = exp2(-.26f * d * d);
  float bounce = (saturate(dot(n, normalize(front + .0001f))) + .23f) * radial;
  float3 reflected =
      light * (.23f + .86f * power) + solar * (.086f + power * .24f);
  float3 cloud = float3(.55f, .75f, .89f);
  float3 original = mix(c, cloud, smoothstep(16.f, 40.f, distance(eye, p)));
  c *= mix(float3(1), float3(.41f, .54f, .72f), root.w);
  c += reflected * bounce * (.25f + .54f * c) * root.w * (legend ? .24f : 1.f);
  if (actor) {
    float rim = 1.f - saturate(dot(n, view));
    c +=
        rim * rim * reflected * (.58f + power) * root.w * (legend ? .33f : 1.f);
    c += c * root.w * .32f;
  } else if (abs(p.y) < .28f && d < 4.2f) {
    float t = marker.x;
    float gi = stoneGrain(p.xz * 11.85f + sin(p.y * 9.34f));
    float f = sin(d * 21.1f - t * .25f + gi * .77f);
    float beam = smoothstep(.77f, 1.f, f) * gi;
    c += (light + .35f * solar) * beam * power *
         (1.f - smoothstep(1.3f, 4.2f, d));
    c *= 1.f - .46f * exp2(-2.24f * d * d) * root.w;
  }
  float haze = smoothstep(8.f, 27.f, distance(eye, p));
  float3 result = mix(c, cloud, haze);
  return mix(original, result, pulse.x);
}

// Both event meshes share this moving fracture. No crossfade and no
// dependency on matching topology. The shadow pass sees the same boundary.
static inline float orbSplit(float3 p, float seam) {
    float fracture = .054f*sin(12.f*p.x+6.f*p.z)
                   + .03f*sin(34.f*p.z+19.f*p.y-9.f*p.x);
    return p.y + fracture - mix(-.35f, 3.82f, seam);
}

static inline float3 awakeningLight(float3 c, float3 p, float3 n, float3 eye,
                                    float4 marker, float4 orb, float4 head,
                                    float4 pulse, float4 action, bool actor) {
  if (marker.y < 0)
    return pillarLight(c, p, n, eye, marker, orb, head, pulse, actor,
                       action.z == -29.f);
  bool sea = marker.y > .5f;
  float3 dye = sea ? float3(1, .063, .017) : float3(.042, .23, 1);
  float3 hot = sea ? float3(.024, .68, 1) : float3(1, .19, .014);
  float3 view = normalize(eye - p);
  float t = marker.x;
  float3 field = mix(dye, hot, pulse.y);
  float darken = .31f * pulse.x + .23f * orb.w;
  c *= (1.f - darken) + .14f * field * pulse.x;
  float3 v = orb.xyz - p;
  float d = dot(v, v);
  float3 u = head.xyz - p;
  float h = dot(u, u);
  float rim = 1.f - saturate(dot(n, view));
  float angular = .21f + .79f * saturate(dot(n, v) * rsqrt(.0001f + d));
  float cone = .19f + .81f * saturate(dot(n, u) * rsqrt(.0001f + h));
  c += dye * (.13f + c) * orb.w * (2.f * angular / (.48f + d));
  c += hot * (action.z == -29.f ? .053f + .66f * c : .27f + c) * head.w *
       (2.5f * cone / (.84f + h));
  if (actor) {
    c += (.19f * pulse.x + .43f * head.w) * field * rim * rim;
    if (action.w == -29.f) {
      float seam = abs(orbSplit(p, action.x));
      float split = exp2(-seam * 4.4f) + 2.4f * exp2(-seam * 39.f);
      float strength = smoothstep(0.f, .1f, action.x) *
                       (1.f - smoothstep(.86f, 1.f, action.x));
      c += (mix(hot, dye, .42f) + .29f) * strength * split;
      // The dark channels ignite from the inside during the cry.
      float groove =
          sea ? saturate((c.r - c.b) * 3.f)
              : 1.f - smoothstep(.048f, .15f, max(max(c.r, c.b), c.g));
      c += hot * (.057f + .36f * pulse.w) * pulse.y * groove;
      c += (.072f + .35f * head.w) * hot * (1.f - smoothstep(.07f, .9f, p.y));
    }
  } else {
    float r = length(u.xz);
    float reach = (1.f - smoothstep(2.f, 7.f, r)) *
                  (1.f - smoothstep(.21f, 1.3f, abs(p.y)));
    float sweep =
        r * 10.f - t * .21f + .63f * sin(dot(p.xz, float2(2.17f, 3.47f)));
    float line = max(0.f, cos(sweep));
    line *= line;
    line *= line;
    line *= line;
    float gleam = saturate(dot(n, normalize(view + normalize(u + .0001f))));
    c += reach * field * (.23f * line + .064f + .59f * pow(gleam, 27.f)) *
         (pulse.x + head.w);
    c *= 1.f - .56f * pulse.y * exp2(-1.2f * r * r);
  }
    // Integrate only the visible portion of the Orb's shell. A raised
    // arm, spine or ledge can pass cleanly in front of the glowing core.
    if (orb.w>0) {
        float along = dot(v,view);
        float3 closest = v - along*view;
        float r2 = dot(closest,closest);
        float cover = smoothstep(-.085f,.10f,along);
        float radius = .178f*saturate(orb.w);
        float inside = 1.f-smoothstep(radius-.012f,radius+.012f,sqrt(r2));
        float3 g = closest/max(.012f,radius);
        float veins = sin(7*g.x+3*g.y+.09f*t+3*g.z)*cos(5*g.z-.1f*t);
        float gloss = exp2(-21.f*dot(g-float3(-.26,.51,0),g-float3(-.26,.51,0)));
        float3 marble = dye*(.51f+1.72f*dot(g,g)+.58f*veins)+.1f+gloss*2.1f;
        c = mix(c,marble,cover*inside);
        float halo = .35f*exp2(-r2*1.7f)+.86f*exp2(-r2*17.f);
        float flare = exp2(-abs(closest.y)*74.f-2.f*r2);
        c += (dye+.075f)*cover*orb.w*(halo+.65f*flare);
    }
    float mist = smoothstep(16.f-5.f*pulse.x,40.f-13.f*pulse.x,distance(p,eye));
    return mix(c, mix(float3(.55f,.75f,.89f),.15f*field+.022f,pulse.x),mist);
}
#endif
#endif
