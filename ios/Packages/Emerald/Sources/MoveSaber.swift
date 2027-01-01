import simd

// Swords Dance draws six blades out of the turf, winds them into a ring,
// rings them together overhead and opens them behind the dancer.
// False Swipe makes one honest cut, then stops a second one short.
private struct Saber {
  let age, h, side, arrival: Float
  let missed: Bool

  init(_ beat: BattleBeat) {
    age = beat.status ? beat.age * (215 / beat.statusDuration) : beat.performanceAge
    side = beat.side
    missed = beat.missed
    h = missed || beat.status ? -1 : beat.impact
    let loaded = smooth(age, 60, 122) * (1 - smooth(age, 214, 248))
    arrival = 5 + (4 * (1 - loaded)).rounded()
  }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: h) }
  var strike: Float { h - arrival }
  var rush: Float { smooth(h, 0, arrival) }
  var unwind: Float { 1 - smooth(age, 214, 252) }
  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float { MoveSculpt.arc(t, a, b) }

  static let clash: Float = 131

  // Bow to the blades, turn once inside the ring on two light steps, leap
  // for the clash and land square with the fan open behind.
  var dance: Pose {
    let t = age
    let bow = clock.envelope(.announce, 5, 27, 34, 54)
    let turn = smooth(t, 50, 118)
    let steps = arc(t, 52, 74) + arc(t, 74, 96)
    let sink = clock.envelope(.announce, 104, 117, 119, 127)
    let leap = arc(t, 119, 145)
    let land = clock.envelope(.announce, 142, 147, 149, 160)
    let proud = clock.envelope(.announce, 146, 160, 172, 194)
    let nod = clock.envelope(.announce, 188, 196, 198, 210)
    var p = Pose(position: .zero, yaw: 0)
    p.yaw = side * (2 * .pi * turn + 0.18 * bow - 0.16 * proud)
    p.position.x = side * 0.10 * sin(2 * .pi * turn)
    p.position.y = 0.05 * proud - 0.05 * bow
    p.tilt = 0.24 * bow - 0.07 * steps + 0.15 * sink - 0.20 * leap + 0.10 * land - 0.10 * proud + 0.08 * nod
    p.action.x = 0.14 * bow + 0.25 * sink - 0.11 * leap + 0.24 * land + 0.09 * nod
    p.action.y = 0.5 * steps + leap + 0.85 * proud
    p.action.z = side * 0.09 * sin(4 * .pi * turn)
    p.lift = max(MoveSculpt.footing(p), 0.10 * steps + 0.38 * leap)
    p.flash = 0.36 * smooth(t, Self.clash - 1, Self.clash + 2) * (1 - smooth(t, Self.clash + 5, Self.clash + 27))
    return p
  }

  func swipe() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if missed {
      let pass = smooth(age, 63, 92)
      p.position.y = 1.35 * pass - 0.10 * arc(age, 20, 62)
      p.yaw = side * (-0.36 * smooth(age, 20, 58) + 0.95 * pass)
      p.tilt = 0.14 * arc(age, 18, 64) + 0.11 * arc(age, 63, 98)
      p.action.y = 0.8 * pass
      p.lift = max(MoveSculpt.footing(p), 0.17 * arc(age, 63, 92))
      return p
    }
    let draw = clock.envelope(.announce, 10, 46, 88, 112) * (1 - rush)
    let run = smooth(age, 96, 142) * unwind * (1 - rush)
    let step = arc(age, 96, 119) + 0.7 * arc(age, 119, 142)
    let home = smooth(h, arrival + 21, 36)
    let drive = rush * (1 - home)
    let cut = smooth(strike, -2, 2)
    let raise = smooth(strike, 4, 10) * (1 - home)
    let stop = smooth(strike, 11, 13) * (1 - smooth(strike, 20, 25))
    let quiver = stop * sin(2.3 * h) * (1 - smooth(strike, 13, 20))
    p.position.y = -0.09 * draw + 0.42 * run + 0.98 * drive + 0.05 * stop
    p.position.x = side * (0.10 * run + 0.14 * drive)
    p.yaw = side * (-0.34 * draw - 0.42 * run + 0.62 * cut * (1 - raise) * (1 - home) - 0.12 * raise + 0.014 * quiver)
    p.tilt = 0.09 * draw - 0.07 * step * (1 - rush) + 0.17 * cut * (1 - raise) * (1 - home) - 0.13 * raise + 0.15 * stop
    p.action.x = 0.13 * draw + 0.12 * cut * (1 - smooth(strike, 3, 8)) + 0.10 * stop
    p.action.y = 0.35 * run + 0.9 * drive
    p.action.z = side * (0.08 * run - 0.13 * cut * (1 - raise) * (1 - home))
    p.lift = 0.11 * step * (1 - rush) + 0.14 * arc(h, 0, arrival) + 0.15 * arc(h, arrival + 21, 36)
    p.lift = max(MoveSculpt.footing(p), p.lift)
    return p
  }

  // The real cut only rocks the target. It ducks from the feint, waits,
  // then straightens up unhurt. False Swipe always leaves it standing.
  func spared() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard h >= 0 else { return p }
    let jolt = smooth(strike, 0, 1.5) * (1 - smooth(strike, 3, 11))
    let slide = smooth(strike, 0, 6) * (1 - smooth(h, 26, 36))
    let duck = smooth(strike, 8, 12) * (1 - smooth(strike, 20, 25))
    let relief = arc(h, arrival + 21, arrival + 28)
    p.position.y = -0.19 * slide - 0.05 * duck
    p.yaw = side * (0.24 * jolt - 0.10 * duck)
    p.tilt = -0.21 * jolt + 0.13 * duck - 0.08 * relief
    p.action.x = 0.19 * jolt + 0.35 * duck
    p.action.z = side * (0.13 * jolt + 0.03 * duck * sin(1.9 * h))
    p.lift = max(MoveSculpt.footing(p), 0.10 * arc(strike, 0, 9) + 0.12 * relief)
    p.flash = 0.42 * jolt
    return p
  }
}

