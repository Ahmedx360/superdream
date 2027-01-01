import simd

// Pain Split and Skill Swap. Pain Split waits on the HP write: both fighters
// feed one thorned knot and the confirmed edge halves it. Skill Swap is a
// status move and runs on the announcement clock alone. Local x runs toward
// the near sideline and y along the attack lane.
private struct Exchange {
  // Pain Split
  static let latch: Float = 62
  static let apart: Float = 9  // ticks the halves hang open after the write
  static let land: Float = 16
  static let rest: Float = 59
  // Skill Swap
  static let lag: Float = 9
  static let meet: Float = 74
  static let click: Float = 107
  static let leave: Float = 140
  static let home: Float = 156

  let pain: Bool
  let side, age, hit, clock: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    side = beat.side
    switch beat.move.rawValue {
    case "pain split":
      pain = true
      age = beat.performanceAge
      hit = beat.missed ? -1 : beat.impact
      knockout = beat.knockout && !beat.missed
      clock = Self.elapsed(age, held: beat.scriptMove != 0) + max(0, hit)
    case "skill swap":
      pain = false
      age = beat.age * (215 / beat.statusDuration)
      hit = -1
      knockout = false
      clock = age
    default: return nil
    }
  }

  // The announcement slows to a crawl while a long health bar plays out.
  // Undo that easing so the knot keeps its pulse for the whole wait.
  private static func elapsed(_ age: Float, held: Bool) -> Float {
    guard held, age > 182 else { return age }
    let end = min(age, 212)
    let step = (end - 182) / 32
    var sum: Float = 182
    for i in 0..<32 {
      sum += step / (1 - 0.976 * smooth(182 + (Float(i) + 0.5) * step, 182, 202))
    }
    return sum + max(0, age - 212)
  }

  static func bump(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  static func hop(_ t: Float, _ a: Float, _ span: Float) -> Float {
    let u = min(1, max(0, (t - a) / span))
    return 4 * u * (1 - u)
  }

  // MARK: Pain Split cues

  // An early write skips the build-up. Catch up over a few ticks, then split.
  private func soon(_ x: Float) -> Float { x + (1 - x) * smooth(hit, 0, 4) }
  // The target may gain HP instead, and then no damage edge ever arrives.
  // Share the knot out quietly, with no flinch.
  private var softOpen: Float { smooth(age, 214, 236) }
  private var softHome: Float { smooth(age, 234, 256) }
  var calm: Bool { hit < 0 }
  var near: Float { soon(smooth(age, 32, 48)) }
  var far: Float { soon(smooth(age, 47, Self.latch)) }
  var swell: Float { soon(0.52 * smooth(age, 62, 92) + 0.48 * smooth(age, 92, 168)) }
  var part: Float { max(softOpen, 1 - powf(1 - min(1, max(0, hit) / Self.apart), 2.4)) }
  var homing: Float {
    let u = min(1, max(0, (hit - Self.apart) / (Self.land - Self.apart)))
    return softHome + (1 - softHome) * u * u * (1.7 * u - 0.7)
  }
  var throb: Float {
    let x = (clock - 92).truncatingRemainder(dividingBy: 40)
    guard clock > 92 else { return 0 }
    let lub = Self.bump(x, 0, 3, 4, 13) + 0.72 * Self.bump(x, 11, 14, 15, 27)
    return lub * (1 - smooth(age, 210, 214)) * (1 - smooth(hit, 0, 4))
  }
  var strain: Float { smooth(age, 70, 150) * (1 - softOpen) * (1 - smooth(hit, 0, 8)) }

  func cast() -> Pose { pain ? ache(true) : trade(true) }
  func receive() -> Pose { pain ? ache(false) : trade(false) }

  private func ache(_ caster: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let live = 1 - smooth(hit, 0, 7)
    let t = hit
    if caster {
      // Curl over the hurt, then throw the chest open as it tears loose.
      let curl = Self.bump(age, 3, 22, 27, 40) * live
      let tear = Self.bump(age, 29, 40, 46, 66) * live
      let shiver = sin(age * 1.25) * Self.bump(age, 10, 22, 27, 38) * live
      p.position.y = -0.08 * curl + 0.13 * tear
      p.position.x = 0.022 * shiver
      p.tilt = 0.26 * curl - 0.23 * tear
      p.yaw = 0.18 * curl - 0.12 * tear + 0.03 * shiver
      p.action.x = 0.20 * curl - 0.06 * tear
      p.action.y = 0.55 * tear
      p.action.z = 0.05 * shiver
      p.lift = 0.10 * Self.hop(age, 30, 16) * live
    } else {
      // The hook only takes up the slack. Nothing hurts until the write.
      let tug = Self.bump(age, Self.latch - 2, Self.latch + 4, Self.latch + 6, 86) * live
      p.position.y = -0.09 * tug
      p.tilt = 0.10 * tug
      p.action.x = 0.05 * tug
    }
    // Tug of war: heels in, leaning off the line and dragged on each beat.
    p.position.y += -0.11 * strain - 0.045 * throb * strain
    p.tilt += -0.12 * strain + 0.075 * throb * strain
    p.action.x += 0.07 * strain + 0.055 * throb * strain
    p.yaw += (caster ? 0.10 : -0.10) * strain

    // The line goes slack, then an equal half lands on either chest.
    let sway = Self.bump(t, 1, 7, 10, Self.land)
    let land = Self.land
    let blow = Self.bump(t, land - 1, land + 2, land + 4, land + 15)
    let back = Self.bump(t, land - 1, land + 7, land + 18, Self.rest - 2)
    let air = Self.hop(t, land, 13)
    let buckle = Self.bump(t, land + 11, land + 15, land + 20, land + 31)
    let quake = sin((t - land) * 1.3) * Self.bump(t, land + 1, land + 3, land + 12, land + 28)
    let sigh = Self.bump(t, 44, 50, 51, Self.rest - 1)
    let weight: Float = caster ? 0.86 : 1
    p.position.y += 0.07 * sway - weight * 0.37 * back
    p.position.x += 0.035 * quake
    p.tilt += 0.09 * sway - weight * 0.30 * blow + 0.20 * buckle - 0.045 * sigh
    p.yaw += (caster ? -0.26 : 0.26) * blow + 0.05 * quake
    p.action.x += 0.10 * blow + 0.24 * buckle - 0.05 * sigh
    p.action.y += 0.35 * air
    p.action.z += 0.05 * quake - 0.12 * blow
    p.lift += weight * 0.19 * air
    p.flash += 0.36 * Self.bump(t, land - 1, land + 1, land + 3, land + 11)
    // An unanswered share sinks in with one long breath.
    let breath = Self.bump(age, 236, 248, 250, 262) * live
    p.action.x += 0.05 * breath
    p.flash += 0.10 * breath
    return grounded(p)
  }

  // MARK: Skill Swap cues

  private func trade(_ caster: Bool) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // The user offers first. Its opposite number follows a beat behind.
    let t = age - (caster ? 0 : Self.lag) * (1 - smooth(age, 60, 100))
    let gather = Self.bump(t, 2, 14, 18, 30)
    let offer = Self.bump(t, 18, 33, 42, 58)
    let hollow = Self.bump(t, 44, 62, 140, 154)
    let look = Self.bump(t, 72, 86, 130, 146)
    let turn = sin(Self.swirl(age) * 3 * .pi)
    let jolt = Self.bump(age, Self.click - 1, Self.click + 3, Self.click + 5, Self.click + 17)
    let brace = Self.bump(age, 144, 152, 153, 159)
    let take = Self.bump(age, Self.home - 1, Self.home + 3, Self.home + 6, Self.home + 20)
    let hop = Self.hop(age, Self.home + 1, 14)
    let plant = Self.bump(age, 168, 172, 173, 181)
    let proud = Self.bump(age, 174, 184, 194, 209)
    let shake = sin((age - 176) * 0.62) * Self.bump(age, 175, 180, 188, 199)
    let hand: Float = caster ? 1 : -1
    p.position.y = -0.07 * gather + 0.10 * offer - 0.05 * hollow - 0.06 * jolt + 0.05 * brace
    p.position.y += -0.17 * take + 0.05 * proud
    p.position.x = 0.03 * turn * look * hand + 0.02 * shake
    p.tilt = 0.17 * gather - 0.21 * offer + 0.085 * hollow - 0.08 * jolt + 0.07 * brace - 0.20 * take
    p.tilt += 0.09 * plant - 0.075 * proud
    p.yaw = hand * (0.12 * gather + 0.13 * turn * look - 0.15 * take) + 0.13 * shake
    p.action.x = 0.17 * gather - 0.05 * offer + 0.085 * hollow + 0.05 * brace + 0.17 * plant - 0.03 * proud
    p.action.y = 0.55 * offer + 0.60 * hop + 0.32 * proud
    p.action.z = 0.045 * turn * look * hand + 0.05 * shake
    p.lift = 0.07 * Self.hop(t, 20, 18) + 0.20 * hop
    p.flash = 0.12 * Self.bump(t, 18, 26, 28, 42) + 0.30 * Self.bump(age, Self.home, Self.home + 2, Self.home + 5, Self.home + 18)
    return grounded(p)
  }
  static func swirl(_ t: Float) -> Float {
    let u = min(1, max(0, (t - meet) / (leave - meet)))
    return u * u * u * (u * (6 * u - 15) + 10)
  }

  // Field pitches and banks about the floor. Keep the low toes above it.
  private func grounded(_ pose: Pose) -> Pose {
    var p = pose
    let toe = 0.31 * abs(sin(p.tilt)) + 0.2 * abs(sin(p.action.z))
    p.lift += 0.62 * max(0, toe * (1 + 0.31 * p.action.x))
    return p
  }
}

