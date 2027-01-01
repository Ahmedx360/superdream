import simd

private extension WaterfallSpan {
  var bank: SIMD4<Float> {
    guard bottom > top else { return .zero }
    return SIMD4(Float(left + right) * 0.5, Float(right - left + 1) * 0.5,
                 Float(top), Float(bottom))
  }
}

struct Waterfall {
  typealias V = SIMD3<Float>
  typealias C = SIMD4<Float>

  // Matches the final three float4s of Frame. No contact slots borrowed.
  struct Surface {
    var first = C.zero, second = C.zero, flow = C.zero
    var margin: Float { first.y > 0 || second.y > 0 ? 3.6 : 0 }

    func height(_ p: V2) -> Float {
      func level(_ b: C) -> Float {
        waterfallHeight(p.x, p.y, b.x, b.y, b.z, b.w)
      }
      return level(first) + level(second)
    }
  }

  private(set) var signal = WaterfallState()
  private var plane = Surface()
  private var riding = false
  private var clock: Float = 0
  private var landing: (point: V2, age: Float)?
  private var point: V2 { V2(Float(signal.x), signal.z) }
  private var lane: C {
    let b = plane.first
    return abs(point.x - b.x) < b.y && (b.z...b.w).contains(point.y) ? b : plane.second
  }
  private var climbing: Bool { signal.phase == WaterfallClimb }
  private var falling: Bool { signal.phase == WaterfallDown || signal.phase == WaterfallLip }
  private var calling: Bool { signal.phase == WaterfallCall }
  var transfer: Bool { calling || climbing }

  mutating func sample(_ surf: SurfRide.Signal, map: Int32) {
    var next = WaterfallState()
    guard map >= 0, surf.phase != 5, surf.diveTick == 0,
          fieldWaterfallRead(&next), next.map == map else {
      if plane.margin > 0 { self = Self() }
      return
    }
    if next.map != signal.map { self = Self() }
    riding = surf.phase == 3
    if !riding { next.phase = WaterfallIdle }
    signal = next
    plane.first = next.first.bank
    plane.second = next.second.bank
    clock += 1
    if let splash = landing {
      let age = splash.age + 1
      landing = age < 35 && riding && !transfer ? (splash.point, age) : nil
    }
    // Only crossing onto flat water releases the standing wave.
    if falling && point.y == lane.w { landing = (point, 0) }
  }

  // Replace only the half-pixel cadence of this specific action. This is
  // upstream of the existing follow position, wake trail and mounted pair.
  func tracked(_ actor: FieldActor) -> FieldActor {
    guard (climbing || falling), actor.tx == signal.x else { return actor }
    var result = actor
    result.z = signal.z
    return result
  }

  private var load: Float {
    let t = signal.charge
    return calling ? waterfallEase((t - 0.13) / 0.42) * (1 - waterfallEase((t - 0.71) / 0.29)) : 0
  }

  // Velocity and pitch come from the grade, with a distinct push off the
  // rock sill. The upper pool is already level when control returns.
  private var pull: Float {
    guard climbing || falling else { return 0 }
    let b = lane
    return waterfallEase((point.y - b.z) / 0.96) * waterfallEase((b.w - point.y) / 0.97)
  }

  func surface(quiet: Bool) -> Surface {
    var result = plane
    let energy = quiet ? 0 : max(load, pull)
    result.flow = C(point.x, point.y, quiet ? 0 : clock / 59.7275, energy)
    return result
  }

  // Lift all actors, including generated props, once on the render copy.
  // Reuse the pair selected by SurfRide. Pitch both around the saddle in
  // world space, keeping the fitted fore/aft and vertical offsets intact.
  func stage(_ poses: inout [Int32: Pose]) {
    guard plane.margin > 0 else { return }
    let seat = riding ? poses[255]?.position : nil
    for id in poses.keys {
      guard var actor = poses[id] else { continue }
      let origin = id == SurfRide.mount ? seat ?? actor.position : actor.position
      actor.lift += plane.height(origin)
      poses[id] = actor
    }
    guard var rider = poses[255], var body = poses[SurfRide.mount],
          climbing || falling || calling || landing != nil else { return }
    let grade = (plane.height(point - V2(0, 0.09)) - plane.height(point + V2(0, 0.09))) / 0.18
    let drive = pull
    let t = landing?.age ?? 0
    let settle: Float = landing == nil ? 0 : sin(0.31*t) * exp(-0.115*t) * waterfallEase((35-t)/10)
    let effort = sin(body.phase * 1.6)
    let pitch = atan(grade) * (climbing ? -0.76 : 0.81)
    let angle = drive * (pitch + 0.043 * effort) + 0.134 * load + 0.149 * settle
    let rise = drive * (0.107 + 0.048 * effort) - 0.129 * load - 0.211 * settle
    let axis = V2(sin(rider.yaw), cos(rider.yaw))
    let center = rider.position
    let saddle = rider.lift + 0.64
    let fore = dot(body.position - center, axis)
    let below = body.lift - saddle
    let c = cos(angle), s = sin(angle)
    body.position += axis * (fore * (c - 1) + below * s)
    body.lift = saddle + rise + below * c - fore * s
    rider.position -= axis * (0.64 * s)
    rider.lift = saddle + rise - 0.64 * c
    rider.tilt += angle
    body.tilt += angle
    body.weight = max(body.weight, max(load, drive))
    if calling && signal.partner > 0 {
      // A pulse travels up the mount during the cartridge's show-mon call.
      body.flash = max(body.flash, 0.39 * load)
    }
    poses[255] = rider
    poses[SurfRide.mount] = body
  }