extension BattleBeat {
  func poseSaber(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let q: Pose
    switch move.rawValue {
    case "swords dance":
      guard casting && !missed else { return true }
      q = Saber(self).dance
    case "false swipe":
      if missed && !casting { return true }
      q = casting ? Saber(self).swipe() : Saber(self).spared()
      if !casting && knockout && impact >= 0 {
        // The cartridge never reports this, but don't strand a fainted actor.
        p.flash += smooth(impact, 32, 61)
        p.scale *= 1 - smooth(impact, 50, 78)
      }
    default: return false
    }
    p.position += forward * q.position.y + V2(0.6, 0.8) * (side * q.position.x)
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

private struct Blade {
  typealias V = SIMD3<Float>
  var hilt, dir, wide: V
  var size: Float = 1
  static let length: Float = 0.98
  var tip: V { hilt + dir * (Self.length * size) }
  static func mix(_ a: Blade, _ b: Blade, _ u: Float) -> Blade {
    Blade(hilt: a.hilt + (b.hilt - a.hilt) * u, dir: turn(a.dir, b.dir, u),
      wide: turn(a.wide, b.wide, u), size: a.size + (b.size - a.size) * u)
  }
  private static func turn(_ a: V, _ b: V, _ u: Float) -> V {
    let m = a + (b - a) * u
    return length_squared(m) > 0.0001 ? normalize(m) : a
  }
}

extension BattleInk {
  mutating func drawSaber(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "swords dance":
      guard !beat.missed else { return true }
      swordsDance(Saber(beat), root, target, view, right, axis)
    case "false swipe":
      guard !beat.missed else { return true }
      falseSwipe(Saber(beat), beat, root, target, view, right, vertical, axis)
    default: return false
    }
    return true
  }

  // Ground steel with a hollow ridge, a swept gold guard, a wound grip and
  // a jewel. The two bevels catch the sun separately as the sword turns.
  private func forge(_ s: inout MoveSculpt, _ b: Blade, _ power: Float, _ heat: Float, _ jewel: V) {
    guard power > 0.02 else { return }
    let k = b.size
    let flat = b.wide - b.dir * dot(b.wide, b.dir)
    guard length_squared(flat) > 1e-6 else { return }
    let wide = normalize(flat)
    let warm = V(1, 0.60, 0.22) * heat
    let steel = MoveSculpt.Skin(V(0.075, 0.115, 0.22) + warm * 0.3, V(0.70, 0.83, 0.97) + warm * 0.4,
      V(0.42, 0.72, 1), 0.95, power)
    let gold = MoveSculpt.Skin(V(0.30, 0.105, 0.010), V(1, 0.58, 0.115), V(1, 0.7, 0.2), 0.7, power)
    let leather = MoveSculpt.Skin(V(0.035, 0.012, 0.030), V(0.20, 0.055, 0.115), V(0.3, 0.1, 0.2), 0.1, power)
    let gem = MoveSculpt.Skin(jewel * 0.25, jewel, V(1, 0.9, 0.8), 1, power)
    let up = b.dir, long = Blade.length * k
    s.loft((0...10).map { b.hilt + up * (long * (0.02 + 0.98 * Float($0) / 10)) }, wide, 4, steel, hard: true) { f in
      let waist = 0.070 - 0.010 * f
      let point = powf(min(1, (1 - f) / 0.26), 0.8)
      return V2(waist * point, 0.021 * (0.35 + 0.65 * point)) * k
    }
    s.loft((0...8).map { j in
      let x = Float(j) / 4 - 1
      return b.hilt + wide * (0.205 * x * k) + up * (0.055 * x * x * k)
    }, up, 6, gold) { f in
      let x = abs(2 * f - 1)
      return V2(0.034 - 0.010 * x + 0.016 * smooth(x, 0.78, 1), 0.030 - 0.010 * x) * k
    }
    s.loft((0...5).map { b.hilt - up * ((0.02 + 0.035 * Float($0)) * k) }, wide, 6, leather) { f in
      V2(repeating: (0.024 + 0.004 * cos(f * 18)) * k)
    }
    s.ball(b.hilt - up * (0.222 * k), wide * (0.038 * k), up * (0.038 * k), cross(wide, up) * (0.038 * k), gold, 8, 6)
    let face = cross(wide, up) * (dot(cross(wide, up), s.view) < 0 ? -1 : 1)
    s.ball(b.hilt + up * (0.012 * k) + face * (0.026 * k), wide * (0.032 * k), up * (0.032 * k), face * (0.020 * k), gem, 8, 6)
  }

  // Follow the actual sweep of the cutting edge.
  private mutating func sweep(_ from: Float, _ to: Float, _ power: Float, _ tint: V, _ at: (Float) -> Blade) {
    guard power > 0.01, to - from > 0.05 else { return }
    var last = at(from)
    let count = 14
    for i in 1...count {
      let f = Float(i) / Float(count)
      let next = at(from + (to - from) * f)
      let a = last.hilt + last.dir * (0.42 * last.size), b = next.hilt + next.dir * (0.42 * next.size)
      let g = Float(i - 1) / Float(count)
      let p = Vertex(position: a, color: C(tint, 0)), q = Vertex(position: b, color: C(tint, 0))
      let r = Vertex(position: next.tip, color: C(tint + (V(1, 1, 1) - tint) * f, 0.74 * power * f * f))
      let s = Vertex(position: last.tip, color: C(tint + (V(1, 1, 1) - tint) * g, 0.74 * power * g * g))
      vertices.append(contentsOf: [p, q, r, r, s, p])
      last = next
    }
    let edge = (0...count).map { at(from + (to - from) * Float($0) / Float(count)) }
    strip(edge.map { $0.tip - $0.dir * 0.03 }, edge.indices.map { edge[$0].dir * (0.075 * power * Float($0) / Float(count)) },
      C(tint, power), 1)
  }

  private mutating func glint(_ p: V, _ right: V, _ vertical: V, _ size: Float, _ power: Float, _ tint: V) {
    guard power > 0.01 else { return }
    for (d, w, l) in [(right, vertical, Float(1)), (vertical, right, 0.8),
      (normalize(right + vertical), normalize(right - vertical), 0.42),
      (normalize(right - vertical), normalize(right + vertical), 0.42)] {
      let reach = d * (size * l * power)
      strip([p - reach, p - reach * 0.12, p + reach * 0.12, p + reach],
        [.zero, w * (0.085 * size), w * (0.085 * size), .zero], C(tint, power), 1)
    }
  }

  private mutating func swordsDance(
    _ c: Saber, _ root: V, _ target: V, _ view: V, _ right: V, _ axis: V
  ) {
    let t = c.age
    guard t > 6, t < 212 else { return }
    let up = V(0, 1, 0), near = V(0.6, 0, 0.8)
    let p = c.dance
    let floor = root - up * (p.lift + 0.012) - axis * p.position.y - near * (c.side * p.position.x)
    // The supplied view starts at the opponent. Face the dancer instead.
    let look = normalize(target + view * 5.2 - (floor + up * 0.9))
    let across = normalize(cross(up, look)), tall = cross(look, across)
    let cyan = V(0.17, 0.62, 1), amber = V(1, 0.46, 0.06)
    let ring = smooth(t, 48, 116)
    let wind = smooth(t, 44, 78) * (1 - smooth(t, 116, 132))
    let clang = t - Saber.clash
    if clang >= 0 {
      illuminate(Impact(source: C(floor + up * 1.98, clang + 1), impulse: C(0, 1, 0, 1.05), tint: C(1, 0.62, 0.18, 1)))
    } else {
      illuminate(Impact(tint: C(0.32, 0.70, 1, 1)))
    }
    let turn = 0.35 + 4.5 * .pi * ring * ring * (1.5 - 0.5 * ring) + 0.004 * t
    let lead = axis * cos(turn) + near * sin(turn)
    let wash = smooth(clang, 0, 22) * (clang >= 0 ? 1 : 0)
    bend(cross(up, lead), C(floor + lead * 0.8, 0.72 * wind), C(floor - lead * 0.8, 0.72 * wind),
      C(floor + up * 0.1, clang >= 0 ? 0.8 * sin(.pi * min(1, wash + 0.03)) : 0))

    func blade(_ i: Int, _ t: Float) -> Blade {
      let k = Float(i), slot = k * .pi / 3
      let ring = smooth(t, 48, 116)
      let spin = slot + 0.35 + 4.5 * .pi * ring * ring * (1.5 - 0.5 * ring) + 0.004 * t
      let out = axis * cos(spin) + near * sin(spin)
      let along = cross(up, out)
      let rise = smooth(t, 10 + 5 * k, 32 + 5 * k)
      let speed = smooth(t, 50, 88) * (1 - smooth(t, 112, 126))
      let bob = 0.05 * sin(0.105 * t + 1.05 * k)
      // Point first out of the ground, leaning into the turn as it gathers.
      let circle = Blade(hilt: floor + out * (0.94 - 0.07 * speed) + up * (-0.86 + 1.18 * rise + bob * rise + 0.18 * speed),
        dir: normalize(up + along * (-0.72 * speed) + out * (0.24 * speed)), wide: along)
      // All six points meet above the crown.
      let meet = floor + up * 2.00
      let crownHilt = floor + out * 0.72 + up * 1.33
      let crown = Blade(hilt: crownHilt, dir: normalize(meet - crownHilt), wide: along, size: 1)
      let u = smooth(t, 112, Saber.clash)
      var b = Blade.mix(circle, crown, u * u)
      // Rebound into an even fan. Keep it upright to the lens.
      let open = smooth(t, Saber.clash + 3, Saber.clash + 23)
      if open > 0 {
        let a = (k + 0.5) * .pi / 3 + 0.35 * (1 - open) + 0.0042 * (t - 150)
        let ray = across * cos(a) + tall * sin(a)
        let fan = Blade(hilt: floor + up * 0.98 - look * 0.42 + ray * (0.40 + 0.09 * sin(.pi * open)),
          dir: ray, wide: across * -sin(a) + tall * cos(a), size: 0.86)
        b = Blade.mix(b, fan, open)
      }
      let away = smooth(t, 176 + 1.5 * k, 198 + 1.5 * k)
      b.hilt += b.dir * (0.45 * away * away)
      return b
    }

    var shape = MoveSculpt(look)
    let dirt = MoveSculpt.Skin(V(0.040, 0.020, 0.008), V(0.19, 0.105, 0.036), V(0.08, 0.10, 0.02))
    for i in 0..<6 {
      let k = Float(i)
      let fade = smooth(t, 9 + 5 * k, 14 + 5 * k) * (1 - smooth(t, 182 + 1.5 * k, 200 + 1.5 * k))
      let heat = clang >= 0 ? 0.8 * (1 - smooth(clang, 0, 26)) : 0.25 * wind
      let b = blade(i, t)
      forge(&shape, b, fade, heat, i.isMultiple(of: 2) ? V(0.95, 0.045, 0.10) : V(0.05, 0.38, 1))
      // A few crumbs of earth fall away as each point breaks the turf.
      for j in 0..<6 {
        let n = Float(j) + 6 * k, u = (t - 13 - 5 * k - Float(j % 3)) / 23
        guard u > 0, u < 1 else { continue }
        let a = n * 2.4, r = 0.036 * (1 - u * u)
        let out = axis * cos(a) + near * sin(a)
        let q = V(b.hilt.x, 0.03, b.hilt.z) + out * (0.06 + 0.24 * u) + up * (4 * u * (1 - u) * (0.16 + 0.12 * abs(sin(n))))
        let d = out * cos(u * 8 + n) + up * sin(u * 8 + n)
        shape.loft([q - d * r, q, q + d * r], cross(out, up), 4, dirt, hard: true) { f in
          V2(repeating: r * (0.4 + 0.6 * sin(.pi * f)))
        }
      }
    }
    shape.paint(&self)
    for i in 0..<6 {
      let k = Float(i)
      sweep(t - 7, t, 0.80 * wind + 0.9 * smooth(t, 114, 124) * (1 - smooth(clang, 1, 10)), cyan) { blade(i, $0) }
      if clang > 2 { sweep(t - 6, t, 0.75 * smooth(clang, 3, 9) * (1 - smooth(clang, 16, 26)), amber) { blade(i, $0) } }
      // Pass one highlight around the fan. Adjacent blades crossfade over half a run.
      let b = blade(i, t)
      let run = (t - 157 - 3 * k) / 6
      if run > 0, run < 1 {
        let q = b.hilt + b.dir * (Blade.length * b.size * run)
        let shine = sin(.pi * run)
        glint(q + look * 0.05, across, tall, 0.20, shine * shine, V(0.62, 0.86, 1))
      }
      let up0 = (t - 24 - 5 * k) / 14
      if up0 > 0, up0 < 1 { glint(b.tip, across, tall, 0.17, sin(.pi * up0), V(0.5, 0.82, 1)) }
      // Steel dissolves into rising splinters.
      for j in 0..<7 {
        let n = Float(j), u = (t - 184 - 1.5 * k - n) / 19
        guard u > 0, u < 1 else { continue }
        let q = b.hilt + b.dir * (0.14 * n * b.size) + (up * 0.32 + across * (0.12 * sin(n * 4 + k))) * u
        let w = across * (0.022 * sin(.pi * u))
        strip([q - up * 0.10, q], [w, w], C(0.42, 0.78, 1, 1 - u), 2)
      }
    }
    if clang >= 0, clang < 30 {
      let meet = floor + up * 2.0
      glint(meet + look * 0.10, across, tall, 0.95, (1 - smooth(clang, 3, 17)) * smooth(clang, -1, 1), V(1, 0.62, 0.20))
      burst(meet, normalize(up + axis * 0.05), look, clang, 0.74)
      for n in 0..<2 {
        let u = (clang - 3 * Float(n)) / 24
        guard u > 0, u < 1 else { continue }
        let r = 0.12 + 1.05 * u * (2 - u)
        let line = (0...36).map { j -> V in
          let a = Float(j) * .pi / 18
          return meet - up * (0.30 * u + 0.14 * Float(n)) + (axis * cos(a) + near * sin(a)) * r
        }
        strip(line, line.map { _ in up * (0.085 * (1 - u) * smooth(u, 0.02, 0.3)) }, C(1, 0.58, 0.15, (1 - u) * 0.9), 1)
      }
    }
    // Power settles into the dancer as the fan holds.
    let charge = smooth(t, 144, 158) * (1 - smooth(t, 180, 200))
    if charge > 0 {
      for i in 0..<18 {
        let k = Float(i), u = (t / 33 + abs(sin(k * 12.9898) * 43.758)).truncatingRemainder(dividingBy: 1)
        let a = k * 2.4 + 2.2 * u
        let q = floor + (axis * cos(a) + near * sin(a)) * (0.66 - 0.18 * u) + up * (0.10 + 1.25 * u)
        let w = across * (0.026 * charge * sin(.pi * u))
        strip([q - up * 0.20, q], [w, w], C(1, 0.42, 0.07, charge * sin(.pi * u)), 2)
      }
    }
  }

  private mutating func falseSwipe(
    _ c: Saber, _ beat: BattleBeat, _ root: V, _ target: V, _ view: V, _ right: V, _ vertical: V, _ axis: V
  ) {
    let up = V(0, 1, 0), near = V(0.6, 0, 0.8)
    let t = c.strike, tint = V(0.20, 0.78, 1)
    let mark = V(10, 0, 15) + axis * 1.30
    let hit = target - axis * 0.24
    // The sword is carried by a sampled body pose so its trail stays true.
    let now = c.swipe()
    let home = root - axis * now.position.y - near * (c.side * now.position.x) - up * now.lift
    func carried(_ out: V, _ dir: V) -> Blade {
      let body = home + axis * now.position.y + near * (c.side * now.position.x) + up * now.lift
      return Blade(hilt: body + out, dir: normalize(dir), wide: normalize(axis * 0.5 + up * 0.5 + near * 0.2), size: 0.98)
    }
    let sway = 0.03 * sin(0.09 * (c.age + max(0, c.h)))
    let sheath = carried(axis * 0.30 + near * 0.52 + up * 0.62, -axis + up * 0.16 + near * 0.12)
    let salute = carried(axis * 0.52 + near * 0.46 + up * (0.66 + sway), up + axis * 0.10)
    let cocked = carried(axis * 0.24 + near * 0.50 + up * (1.02 + sway), up * 0.62 - axis * 0.86 + near * 0.10)
    func blade(_ t: Float) -> Blade {
      let ready = Blade.mix(Blade.mix(sheath, salute, smooth(c.age, 26, 58)), cocked, smooth(c.age, 92, 128))
      let cut = Blade(hilt: mark - axis * 0.86 + near * 0.32 + up * 0.80, dir: normalize(axis * 0.97 + up * 0.10), wide: up)
      let through = Blade(hilt: mark - axis * 0.80 + near * 0.46 + up * 0.52, dir: normalize(axis * 0.42 - up * 0.42 + near * 0.72), wide: axis)
      let high = Blade(hilt: mark - axis * 0.80 + near * 0.26 + up * 1.62, dir: normalize(up * 0.90 - axis * 0.40), wide: axis)
      let halt = Blade(hilt: mark - axis * 0.80 + near * 0.26 + up * 1.36, dir: normalize(axis * 0.99 + up * 0.03), wide: up)
      if t < 0 {
        // Turn the point over the top instead of through the shoulder.
        let u = max(0, 1 + t / c.arrival)
        let over = Blade(hilt: (ready.hilt + cut.hilt) * 0.5 + up * 0.62, dir: normalize(up + axis * 0.30), wide: axis)
        return Blade.mix(Blade.mix(ready, over, u), Blade.mix(over, cut, u), u)
      }
      if t < 4 { return Blade.mix(cut, through, 1 - powf(1 - t / 4, 2)) }
      if t < 11 { return Blade.mix(through, high, smooth(t, 4, 10)) }
      var stop = Blade.mix(high, halt, min(1, powf((t - 11) / 2.4, 1.7)))
      // The arms fight the weight of the sword, then let it go.
      let strain = smooth(t, 12, 13.4) * (1 - smooth(t, 15, 21))
      stop.dir = normalize(stop.dir + up * (0.05 * strain * sin(2.6 * t)))
      let flip = smooth(t, 20, 27)
      stop.hilt += (up * 0.30 - axis * 0.12) * flip
      stop.dir = normalize(stop.dir * (1 - flip) + (up - axis * 0.15) * flip)
      return stop
    }
    let begun = smooth(c.age, 12, 30) * c.unwind
    let power = (begun + (1 - begun) * c.rush) * (1 - smooth(t, 21, 28))
    if t >= 0 {
      illuminate(Impact(source: C(hit, t + 1), impulse: C(normalize(axis - up * 0.35 + near * 0.3), 0.72), tint: C(tint, 1)))
    } else {
      illuminate(Impact(tint: C(tint, 1)))
    }
    let still = smooth(t, 12, 14) * (1 - smooth(t, 16, 27))
    bend(normalize(axis + near * 0.5), C(root, 0.42 * smooth(c.age, 92, 112) * (1 - smooth(c.h, 0, 12))),
      C(hit - up * 0.35, t >= 0 ? 0.9 * (1 - smooth(t, 0, 12)) : 0), C(mark + up * 0.3 - axis * 0.2, 0.6 * still))
    let b = blade(max(t, -c.arrival))
    var shape = MoveSculpt(view)
    forge(&shape, b, power, 0, V(0.05, 0.70, 0.55))
    shape.paint(&self)
    if t > -c.arrival {
      let now = min(t, 6), from = max(-c.arrival * 0.72, now - 6)
      sweep(from, now, 1 - smooth(t, 3, 12), tint) { blade($0) }
      if t > 11 { sweep(11, min(t, 13.4), 1 - smooth(t, 13, 21), V(0.55, 0.86, 1)) { blade($0) } }
    }
    // One clean line, a beat later than the sword. It opens and heals.
    if t >= 0, t < 24 {
      let u = smooth(t, 0, 4), close = 1 - smooth(t, 9, 24)
      let dir = normalize(axis * 0.80 - up * 0.52 + near * 0.35)
      let p = hit + near * 0.30 + up * 0.06
      let line = (0...16).map { p + dir * ((Float($0) / 16 - 0.5) * 1.75 * u) }
      let n = normalize(cross(dir, view))
      let bow = line.indices.map { n * (sin(.pi * Float($0) / 16)) }
      for i in 1..<line.count {
        let a = bow[i - 1] * (0.034 * close), b = bow[i] * (0.034 * close)
        quad(line[i - 1] - a, line[i] - b, line[i] + b, line[i - 1] + a, C(1, 1, 1, close), C(0.66, 0.93, 1, close))
      }
      strip(line, bow.map { $0 * (0.22 * close) }, C(tint, close), 1)
      burst(hit, normalize(axis - up * 0.2), view, t, 0.62)
    }
    // Draw, ready and the halted edge each get one crisp star.
    let ready = MoveSculpt.arc(c.age, 54, 76) * (c.h < 0 ? 1 : 0)
    glint(b.hilt + b.dir * (0.98 * smooth(c.age, 52, 74)) + view * 0.05, right, vertical, 0.34, ready, V(0.55, 0.88, 1))
    if t > 12 {
      let u = (t - 12.5) / 11
      let stop = blade(13.4)
      let p = stop.hilt + stop.dir * 0.74 - up * 0.03
      glint(p + view * 0.08, right, vertical, 0.50, 1 - smooth(u, 0.1, 1), V(0.72, 0.94, 1))
      if u > 0, u < 1 {
        // The unspent force rolls out flat beneath the blade.
        for n in 0..<2 {
          let r = (0.16 + 0.62 * u) * (1 - 0.32 * Float(n))
          let line = (0...28).map { j -> V in
            let a = Float(j) * .pi / 14
            return p - up * (0.04 + 0.10 * Float(n)) + (axis * cos(a) + near * sin(a)) * r
          }
          strip(line, line.map { _ in up * (0.045 * (1 - u)) }, C(tint, 0.85 * (1 - u)), 1)
        }
      }
    }
    for i in 0..<14 {
      let k = Float(i), u = (t - 21 - 0.3 * k) / 12
      guard u > 0, u < 1 else { continue }
      let q = b.hilt + b.dir * (0.07 * k) + up * (0.30 * u) + right * (0.10 * sin(k * 3) * u)
      let w = right * (0.024 * sin(.pi * u))
      strip([q - up * 0.12, q], [w, w], C(0.38, 0.86, 1, 1 - u), 2)
    }
  }
}