extension BattleBeat {
  func poseExchange(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Exchange(self) else { return false }
    if missed && !casting { return true }
    let m = casting ? f.cast() : f.receive()
    let axis = casting ? forward : -forward
    let near = V2(-axis.y, axis.x) * side
    // Receding and advancing are mirrored for the target: local y is always
    // toward the opponent.
    let ahead = casting ? axis : -axis
    p.position += near * m.position.x + ahead * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    if !casting && f.knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

// MARK: - Solids

// Ink reads the actors' depth but never writes its own. Gather every lit
// triangle, drop the ones facing away and paint from the back.
private struct ExchangeForge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  struct Glaze {
    var dark, lit, sheen, shine: V
    var line: Float
    static let sinew = Glaze(
      dark: V(0.17, 0.002, 0.018), lit: V(0.66, 0.030, 0.055), sheen: V(0.10, 0.05, 0.05),
      shine: V(0.55, 0.50, 0.42), line: 0.72)
    static let thorn = Glaze(
      dark: V(0.095, 0.005, 0.018), lit: V(0.29, 0.034, 0.050), sheen: V(0.10, 0.06, 0.08),
      shine: V(0.42, 0.30, 0.30), line: 0.5)
    static let molten = Glaze(
      dark: V(1, 0.24, 0.02), lit: V(0, 0.38, 0.10), sheen: V(0, 0.10, 0.12), shine: V(0, 0.2, 0.4),
      line: 0.30)
    static let gold = Glaze(
      dark: V(0.42, 0.13, 0.008), lit: V(0.58, 0.50, 0.07), sheen: V(0.05, 0.17, 0.16),
      shine: V(0.3, 0.5, 0.75), line: 0.62)
    static let pearl = Glaze(
      dark: V(0.055, 0.12, 0.38), lit: V(0.38, 0.66, 0.60), sheen: V(0.20, 0.17, 0.06),
      shine: V(0.5, 0.4, 0.3), line: 0.60)
    static let sunlit = Glaze(
      dark: V(0.66, 0.10, 0.006), lit: V(0.34, 0.50, 0.04), sheen: V(0, 0.10, 0.08),
      shine: V(0, 0.2, 0.4), line: 0.35)
    static let moonlit = Glaze(
      dark: V(0.03, 0.30, 0.62), lit: V(0.24, 0.62, 0.38), sheen: V(0.2, 0.1, 0.04),
      shine: V(0.5, 0.2, 0.1), line: 0.35)
    static let turf = Glaze(
      dark: V(0.055, 0.12, 0.012), lit: V(0.32, 0.44, 0.045), sheen: .zero, shine: .zero, line: 0)
  }
  struct Chip {
    let a, b, c: Vertex
    let depth: Float
  }
  let view, half: V
  static let sun = simd_normalize(V(-0.42, 0.82, 0.38))
  var chips = [Chip]()

  init(_ view: V) {
    self.view = view
    half = normalize(view + Self.sun)
    chips.reserveCapacity(5000)
  }

  func shade(_ n: V, _ g: Glaze, heat: Float = 0, _ hot: V = V(1, 0.62, 0.16)) -> C {
    let key = smooth(dot(n, Self.sun), -0.60, 0.92)
    let line = 1 - smooth(max(0, dot(n, view)), 0.08, 0.42)
    let gloss = dot(n, half)
    var c = g.dark + g.lit * key + g.sheen * smooth(gloss, 0.62, 0.98)
    c += g.shine * smooth(gloss, 0.945, 0.992)
    c *= 1 - g.line * line
    c += (hot - c) * min(1, max(0, heat))
    return C(simd_clamp(c, .zero, V(repeating: 1)), 1)
  }

  mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ bias: Float = 0) {
    guard dot(cross(b.position - a.position, c.position - a.position), view) > 1e-9 else { return }
    chips.append(
      Chip(a: a, b: b, c: c, depth: dot(a.position + b.position + c.position, view) + bias))
  }
  // Either winding. For flat pieces and open ribbons.
  mutating func either(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ bias: Float = 0) {
    face(a, b, c, bias)
    face(a, c, b, bias)
  }

  // One flat facet, turned away from the middle of its solid. Cut stones pick
  // up a second, faster glitter that runs over the facets as they turn.
  mutating func facet(_ a: V, _ b: V, _ c: V, _ core: V, _ g: Glaze, glitter: Float = 0) {
    var n = cross(b - a, c - a)
    guard length_squared(n) > 1e-14 else { return }
    n = normalize(n)
    let out = dot(n, a + b + c - core * 3) > 0
    if !out { n = -n }
    var color = shade(n, g)
    if glitter > 0 {
      let r = n * (2 * dot(n, view)) - view
      let spark = powf(0.5 + 0.5 * sin(9 * r.x + 7 * r.y - 5 * r.z), 5)
      let deep = 0.5 + 0.5 * sin(6 * r.y - 8 * r.x + 1.3)
      let rgb = V(color.x, color.y, color.z) * (0.52 + 0.62 * deep)
      color = C(simd_clamp(rgb + (V(repeating: 1) - rgb) * (spark * glitter * 0.8), .zero, V(repeating: 1)), 1)
    }
    let x = Vertex(position: a, color: color), y = Vertex(position: b, color: color)
    let z = Vertex(position: c, color: color)
    if out { face(x, y, z) } else { face(x, z, y) }
  }