  // Carry the existing projection (including the indoor lens and edge
  // framing). The same transform must move the view origin for lighting.
  // Position controls the track in both directions, even after a restore.
  func camera(clip: inout simd_float4x4, eye: inout C, at p: V2, quiet: Bool) {
    guard plane.margin > 0 else { return }
    let h = plane.height(p)
    var close: Float = 0
    for b in [plane.first, plane.second] where b.y > 0 {
      let reach = waterfallEase((p.y - b.z + 3.8) / 4.3) * waterfallEase((b.w + 4.5 - p.y) / 5)
      close = max(close, reach * waterfallEase((b.y + 3 - abs(p.x - b.x)) / 3))
    }
    let amount = quiet ? 0 : close
    let track = V(0, h + 0.09 * amount, -0.14 * amount)
    let focus = V(p.x, 0.96, p.y - 0.64)
    let origin = V(eye.x, eye.y, eye.z)
    // Lower the boom to expose the mount's flank on the steepest slope.
    // The more overhead cave lens has further to travel than a route lens.
    let arm = origin - focus
    let lower = max(0, atan2(arm.y, arm.z) - 0.59) * amount * 0.74
    let turn = simd_quatf(angle: 0.38 * amount, axis: V(0, 1, 0))
      * simd_quatf(angle: lower, axis: V(1, 0, 0))
    let target = focus + track + turn.act(arm) * (1 - 0.19 * amount)
    // Invert the rigid camera move, leaving the projection untouched.
    var inverse = simd_float4x4(turn.inverse)
    inverse.columns.3 = C(origin - turn.inverse.act(target), 1)
    clip = clip * inverse
    eye = C(target, eye.w)
  }

  func draw(_ ink: inout BattleInk, at p: V2, quiet: Bool) {
    guard plane.margin > 0, !quiet else { return }
    // The incoming vertices are the ordinary, already shore-clipped wake.
    // Bend each old crest at its own position, never at the rider's height.
    for i in ink.vertices.indices {
      let p = ink.vertices[i].position
      ink.vertices[i].position.y += plane.height(V2(p.x, p.z))
    }
    for b in [plane.first, plane.second] where b.y > 0 {
      if abs(p.x - b.x) < b.y + 16 && p.y > b.z - 16 && p.y < b.w + 21 {
        curtain(&ink, bank: b)
      }
    }
    if signal.phase != WaterfallIdle { bow(&ink) }
    if let landing { plunge(&ink, at: landing.point, age: landing.age) }
  }
}

private extension Waterfall {
  func water(_ x: Float, _ z: Float, _ h: Float) -> V {
    V(x, plane.height(V2(x, z)) + h, z)
  }

  func cycle(_ phase: Float) -> Float { phase - floor(phase) }

