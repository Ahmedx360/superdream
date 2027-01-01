import simd

// Work in the attacker's lane. X is the near sideline on *both* shots,
// Z points at the opponent. The rigs solve the arms level before Field
// restores the root yaw, so pitch only enters the victim's .52 socket.
private struct Crescent {
  let leaf: Bool
  let age, wind, approach, hit, delay: Float
  var time: Float { hit - delay }

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "leaf blade": leaf = true
    case "karate chop": leaf = false
    default: return nil
    }
    age = beat.performanceAge
    wind = 1 - smooth(beat.age, leaf ? 221 : 220, 263)
    approach = smooth(age, leaf ? 103 : 96, leaf ? 170 : 165) * wind
    hit = beat.missed ? -1 : beat.impact
    // The outer Leaf0 overtakes the hand on three. FingerE1 leads
    // Machop's open hand on four. Spend up to three more ticks closing
    // from an interrupted crouch. Never release on the announce clock.
    // The rig also attenuates the stage translation during timeout.
    let loaded = approach * wind
    delay = (leaf ? 3 : 4) + (3 * (1 - loaded)).rounded()
  }

  func bound(_ t: Float, _ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (t - start) / (end - start)))
    return 4 * u * (1 - u)
  }

  func attack(_ h: Float) -> Pose {
    let t = h - delay
    let close = smooth(h, 0, delay)
    let load = smooth(age, 8, leaf ? 77 : 68) * (1 - smooth(age, 94, 119))
    let gather = load * (1 - close)
    let stride = approach * (1 - close)
    let push = bound(h, 0, delay)
    let plant = smooth(h, 22, 28) * (1 - smooth(h, 29, 37))
    var p = Pose(position: .zero, yaw: 0)
    if leaf {
      // Carve out towards the camera during GrovyleRig's 107...172
      // tuck. Let the wrist cross the lane before the outside foot brakes.
      let vault = bound(age, 107, 172) * (1 - close)
      let pass = smooth(t, 0, 5) * (1 - smooth(h, 11, 22))
      let drive = close * (1 - smooth(h, 10, 27))
      let spring = bound(h, 10, 27)
      p.position.x = 0.23 * vault + 0.12 * stride - 0.21 * pass - 0.13 * spring
      // Edge0 reaches a tile beyond the root. The guard opens as the
      // arm sweeps down, so carry the point farther on the low stroke.
      let reach = 1.38 - 0.065 * approach + 0.11 * bound(approach, 0, 1)
      p.position.y = 0.87 * stride - 0.092 * gather + reach * drive + 0.097 * pass
      p.yaw = -0.38 * gather - 0.31 * stride + 0.135 * drive + 0.43 * pass - 0.22 * spring
      p.tilt = 0.15 * gather - 0.12 * stride + 0.076 * drive + 0.12 * pass - 0.14 * spring
      p.lift = 0.23 * vault + 0.042 * (drive - pass) + 0.23 * spring
      p.lift += (0.08 + 0.16 * (1 - approach)) * push
      p.action.x = 0.18 * gather + 0.13 * pass + 0.19 * plant
      p.action.y = stride + 0.63 * drive
      p.action.z = -0.12 * vault + 0.14 * pass - 0.09 * spring
    } else {
      // Raise the guard on the bound, drop the weight onto the leading
      // foot, then let the rear heel and shoulder finish over the palm.
      let rise = bound(age, 99, 171) * (1 - close)
      let leap = 1 - smooth(age, 95, 151) * wind
      let drive = close * (1 - smooth(h, 11, 28))
      let press = smooth(t, 0, 3) * (1 - smooth(t, 4, 10))
      let back = bound(h, 11, 28)
      // Seat the last phalanx in the guard, with the heel of the
      // hand just outside it. The open hand reaches farther on the dive.
      let reach = 1.535 - 0.065 * leap
      p.position.y = 0.99 * stride - 0.072 * gather + reach * drive + 0.035 * press
      p.position.y += 0.16 * push * leap
      p.position.x = -0.073 * stride + 0.065 * drive + 0.071 * press + 0.088 * back
      p.yaw = -0.22 * gather - 0.28 * stride + 0.026 * drive + 0.13 * press - 0.12 * back
      p.tilt = 0.083 * gather - 0.15 * stride + 0.17 * drive + 0.11 * press - 0.12 * back
      p.lift = 0.12 * rise + (0.094 + 0.39 * leap) * push + 0.16 * back
      p.action.x = 0.14 * gather + 0.21 * press + 0.17 * plant
      p.action.y = 0.72 * stride + 0.47 * drive
      p.action.z = -0.064 * rise + 0.071 * press
    }
    return p
  }

  func reaction() -> Pose {
    let t = time
    let shock = smooth(t, 0, 1.6) * (1 - smooth(t, 3, 8))
    let brace = smooth(age, 50, 119) * wind * (1 - smooth(t, 0, 4))
    let step = smooth(hit, 19, 35)
    let rock = 4 * step * (1 - step)
    let catchFoot = smooth(t, 8, 13) * (1 - smooth(t, 14, 21))
    var p = Pose(position: .zero, yaw: 0)
    if leaf {
      // The cut takes the near shoulder away first. The feet follow
      // diagonally and turn back under it on the second plant.
      let u = min(1, max(0, t / 13))
      let skid = u * (2 - u) - step
      let air = 4 * u * (1 - u)
      p.position = V2(-0.29 * skid, 0.47 * skid)
      p.yaw = -0.46 * skid + 0.16 * catchFoot
      p.tilt = -0.21 * air + 0.11 * catchFoot
      p.lift = 0.21 * air + 0.045 * catchFoot + 0.11 * rock
      p.action.x = 0.07 * brace + 0.12 * shock + 0.16 * catchFoot
      p.action.z = -0.21 * air + 0.074 * catchFoot
    } else {
      // Pin, then bounce. Keep the feet under the first compression.
      let crush = smooth(t, 0, 2.6) * (1 - smooth(t, 3, 8))
      let u = min(1, max(0, (t - 2) / 9))
      let skid = u * (2 - u) - step
      let bounce = 4 * u * (1 - u)
      p.position = V2(0.087 * skid, 0.055 * crush + 0.32 * skid)
      p.tilt = 0.16 * crush - 0.19 * bounce + 0.085 * catchFoot
      p.yaw = 0.18 * skid - 0.12 * catchFoot
      p.lift = 0.038 * crush + 0.12 * bounce + 0.039 * catchFoot + 0.081 * rock
      p.action.x = 0.09 * brace + 0.29 * crush + 0.17 * catchFoot
      p.action.z = 0.067 * crush - 0.11 * bounce
    }
    p.flash = (leaf ? 0.32 : 0.39) * shock
    return p
  }
}