  // A round section along a Catmull-Rom path. `heat` runs along its length.
  mutating func tube(
    _ path: [V], _ radii: [Float], _ ref: V, _ g: Glaze, cuts: Int = 8, steps: Int = 2,
    flat: Float = 1, closed: Bool = false, bias: Float = 0, hot: V = V(1, 0.62, 0.16),
    heat: (Float) -> Float = { _ in 0 }
  ) {
    guard path.count > 1, radii.count == path.count else { return }
    let last = path.count - 1
    func at(_ s: Float) -> (V, Float) {
      let i = min(last - 1, max(0, Int(s)))
      let u = s - Float(i)
      let b = path[i], c = path[i + 1]
      let a = i > 0 ? path[i - 1] : closed ? path[last - 1] : b * 2 - c
      let d = i + 2 <= last ? path[i + 2] : closed ? path[1] : c * 2 - b
      let m = (c - a) * 0.5, n = (d - b) * 0.5
      let k = u * u * (3 - 2 * u), v = 1 - u
      return (b + (c - b) * k + m * (v * v * u) - n * (u * u * v), radii[i] + (radii[i + 1] - radii[i]) * u)
    }
    var x = ref
    var row = [Vertex](), old = row
    let count = last * steps
    for j in 0...count {
      let s = Float(j) / Float(steps)
      let (p, r) = at(s)
      let ahead = at(min(Float(last), s + 0.06)), back = at(max(0, s - 0.06))
      let run = ahead.0 - back.0
      guard length_squared(run) > 1e-12 else { continue }
      let z = normalize(run)
      if closed { x = ref }
      x -= z * dot(x, z)
      if length_squared(x) < 1e-6 { x = cross(z, abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)) }
      x = normalize(x)
      let y = cross(z, x)
      let slope = max(-2.5, min(2.5, (ahead.1 - back.1) / length(run)))
      let glow = heat(s / Float(last))
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let n = normalize(x * (cos(a) / flat) + y * sin(a) - z * slope)
        row.append(.init(
          position: p + (x * (cos(a) * flat) + y * sin(a)) * r, color: shade(n, g, heat: glow, hot)))
      }
      if !old.isEmpty {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          face(old[i], old[k], row[k], bias)
          face(row[k], row[i], old[i], bias)
        }
      }
      old = row
    }
  }

  // Two pyramids on a shared waist: splinters, sparks and grass chips.
  mutating func shard(_ p: V, _ long: V, _ wide: V, _ g: Glaze, glitter: Float = 0) {
    guard length_squared(long) > 1e-9, length_squared(wide) > 1e-9 else { return }
    let deep = normalize(cross(long, wide)) * (length(wide) * 0.8)
    let ring = [wide, deep, -wide, -deep]
    for tip in [long, -long] {
      for i in 0..<4 {
        facet(p + ring[i], p + ring[(i + 1) % 4], p + tip, p, g, glitter: glitter)
      }
    }
  }

  // MARK: Half of the knot

  // Directions are in the knot's own frame: x along the lane, so the two
  // halves meet exactly while it is whole.
  static func knot(_ d: V, _ spin: Float) -> (radius: Float, crease: Float) {
    let a = atan2(d.z, d.y)
    let ring = sqrt(max(0, 1 - d.x * d.x))
    let coil = sin(3 * a + 5.2 * d.x + spin)
    let fine = sin(5 * a - 4.1 * d.x - 0.6 * spin)
    let fold = 1 - abs(coil)
    return (1 + ring * (0.13 * abs(coil) + 0.007 * fine) - 0.05, smooth(fold, 0.62, 0.97) * ring)
  }

  mutating func halfKnot(
    _ p: V, pole: V, x: V, y: V, sign: Float, _ size: Float, spin: Float, heat: Float,
    squash: Float, open: Float
  ) {
    guard size > 0.004 else { return }
    let rows = 16, cuts = 48
    // Wind the mesh with the coils, so no ridge is cut across its grain.
    func skin(_ b: Float, _ along: Float) -> (V, Float) {
      let a = along - 5.2 / 3 * sign * cos(b)
      let d = V(sign * cos(b), sin(b) * cos(a), sin(b) * sin(a))
      let (r, crease) = Self.knot(d, spin)
      return (pole * (cos(b) * r * squash) + (x * d.y + y * d.z) * r, crease)
    }
    var old = [Vertex](), row = old
    for j in 0...rows {
      let b = Float(j) / Float(rows) * (.pi / 2)
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let (q, crease) = skin(b, a)
        let e: Float = 0.03
        let bb = max(b, 0.02)
        let du = skin(bb + e, a).0 - skin(bb - e, a).0
        let dv = skin(bb, a + e).0 - skin(bb, a - e).0
        var n = cross(du, dv)
        n = length_squared(n) > 1e-14 ? normalize(n) : pole
        if dot(n, q) < 0 { n = -n }
        let wound = max(crease * (0.35 + 0.65 * heat), 0.5 * open * smooth(b, 1.35, 1.571))
        row.append(.init(position: p + q * size, color: shade(n, .sinew, heat: wound, V(1, 0.36 + 0.30 * heat, 0.05))))
      }
      if j > 0 {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          // The two halves have mirrored windings.
          either(old[i], old[k], row[k])
          either(row[k], row[i], old[i])
        }
      }
      old = row
    }
    // The cut face: a hot core, marbled out to a dark rind.
    guard open > 0.02, dot(pole, view) < 0 else { return }
    let bands: [(Float, V)] = [
      (0, V(1, 0.97, 0.72)), (0.22, V(1, 0.86, 0.34)), (0.46, V(1, 0.45, 0.06)),
      (0.68, V(0.86, 0.12, 0.035)), (0.86, V(0.42, 0.012, 0.035)), (0.93, V(1, 0.52, 0.30)),
      (1, V(0.30, 0.006, 0.03)),
    ]
    var inner = [Vertex]()
    for (k, band) in bands.enumerated() {
      var ring = [Vertex]()
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let rim = skin(.pi / 2, a).0
        let vein = 1 + 0.17 * sin(6 * a + spin) * sin(.pi * band.0)
        let dome = 0.06 * (1 - band.0 * band.0)
        let fibre = 0.86 + 0.14 * sin(17 * a + 9 * band.0)
        ring.append(.init(
          position: p + (rim * (band.0 * vein) - pole * dome) * size,
          color: C(simd_min(band.1 * fibre, V(repeating: 1)), 1)))
      }
      if k > 0 {
        for i in 0..<cuts {
          let n = (i + 1) % cuts
          either(inner[i], inner[n], ring[n], 0.02)
          either(ring[n], ring[i], inner[i], 0.02)
        }
      }
      inner = ring
    }
  }

  // MARK: The two abilities

  // A brilliant-cut stone in a ring of rays. z faces the viewer.
  mutating func sunstone(_ p: V, _ x: V, _ y: V, _ size: Float, _ spin: Float) {
    guard size > 0.004 else { return }
    let z = cross(x, y)
    func on(_ a: Float, _ r: Float, _ h: Float) -> V {
      p + (x * (cos(a) * r) + y * (sin(a) * r) + z * h) * size
    }
    let n = 8
    let step = 2 * Float.pi / Float(n)
    for i in 0..<n {
      let a = Float(i) * step - spin * 1.4, b = a + step, m = a + step / 2
      facet(on(a, 0.27, 0.36), on(b, 0.27, 0.36), on(0, 0, 0.36), p, .sunlit, glitter: 0.9)
      facet(on(a, 0.27, 0.36), on(b, 0.27, 0.36), on(m, 0.49, 0.22), p, .sunlit, glitter: 0.9)
      facet(on(a, 0.27, 0.36), on(m, 0.49, 0.22), on(m - step, 0.49, 0.22), p, .sunlit, glitter: 0.9)
      facet(on(m, 0.49, 0.22), on(m - step, 0.49, 0.22), on(a, 0.60, 0), p, .sunlit, glitter: 0.9)
      facet(on(a, 0.60, 0), on(b, 0.60, 0), on(m, 0.49, 0.22), p, .sunlit, glitter: 0.9)
      facet(on(a, 0.60, 0), on(b, 0.60, 0), on(0, 0, -0.5), p, .sunlit, glitter: 0.5)
    }
    var path = [V]()
    for i in 0...20 { path.append(on(Float(i) * (.pi / 10), 0.80, 0)) }
    tube(path, [Float](repeating: 0.088 * size, count: 21), z, .gold, cuts: 8, steps: 2, closed: true)
    for i in 0..<16 {
      let a = Float(i) * (.pi / 8) + spin
      let long: Float = i % 2 == 0 ? 0.62 : 0.32
      let w: Float = i % 2 == 0 ? 0.125 : 0.09
      let tip = on(a, 0.92 + long, 0)
      let left = on(a - w, 0.93, 0), right = on(a + w, 0.93, 0)
      let front = on(a, 1.0, 0.10), back = on(a, 1.0, -0.10)
      let core = on(a, 1.0, 0)
      facet(left, front, tip, core, .gold)
      facet(front, right, tip, core, .gold)
      facet(right, back, tip, core, .gold)
      facet(back, left, tip, core, .gold)
    }
  }

  // A crescent cradling a double-ended crystal.
  mutating func moonstone(_ p: V, _ x: V, _ y: V, _ size: Float, _ spin: Float) {
    guard size > 0.004 else { return }
    let z = cross(x, y)
    var path = [V](), width = [Float]()
    for i in 0...18 {
      let u = Float(i) / 18 * 2 - 1
      let a = .pi + u * 2.12
      let w = 0.315 * powf(max(0, 1 - u * u), 0.72)
      // Pull the horns round the crystal, thickest at the back.
      path.append(p + (x * (cos(a) * 0.98 + 0.12) + y * (sin(a) * 1.04)) * size)
      width.append(max(0.004, w) * size)
    }
    tube(path, width, z, .pearl, cuts: 12, steps: 2, flat: 0.62)
    // The prism turns on its long axis inside the horns.
    let lean = 0.22 + 0.07 * sin(spin * 0.8)
    let long = y * cos(lean) + x * sin(lean)
    let flat = x * cos(lean) - y * sin(lean)
    let middle = p + x * (0.20 * size)
    prism(middle, long, flat, z, size * 0.72, size * 0.25, spin * 1.3)
    for (i, h) in [Float(-1), 1].enumerated() {
      let a = spin * 0.9 + Float(i) * .pi
      let q = middle + (flat * (0.44 * cos(a)) + z * (0.44 * sin(a)) + long * (0.24 * h)) * size
      prism(q, long, flat, z, size * 0.22, size * 0.075, -spin)
    }
  }

  mutating func prism(_ p: V, _ up: V, _ x: V, _ z: V, _ long: Float, _ r: Float, _ spin: Float) {
    for i in 0..<6 {
      func edge(_ k: Int) -> V {
        let a = Float(k) * (.pi / 3) + spin
        return (x * cos(a) + z * sin(a)) * r
      }
      let a = edge(i), b = edge(i + 1)
      let h = up * (long * 0.50)
      facet(p + a - h, p + b - h, p + b + h, p, .moonlit, glitter: 0.85)
      facet(p + a - h, p + b + h, p + a + h, p, .moonlit, glitter: 0.85)
      facet(p + a + h, p + b + h, p + up * long, p, .moonlit, glitter: 0.85)
      facet(p + a - h, p + b - h, p - up * long, p, .moonlit, glitter: 0.85)
    }
  }

  mutating func fire(_ ink: inout BattleInk) {
    chips.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * chips.count)
    for c in chips {
      ink.vertices.append(c.a)
      ink.vertices.append(c.b)
      ink.vertices.append(c.c)
    }
  }
}