  // Soft, backlit aerosol. Brush 11 carries a rotating density field, so
  // overlapping wisps can thin and tear without hard rectangular edges.
  func mist(_ ink: inout BattleInk, _ p: V, _ radius: Float, _ alpha: Float, _ age: Float) {
    let dx = V(radius, 0, 0), dy = V(0, 0.68, -0.66) * radius
    let color = C(0.64, 0.92, 1, alpha)
    func corner(_ x: Float, _ y: Float) -> BattleInk.Vertex {
      .init(position: p + x * dx + y * dy, color: color, brush: C(x, y, 11, age))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    ink.vertices.append(contentsOf: [a, b, c, a, c, d])
  }

  // Orient a two-tone fleck along its velocity. Flattening the tail as
  // gravity takes over keeps the descending drops legible against foam.
  func drop(_ ink: inout BattleInk, _ p: V, velocity: V, size: Float, opacity: Float) {
    let u = normalize(velocity + V(0.0001, 0.0001, 0))
    let w = cross(u, V(0, 0.69, 0.72)) * size
    let tip = u * size * (1.16 + min(1.8, length(velocity) * 17))
    let light = C(1, 1, 0.94, opacity)
    let shade = C(0.31, 0.82, 1, opacity * 0.64)
    ink.quad(p - w, p + tip, p + w, p - tip, light, shade)
  }

  func curtain(_ ink: inout BattleInk, bank b: C) {
    let span = b.w - b.z
    let strands = Int(b.y * 14)
    // Narrow ribbons peel off the sill, accelerate and lengthen. Their
    // roots share the high reservoir's exact edge with the painted mesh.
    for i in 0..<strands {
      let seed = Float(i) * 2.39996 + b.x
      let x = b.x - b.y + (Float(i) + 0.5) / 7
      let u = cycle(clock / (42 + 4 * span + 5 * cos(seed)) + seed)
      let width = (0.033 + 0.019 * cos(seed * 3.4)) * sin(.pi * u)
      let edge = waterfallEase((abs(x - b.x) - b.y + 0.63) / 0.6)
      let alpha = (0.46 + 0.19 * sin(seed)) * sin(.pi * u)
      var left = V.zero, right = V.zero
      for j in 0...5 {
        let f = Float(j) / 5
        let a = max(0, u - (1 - f) * (0.087 + 0.043 * sin(seed)))
        let r = a * (0.39 + 0.61 * a)
        let z = b.z + 0.28 + r * (span - 0.51)
        let drift = sin(4.2 * r + seed) * 0.079 + 0.026 * sin(13 * r + seed)
        let roll = 0.142 + 0.029 * cos(17 * r + seed) + 0.68 * edge * sin(.pi * r)
        let p = water(x + drift, z, roll)
        let w = V(width * sin(.pi * f), 0.006, 0)
        if j > 0 {
          let a = C(0.28, 0.83, 1, alpha * 0.52)
          let c = C(0.94, 1, 1, alpha)
          ink.quad(left, p - w, p + w, right, a, c)
        }
        left = p - w
        right = p + w
      }
      // Separate cycles keep the mist drifting after a crest has broken.
      let age = cycle(clock / (29 + 7 * cos(seed)) + seed * 0.69)
      let q = V2(x + 0.16 * sin(seed) * age, b.w - 0.5 + age * (0.61 + 0.32 * cos(seed)))
      let h = 0.126 + 0.5 * age + 0.17 * sin(seed + 3 * age)
      if i % 2 == 0 {
        mist(&ink, water(q.x, q.y, h), 0.28 + 0.56 * age, 0.31 * sin(.pi * age), seed + age)
      }
      let k = cycle(clock / (16 + 4 * sin(3 * seed)) + seed * 2.15)
      let arc = 1.63 + 0.63 * sin(seed)
      let pos = water(x + k * 0.2 * sin(seed), b.w - 0.56 + k * 0.69, 0.121 + arc*k*(1-k))
      let v = V(0.017 * sin(seed), (1 - 2*k) * arc * 0.059, 0.042)
      drop(&ink, pos, velocity: v, size: 0.039 + 0.016 * cos(seed), opacity: sin(.pi * k))
      // Short arcs spread across the foot, then curl away from the jets.
      // Keep the backwash low so the silhouette stays clear at approach.
      let w = cycle(clock / (28 + 5 * cos(seed)) + seed)
      let r = 0.14 + 0.45 * w
      let sweep = seed + 1.16 * w
      let root = V2(x, b.w - 0.37 + 0.53 * w)
      for j in 0..<4 {
        let a = sweep + Float(j) * 0.31
        let edge = root + V2(cos(a), sin(a) * 0.63) * r
        if abs(edge.x - b.x) > b.y - 0.07 { continue }
        let q = water(edge.x, edge.y, 0.121 + 0.067 * (1 - w))
        let along = V(-sin(a), 0.013, cos(a) * 0.63) * (r * 0.15)
        let across = V(cos(a), 0.49, sin(a)) * (0.031 + 0.018 * sin(a + seed))
        let fade = sin(w * .pi) * (j == 0 || j == 3 ? 0.42 : 0.85)
        ink.quad(q - along, q + across, q + along, q - across,
                 C(0.94, 1, 1, fade), C(0.34, 0.93, 1, 0.26 * fade))
      }
    }
  }

  // At rest, swept foam marks the collision directly in front of the
  // trainer. Only BPEE's printer actually asks whether to use the HM.
  // When the partner is called, this pair of eddies closes under its nose.
  func bow(_ ink: inout BattleInk) {
    let asking = signal.phase == WaterfallApproach || signal.phase == WaterfallPrompt
    let strength = asking ? 0.37 : max(load, pull)
    guard strength > 0 else { return }
    let sign: Float = falling ? 1 : -1
    for side: Float in [-1, 1] {
      var last = V.zero, inner = V.zero
      for i in 0...16 {
        let f = Float(i) / 16
        let curl = sin(.pi * f)
        let wake = sin(13 * f + 0.22 * clock + side)
        let dx = 0.09 + 0.83 * f + 0.051 * wake
        let z = point.y + sign * (0.61 - (asking ? 0.32 : 1.04) * f * f)
        let y = 0.126 + strength * curl * (0.24 + 0.067 * wake)
        let crest = water(point.x + side * dx, z, y)
        let root = crest - V(side * 0.098, 0.16, sign * 0.073) * curl
        if i > 0 {
          let a = strength * curl
          ink.quad(inner, root, crest, last, C(0.07, 0.63, 0.96, a*0.39), C(0.9, 1, 1, a))
        }
        last = crest
        inner = root
      }
      if asking { continue }
      // Reconstruct the release point in tile space. The wake peels away
      // behind the accelerating rider instead of sticking to the saddle.
      for i in 0..<16 {
        let seed = Float(i) * 2.4 + side
        let life = 12 + 6 * cos(2.8 * seed)
        let age = cycle(clock / life + seed)
        let speed: Float = falling ? 1 / 6 : climbing ? 1 / 31 : 0
        let distance = min(abs(point.y - (falling ? lane.z : lane.w)), age * life * speed)
        let z = point.y + sign * (0.39 - distance) + age * 0.4
        let x = point.x + side * (0.27 + age * (0.59 + 0.3 * cos(seed)))
        let jump = strength * (1.91 + 1.06 * sin(seed))
        let p = water(x, z, 0.19 + jump * age * (1 - age))
        let v = V(side * 0.05, jump * (1 - 2 * age) / life, 0.027)
        let a = sin(.pi * age) * strength
        if i % 5 == 0 { mist(&ink, p, 0.21 + age * 0.29, 0.31 * a, age + seed) }
        drop(&ink, p, velocity: v, size: 0.042 + 0.017 * cos(seed), opacity: a)
      }
    }
  }

  // On re-entry a split pressure ring runs out ahead of the rider. Its
  // origin is fixed in the pool even if the player steers away immediately.
  func plunge(_ ink: inout BattleInk, at p: V2, age: Float) {
    let t = age / 35
    let bank = plane.first.w == p.y ? plane.first : plane.second
    for i in 0..<40 {
      let a = Float(i) * (.pi / 20)
      let dir = V(sin(a), 0, cos(a)), lateral = V(dir.z, 0, -dir.x)
      let radius = 0.35 + 1.44 * (1 - (1-t)*(1-t)) + 0.076 * sin(6*a + t*10)
      let q = p + V2(dir.x, dir.z) * radius
      guard abs(q.x - bank.x) < bank.y - 0.07 else { continue }
      let crest = water(q.x, q.y, 0.11 + 0.053 * cos(a * 7 + 9*t))
      let width = lateral * (0.075 * radius)
      let root = crest - dir * (0.21 * (1 - t)) - V(0, 0.041, 0)
      let opacity = (1-t) * (1-t) * waterfallEase(age / 3)
      ink.quad(crest - width, crest + width, root + width, root - width,
               C(0.89, 1, 1, opacity), C(0.12, 0.76, 0.94, 0.13 * opacity))
      let k = age / (18 + 7 * cos(9*a))
      if k >= 1 { continue }
      let r = 0.25 + k * (0.86 + 0.38 * cos(a*13))
      let arc = 2.53 + 1.24 * sin(a*7)
      let pos = water(p.x + dir.x*r, p.y + dir.z*r, 0.12 + arc*k*(1-k))
      let v = dir * 0.052 + V(0, arc * (1-2*k) * 0.049, 0)
      if i % 4 == 0 { mist(&ink, pos, 0.29 + k*0.44, 0.42 * sin(.pi*k), a+k) }
      drop(&ink, pos, velocity: v, size: 0.051 * (1 - 0.58*k), opacity: sin(.pi*k))
    }
  }
}