extension BattleBeat {
  func poseCrescent(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = Crescent(self) else { return false }
    if !casting && missed { return true }
    let motion = casting ? cue.attack(cue.hit) : cue.reaction()
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * motion.position.y + near * motion.position.x
    p.yaw += side * motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += motion.flash
    if !casting && knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// The ink hook has no bone palette. These are level-frame fits to the
// leading L/R sockets, sampled with the normalized binds on both sides.
// Re-evaluate the stroke at any fractional hit tick, including on a seek.
private struct CrescentStroke {
  typealias V = SIMD3<Float>
  let cue: Crescent
  let axis, near, home, mark: V
  let up = V(0, 1, 0)

  init(_ beat: BattleBeat, _ cue: Crescent, _ root: V, _ target: V, _ axis: V) {
    self.cue = cue
    self.axis = axis
    near = cross(axis, up) * beat.side
    let a = cue.attack(cue.hit)
    home = root - axis * a.position.y - near * a.position.x - up * a.lift
    // Undo BattleInk.world(victim, [0, .52, 0]). Keep contact and
    // kicked-up material still in the clearing during the return step.
    let r = cue.reaction()
    let face = near * sin(r.yaw) - axis * cos(r.yaw)
    let offset = up * (r.lift + 0.52 * cos(r.tilt)) + face * (0.52 * sin(r.tilt))
    mark = target - offset - axis * r.position.y - near * r.position.x
  }

  func hand(_ h: Float) -> (base: V, edge: V) {
    let p = cue.attack(h)
    let t = cue.age
    let reach = smooth(h, 0, cue.delay)
    let start = home + (mark - axis * 2.6 - home) * reach
    // Both rigs undo the retiring stride and restore it over six ticks
    // on a late HP write. Only Grovyle also levels the root yaw.
    let motion = cue.wind + (1 - cue.wind) * smooth(h, 0, 6)
    let yaw = cue.leaf ? p.yaw * motion : p.yaw
    let out = near * cos(yaw) + axis * sin(yaw)
    let front = axis * cos(yaw) - near * sin(yaw)
    var root = start + axis * p.position.y + near * p.position.x + up * (p.lift * motion)
    func world(_ v: V) -> V { root + out * v.x + up * v.y + front * v.z }
    if cue.leaf {
      root -= (axis * p.position.y + near * p.position.x) * (1 - motion)
      // Leaf0 to its distal point on Edge0 (±607, 679, -20)/768.
      // The fan turns out around the elbow before sweeping inwards.
      let raise = smooth(t, 92, 116)
      let high = smooth(t, 111, 155) * cue.wind
      let open = smooth(h, 0, 3)
      let turn = smooth(h, 2, 7)
      let roll = cue.bound(h, 0, 3)
      let stem = V(0.37, 0.36 + 0.29 * raise + 0.40 * high, -0.03 + 0.31 * raise - 0.36 * high)
      let tip = V(
        0.73 - 0.14 * raise - 0.24 * high, 0.31 + 0.70 * raise + 0.23 * high,
        -0.21 + 0.46 * raise - 0.69 * high)
      let bone = V(0.10, 0.75, 0.67) + V(-0.15, -0.28, 0.05) * turn
      let tooth = V(0.36, 0.79, 1.0) + V(-0.34, -0.26, 0.13) * turn
      let base = stem + (bone - stem) * open + V(0.14, 0.066, 0.02) * roll
      let bend = V(0.22 + 0.14 * high, 0.14, 0.10 * (1 - high)) * roll
      return (world(base), world(tip + (tooth - tip) * open + bend))
    }

    // Hand to FingerE1, on the little-finger side. The guard is still
    // closed on short announcements. Carry that low start into the blow.
    root -= front * (min(0, p.position.y) + max(0, p.position.y) * (1 - motion))
    let high = smooth(t, 97, 163) * cue.wind
    let load = smooth(t, 5, 71) * (1 - smooth(t, 106, 118))
    let fall = smooth(h, 0, 4.6)
    let swing = cue.bound(h, 0, 4.6)
    let down = smooth(h, 4, 8)
    let wrist = V(0.26 + 0.10 * high, 0.71 + 0.38 * high, 0.3 - 0.16 * high - 0.21 * load)
    let knuckle = V(0.37 + 0.074 * high, 0.77 + 0.49 * high, 0.44 - 0.28 * high - 0.21 * load)
    let curl = V(0.052, -0.012, 0.036) * swing
    let base = wrist + (V(0.11, 0.56, 0.70) - wrist) * fall + curl
    let edge = knuckle + (V(0.132, 0.51 - 0.068 * down, 0.865) - knuckle) * fall
    return (world(base), world(edge + curl + V(0.013, -0.02, -0.022) * swing))
  }
}

extension BattleInk {
  mutating func drawCrescent(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = Crescent(beat) else { return false }
    guard !beat.missed, cue.hit < 33 else { return true }
    let stroke = CrescentStroke(beat, cue, root, target, axis)
    let t = cue.time
    let hit = stroke.hand(cue.delay).edge
    let up = stroke.up
    let near = stroke.near
    let tint = cue.leaf ? C(0.42, 1, 0.11, 1) : C(1, 0.32, 0.045, 1)
    if t >= 0 {
      let force = cue.leaf ? axis - near * 0.81 - up * 0.48 : axis * 0.42 - up
      illuminate(
        Impact(
          source: C(hit, t + 1), impulse: C(normalize(force), cue.leaf ? 0.92 : 1.08),
          tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let load = beat.timeline.envelope(.announce, 28, 83, 96, 117) * (1 - smooth(cue.hit, 0, 3))
    if load > 0 {
      let heel = V(root.x, 0.047, root.z) - axis * 0.16 - near * 0.19
      bend(-axis, C(heel, 0.24 * load))
    }

    if cue.leaf {
      leafBlade(stroke, hit, view)
    } else {
      karateChop(stroke, hit, view)
    }
    return true
  }

  // Four hard facets meet along a keel. The ink pass tests scene depth
  // but doesn't write its own. Emit only the outward, visible triangles,
  // including one triangle per facet where the section closes to a point.
  private struct Ridge {
    let a, b, c, d: V
    init(_ p: V, _ wing: V, _ fold: V) {
      a = p - wing
      b = p + fold
      c = p + wing
      d = p - fold
    }
  }

  private mutating func ridge(
    _ i: Ridge, _ j: Ridge, _ view: V, _ back: C, _ spine: C, _ edge: C
  ) {
    let center = (i.a + i.c + j.a + j.c) * 0.25
    func face(_ a: V, _ b: V, _ c: V, _ d: V, _ lo: C, _ hi: C) {
      let n = cross(c - a, d - b)
      let outward = (a + b + c + d) * 0.25 - center
      guard dot(n, view) * dot(n, outward) > 0 else { return }
      let normal = normalize(n) * (dot(n, view) > 0 ? 1 : -1)
      let sun = max(0, dot(normal, V(0.38, 0.82, -0.42)))
      let shade = C(V(repeating: 0.67 + 0.33 * sun), 1)
      let x = Vertex(position: a, color: lo * shade)
      let z = Vertex(position: c, color: hi * shade)
      if b != c {
        vertices.append(x)
        vertices.append(Vertex(position: b, color: x.color))
        vertices.append(z)
      }
      if d != a {
        vertices.append(z)
        vertices.append(Vertex(position: d, color: z.color))
        vertices.append(x)
      }
    }
    face(i.a, j.a, j.b, i.b, back, spine)
    face(i.a, j.a, j.d, i.d, back, spine)
    face(i.b, j.b, j.c, i.c, spine, edge)
    face(i.d, j.d, j.c, i.c, spine, edge)
  }

  // A folded lanceolate leaf. The two sides roll around the midrib
  // independently after the cut. Use the same folds at wrist and turf scale.
  private mutating func frond(
    _ start: V, _ end: V, _ width: V, _ arch: V, _ view: V, _ light: Float,
    half: Float = 0, gleam: Float? = nil
  ) {
    let span = end - start
    let normal = cross(span, width)
    guard light > 0.002, length_squared(normal) > 1e-12 else { return }
    let blade = gleam != nil
    let rib = normalize(normal) * (length(width) * 0.38)
    let spine = C(0.81, 1, 0.24, light)
    let shadow = C(0.012, 0.18, 0.087, light)
    let lime = C(0.25, 0.76, 0.028, light)
    let rim = blade ? C(0.94, 1, 0.64, light) : lime
    var last = Ridge(start, .zero, .zero)
    let steps = blade ? 18 : 6
    var line = [V]()
    var sizes = [V]()
    for j in 0...steps {
      let u = Float(j) / Float(steps)
      let bow = 4 * u * (1 - u)
      let shape = bow * (1.31 - 0.63 * u)
      let point = start + span * u + arch * bow
      let w = width * shape
      let split = half * 0.5
      let next = Ridge(point + w * split, w * (1 - abs(split)), rib * shape)
      if j > 0 {
        let flash = smooth(1 - abs((gleam ?? -1) - u), 0.76, 1)
        let green = C(0.072, 0.58 + 0.32 * u, 0.084, light)
        let vein = green + (C(0.97, 1, 0.73, light) - green) * flash
        if half == 0 {
          ridge(last, next, view, shadow, blade ? vein : spine, rim)
        } else {
          ridge(last, next, view, half > 0 ? spine : shadow, green, half > 0 ? lime : spine)
        }
      }
      if blade {
        let n = dot(rib, view) > 0 ? rib : -rib
        line.append(point + n * shape)
        sizes.append(width * (0.046 + 0.15 * shape))
      }
      last = next
    }
    if blade { strip(line, sizes, spine, 1) }
  }

  private mutating func leafBlade(_ s: CrescentStroke, _ hit: V, _ view: V) {
    let cue = s.cue
    let a = cue.age
    let t = cue.time
    let h = cue.hit
    let near = s.near
    let axis = s.axis
    let up = s.up
    let hand = s.hand(h)
    // Three pickups from the crouch. Each leaf rolls over a different
    // shoulder of the vortex and folds into the raised forearm fan.
    for i in 0..<3 {
      let k = Float(i)
      let u = (a - 18 - 34 * k) / (94 - 9 * k)
      guard u > 0, u < 1 else { continue }
      let angle = 5.9 * u + 2.1 * k
      let radial = near * cos(angle) + axis * sin(angle)
      let tangent = axis * cos(angle) - near * sin(angle)
      let from = s.home + radial * (0.46 + 0.35 * sin(.pi * u)) + up * 0.071
      let gather = smooth(u, 0.35, 1)
      let p = from + (hand.edge - from) * gather + up * (0.74 * sin(.pi * u))
      let power = smooth(u, 0, 0.19) * (1 - smooth(u, 0.78, 1)) * (1 - smooth(h, 0, 3))
      let stem = (tangent + up * (0.68 - u)) * (0.14 * power)
      let wing = (radial * sin(9 * u) + up * cos(9 * u)) * (0.048 * power)
      frond(p - stem, p + stem, wing, radial * (0.046 * power), view, power)
    }

    // First the live blade, then the outer edge it leaves in the air.
    let charge = smooth(a, 109, 150) * (1 - smooth(a, 218, 244))
    let power = (charge + (1 - charge) * smooth(h, 0, 2)) * (1 - smooth(t, 1, 6))
    if power > 0.002 {
      let span = hand.edge - hand.base
      let roll = smooth(h, 0, cue.delay + 2)
      let width = (axis * (0.53 * (1 - roll)) + up * (0.83 + 0.17 * roll) - near * 0.32)
      let tip = hand.edge + span * (0.61 * (1 - smooth(h, 0, cue.delay)))
      let arch = (up * 0.075 + near * 0.069) * power
      let gleam = 1.43 * smooth(a, 145, 207) - 0.23 - 1.31 * roll
      frond(hand.base, tip, width * (0.105 * power), arch, view, power, gleam: gleam)
    }

    let dir = normalize(axis * 0.78 - near)
    let exit = V(hit.x, 0.069, hit.z) + axis * 0.59 - near * 0.68
    if h > 0 && t < 15 {
      // On contact the bright tip breaks free, cutting around the guard
      // and down into the meadow. Peel away from the hilt end first.
      let head = min(h, cue.delay + 6)
      let tail = min(head * 0.44, max(0, h - 2.6)) + 0.56 * head * smooth(t, 0, 15)
      let fade = smooth(h, 0, 2) * (1 - smooth(t, 5, 15))
      var last: Ridge?
      for i in 0...36 {
        let f = Float(i) / 36
        let tick = tail + (head - tail) * f
        let u = max(0, (tick - cue.delay) / 6)
        let point: V
        if tick <= cue.delay {
          // The wake billows up over the shoulder. Pin the live end to
          // Edge0 and let the freed end keep turning after the check.
          let curl = cue.bound(tick, 0, cue.delay) * smooth(h - tick, 0, 1.6)
          point = s.hand(tick).edge + (up * 0.42 + near * 0.14 + axis * 0.12) * curl
        } else {
          let arc = (axis * 0.13 + near * 0.17 + up * 0.092) * (4 * u * (1 - u))
          point = hit + (exit - hit) * u + arc
        }
        let roll = tick / (cue.delay + 6)
        let taper = 4 * f * (1 - f) * (0.24 + f) * fade
        let wing = (up * (1 - 0.52 * roll) + axis * (0.84 * roll) + near * (0.41 * roll - 0.23))
        let w = wing * (0.11 * taper)
        let fold = (near + axis * (0.35 - roll)) * (0.058 * taper)
        let next = Ridge(point + w * 0.67, w, fold)
        let dark = C(0.012, 0.28, 0.18, 0.44 * fade)
        let green = C(0.23, 1, 0.065, 0.93 * fade)
        let white = C(0.91, 1, 0.68, fade)
        if let last { ridge(last, next, view, white, green, dark) }
        last = next
      }
    }
    guard t >= 0 else { return }
    // The crossing pair of edges springs apart from the point of
    // contact. One cuts over the cheek, the other under the guard.
    for sign: Float in [-1, 1] {
      let u = (t + (sign > 0 ? 1 : 0.2)) / 9
      guard u < 1 else { continue }
      let reach = smooth(u, 0, 0.36)
      let taper = 1 - smooth(u, 0.32, 1)
      let dir = axis * 0.62 + up * (0.44 * sign) + near * 0.16
      let normal = up * 0.77 - axis * (0.63 * sign)
      var last: Ridge?
      for j in 0...16 {
        let k = Float(j) / 8 - 1
        let v = k * reach
        let p = hit + dir * v + near * (0.065 + 0.21 * v * v) + normal * (0.12 * u * sign)
        let w = (1 - abs(k)) * taper * reach
        let next = Ridge(p, normal * (0.063 * w), near * (0.046 * w))
        if let last {
          ridge(
            last, next, view, C(0.16, 0.94, 0.25, taper), C(1, 1, 0.84, taper),
            C(0.84, 1, 0.075, taper))
        }
        last = next
      }
    }
    // Open the two halves along the vein in opposing banks. Give the
    // lower half a shorter fall and let the high one turn in the light.
    let along = normalize(axis + near * 0.78)
    for i in 0..<9 {
      let k = Float(i)
      let seed = sin(4.71 * k + 0.45)
      let outward = along * cos(k * 2.4) + dir * sin(k * 2.4)
      let across = cross(up, outward)
      for half: Float in [-1, 1] {
        let u = (t - 0.39 * k) / (18 + 4 * seed + 4 * half)
        guard u > 0, u < 1 else { continue }
        let size = smooth(u, 0, 0.12) * (1 - smooth(u, 0.66, 1))
        let glide = u * (2 - u)
        let height = 4 * u * (1 - u) * (0.36 + 0.19 * half + 0.11 * seed)
        var p = hit + (outward * (0.96 + 0.25 * seed) + dir * 0.42) * glide
        p += across * (half * 0.41 * glide) + up * (height - u * (hit.y - 0.08))
        let twist = k + half * u * 5.2
        let wing = (up * cos(twist) + across * sin(twist)) * (0.078 * size)
        let stem = (outward + up * (0.59 - 1.1 * u)) * ((0.132 + 0.043 * seed) * size)
        frond(p - stem, p + stem, wing, up * (0.036 * size), view, size, half: half)
      }
    }
    let run = min(1, max(0, (t - 6) / 12))
    if run > 0 {
      let force = smooth(t, 6, 8) * (1 - smooth(t, 17, 26))
      func track(_ f: Float) -> V { exit + dir * (1.12 * f * (2 - f)) }
      let front = track(run)
      bend(dir, C(front, 0.71 * force), C(front - dir * 0.34 + along * 0.26, 0.27 * force))
      // A last row of cut tips turns up the bright underside, in order
      // along the wake. The first stem is where the wrist arc ended.
      for i in 0..<10 {
        let k = Float(i)
        let at = 0.083 * k
        let u = (t - 6 - 12 * at) / (9 + 2 * sin(2.4 * k))
        guard u > 0, u < 1 else { continue }
        let arc = 4 * u * (1 - u)
        let flick = along * (0.34 * sin(4.1 * k)) + dir * 0.22
        let p = track(at) + flick * u + up * (arc * (0.21 + 0.094 * cos(k)))
        let stem = (up * cos(5 * u) + along * sin(5 * u)) * (0.10 * arc)
        frond(p - stem, p + stem, dir * (0.032 * arc), up * (0.027 * arc), view, arc)
      }
    }
  }

  private mutating func karateChop(_ s: CrescentStroke, _ hit: V, _ view: V) {
    let cue = s.cue
    let h = cue.hit
    let t = cue.time
    let up = s.up
    let axis = s.axis
    let near = s.near
    let hand = s.hand(h)
    let loaded = smooth(cue.age, 18, 64) * (1 - smooth(cue.age, 217, 242))
    let power = (loaded + (1 - loaded) * smooth(h, 0, 2)) * (1 - smooth(t, 2, 7))
    let dark = V(0.41, 0.028, 0.012)
    let copper = V(1, 0.245, 0.027)
    let hot = V(1, 0.96, 0.62)
    if power > 0.002 {
      // Two open cuffs move from the wrist to the hand.
      // Pinch them together at the heel of the palm on the downstroke.
      let shaft = normalize(hand.edge - hand.base)
      let x = normalize(cross(shaft, near))
      let y = cross(shaft, x)
      let snap = smooth(h, 0, cue.delay)
      for i in 0..<2 {
        let k = Float(i)
        let rock = sin(cue.age * 0.097 + k) * (1 - snap)
        let center = hand.base + shaft * (0.103 * k + 0.015 * rock + (0.16 - 0.07 * k) * snap)
        let radius = (0.144 + 0.024 * k + 0.012 * rock) * power
        var last: Ridge?
        for j in 0...12 {
          let f = Float(j) / 12
          let angle = 5.24 * f - 1.05 + 1.37 * k + 0.31 * rock - snap
          let radial = x * cos(angle) + y * sin(angle)
          let w = radius * (4 * f * (1 - f))
          let next = Ridge(center + radial * radius, shaft * (0.23 * w), radial * (0.105 * w))
          if let last {
            ridge(last, next, view, C(dark, power), C(copper, power), C(hot, power))
          }
          last = next
        }
      }
    }

    // The knuckle drives a wedge of air ahead of it. Two shorter fins
    // peel back towards the wrist. On a short leap the hand starts low,
    // so let the wedge crest first and then come down almost vertically.
    if h > 0 && t < 9 {
      let head = min(h, cue.delay + 2)
      let tail = max(0, head - 3.7)
      let fade = smooth(h, 0, 1.7) * (1 - smooth(t, 3, 9))
      let close = smooth(t, 0.5, 9)
      for i in 0..<3 {
        let k = Float(i)
        let fin: Float = i == 0 ? 1 : 0.31
        var last: Ridge?
        for j in 0...16 {
          let f = Float(j) / 16
          let u = (1 - f) * (1 - close) * (1 - 0.21 * k)
          let palm = s.hand(head - (head - tail) * u)
          let edge = palm.edge + (palm.base - palm.edge) * (0.29 * k)
          let bow = u * (2 - u) * smooth(h, 0, 2)
          let high = (0.38 + 0.16 * (1 - cue.approach)) * bow
          let lip = axis * (0.098 + 0.36 * bow - 0.18 * k * u)
          let center = edge + lip + up * high + near * (0.044 + 0.047 * k)
          let cut = smooth(f, 0, 0.68) * (1 - smooth(f, 0.83, 1)) * fade * fin
          let next = Ridge(center, axis * (0.102 * cut), near * (0.065 * cut))
          if let last {
            ridge(last, next, view, C(dark, 0.53 * fade), C(copper, 0.95 * fade), C(hot, fade))
          }
          last = next
        }
      }
    }
    guard t >= 0 else { return }
    let heel = V(hit.x, 0.056, hit.z) + axis * 0.154
    let normal = normalize(hit - heel)
    let across = normalize(cross(near, normal))
    // The collar buckles down the line of force in two staggered
    // sections. The first reaches the grass as the rear heel comes down.
    for i in 0..<2 {
      let k = Float(i)
      let u = (t - k * 1.4) / (8 + 2 * k)
      guard u >= 0, u < 1 else { continue }
      let fall = smooth(u, 0, 0.48)
      let p = hit + (heel - hit) * fall
      let radius = 0.11 + (0.86 - k * 0.19) * u * (2 - u)
      let strength = (1 - smooth(u, 0.46, 1)) * (1 - 0.37 * k)
      for side: Float in [-1, 1] {
        var last: Ridge?
        for j in 0...12 {
          let f = Float(j) / 12
          let a = (f - 0.5) * (2.67 - u) + 0.26 * k
          let r = near * (side * cos(a)) + across * sin(a)
          let point = p + r * radius
          let width = strength * 4 * f * (1 - f)
          let high = 0.091 * width * (1 - 0.72 * fall)
          let fold = r * (0.038 * width)
          let base = V(point.x, max(0.047, point.y), point.z)
          let next = Ridge(base, normal * min(high, base.y - 0.017), fold)
          if let last {
            ridge(last, next, view, C(hot, strength), C(copper, strength), C(dark, 0.54 * strength))
          }
          last = next
        }
      }
    }

    // Radial fracture of the collar. Each pointed chip turns end over
    // end about its own tangent and loses its heat on the way down.
    for i in 0..<15 {
      let k = Float(i)
      let a = 2.4 * k
      let start = 0.14 * k
      let u = (t - start) / (10 + 4 * abs(cos(k)))
      guard u > 0, u < 1 else { continue }
      let direction = axis * cos(a) + near * sin(a)
      let side = cross(up, direction)
      let size = smooth(u, 0, 0.09) * (1 - smooth(u, 0.51, 1))
      let speed = 0.53 + 0.42 * abs(sin(k * 5.37))
      let height = 0.19 + 0.18 * sin(k * 1.67)
      let p = hit + direction * (speed * u * (2 - u)) + up * (4 * u * (1 - u) * height - 0.39 * u)
      let angle = u * 3.7 + k
      let reach = (direction * cos(angle) + up * sin(angle)) * (0.132 * size)
      let normal = up * cos(angle) - direction * sin(angle)
      let waist = Ridge(p, side * (0.041 * size), normal * (0.026 * size))
      let lit = C(hot, size)
      let amber = C(copper, size)
      ridge(Ridge(p - reach, .zero, .zero), waist, view, C(dark, size), amber, lit)
      ridge(waist, Ridge(p + reach, .zero, .zero), view, amber, lit, lit)
    }
    let land: Float = 8 * 0.48
    if t > land { chopSplit(heel, t - land, axis, near, view) }
  }

  private mutating func chopSplit(_ heel: V, _ t: Float, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let u = min(1, t / 11)
    let force = smooth(t, 0, 2) * (1 - smooth(t, 10, 19))
    func front(_ sign: Float, _ f: Float) -> V {
      let run = f * (2 - f)
      return heel + axis * (0.89 * run) + near * (sign * run * (0.45 + 0.38 * f))
    }
    bend(axis, C(front(1, u), 0.53 * force), C(front(-1, u), 0.53 * force))
    // Two faults open out under the strike. Hinged slabs of sod start
    // exactly as each front reaches them, turning the cut face to the sky
    // before a short second bounce. Keep the dark, freshly torn underside.
    for i in 0..<18 {
      let k = Float(i)
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let at = Float(i / 2) * 0.096
      let seed = abs(cos(k * 4.51))
      let age = (t - 11 * at) / (8.4 + 3.1 * seed)
      guard age > 0, age < 1.41 else { continue }
      let flight = min(1, age)
      let bounce = max(0, (age - 1) / 0.41)
      let arc = 4 * (flight * (1 - flight) + 0.168 * bounce * (1 - bounce))
      let scale = smooth(age, 0, 0.13) * (1 - smooth(age, 0.95, 1.41))
      // Keep the first clods under the palm. Let the split lose force
      // along both branches as the hand pulls back.
      let strength = 1 - 0.6 * smooth(at, 0, 0.8)
      let width = (0.053 + 0.065 * seed) * scale * strength
      let run = normalize(near * sign + axis * (0.19 + 0.61 * at))
      let axle = cross(up, run)
      let turn = 0.38 + (3.7 + seed) * flight + 0.91 * bounce
      let along = run * cos(turn) + up * sin(turn)
      let cap = up * cos(turn) - run * sin(turn)
      let rise = (0.14 + 0.33 * seed) * arc * strength
      let p = front(sign, at) + run * (0.38 * flight + 0.09 * bounce) * strength + up * (rise + width * 0.39)
      let lip = Ridge(p, cap * (0.47 * width), axle * (0.66 * width))
      let earth = C(0.16, 0.051, 0.017, scale)
      let ochre = C(0.51, 0.24, 0.058, scale)
      let turf = C(0.22, 0.49, 0.042, scale)
      ridge(Ridge(p - along * width, .zero, .zero), lip, view, earth, ochre, turf)
      ridge(lip, Ridge(p + along * (0.72 * width), .zero, .zero), view, earth, ochre, turf)
      if seed > 0.53 {
        let stem = p + cap * (0.41 * width)
        let length = min(width, (stem.y - 0.017) * 0.61)
        let tip = stem + (cap * 1.27 + along * 0.37) * length
        frond(stem, tip, axle * (0.26 * length), -along * (0.15 * length), view, scale)
      }
    }
  }
}