// Undo the live poses so launches and detached debris stay in the meadow.
private struct ExchangeStage {
  typealias V = BattleInk.V
  let base, mark, axis, near, view, right: V
  let up = V(0, 1, 0)
  let caster, victim: Pose

  init(_ f: Exchange, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V) {
    self.axis = axis
    self.view = view
    self.right = right
    near = cross(axis, V(0, 1, 0)) * f.side
    caster = f.cast()
    victim = f.receive()
    base = root - near * caster.position.x - axis * caster.position.y - V(0, caster.lift, 0)
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + victim.yaw * f.side
    let forward = V(sin(yaw), 0, cos(yaw))
    let pivot = V(0, 0.52 * cos(victim.tilt), 0) + forward * (0.52 * sin(victim.tilt))
    mark = target - pivot - near * victim.position.x + axis * victim.position.y
      - V(0, victim.lift, 0)
  }
  // A point `high` up the front of either fighter, following its pose.
  func chest(_ first: Bool, _ high: Float, _ out: Float) -> V {
    let p = first ? caster : victim
    let ahead = first ? axis : -axis
    let lean = high * sin(p.tilt) + out * cos(p.tilt)
    return (first ? base : mark) + near * p.position.x + ahead * (p.position.y + lean)
      + up * (p.lift + high * cos(p.tilt) - out * sin(p.tilt))
  }
  var middle: V { (base + mark) * 0.5 }
}

extension BattleInk {
  mutating func drawExchange(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Exchange(beat) else { return false }
    guard !beat.missed, f.pain ? f.hit < Exchange.rest && f.age < 262 : f.age < 213 else { return true }
    let stage = ExchangeStage(f, root, target, axis, view, right)
    var forge = ExchangeForge(view)
    if f.pain { painSplit(f, stage, &forge) } else { skillSwap(f.age, stage, &forge) }
    forge.fire(&self)
    return true
  }

  // MARK: - Pain Split

