import simd

// The announcement can finish without a shot (including a turn gathering
// sunlight). The HP write freezes that exact wind-up. Give a cold start a
// few extra ticks to fill the chamber before letting the beam leave it.
private struct HeliosCue {
  let solar: Bool
  let clock: MoveTimeline
  let charge, aim, fire: Float
  var flight: Float { solar ? 4 : 3 }
  var strike: Float { fire - flight }
  var time: Float { clock.age + max(0, clock.hit) }
  var waiting: Float { 1 - smooth(clock.hit, 0, 5) }
  var open: Float { smooth(fire, 0, 2) }
  var feed: Float { 1 - smooth(clock.hit, solar ? 11 : 14, solar ? 16 : 18) }

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "solar beam": solar = true
    case "hyper beam": solar = false
    default: return nil
    }
    clock = MoveTimeline(age: beat.age, hit: beat.missed ? -1 : beat.impact)
    let hold = 1 - smooth(clock.age, 218, 263)
    let fill = smooth(clock.age, 4, solar ? 49 : 62) * hold
    let lock = smooth(clock.age, solar ? 45 : 34, solar ? 91 : 77) * hold
    let prime = (4 * (1 - lock)).rounded()
    let seat = smooth(clock.hit, 0, 2 + prime)
    charge = fill + (1 - fill) * seat
    aim = lock + (1 - lock) * seat
    fire = clock.hit - prime
  }

  // The first fan meets the raised socket. The next two land against
  // planted feet. Keep the stored light still through a long wait.
  static let first: Float = 49, second: Float = 112, last: Float = 165
  var catchLight: Float {
    let b = Self.second, c = Self.last
    return (clock.envelope(.announce, b - 10, b + 3, b + 5, b + 26)
      + clock.envelope(.announce, c - 8, c + 3, c + 5, c + 20)) * waiting
  }
  var focus: Float {
    let close = smooth(clock.age, Self.last + 5, 198)
    return close + (1 - close) * smooth(clock.hit, 0, 2)
  }

  // Three increasingly short draws pull the shoulders back with the rings.
  var squeeze: Float {
    let a = clock.envelope(.announce, 34, 54, 56, 72)
    let b = clock.envelope(.announce, 91, 106, 108, 121)
    let c = clock.envelope(.announce, 149, 160, 162, 172)
    return (a + b + c) * waiting
  }

  // Local pose coordinates are lateral (+X in the bind) and forward (+Z).
  func cast() -> Pose {
    let h = clock.hit
    var p = Pose(position: .zero, yaw: 0)
    if solar {
      // Scoop low, follow the light up onto the toes, plant and pour it
      // forward. Each bundle of sunlight gives the shoulders a small kick.
      let scoop = clock.envelope(.announce, 2, 22, 25, 46) * waiting
      let reach = clock.envelope(.announce, 22, Self.first, 52, 87) * waiting
      let brace = aim * focus * (1 - open)
      let arch = aim * (0.69 * waiting + 0.76 * catchLight)
      // Hips drive first. The shoulders reach full extension as the
      // leading edge arrives, then yield while the feet stay planted.
      let drive = smooth(fire, 0, 3) * (1 - smooth(h, 15, 31))
      let thrust = smooth(fire, 0, flight) * (1 - smooth(fire, flight, 9))
      let pour = open * (1 - smooth(h, 13, 22))
      let step = clock.envelope(.hit, 16, 23, 24, 32)
      let set = clock.envelope(.hit, 29, 32, 33, 37)
      p.position = V2(0.059 * scoop - 0.046 * step, -0.083 * scoop - 0.086 * arch)
      p.position.y += 0.17 * drive - 0.065 * brace - 0.074 * step
      p.tilt = 0.16 * scoop - 0.22 * reach - 0.11 * arch + 0.12 * pour
      p.tilt += 0.09 * thrust - 0.15 * step + 0.095 * set
      p.yaw = -0.24 * scoop + 0.13 * reach - 0.09 * brace + 0.087 * step
      p.action.x = 0.22 * scoop + 0.11 * brace + 0.058 * pour + 0.19 * set
      p.action.y = (0.91 * reach + 0.52 * arch) * (1 - open) + 0.72 * pour + 0.19 * thrust
      p.action.z = 0.072 * scoop - 0.06 * reach + 0.074 * step
      p.lift = 0.076 * reach + 0.103 * step
      p.flash = 0.16 * charge * feed + 0.09 * reach + 0.088 * arch
    } else {
      // Wind against the rear foot. The first kick breaks traction, then
      // the sustained thrust drives the heels back. Sag before standing.
      let coil = clock.envelope(.announce, 3, 29, 33, 54) * waiting
      let brace = aim * waiting
      let clamp = squeeze
      let quiver = sin(time * 0.92) * brace
      let punch = smooth(fire, 0, 2) * (1 - smooth(fire, 2, 7))
      let kick = smooth(fire, 2, 6) * (1 - smooth(fire, 7, 12))
      let push = smooth(fire, 4, 14) * (1 - smooth(h, 18, 32))
      let grind = sin(fire * 1.34) * push * feed
      let step = clock.envelope(.hit, 19, 25, 25, 31)
      let spent = clock.envelope(.hit, 26, 30, 32, 37)
      p.position = V2(-0.065 * coil + 0.071 * push, -0.095 * coil - 0.068 * clamp)
      p.position.y += 0.12 * punch - 0.11 * kick - 0.28 * push
      p.tilt = 0.14 * coil - 0.12 * clamp + 0.072 * brace + 0.14 * punch
      p.tilt += -0.22 * kick + 0.053 * push + 0.036 * grind + 0.19 * spent
      p.yaw = 0.31 * coil - 0.096 * clamp + 0.016 * quiver - 0.13 * push + 0.15 * step
      p.action.x = 0.24 * coil + 0.13 * brace + 0.071 * clamp + 0.086 * punch
      p.action.x += 0.17 * push + 0.035 * grind + 0.25 * spent
      p.action.y = 0.43 * clamp * (1 - open) + 0.91 * open * feed
      p.action.z = -0.076 * coil + 0.055 * kick + 0.07 * push - 0.085 * step
      p.lift = 0.053 * kick + 0.091 * step
      p.flash = 0.12 * charge * feed + 0.16 * clamp + 0.19 * punch
    }
    p.lift += max(0.49 * p.tilt, -0.31 * p.tilt) + 0.26 * abs(p.action.z)
    return p
  }

  func recoil(knockout: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = strike
    guard t > 0 else { return p }
    let hit = MoveTimeline(age: clock.age, hit: t)
    let snap = hit.envelope(.hit, 0, 2, 3, 7)
    let home = knockout ? 0 : smooth(clock.hit, 22, 35)
    let step = 4 * home * (1 - home)
    let plant = knockout ? 0 : clock.envelope(.hit, 32, 35, 35, 37)
    if solar {
      // Pin, lift in the column, then land one foot ahead of the other.
      let u = min(1, max(0, (t - 2) / 14))
      let air = 4 * u * (1 - u)
      let heel = hit.envelope(.hit, 13, 16, 17, 22)
      p.position = V2(-0.11, -0.45) * (u * (2 - u) * (1 - home))
      p.tilt = 0.11 * snap - 0.26 * air + 0.13 * heel
      p.yaw = -0.18 * snap + 0.29 * air - 0.13 * step
      p.action.z = -0.14 * air + 0.079 * step
      p.action.x = 0.24 * snap + 0.20 * heel
      p.lift = 0.25 * air + 0.082 * step
      p.flash = 0.36 * snap + 0.22 * air
    } else {
      // Punch the chest back first. The heels dig in on the short second
      // bounce and plough a further groove before the return step.
      let u = min(1, t / 11)
      let arc = 4 * u * (1 - u)
      let dig = hit.envelope(.hit, 8, 11, 12, 16)
      let skip = hit.envelope(.hit, 11, 14, 14, 18)
      let slide = 0.48 * u * (2 - u) + 0.15 * smooth(t, 10, 18)
      p.position = V2(0.12 * smooth(t, 0, 13), -slide) * (1 - home)
      p.tilt = -0.17 * snap - 0.19 * arc + 0.16 * dig - 0.13 * skip
      p.yaw = 0.33 * arc - 0.14 * dig + 0.18 * skip - 0.16 * step
      p.action.z = 0.19 * arc - 0.07 * dig - 0.12 * step
      p.action.x = 0.17 * snap + 0.27 * dig + 0.12 * skip
      p.lift = 0.135 * arc + 0.071 * skip + 0.136 * step
      p.flash = 0.49 * snap + 0.18 * dig
    }
    let fold = knockout ? clock.envelope(.hit, 22, 30, 39, 54) : 0
    p.tilt += 0.10 * plant + 0.14 * fold
    p.action.x += 0.18 * plant + 0.21 * fold
    p.lift += max(0.46 * p.tilt, -0.24 * p.tilt) + 0.22 * abs(p.action.z)
    if knockout {
      p.flash += smooth(clock.hit, 32, 61)
      p.lift += 0.57 * smooth(clock.hit, 33, 78)
      p.scale *= 1 - smooth(clock.hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseHelios(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let delta: Pose
    if move == .sacredFire {
      let fire: SacredFireCue = SacredFireCue(self)
      delta = casting ? fire.cast() : fire.recoil(knockout: knockout)
    } else {
      guard let cue = HeliosCue(self) else { return false }
      delta = casting ? cue.cast() : cue.recoil(knockout: knockout)
    }
    p.position += forward * delta.position.y + V2(forward.y, -forward.x) * delta.position.x
    p.lift += delta.lift
    p.tilt += delta.tilt
    p.yaw += delta.yaw
    p.action += delta.action
    p.flash += delta.flash
    p.scale *= delta.scale
    return true
  }
}

// Ink tests against the field but does not write depth. Keep the front
// facets of the closed sections, then interleave petals, rings and shaft
// from far to near. None of the cross sections turn to face the camera.
private struct HeliosSkin {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  let view: V
  private var faces = [Face]()

  init(_ view: V) { self.view = view }

  private mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex) {
    let normal = cross(b.position - a.position, c.position - a.position)
    guard dot(normal, view) > 0 else { return }
    let depth = dot(a.position + b.position + c.position, view)
    faces.append(Face(a: a, b: b, c: c, depth: depth))
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }

  private mutating func lathe(
    _ steps: Int, _ sides: Int, _ section: (Float, inout [Vertex]) -> Void
  ) {
    var a = [Vertex](repeating: Vertex(position: .zero, color: .zero), count: sides)
    var b = a
    section(0, &a)
    for i in 1...steps {
      section(Float(i) / Float(steps), &b)
      for j in 0..<sides {
        let k = (j + 1) % sides
        face(a[j], a[k], b[k])
        face(a[j], b[k], b[j])
      }
      swap(&a, &b)
    }
  }

  // A folded profile with a bright spine and a thin, darker underside.
  // Across and ridge follow the curve, including the twist at the tip.
  private mutating func fold(
    _ steps: Int, _ edge: C, _ vein: C, _ back: C,
    _ sample: (Float) -> (V, V, V)
  ) {
    lathe(steps, 4) { u, row in
      let (p, width, ridge) = sample(u)
      let taper = 4 * u * (1 - u)
      let w = width * taper
      let r = ridge * taper
      row[0] = Vertex(position: p + w, color: edge)
      row[1] = Vertex(position: p + r, color: vein)
      row[2] = Vertex(position: p - w, color: edge + (vein - edge) * (0.46 * u))
      row[3] = Vertex(position: p - r * 0.56, color: back)
    }
  }

  private mutating func sliver(
    _ p: V, _ arm: V, _ width: V, _ shadow: C, _ lit: C
  ) {
    let n = cross(arm, width)
    guard length_squared(n) > 1e-14 else { return }
    let ridge = normalize(n) * (length(width) * 0.64)
    let toe = Vertex(position: p - arm, color: shadow)
    let tip = Vertex(position: p + arm, color: lit)
    let a = Vertex(position: p + width, color: shadow)
    let b = Vertex(position: p + ridge, color: lit)
    let c = Vertex(position: p - width, color: (shadow + lit) * 0.5)
    let d = Vertex(position: p - ridge, color: shadow)
    face(a, b, tip)
    face(b, c, tip)
    face(c, d, tip)
    face(d, a, tip)
    face(b, a, toe)
    face(c, b, toe)
    face(d, c, toe)
    face(a, d, toe)
  }

  // The sun has a rippled gold photosphere. The other chamber turns
  // nearly black between the two red seams until it burns through.
  mutating func core(_ cue: HeliosCue, _ center: V, _ pole: V, _ side: V, _ r: Float) {
    guard r > 0.003 else { return }
    let eye = view
    let up = cross(pole, side)
    let turn = cue.time * (cue.solar ? 0.068 : -0.142)
    lathe(12, 20) { u, row in
      let phi = Float.pi * u
      let height = -cos(phi)
      let spread = max(0, sin(phi))
      for j in row.indices {
        let a = Float(j) * (.pi / 10)
        let out = side * cos(a) + up * sin(a)
        let n = pole * height + out * spread
        let flare = cos(a * 3 + turn + height * 3.7) * spread
        let light = smooth(dot(eye, n), -0.08, 0.87)
        let tint: V
        if cue.solar {
          let hot = min(1, light + 0.12 * flare + 0.21 * cue.open)
          tint = V(1, 0.34 + 0.66 * smooth(hot, -0.12, 0.68), 0.83 * smooth(hot, 0.34, 1))
        } else {
          let seam = smooth(abs(sin(4.6 * height + 0.73 * flare + turn)), 0.87, 1)
          let red = 1 - smooth(light, 0, 0.42)
          let skin = V(0.009, 0.001, 0.018) + V(0.96, 0.003, 0.037) * red
          let heat = skin + (V(1, 0.092, 0.013) - skin) * seam
          tint = heat + (V(1, 0.061 + 0.939 * light, 0.75 * light) - heat) * cue.open
        }
        row[j] = Vertex(position: center + n * (r * (1 + 0.034 * flare)), color: C(tint, 1))
      }
    }
  }

  // Solar carries a hot shoulder just behind the advancing tip.
  mutating func shaft(
    _ cue: HeliosCue, _ start: V, _ end: V, _ pole: V, _ side: V,
    _ head: Float, _ tail: Float, _ power: Float
  ) {
    let span = end - start
    let up = cross(pole, side)
    let solar = cue.solar
    // Shade the ray across its visible width even in a foreshortened lane.
    let across = view - pole * dot(view, pole)
    let eye = solar ? (length_squared(across) > 0.0001 ? normalize(across) : side) : view
    let radius = (solar ? Float(0.128) : 0.209) * power
    lathe(28, 16) { u, row in
      let f = tail + u * (head - tail)
      let phase = 1.12 * cue.fire - f * 15
      let cap = sqrt(min(1, min(u, 1 - u) * 10))
      let pulse: Float
      let r: Float
      if solar {
        let elapsed = cue.fire - f * cue.flight
        pulse = 1 - smooth(elapsed, 0.25, 2.4)
        r = radius * cap * (1 + 0.48 * pulse)
      } else {
        pulse = 0.5 + 0.5 * cos(phase)
        r = radius * cap * (0.72 + 0.35 * pulse + 0.21 * f)
      }
      let p = start + span * f
      for j in row.indices {
        let angle = Float(j) * (.pi / 8)
        let n = side * cos(angle) + up * sin(angle)
        let flute: Float = solar ? 0 : cos(5 * angle + 0.84 * phase)
        let hot = dot(eye, n) + 0.08 * flute + 0.10 * pulse
        let rgb: V
        if solar {
          let gold = smooth(hot, 0.27, 0.73)
          let white = smooth(hot + 0.12 * pulse, 0.68, 1.00)
          rgb = V(0.04 + 0.96 * gold, 0.81 + 0.19 * gold, 0.18 + 0.82 * white)
        } else {
          rgb = V(
            0.74 + 0.26 * smooth(hot, 0, 0.4), 0.024 + 0.976 * smooth(hot, 0.34, 0.84),
            0.017 + 0.86 * smooth(hot, 0.64, 0.98))
        }
        row[j] = Vertex(position: p + n * (r * (1 + 0.039 * flute)), color: C(rgb, 1))
      }
    }
  }

  // Two staggered whorls turn from the sky to the mark. The outer leaves
  // flare backwards on release. At impact the same folds peel open tip first.
  mutating func bloom(
    _ center: V, _ pole: V, _ side: V, _ turn: Float, _ size: Float, _ curl: Float
  ) {
    guard size > 0.008 else { return }
    let up = cross(pole, side)
    for i in 0..<14 {
      let leaf = i.isMultiple(of: 2)
      let a = Float(i) * (.pi / 7) + turn
      let out = side * cos(a) + up * sin(a)
      let tangent = cross(pole, out)
      let reach = size * (leaf ? 1 : 0.79)
      let edge = leaf ? C(0.014, 0.40, 0.095, 1) : C(1, 0.31, 0.012, 1)
      let vein = leaf ? C(0.85, 1, 0.084, 1) : C(1, 1, 0.72, 1)
      let underside = leaf ? C(0.065, 0.82, 0.24, 1) : C(1, 0.79, 0.03, 1)
      fold(8, edge, vein, underside) { u in
        let bow = 4 * u * (1 - u)
        let sweep = 0.17 * u * u - 0.056 * bow
        let spread = 0.11 + u * (0.61 - 0.22 * abs(curl)) + 0.074 * bow
        let cup = (leaf ? Float(-0.16) : -0.035) + 0.11 * bow + u * (0.08 + 0.55 * curl)
        let p = center + (out * spread + pole * cup + tangent * sweep) * reach
        let width = tangent + pole * (0.65 * u - 0.21)
        let normal = pole - out * curl
        return (p, width * (0.106 * reach), normal * (0.052 * reach))
      }
    }
  }

  mutating func sunlight(_ cue: HeliosCue, _ sun: V, _ axis: V, _ side: V) {
    let strength = cue.charge * cue.waiting
    guard strength > 0 else { return }
    let up = V(0, 1, 0)
    // Rake across the sky from alternating sides. The outside rays
    // arrive last and vanish into the gold before the shoulders settle.
    let age = cue.clock.age
    let early = age < HeliosCue.first + 6
    let late = age > HeliosCue.second + 6
    let arrival = early ? HeliosCue.first : (late ? HeliosCue.last : HeliosCue.second)
    let span: Float = early ? 32 : (late ? 26 : 39)
    let remaining = arrival - age
    guard remaining < span, remaining > -5 else { return }
    let lean: Float = early ? 0 : (late ? -0.52 : 0.52)
    for i in -3...3 {
      let k = Float(i) / 3
      let u = 1 - (remaining + 4 * abs(k)) / span
      guard u > 0, u < 1 else { continue }
      let ray = up * (1.46 - 0.39 * k * k) + side * (lean + 0.88 * k)
      let bow = axis * (0.38 + 0.18 * k)
      // A short announcement freezes age mid-draw. Pull the remaining
      // distance into the socket as the caster plants for the shot.
      let offset = ray * (1 - u * u) + bow * (4 * u * (1 - u))
      let p = sun + offset * cue.waiting
      let velocity = ray * (2 * u) + bow * (8 * u - 4)
      let size = strength * sin(.pi * u)
      let arm = velocity * (0.14 * size)
      let width = cross(axis, ray) * (0.021 * size)
      sliver(p, arm, width, C(0.98, 0.53, 0.013, 1), C(1, 1, 0.78, 1))
    }
  }

  // Each collar has a broad dark trailing bevel and a knife edge of
  // incandescent orange. The gaps expose the white shaft as it rotates.
  private mutating func collar(
    _ center: V, _ pole: V, _ side: V, _ turn: Float, _ radius: Float, _ lip: Float
  ) {
    guard radius > 0.012, abs(lip) > 0.002 else { return }
    let up = cross(pole, side)
    // The bottom of the expanding cone runs along the grass as the top
    // keeps expanding. Leave room for the tilted bevel below its center.
    let depth = center.y - 0.032 - 1.5 * abs(lip * pole.y)
    let skirt = min(1, max(0, depth / (radius + 0.38 * abs(lip))))
    for i in 0..<4 {
      let start = turn + Float(i) * (.pi / 2)
      fold(9, C(0.053, 0.001, 0.023, 1), C(1, 0.20, 0.016, 1), C(1, 0.012, 0.008, 1)) { u in
        let a = start + 1.38 * u
        var out = side * cos(a) + up * sin(a)
        if out.y < 0 { out.y *= skirt }
        let p = center + out * radius + pole * ((u - 0.5) * 1.63 * lip)
        let width = pole * (0.68 * lip) - out * (0.38 * abs(lip))
        let ridge = (out * lip + pole * (0.38 * abs(lip))) * 0.32
        return (p, width, ridge)
      }
    }
  }

  mutating func chamber(_ cue: HeliosCue, _ center: V, _ pole: V, _ side: V, _ r: Float) {
    let load = cue.charge * (1 - cue.open)
    guard load > 0.002 else { return }
    let up = cross(pole, side)
    for i in 0...2 {
      let k = Float(i)
      let sign: Float = i == 1 ? -1 : 1
      let u = (0.037 * cue.time + k / 3).truncatingRemainder(dividingBy: 1)
      let weight = load * sin(.pi * u)
      let pull = (1 - u) * (1 - 0.43 * cue.squeeze)
      let hub = center + pole * ((0.56 * pull - 0.14) * load)
      let radius = r * 0.90 + 0.33 * pull * load
      collar(hub, pole, side, sign * (cue.time * 0.12 + 1.9 * u), radius, 0.079 * weight)
      let orbit = radius + 0.18 * pull * load
      let clearance = hub.y - 0.036 - 0.18 * weight
      for j in 0..<5 {
        let a = Float(j) * 1.2566 + sign * 3.5 * u + 2.41 * k
        var out = side * cos(a) + up * sin(a)
        if out.y < 0 { out.y *= min(1, max(0, clearance / orbit)) }
        let p = hub + out * orbit
        let tangent = cross(pole, out)
        let v = tangent * (sign * 0.12) - (out + pole) * 0.055
        sliver(p, v * weight, out * (0.041 * weight), C(0.23, 0.004, 0.033, 1), C(1, 0.30, 0.04, 1))
      }
    }
  }

  mutating func shocks(
    _ cue: HeliosCue, _ start: V, _ end: V, _ pole: V, _ side: V,
    _ head: Float, _ tail: Float, _ power: Float
  ) {
    // A succession of cones chases the leading edge down the barrel.
    for i in 0..<7 {
      let k = Float(i)
      let u = (cue.fire - 2.8 * k) / 7
      guard u > tail && u < head else { continue }
      let size = power * sin(.pi * (u - tail) / (head - tail))
      let p = start + (end - start) * u
      collar(p, pole, side, k + 2.4 * u, (0.18 + 0.19 * size) * power, 0.092 * size)
    }
    // The thin outer skin shears off in hot splinters. Let them outrun
    // the collars but never the leading edge, even on a foreshortened lane.
    let up = cross(pole, side)
    for i in 0..<17 {
      let k = Float(i)
      let u = (cue.fire / (4.4 + sin(k)) + k * 0.382).truncatingRemainder(dividingBy: 1)
      let a = k * 2.4 + 0.63 * u
      let out = side * cos(a) + up * sin(a)
      let tip = tail + (head - tail) * u
      let trail = min(u, 0.18 + 0.14 * abs(cos(k))) * (head - tail)
      let size = power * sin(.pi * u)
      let width = cross(pole, out) * (0.026 * size)
      let arm = (end - start) * (0.5 * trail) + out * (0.038 * size)
      let at = start + (end - start) * tip
      let p = at + out * (power * (0.27 + 0.14 * u)) - arm
      sliver(p, arm, width, C(0.92, 0.018, 0.006, 1), C(1, 0.94, 0.52, 1))
    }
  }

  // The two outer sepals of the bud unspool around the ray. The nearest
  // coil alternates between its green blade and the pale sunlit ridge.
  mutating func solarFlutes(
    _ cue: HeliosCue, _ start: V, _ end: V, _ pole: V, _ side: V,
    _ head: Float, _ tail: Float, _ power: Float
  ) {
    let span = end - start
    let up = cross(pole, side)
    let turn = 0.31 * cue.fire
    let flash = C(1, 1, 0.74, 1)
    let shade = C(0.009, 0.37, 0.12, 1)
    let jade = C(0.19, 0.96, 0.26, 1)
    for leaf: Float in [0, .pi] {
      fold(24, jade, flash, shade) { u in
        let f = tail + (head - tail) * u
        let phase = turn + leaf - f * 7.1
        let out = side * cos(phase) + up * sin(phase)
        let sideward = cross(pole, out)
        let radius = power * (0.11 + 0.19 * sin(u * .pi) + 0.044 * cos(1.4 * phase))
        let anchor = start + span * f + out * radius
        return (anchor, sideward * (0.11 * power), out * (0.026 * power))
      }
    }
    // A hot ring of pollen rolls along the entering wave, followed by a
    // smaller one. Each sprays outwards as it arrives at the defender.
    for i in 0..<2 {
      let age = cue.fire - Float(i) * 5
      let travel = min(1, max(0, age / cue.flight))
      let arrival = age - cue.flight
      let flare = smooth(arrival, 0, 7)
      let strength = smooth(age, 0, 2) * (1 - flare) * power
      guard strength > 0 else { continue }
      let center = start + span * travel + pole * (0.24 * flare)
      for j in 0..<11 {
        let k = Float(j)
        let a = 0.5712 * k + 0.47 * Float(i) + 0.61 * travel
        let out = up * cos(a) + side * sin(a)
        let p = center + out * (0.23 + 0.54 * flare + 0.041 * sin(k * 2.4))
        let arm = (pole * (1 - travel) + out * (travel + 0.13)) * (0.19 * strength)
        let rib = cross(pole, out) * (0.033 * strength)
        sliver(p, arm, rib, C(1, 0.56, 0.021, 1), flash)
      }
    }
  }

  mutating func rupture(_ cue: HeliosCue, _ mark: V, _ axis: V, _ side: V) {
    let t = cue.strike
    guard t > 0 else { return }
    let up = V(0, 1, 0)
    if cue.solar {
      let u = smooth(t, 0, 16)
      let p = mark + axis * (0.36 * u) + up * (0.55 * u)
      let size = 1.33 * smooth(t, 0, 5) * (1 - smooth(t, 9, 21))
      bloom(p, axis, side, -1.6 * u, size, 1 - 2 * u)
    } else {
      for i in 0...1 {
        let u = (t - 6 * Float(i)) / 13
        guard u > 0 && u < 1 else { continue }
        let move = u * (2 - u)
        let size = sin(.pi * u)
        let p = mark + axis * (0.89 * move)
        collar(p, axis, side, 2.1 * u + Float(i), 0.21 + 0.74 * move, 0.17 * size)
      }
    }

    // Launch from the stationary bruise. Sunlit leaves tumble and show
    // their pale backs. The red fragments race ahead and cool to cinders.
    for i in 0..<(cue.solar ? 12 : 37) {
      let k = Float(i)
      let a = k * 2.39996
      let life = (cue.solar ? Float(21) : 14) + 3.2 * sin(k * 7)
      let delay = Float(i % 4) * (cue.solar ? 1.2 : 2.3)
      let u = (t - delay) / life
      guard u > 0, u < 1 else { continue }
      let out = side * cos(a) + axis * sin(a)
      let bias: Float = cue.solar ? 0.29 : 0.82
      let push = (out + axis * bias) * (0.87 + 0.31 * sin(k * 3.4))
      let rise: Float = cue.solar ? 0.79 + 0.43 * cos(k) : 0.46 + 0.37 * sin(k * 5.1)
      let drop = mark.y - 0.054
      let p = mark + push * u + up * (u * (4 * rise * (1 - u) - drop))
      let size = smooth(u, 0, 0.16) * (1 - smooth(u, 0.62, 1))
      let tangent = cross(up, out)
      if cue.solar {
        let spin = k + (7 + 4 * sin(k)) * u
        let dir = out * cos(spin) + up * sin(spin)
        let roll = tangent * cos(0.73 * spin) + cross(dir, tangent) * sin(0.73 * spin)
        let r = (0.081 + 0.048 * abs(sin(k))) * size
        let mid = cross(dir, roll)
        fold(4, C(0.027, 0.38, 0.055, 1), C(1, 1, 0.21, 1), C(0.53, 0.93, 0.06, 1)) { f in
          let along = 2 * f - 1
          let at = p + (dir * along + mid * (0.45 * along * along)) * r
          return (at, roll * (0.54 * r), mid * (0.23 * r))
        }
      } else {
        let velocity = push + up * (4 * rise * (1 - 2 * u) - drop)
        let arm = velocity * (0.094 * size * (1 - 0.59 * u))
        let hue = C(1 - 0.57 * u, 0.88 * (1 - u), 0.19 * (1 - u), 1)
        sliver(p, arm, tangent * (0.037 * size), C(0.64 - 0.49 * u, 0.009, 0.016, 1), hue)
      }
    }
  }

  // Paired scuffs peel away from the feet and fall to blade height.
  mutating func divot(_ base: V, _ dir: V, _ side: V, _ age: Float, _ power: Float) {
    guard age > 0 && age < 17 else { return }
    let up = V(0, 1, 0)
    for i in 0..<18 {
      let k = Float(i)
      let rail = i.isMultiple(of: 2) ? side : -side
      let u = (age - 0.14 * k) / (11 + 3 * cos(k))
      guard u > 0 && u < 1 else { continue }
      let toe = base + rail * 0.17
      let path = dir * (0.67 + 0.37 * cos(k * 2)) + rail * (0.31 + 0.26 * sin(k * 1.76))
      let rise = 0.36 + 0.22 * cos(k * 4.72)
      let p = toe + (path * u + up * (rise * 4 * u * (1 - u))) * power
      let spin = k + u * 9
      let arm = (dir * sin(spin) + up * cos(spin)) * 0.068
      let size = power * sin(.pi * u)
      sliver(
        p, arm * size, rail * (0.039 * size), C(0.092, 0.027, 0.009, 1), C(0.48, 0.73, 0.07, 1))
    }
  }
}

extension BattleInk {
  mutating func drawHelios(
    _ beat: BattleBeat, root: V, target: V, view: V, axis: V, aim: () -> (mouth: V, rise: Float)
  ) -> Bool {
    guard let cue = HeliosCue(beat) else { return false }
    guard !beat.missed, cue.charge > 0, beat.impact < 37 else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let solar = cue.solar
    let h = beat.impact
    let t = cue.strike
    let cast = cue.cast()
    // Field applies compression and bank before pitch and yaw. Root already
    // contains the rendered lift, including the .012 stage offset.
    let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
    let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
    let yaw = simd_quatf(angle: cast.yaw + (beat.side > 0 ? 2.215 : -0.927), axis: up)
    let height: Float = beat.side > 0 ? 0.91 : 0.71
    let depth: Float =
      (beat.side > 0 ? 0.61 : 0.76) + 0.065 * cue.aim * (1 - cue.open)
    let socket = V(0, height * (1 - cast.action.x), depth * (1 + 0.31 * cast.action.x))
    let shot = solar ? aim() : nil
    let gather = up * (0.43 * cue.charge * (1 - cue.aim))
    let start =
      shot.map { $0.mouth + gather + axis * 0.11 } ?? (root + (yaw * pitch * bank).act(socket))
    let rise = up * (shot?.rise ?? 0)

    // Track the live victim with the beam. Undo the tilted .52 chest
    // transform for the contact light, pressure shell and detached debris.
    let victim = cue.recoil(knockout: beat.knockout)
    let facing = victim.yaw + (beat.side > 0 ? -0.927 : 2.215)
    let pivot = up * cos(victim.tilt) + V(sin(facing), 0, cos(facing)) * sin(victim.tilt)
    let shift = axis * victim.position.y + side * victim.position.x
    let chest = target + shift - pivot * (0.52 * victim.scale) + up * (0.52 - victim.lift)
    let inset = axis * (beat.side > 0 ? 0.43 : 0.29)
    let mark = chest - inset + rise
    let end = target - inset + axis * (0.23 * smooth(t, 0, 5)) + rise
    let span = end - start
    let pole = length_squared(span) > 0.0001 ? normalize(span) : axis
    let radial = cross(up, pole)
    let across = length_squared(radial) > 0.0001 ? normalize(radial) : side
    let head = min(1, max(0, cue.fire / cue.flight))
    let tail = smooth(h, solar ? 14 : 16, solar ? 19 : 21)
    let power = cue.open * (1 - tail)
    let load = cue.charge * cue.feed
    let pulse = solar ? cue.catchLight : 0.5 + 0.5 * cos(cue.time * 0.37)
    var mesh = HeliosSkin(view)
    if solar {
      // The whorls cup the growing sun, close down to a bud and fold
      // back as the reserve empties through the narrow throat.
      let focus = cue.focus
      let drain = smooth(cue.fire, 0, cue.flight)
      let stored = 0.14 + 0.095 * cue.aim + 0.037 * pulse
      let r = stored * (1 - 0.23 * focus - 0.41 * drain) * load
      let normal = normalize(pole + up * (1.61 * (1 - cue.aim)))
      let turn = 0.029 * min(cue.time, 198) + 0.46 * drain
      let size = load * (0.83 + 0.09 * pulse - 0.26 * focus - 0.17 * drain)
      let curl = 0.34 * cue.aim + 0.59 * focus - 1.76 * drain - 0.22 * pulse
      mesh.sunlight(cue, start, axis, side)
      mesh.bloom(start, normal, across, turn, size, curl)
      mesh.core(cue, start, normal, across, r)
    } else {
      let r = (0.21 + 0.065 * cue.aim - 0.093 * cue.squeeze + 0.018 * pulse) * load
      mesh.core(cue, start, pole, across, r)
      mesh.chamber(cue, start, pole, across, r)
      let plant = root - axis * cast.position.y - side * cast.position.x
      let skid = V(plant.x, 0.044, plant.z) + axis * 0.12
      mesh.divot(skid, -axis, side, cue.fire - 2, 0.82)
      let heels = V(chest.x, 0.044, chest.z) + axis * 0.49 - side * 0.11
      mesh.divot(heels, axis, side, t - 11, 1.12)
    }
    if power > 0.001, head > tail, length_squared(span) > 0.0001 {
      mesh.shaft(cue, start, end, pole, across, head, tail, power)
      if solar {
        mesh.solarFlutes(cue, start, end, pole, across, head, tail, power)
      } else {
        mesh.shocks(cue, start, end, pole, across, head, tail, power)
      }
    }
    mesh.rupture(cue, mark, axis, side)
    mesh.paint(&self)

    let tint = solar ? C(0.85, 1, 0.097, 1) : C(1, 0.13, 0.023, 1)
    var light = Impact(tint: tint)
    var wake = C.zero
    if t >= 0 && t < 27 {
      let direction = normalize(axis + up * (solar ? 0.37 : -0.13))
      light.source = C(mark, t + 1)
      light.impulse = C(direction, 1.17)
      let u = min(1, t / 19)
      let push = mark + axis * (1.46 * u * (2 - u))
      let fall = solar ? up * ((mark.y - 0.08) * smooth(t, 0, 9)) : V.zero
      wake = C(push - fall, 1 - u)
    }
    let draft = load * (0.31 + 0.11 * pulse + 0.27 * cue.open)
    let front = start + span * head
    let rush = power * (solar ? 0.76 : 0.83)
    illuminate(light)
    bend(axis, C(start - axis * 0.19, draft), C(front, rush), wake)
    return true
  }
}

// Let the coals rise with the sternum. On a short announcement, finish
// opening the wings before throwing them, without predicting the HP edge.
private struct SacredFireCue {
  let clock: MoveTimeline
  let heat, spread, release, time: Float
  var strike: Float { release - 5 }
  var fold: Float { smooth(release, 0, 4) }

  init(_ beat: BattleBeat) {
    let h: Float = beat.missed ? -1 : beat.impact
    clock = MoveTimeline(age: beat.age, hit: h)
    time = beat.running
    let hold: Float = 1 - smooth(beat.age, 216, 263)
    let load: Float = smooth(beat.age, 5, 102) * hold
    let rise: Float = smooth(beat.age, 83, 197) * hold
    let catchUp: Float = 4 * (1 - rise)
    release = h - catchUp
    let open: Float = smooth(h, 0, max(1, catchUp))
    heat = load + (1 - load) * open
    spread = rise + (1 - rise) * open
  }

  func cast() -> Pose {
    var p: Pose = Pose(position: .zero, yaw: 0)
    let sink: Float = heat * (1 - spread) * (1 - fold)
    let arch: Float = spread * (1 - fold)
    let drive: Float = smooth(release, 0, 5) * (1 - smooth(release, 7, 19))
    let hop: Float = smooth(release, 0, 3) * (1 - smooth(release, 3, 11))
    let land: Float = smooth(release, 8, 12) * (1 - smooth(release, 13, 24))
    let step: Float = clock.envelope(.hit, 21, 26, 26, 32)
    let advance: Float = smooth(release, 0, 9) * (1 - smooth(clock.hit, 20, 32))
    p.position = V2(0.055 * sink - 0.045 * step, 0.19 * advance - 0.11 * heat * (1 - fold))
    p.tilt = 0.18 * sink - 0.24 * arch + 0.26 * drive + 0.09 * land
    p.yaw = 0.27 * sink - 0.14 * arch + 0.11 * drive - 0.08 * step
    p.action.x = 0.24 * sink + 0.2 * land
    p.action.y = 0.84 * arch + 0.94 * drive
    p.action.z = 0.09 * sink - 0.064 * drive + 0.05 * step
    p.lift = 0.105 * arch + 0.19 * hop + 0.06 * step + 0.32 * abs(p.tilt)
    p.flash = 0.10 * sink + 0.21 * arch + 0.29 * hop
    return p
  }

  func recoil(knockout: Bool) -> Pose {
    var p: Pose = Pose(position: .zero, yaw: 0)
    let t: Float = strike
    guard t > 0 else { return p }
    // Catch under the chest, turn in the updraft and take the weight
    // on the rear foot. A faint never takes the return step.
    let catchFire: Float = smooth(t, 0, 2) * (1 - smooth(t, 2, 6))
    let u: Float = min(1, max(0, (t - 1) / 11))
    let lift: Float = 4 * u * (1 - u)
    let land: Float = smooth(t, 9, 13) * (1 - smooth(t, 14, 20))
    let home: Float = knockout ? 0 : smooth(clock.hit, 23, 36)
    let step: Float = 4 * home * (1 - home)
    p.position = V2(0.09, -0.38) * (u * (2 - u) * (1 - home))
    p.tilt = -0.19 * catchFire - 0.28 * lift + 0.17 * land
    p.yaw = 0.31 * lift + 0.14 * land - 0.095 * step
    p.action.x = 0.17 * catchFire + 0.26 * land
    p.action.z = 0.16 * lift - 0.08 * step
    p.lift = 0.25 * lift + 0.087 * step + 0.34 * abs(p.tilt)
    p.flash = 0.56 * catchFire + 0.17 * lift
    if knockout {
      p.flash += smooth(clock.hit, 32, 61)
      p.lift += 0.57 * smooth(clock.hit, 33, 78)
      p.scale *= 1 - smooth(clock.hit, 50, 78)
    }
    return p
  }
}

private extension HeliosSkin {
  func flameEdge(_ power: Float) -> C { C(1, 0.085, 0.008, power) }
  func flameHeart(_ power: Float) -> C { C(1, 0.94, 0.48, power) }

  mutating func wings(_ cue: SacredFireCue, _ center: V, _ across: V, _ axis: V) {
    let up: V = V(0, 1, 0)
    let power: Float = cue.heat * (1 - cue.fold)
    guard power > 0.005 else { return }
    let edge: C = flameEdge(power)
    let gold: C = C(1, 0.51, 0.026, power)
    let heart: C = flameHeart(power)
    // The two low cups draw inward. The leading quills uncurl first,
    // leaving long notches of sky between the trailing tips.
    for sign: Float in [-1, 1] {
      let out: V = across * sign
      let normal: V = cross(across, up)
      for i in 0..<5 {
        let k: Float = Float(i) * 0.25
        let open: Float = smooth(cue.spread, 0.27 * k, 0.79 + 0.21 * k)
        let phase: Float = cue.time * 0.18 - 3.1 * k + sign * 0.39
        let reach: Float = 0.32 + 0.23 * k + open * (0.79 - 0.48 * k)
        let height: Float = -0.11 - 0.14 * k + open * (1.21 - 1.02 * k)
        let width: Float = power * (0.074 + 0.049 * open)
        fold(9, edge, heart, gold) { u in
          let bow: Float = 4 * u * (1 - u)
          let flick: Float = 0.045 * sin(phase - 6 * u) * u * u
          let x: Float = reach * u + bow * 0.069 + flick
          let y: Float = height * u - bow * (0.10 + 0.08 * open) + flick
          let z: Float = -0.14 * u * u + 0.09 * bow * k
          let point: V = center + (out * x + up * y + axis * z) * power
          let span: V = out * (height + 0.74 * (2 * u - 1)) - up * reach
          let tip: Float = 1 - 0.72 * smooth(u, 0.46, 0.95)
          // Keep the bright ridge on the visible face of both mirrored folds.
          return (point, span * (-sign * width * tip), normal * (0.53 * width * tip))
        }
      }
    }
    let height: Float = power * (0.31 + 0.21 * cue.spread)
    fold(8, gold, heart, heart) { u in
      let curl: Float = 0.06 * sin(0.21 * cue.time - 5 * u) * u * power
      let p: V = center + up * (height * (u - 0.32)) + across * curl
      return (p, -across * (0.12 * power), cross(across, up) * (0.12 * power))
    }
  }

  mutating func firebolt(_ tail: V, _ front: V, _ width: V, _ spark: Float) {
    let up: V = V(0, 1, 0)
    fold(8, C(1, 0.38, 0.014, spark), C(1, 1, 0.91, spark), C(1, 0.89, 0.35, spark)) { u in
      let point: V = tail + (front - tail) * u
      let r: Float = (0.054 + 0.19 * u) * spark
      return (point, width * r, up * r)
    }
  }

  // At the landing the leading pair splits apart at grass height. Each
  // primary climbs on a different curl and leaves a slower ember behind.
  mutating func firePlumes(_ t: Float, _ mark: V, _ axis: V, _ across: V) {
    guard t > 0, t < 36 else { return }
    let up = V(0, 1, 0)
    let normal = cross(across, up)
    let base = V(mark.x, 0.094, mark.z)
    for sign: Float in [-1, 1] {
      let out = across * sign
      for i in 0..<6 {
        let n = Float(i)
        let age = t - 0.91 * n - (sign > 0 ? 0 : 1.13)
        guard age > 0, age < 29 else { continue }
        let reveal = smooth(age, 0, 9)
        let fall = smooth(age, 11, 29)
        let weight = smooth(age, 0, 4) * (1 - fall)
        let length = (1.19 - 0.113 * n) * reveal
        let rise = (0.78 + 0.235 * n) * reveal
        let width = 0.127 * weight
        let foot = base + out * (0.098 + 0.13 * reveal)
        let vein = C(1, 0.96 - 0.044 * n, 0.31, weight)
        let back = C(1, 0.41 - 0.052 * n, 0.014, weight)
        fold(11, flameEdge(weight), vein, back) { u in
          let v = u + (1 - u) * fall
          let bow = 4 * v * (1 - v)
          let flick = sin(6.4 * v - 0.38 * age + n) * v
          let x = length * (v + 0.21 * bow + flick * 0.051)
          let y = rise * v * v + 0.57 * fall + 0.092 * flick
          let z = (0.27 - 0.14 * n) * bow - 0.23 * v * v
          let p = foot + out * x + up * y + axis * z
          let feather = out * (1.01 * v) - up * (1.24 - 1.14 * v)
          let taper = sin(2.75 * u + 0.38) * (1 - 0.56 * fall)
          return (p, feather * (-sign * width * taper), normal * (0.74 * width * taper))
        }
        let cinder = smooth(age, 9, 29)
        if cinder > 0 {
          let catchLight = sin(.pi * cinder)
          let pin = base + out * (length * (1 - cinder * 0.29) + 0.29)
          let drift = up * (rise + 0.63 * cinder) - axis * (0.39 * cinder)
          let spark = (out * (0.1 * cos(age * 0.31)) + up * 0.113) * catchLight
          sliver(
            pin + drift, spark, across * (0.028 * catchLight),
            flameEdge(catchLight), flameHeart(catchLight))
        }
      }
    }
  }

  mutating func flare(_ t: Float, _ mark: V, _ axis: V, _ across: V) {
    guard t >= 0, t < 26 else { return }
    let up: V = V(0, 1, 0)
    let flash: Float = 1 - smooth(t, 2, 8)
    if flash > 0 {
      let reach: Float = 0.22 + 0.68 * smooth(t, 0, 6)
      for i in -2...2 {
        let k: Float = Float(i) * 0.5
        let ray: V = across * (0.66 * k) + up * (1 - 0.47 * abs(k))
        let width: V = across - up * (0.65 * k)
        fold(5, flameEdge(flash), flameHeart(flash), C(1, 0.7, 0.09, flash)) { u in
          let p: V = mark + ray * (reach * u) - up * (0.23 * flash) + axis * (0.19 * u * u)
          return (p, -width * (0.13 * flash), cross(across, up) * (0.11 * flash))
        }
      }
    }
    for i in 0..<11 {
      let k: Float = Float(i)
      let a: Float = k * 2.4
      let u: Float = (t - Float(i % 4)) / (16 + Float(i % 7))
      guard u > 0, u < 1 else { continue }
      let fade: Float = smooth(u, 0, 0.13) * (1 - smooth(u, 0.48, 1))
      let drift: V = across * (0.6 * cos(a)) + axis * (0.25 + 0.20 * sin(a))
      let rise: Float = u * (1.47 + 0.33 * sin(a) - 0.79 * u)
      let p: V = mark + drift * (u * (2 - u)) + up * rise
      let arm: V = up * (0.055 - 0.036 * u) + across * (0.023 * sin(8 * u + a))
      sliver(p, arm * fade, across * (0.021 * fade), flameEdge(fade), flameHeart(fade))
    }
  }
}

extension BattleInk {
  mutating func drawSacredFire(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, axis: V
  ) -> Bool {
    guard !beat.missed, !beat.collapse else { return true }
    let cue: SacredFireCue = SacredFireCue(beat)
    let t: Float = cue.strike
    guard cue.heat > 0, t < 36 else { return true }
    let up: V = V(0, 1, 0)
    let side: V = cross(up, axis)
    let across: V = normalize(right + side * (dot(side, right) * 0.38))
    let start: V = root + axis * 0.48 + up * (0.27 + 0.43 * cue.spread)
    // Remove the receiver's rebound so the cinders leave the strike point.
    let delta: Pose = cue.recoil(knockout: beat.knockout)
    let facing: Float = delta.yaw + (beat.side > 0 ? -0.927 : 2.215)
    let pivot: V = up * cos(delta.tilt) + V(sin(facing), 0, cos(facing)) * sin(delta.tilt)
    let shift: V = axis * delta.position.y + side * delta.position.x
    let chest: V = target + shift - pivot * 0.52 + up * (0.52 - delta.lift)
    let mark: V = chest - axis * 0.30
    let travel: Float = min(1, max(0, cue.release / 5))
    let front: V = start + (mark - start) * travel + up * (0.29 * travel * (1 - travel))
    var skin: HeliosSkin = HeliosSkin(view)
    skin.wings(cue, start, across, axis)
    let spark: Float = smooth(cue.release, 0, 2) * (1 - smooth(t, 0, 3))
    if spark > 0 {
      let trail: Float = smooth(cue.release, 2, 7)
      let tail: V = start + (mark - start) * trail
      skin.firebolt(tail, front, side, spark)
    }
    skin.flare(t, mark, axis, across)
    skin.paint(&self)
    if t > 0 {
      // Both fans share one footprint as the camera widens for large
      // battlers. The in-flight streak above still spans the whole lane.
      let first = vertices.count
      var landing = HeliosSkin(view)
      landing.firePlumes(t, mark, axis, across)
      landing.paint(&self)
      anchorPlates(from: first, at: mark)
    }
    if t >= 0, t < 17 {
      var light: Impact = Impact(tint: C(1, 0.36, 0.035, 1))
      light.source = C(mark, t + 1)
      light.impulse = C(normalize(axis + up * 0.74), 0.93)
      illuminate(light)
    }
    let gust = smooth(t, 0, 3) * (1 - smooth(t, 4, 16))
    let sweep = smooth(t, 1, 21)
    let rise = 0.83 * sin(.pi * sweep)
    let foot = V(mark.x, 0.08, mark.z)
    let out = across * (0.21 + 0.92 * sweep)
    if t >= 2 {
      let lit = C(1, 0.34, 0.028, 0.78 * rise)
      let first = vertices.count
      for sign: Float in [-1, 1] {
        let crest = foot + out * sign
        arcLight(crest, view, 0.43, lit)
        let tip = crest + up * (0.74 * rise) - axis * 0.21
        let mid = crest + up * (0.27 * rise)
        strip([foot, mid, tip], [.zero, across * (sign * 0.18 * rise), .zero], lit, 1)
      }
      anchorPlates(from: first, at: mark)
      bend(axis, C(foot, gust), C(foot + out, rise), C(foot - out, rise))
    } else {
      bend(axis, C(start, 0.24 * cue.heat * (1 - cue.fold)), C(front, spark * 0.66), C(mark, gust))
    }
    return true
  }
}