  private mutating func painSplit(_ f: Exchange, _ s: ExchangeStage, _ forge: inout ExchangeForge) {
    let up = s.up
    let t = f.hit
    let land = Exchange.land
    let red = C(1, 0.13, 0.07, 1)
    let size = 0.37 * f.swell * (1 + 0.115 * f.throb + 0.10 * Exchange.bump(t, 0, 1, 2, 6))
    let center = s.middle + up * (0.98 + 0.035 * sin(f.clock * 0.07)) + s.near * 0.22
    let part = f.part, homing = f.homing
    let chests = [s.chest(true, 0.60, 0.32), s.chest(false, 0.60, 0.32)]
    let spin = 0.55 + 0.012 * f.clock
    let flat = normalize(V(s.view.x, 0, s.view.z))
    let live: Float = homing < 1 ? 1 : 0

    // The hurt shows at the breast before anything leaves it.
    let ache = Exchange.bump(f.age, 6, 20, 30, 44) * (1 - smooth(t, 0, 3))
    if ache > 0.01 {
      for i in 0..<7 {
        let k = Float(i)
        let a = k * 0.9 + 0.35
        let dir = up * sin(a) + s.near * cos(a)
        let beat = 0.72 + 0.28 * sin(f.age * 0.55 + k)
        let from = chests[0] + s.axis * 0.06 + s.near * 0.16 + dir * 0.05
        let path = [
          from, from + (dir * 0.17 + s.axis * 0.13) * ache,
          from + (dir * (0.42 * beat) + s.axis * 0.12) * ache,
        ]
        forge.tube(path, [0.055 * ache, 0.038 * ache, 0.001], s.axis, .sinew, cuts: 6, steps: 3) { 0.7 * (1 - $0) }
      }
    }

    // Each half swings open toward the lens, then flies pole first.
    var poles = [V](), places = [V]()
    for i in 0..<2 {
      let sign: Float = i == 0 ? -1 : 1
      let out = s.axis * sign
      let open = part * (1 - smooth(homing, 0, 0.5)) * 1.02
      let hang = center + out * (0.46 * part) + up * (0.05 * part)
      let pole = normalize(out * cos(open) - flat * sin(open))
      let end = chests[i]
      let from = hang - out * (0.10 * Exchange.bump(t, 7, 10, 10, 12))
      let place = from + (end - from) * homing + up * (0.10 * sin(.pi * homing))
      poles.append(pole)
      places.append(place)
      let grow = size * (1 - 0.30 * homing) * live
      let x = normalize(up - pole * dot(up, pole))
      // Mirror y so the seam lines up while the knot is whole.
      let y = normalize(cross(s.axis, up) - pole * dot(cross(s.axis, up), pole))
      let heat = min(1, 0.30 * f.swell + 0.55 * f.throb + part)
      forge.halfKnot(
        place, pole: pole, x: x, y: y, sign: sign, grow, spin: spin, heat: heat,
        squash: 1 + 0.35 * smooth(homing, 0, 0.6), open: part)
      thorns(place, pole, x, y, sign, grow, f, &forge)
      sinew(i, chests[i], place + pole * (grow * 0.9), f, s, &forge)
    }
    crack(center, size, f, s, &forge)
    strands(places, poles, size, f, s, &forge)

    // Light and grass answer the pulse, then both landings alike.
    let pull = 0.42 * f.swell * (1 - homing) * (0.6 + 0.6 * f.throb)
    let wave = Exchange.bump(t, land - 1, land + 3, land + 5, land + 24)
    let reach = smooth(t, land, land + 22)
    if wave > 0 {
      bend(
        s.axis, C(s.base + up * 0.08 - s.axis * (0.2 + 0.7 * reach), 0.85 * wave),
        C(s.mark + up * 0.08 + s.axis * (0.2 + 0.7 * reach), 0.85 * wave))
    } else {
      bend(s.axis, C(V(center.x, s.base.y + 0.12, center.z), max(pull, 0.7 * part * live)))
    }
    if t >= land {
      illuminate(Impact(source: C(chests[1], t - land + 1), impulse: C(s.axis, 0.95), tint: red))
    } else if t >= 0 {
      illuminate(Impact(source: C(center, t + 1), impulse: C(up, 0.55), tint: C(1, 0.46, 0.12, 1)))
    } else {
      illuminate(Impact(tint: red))
    }
    if t >= land - 1 {
      for i in 0..<2 { wound(i, t - land, f, s, &forge) }
    } else if f.calm && homing > 0.8 {
      // No damage edge: the shares soak in as two slow rings.
      let u = smooth(f.age, 246, 262)
      for p in [s.base, s.mark] { hoop(p + up * (0.12 + 0.5 * u), 0.55, C(1, 0.30, 0.26, sin(.pi * u)), s) }
    }
  }

  private func thorns(
    _ p: V, _ pole: V, _ x: V, _ y: V, _ sign: Float, _ size: Float, _ f: Exchange,
    _ forge: inout ExchangeForge
  ) {
    guard size > 0.03 else { return }
    let spin = 0.55 + 0.012 * f.clock
    for i in 0..<10 {
      let k = Float(i) + (sign > 0 ? 0.37 : 0)
      let b = 0.42 + 0.98 * ((k * 0.618).truncatingRemainder(dividingBy: 1))
      let a = k * 2.39996 + 0.5
      let push = smooth(f.age, 84 + 6 * k, 112 + 6 * k)
      let grow = (push + (1 - push) * smooth(f.hit, 1, 5)) * (0.74 + 0.26 * sin(2.1 * k) + 0.34 * f.throb)
      guard grow > 0.03 else { continue }
      let d = pole * cos(b) + (x * cos(a) + y * sin(a)) * sin(b)
      let turn = normalize(cross(d, pole + x * 0.01))
      let r = ExchangeForge.knot(V(sign * cos(b), sin(b) * cos(a), sin(b) * sin(a)), spin).radius
      let long = size * 0.92 * grow
      let from = p + d * (size * (r - 0.05))
      let path = [
        from, from + d * (long * 0.38) + turn * (long * 0.02),
        from + d * (long * 0.74) + turn * (long * 0.14), from + d * long + turn * (long * 0.40),
      ]
      forge.tube(
        path, [size * 0.155, size * 0.105, size * 0.056, 0.001], turn, .thorn, cuts: 9, steps: 2,
        bias: size * 0.7 * smooth(abs(dot(d, forge.view)), 0.1, 0.5) * (dot(d, forge.view) > 0 ? 1 : -1)
      ) { 0.85 * smooth($0, 0.52, 1) }
    }
  }

  // Three strands laid up like rope. Swellings run in from the body and
  // the line rings like a plucked string on every beat.
  private func sinew(
    _ i: Int, _ from: V, _ to: V, _ f: Exchange, _ s: ExchangeStage, _ forge: inout ExchangeForge
  ) {
    let grown = i == 0 ? f.near : f.far
    guard grown > 0.02, f.homing < 0.98 else { return }
    let taut = smooth(f.age, 66, 128) + smooth(f.hit, 0, 4)
    let hang = 0.24 * (1 - min(1, taut)) - 0.16 * f.part * (1 - f.homing)
    let ring = 0.05 * f.throb * sin(f.clock * 1.9)
    let thin = 1 - 0.45 * f.part
    // The user's end grows out of its chest, the far one from the middle.
    func point(_ u: Float) -> V {
      let v = i == 0 ? u * grown : 1 - u * grown
      let bow = 4 * v * (1 - v)
      let snake = (1 - min(1, taut)) * sin(9 * v - f.age * 0.21) * 0.10 * bow
      return from + (to - from) * v - s.up * (hang * bow) + s.near * snake + s.up * (ring * sin(2 * .pi * v))
    }
    let n = 17
    for strand in 0..<3 {
      var path = [V](), width = [Float]()
      for j in 0...n {
        let u = Float(j) / Float(n)
        let v = i == 0 ? u * grown : 1 - u * grown
        let a = Float(strand) * 2.0944 + v * 11 + 0.02 * f.clock
        let wave = powf(0.5 + 0.5 * cos(2 * .pi * (v * 1.5 - f.clock * 0.026)), 7)
        let gorge = 1 + 0.62 * wave * smooth(f.age, 62, 84) * (1 - f.part)
        let taper = smooth(1 - u, 0, 0.18) * 0.92 + 0.08
        let r = 0.034 * gorge * thin * (grown < 1 ? taper : 1)
        path.append(point(u) + (s.up * cos(a) + s.near * sin(a)) * (r * 1.05))
        width.append(r)
      }
      let wide = grown
      forge.tube(path, width, s.up, .sinew, cuts: 7, steps: 2, hot: V(1, 0.34, 0.08)) { u in
        let v = i == 0 ? u * wide : 1 - u * wide
        return 0.55 * powf(0.5 + 0.5 * cos(2 * .pi * (v * 1.5 - f.clock * 0.026)), 7) * smooth(f.age, 62, 84)
      }
    }
    // A barbed head leads the way across.
    if grown < 1 || (i == 1 && f.age < 84 && f.hit < 0) {
      let tip = point(1), dir = normalize(tip - point(0.94))
      let bite = i == 1 ? 1 - smooth(f.age, 70, 84) : 1
      let live = i == 0 ? 1 - smooth(f.age, 46, 49) : bite
      let long = 0.17 * live
      forge.shard(tip + dir * long * 0.35, dir * long, s.up * (0.05 * live), .thorn)
      for k in 0..<3 {
        let a = Float(k) * 2.0944
        let out = s.up * cos(a) + s.near * sin(a)
        let root = tip + dir * (long * 0.2)
        forge.tube(
          [root, root + (out * 0.55 - dir * 0.2) * long, root + (out * 0.8 - dir * 0.85) * long],
          [0.032 * live, 0.02 * live, 0.001], dir, .thorn, cuts: 5, steps: 2) { 0.7 * $0 }
      }
    }
  }

  // The seam lets in light a little further with each beat of the wait.
  private func crack(_ p: V, _ size: Float, _ f: Exchange, _ s: ExchangeStage, _ forge: inout ExchangeForge) {
    let creep = 0.62 * smooth(f.age, 128, 200) + 0.06 * f.throb
    let run = max(creep, smooth(f.hit, 0, 2)) * (1 - smooth(f.part, 0.05, 0.4))
    guard run > 0.02, size > 0.05 else { return }
    let flat = normalize(s.view - s.axis * dot(s.view, s.axis))
    let crown = normalize(s.up - flat * dot(s.up, flat))
    for sign: Float in [1, -1] {
      // Down the front from the crown, and a short way over the back.
      let span = sign > 0 ? 3.0 * run : 0.7 * run
      var path = [V](), width = [Float]()
      let n = 20
      for j in 0...n {
        let u = Float(j) / Float(n)
        let a = sign * span * u
        let zig = (j % 2 == 0 ? Float(1) : -1) * 0.075 * (0.6 + 0.4 * sin(Float(j) * 2.7))
        let d = crown * cos(a) + flat * sin(a)
        path.append(p + (d * 1.07 + s.axis * zig) * size)
        width.append(size * (0.058 + 0.05 * smooth(f.hit, 0, 2)) * (1 - u * 0.92))
      }
      forge.tube(path, width, s.axis, .molten, cuts: 5, steps: 1) { _ in 0.55 }
    }
  }

  // Hot threads pull out between the faces, sag, then let go.
  private func strands(
    _ p: [V], _ poles: [V], _ size: Float, _ f: Exchange, _ s: ExchangeStage,
    _ forge: inout ExchangeForge
  ) {
    let give = smooth(f.homing, 0, 0.12) + smooth(f.age, 226, 238)
    guard f.part > 0.06, give < 1, size > 0.05 else { return }
    for i in 0..<7 {
      let k = Float(i)
      let a = k * 2.39996
      let r = size * (0.24 + 0.60 * abs(sin(k * 1.7)))
      func root(_ e: Int) -> V {
        let x = normalize(s.up - poles[e] * dot(s.up, poles[e]))
        let y = normalize(cross(s.axis, s.up) - poles[e] * dot(cross(s.axis, s.up), poles[e]))
        return p[e] + (x * cos(a) + y * sin(a)) * r
      }
      let from = root(0), to = root(1)
      let snap = smooth(f.part, 0.70 + 0.04 * k, 0.86 + 0.04 * k)
      var path = [V](), width = [Float]()
      for j in 0...8 {
        let u = Float(j) / 8
        let bow = 4 * u * (1 - u)
        path.append(from + (to - from) * u - s.up * (0.12 * f.part * bow * (0.4 + abs(cos(k)))))
        width.append(size * 0.105 * (1 - give) * max(0.02, 1 - bow * (0.55 * f.part + 0.45 * snap)))
      }
      forge.tube(path, width, s.up, .molten, cuts: 5, steps: 2) { 0.6 * abs(2 * $0 - 1) }
    }
  }

  // The same blow on either breast: a crown of torn petals, thorns that
  // bounce in the grass, and a ring rolling out from each pair of feet.
  private mutating func wound(
    _ i: Int, _ age: Float, _ f: Exchange, _ s: ExchangeStage, _ forge: inout ExchangeForge
  ) {
    let first = i == 0
    let foot = first ? s.base : s.mark
    let back = first ? -s.axis : s.axis
    let up = s.up
    // Detached: fixed where the half arrived.
    let hit = foot - back * 0.34 + up * 0.62
    let bloom = Exchange.bump(age, -1, 3, 5, 17)
    if bloom > 0.01 {
      let u = smooth(age, -1, 13)
      for k in 0..<11 {
        let q = Float(k)
        let a = q * (2 * .pi / 11) + 0.2
        let dir = up * cos(a) + s.near * sin(a)
        let long = (0.42 + 0.20 * abs(sin(q * 2.3))) * (0.35 + 0.65 * u)
        let start = hit + dir * (0.10 + 0.34 * u)
        let path = [
          start, start + dir * (long * 0.45) - back * (0.13 * bloom),
          start + dir * long - back * (0.02 + 0.10 * u),
        ]
        forge.tube(
          path, [0.018 * bloom, 0.082 * bloom, 0.001], s.axis, .sinew, cuts: 7, steps: 4, flat: 0.6
        ) { 0.9 * (1 - u) * (1 - $0 * 0.5) }
      }
      for k in 0..<2 {
        let v = smooth(age, Float(k) * 3 - 1, 13 + Float(k) * 4)
        ringed(hit - back * (0.06 + 0.12 * Float(k)), s.axis, 0.18 + 0.78 * v, C(1, 0.22, 0.10, (1 - v) * 1.1), s)
      }
    }
    let roll = smooth(age, 1, 30)
    if roll > 0 && roll < 1 {
      hoop(foot + up * 0.10, 0.34 + 1.0 * roll, C(1, 0.16, 0.10, 1.05 * (1 - roll)), s)
    }
    for k in 0..<15 {
      let q = Float(k)
      let a = q * 2.39996
      let life = 25 + 14 * abs(sin(q * 5.1))
      let time = age - 0.35 * Float(k % 4)
      guard time > 0, time < life else { continue }
      let dir = normalize(back * (0.35 + 0.5 * cos(q)) + s.near * sin(a) + s.axis * (0.55 * cos(a)))
      let speed = 0.026 + 0.022 * abs(sin(q * 3.3))
      let rise = 0.050 + 0.045 * abs(cos(q * 1.9))
      let gravity: Float = 0.0054
      let floor = s.base.y + 0.05
      // One ballistic arc and one low bounce.
      let drop = (rise + sqrt(rise * rise + 2 * gravity * (hit.y - floor))) / gravity
      let over = time - drop
      let y = over < 0
        ? hit.y + rise * time - 0.5 * gravity * time * time
        : floor + max(0, 0.040 * over - 0.5 * gravity * over * over)
      let slide = over < 0 ? time : drop + 0.45 * min(over, 14)
      var p = hit + dir * (0.16 + speed * slide)
      p.y = y
      let shrink = smooth(time, 0, 2) * (1 - smooth(time, life - 11, life))
      let turn = q + (over < 0 ? time * 0.42 : drop * 0.42 + 0.2 * min(over, 14))
      let long = dir * cos(turn) + up * sin(turn)
      let wide = normalize(cross(dir, up))
      let r = (0.075 + 0.045 * abs(sin(q * 7))) * shrink
      forge.shard(p, long * r, wide * (r * 0.30), k % 3 == 0 ? .molten : k % 3 == 1 ? .thorn : .sinew)
    }
    // Torn grass jumps with the feet.
    for k in 0..<9 {
      let q = Float(k)
      let time = age - 2 - Float(k % 3)
      let y = time * (0.045 + 0.02 * abs(sin(q * 4))) - 0.0024 * time * time
      guard time > 0, y > 0 else { continue }
      let dir = V(cos(q * 2.4), 0, sin(q * 2.4))
      let spin = time * 0.26 + q
      forge.shard(
        foot + dir * (0.30 + 0.024 * time) + up * (y + 0.04), (dir * cos(spin) + up * sin(spin)) * 0.062,
        cross(dir, up) * 0.018, .turf)
    }
  }

  // Broken light on the ground and around a strike.
  private mutating func hoop(_ p: V, _ r: Float, _ tint: C, _ s: ExchangeStage) {
    ringed(p, s.up, r, tint, s)
  }
  private mutating func ringed(_ p: V, _ normal: V, _ r: Float, _ tint: C, _ s: ExchangeStage) {
    guard tint.w > 0.01 else { return }
    let a = normalize(cross(normal, abs(normal.y) > 0.9 ? s.axis : s.up))
    let b = cross(normal, a)
    for part in 0..<3 {
      var path = [V](), width = [V]()
      for j in 0...18 {
        let t = (Float(j) / 18 * 1.12 + Float(part)) * 2.0944
        let out = a * cos(t) + b * sin(t)
        path.append(p + out * r)
        width.append((out * 0.6 + normal * 0.5) * (0.075 + 0.03 * sin(3 * t)))
      }
      strip(path, width, tint, 1)
    }
  }

  // MARK: - Skill Swap

  // Out of the breast, up beside the head, round the middle one and a half
  // times, and down into the other one's breast.
  private func abilityPath(_ t: Float, _ first: Bool, _ s: ExchangeStage) -> V {
    let lag: Float = first ? 0 : Exchange.lag
    let sign: Float = first ? -1 : 1
    let up = s.up
    let center = s.middle + up * 1.02 + s.near * 0.26
    let own = first ? s.base : s.mark, other = first ? s.mark : s.base
    let ahead = s.axis * -sign
    let from = own + ahead * 0.12 + up * 0.55
    let show = own + ahead * 0.58 + up * 1.05 + s.near * 0.10 + s.view * 0.60
    let to = other - ahead * 0.10 + up * 0.55
    let rise = smooth(t, 16 + lag, 42 + lag)
    let gather = smooth(t, 50 + lag * 0.4, Exchange.meet + 12)
    let turn = Exchange.swirl(t) * 3 * .pi
    let wide = 0.90 - 0.40 * Exchange.bump(t, Exchange.meet, 92, 121, Exchange.leave)
    let spoke = s.axis * cos(turn) + up * (sin(turn) * 0.88) + s.near * (0.20 * sin(turn))
    let orbit = center + spoke * (sign * wide)
    let lifted = from + (show - from) * rise + up * (0.10 * sin(.pi * rise))
    let p = lifted + (orbit - lifted) * gather
    let v = min(1, max(0, (t - Exchange.leave + 4) / (Exchange.home - Exchange.leave + 4)))
    let dive = v * v * (3 - 2 * v)
    return p + (to - p) * (dive * dive) + up * (0.34 * sin(.pi * v) * (1 - v))
  }

  private mutating func skillSwap(_ t: Float, _ s: ExchangeStage, _ forge: inout ExchangeForge) {
    let up = s.up
    let amber = C(1, 0.62, 0.10, 1), aqua = C(0.16, 0.72, 1, 1)
    let center = s.middle + up * 1.02 + s.near * 0.26
    let vertical = cross(s.view, s.right)
    var glows = [C](repeating: .zero, count: 2)

    for i in 0..<2 {
      let first = i == 0
      let lag: Float = first ? 0 : Exchange.lag
      let tint = first ? amber : aqua
      let glaze: ExchangeForge.Glaze = first ? .sunlit : .moonlit
      let own = first ? s.base : s.mark, other = first ? s.mark : s.base

      // Motes climb out of the grass into the breast as the user gathers.
      for k in 0..<12 {
        let q = Float(k)
        let u = (t - 3 - lag - q * 1.7) / 24
        guard u > 0, u < 1 else { continue }
        let a = q * 2.39996 + u * 3.4
        let r = 0.74 * (1 - u) * (1 - 0.4 * u) + 0.12
        let p = own + (s.axis * cos(a) + s.near * sin(a)) * r + up * (0.08 + 0.60 * u * u)
        let long = up * cos(3 * u + q) + s.near * sin(3 * u + q)
        forge.shard(p, long * (0.085 * sin(.pi * u)), s.axis * (0.026 * sin(.pi * u)), glaze, glitter: 0.6)
      }

      // The ability itself.
      if t > 15 + lag && t < Exchange.home + 3 {
        let grow = smooth(t, 16 + lag, 40 + lag)
        let sink = smooth(t, Exchange.home - 5, Exchange.home + 3)
        let near = Exchange.bump(t, Exchange.click - 3, Exchange.click, Exchange.click + 2, Exchange.click + 14)
        let size = 0.295 * grow * (1 - 0.92 * sink) * (1 + 0.24 * near)
        let p = abilityPath(t, first, s)
        let v = abilityPath(t + 0.5, first, s) - abilityPath(t - 0.5, first, s)
        let sway = 0.36 * sin(t * 0.075 + lag) * (1 - near) + 0.9 * (1 - grow) + min(0.32, max(-0.32, dot(v, s.right) * 5)) * (1 - near)
        let nod = 0.20 * sin(t * 0.06 + 1) - min(0.25, max(-0.25, v.y * 4)) * (1 - near)
        let face = normalize(s.view + s.right * sway + vertical * nod)
        let x0 = normalize(cross(vertical, face))
        let y0 = cross(face, x0)
        if first {
          forge.sunstone(p, x0, y0, size, t * 0.045)
        } else {
          // The horns stay open toward the sun, all the way round.
          var x = abilityPath(t, true, s) - p
          x -= face * dot(x, face)
          x = length_squared(x) > 1e-6 ? normalize(x) : x0
          forge.moonstone(p, x, cross(face, x), size * 1.08, t * 0.06)
        }
        glows[i] = C(V(p.x, max(s.base.y + 0.10, p.y - 0.62), p.z), 0.22 * grow * (1 - sink))
        flare(p + s.view * size, 0.60 * near + 0.42 * Exchange.bump(t, 36 + lag, 42 + lag, 43 + lag, 56 + lag), tint, s)
      }
      tail(t, first, s, &forge)

      // It drops in, and the new owner is lit from the feet up.
      let after = t - Exchange.home
      if after > -1 {
        for k in 0..<3 {
          let u = (after - 4 * Float(k)) / 24
          guard u > 0, u < 1 else { continue }
          let r = 0.62 - 0.16 * u
          band(other + up * (0.06 + 1.28 * smooth(u, 0, 1)), r, 0.032 * sin(.pi * u), after * 0.13 + Float(k), glaze, s, &forge)
        }
        let u = smooth(after, 0, 24)
        ringed(other + up * 0.10, up, 0.25 + 1.0 * u, C(tint.x, tint.y, tint.z, 1.1 * (1 - u)), s)
        for k in 0..<14 {
          let q = Float(k)
          let v = (after - 0.5 * Float(k % 4)) / (26 + 8 * abs(sin(q * 3)))
          guard v > 0, v < 1 else { continue }
          let a = q * 2.39996
          let dir = s.axis * cos(a) + s.near * sin(a)
          let travel = v * (2 - v)
          let p = other + dir * (0.34 + 0.62 * travel) + up * (0.62 + (0.75 + 0.3 * sin(q)) * travel - 0.95 * v * v)
          let turn = 9 * v + q
          let r = 0.075 * (1 - smooth(v, 0.55, 1)) * smooth(v, 0, 0.12)
          forge.shard(p, (dir * cos(turn) + up * sin(turn)) * r, cross(dir, up) * (r * 0.36), glaze, glitter: 0.7)
        }
        // The emblem pops up over its new owner, turns once and is worn in.
        let show = Exchange.bump(t, 169, 178, 195, 208)
        if show > 0.01 {
          let over = 1 + 0.28 * Exchange.bump(t, 173, 177, 178, 184)
          let p = other + up * (1.50 + 0.10 * Exchange.hop(t, 169, 18) + 0.02 * sin(t * 0.2) - 0.22 * smooth(t, 196, 209)) + s.view * 0.80
          let spin = 2 * Float.pi * smooth(t, 172, 198)
          let x = s.right * cos(spin) + s.view * sin(spin)
          if first {
            forge.sunstone(p, x, vertical, 0.215 * show * over, t * 0.045)
          } else {
            forge.moonstone(p, x, vertical, 0.235 * show * over, t * 0.06)
          }
          flare(p + s.view * 0.2, 0.34 * Exchange.bump(t, 192, 197, 198, 206), tint, s)
        }
      }
    }

    // The moment they cross: one ring closes round both and lets go.
    let at = t - Exchange.click
    if at > -13 && at < 24 {
      let close = smooth(at, -13, -1)
      let r = at < 0 ? 1.20 - 0.30 * close : 0.90 + 0.85 * smooth(at, 0, 22)
      let power = at < 0 ? close : 1 - smooth(at, 5, 22)
      let n = s.near * 0.98 + up * 0.2
      halo(center, normalize(n), r, 0.036 * power, t * 0.06, s, &forge)
      if at > 0 {
        for k in 0..<22 {
          let q = Float(k)
          let v = at / (17 + 7 * abs(sin(q * 2.7)))
          guard v < 1 else { continue }
          let a = q * (2 * .pi / 22) + 0.3
          let dir = s.axis * cos(a) + up * sin(a) + s.near * (0.3 * sin(q * 5))
          let p = center + dir * (0.42 + 0.95 * v * (2 - v)) - up * (0.30 * v * v)
          let r = (0.085 + 0.04 * sin(q * 3)) * (1 - v)
          forge.shard(p, dir * (r * 1.5), cross(normalize(dir), s.view) * (r * 0.34), k % 2 == 0 ? .sunlit : .moonlit, glitter: 0.7)
        }
      }
    }
    let press = Exchange.bump(t, 86, 104, 110, 132)
    bend(s.axis, glows[0], glows[1], C(V(center.x, s.base.y + 0.1, center.z), 0.32 * press))
    if t >= Exchange.home {
      illuminate(Impact(source: C(s.mark + up * 0.6, t - Exchange.home + 1), impulse: C(up, 0.50), tint: amber))
    } else if at >= 0 {
      illuminate(Impact(source: C(center, at + 1), impulse: C(up, 0.40), tint: C(0.62, 0.50, 0.26, 1)))
    } else {
      illuminate(Impact(tint: amber))
    }
  }

  // A satin comet tail. The two of them draw the swirl in the air.
  private func tail(_ t: Float, _ first: Bool, _ s: ExchangeStage, _ forge: inout ExchangeForge) {
    let lag: Float = first ? 0 : Exchange.lag
    let end = min(t - 1, Exchange.home)
    let start = max(44 + lag, t - 21)
    guard end > start + 1 else { return }
    let live = smooth(t, 50 + lag, 72)
    let n = 26
    var path = [V](), width = [Float]()
    for j in 0...n {
      let u = Float(j) / Float(n)
      path.append(abilityPath(start + (end - start) * u, first, s) - s.view * 0.10)
      width.append(max(0.001, 0.105 * powf(u, 1.35) * live * (1 - 0.6 * smooth(u, 0.9, 1))))
    }
    guard zip(path, path.dropFirst()).allSatisfy({ distance_squared($0, $1) > 1e-8 }) else { return }
    forge.tube(path, width, s.view, first ? .sunlit : .moonlit, cuts: 8, steps: 1, flat: 0.45)
  }

  // An engraved hoop, thicker at four studs.
  private func band(
    _ p: V, _ r: Float, _ w: Float, _ spin: Float, _ g: ExchangeForge.Glaze, _ s: ExchangeStage,
    _ forge: inout ExchangeForge
  ) {
    guard w > 0.002 else { return }
    var path = [V](), width = [Float]()
    for i in 0...28 {
      let a = Float(i) * (.pi / 14)
      path.append(p + (s.axis * cos(a) + s.near * sin(a)) * r)
      width.append(w * (0.62 + 0.75 * powf(0.5 + 0.5 * cos(4 * (a - spin)), 6)))
    }
    forge.tube(path, width, s.up, g, cuts: 6, steps: 1, flat: 1.5, closed: true)
  }

  // Half gold, half pearl, turning with the pair.
  private func halo(
    _ p: V, _ normal: V, _ r: Float, _ w: Float, _ spin: Float, _ s: ExchangeStage,
    _ forge: inout ExchangeForge
  ) {
    guard w > 0.002 else { return }
    let a = normalize(cross(normal, s.up)), b = cross(normal, a)
    for part in 0..<2 {
      var path = [V](), width = [Float]()
      for i in 0...22 {
        let u = Float(i) / 22
        let t = (u + Float(part)) * .pi * 0.98 - spin
        path.append(p + (a * cos(t) + b * sin(t)) * r)
        width.append(max(0.001, w * (0.25 + 1.1 * sin(.pi * u))))
      }
      forge.tube(path, width, normal, part == 0 ? .gold : .pearl, cuts: 7, steps: 2)
    }
  }

  private mutating func flare(_ p: V, _ size: Float, _ tint: C, _ s: ExchangeStage) {
    guard size > 0.01 else { return }
    let up = cross(s.view, s.right)
    for (d, w, r) in [(s.right, up, Float(1)), (up, s.right, 0.8)] {
      strip([p - d * (size * r), p, p + d * (size * r)], [.zero, w * (size * 0.10), .zero], tint, 1)
    }
  }
}
