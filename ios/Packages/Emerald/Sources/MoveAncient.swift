import simd

// Frenzy Plant. A stamp wakes something old under the meadow. Its roots lope
// down the lane in arches and close a cage of claws around the opponent. The
// HP edge brings the trunk up from below, the claws wind in, and one last root
// is swung overhead like a hammer. What is left standing hardens, comes into
// leaf and is drawn back under the turf.
private struct Ancient {
  static let erupt: Float = 4
  static let grip: Float = 9
  static let slam: Float = 29
  let age, h, side, span, clock, strain: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    guard beat.move.rawValue == "frenzy plant" else { return nil }
    age = beat.age
    h = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && h >= 0
    span = beat.ancientSpan
    clock = beat.running
    strain = beat.strain
  }

  var time: Float { clock }
  // An early result still has to get the roots down the lane first.
  var rush: Float { smooth(h, 0, 4) }
  var kept: Float { 1 - smooth(age, 226, 262) }
  func cue(_ a: Float, _ b: Float) -> Float { smooth(age, a, b) * kept * (1 - rush) + rush }
  func envelope(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d)) * (1 - rush)
  }
  func strike(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(h, a, b) * (1 - smooth(h, c, d))
  }
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  var lane: Float { cue(56, 122) }
  var cage: Float { cue(104, 158) }
  var trunk: Float { smooth(h, Self.erupt - 1, 10) }
  var coil: Float { smooth(h, Self.grip - 4, 16) * (1 - burst) }
  var burst: Float { smooth(h, Self.slam - 3, Self.slam + 4) }
  var hammer: Float { smooth(h, 7, 23) }
  // Cocked back over the shoulder, then through and down in five ticks.
  var swing: Float {
    let u = min(1, max(0, (h - 22) / (Self.slam - 22)))
    return powf(u, 1.5)
  }
  var bloom: Float { smooth(h, 36, 52) }
  var sink: Float { smooth(h, span - 21, span - 3) }

  // Local x crosses the stance, y runs down the lane.
  func caster() -> Pose {
    let coil = envelope(3, 28, 33, 45)
    let rear = envelope(31, 47, 50, 56)
    let stamp = envelope(51, 57, 61, 84)
    let brace = envelope(66, 98, 226, 262)
    let strain = brace * sin(clock * 0.71) * smooth(age, 110, 170)
    let push = strike(0, 3, 6, 13)
    let raise = strike(10, 19, 24, Self.slam)
    let hop = Self.arc(h, 18, Self.slam)
    let drop = strike(Self.slam - 3, Self.slam, 34, 47)
    let spent = strike(42, 50, span - 15, span - 2)
    let pant = spent * sin((h - 42) * 0.34)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.13 * coil - 0.08 * rear + 0.17 * stamp + 0.09 * brace
    p.position.y += 0.13 * push - 0.10 * raise + 0.21 * drop - 0.05 * spent
    p.position.x = side * (0.05 * coil - 0.04 * raise)
    p.tilt = 0.17 * coil - 0.29 * rear + 0.28 * stamp + 0.12 * brace + 0.009 * strain
    p.tilt += 0.17 * push - 0.33 * raise + 0.31 * drop + 0.14 * spent + 0.03 * pant
    p.yaw = side * (0.22 * coil - 0.13 * rear + 0.04 * brace - 0.16 * raise + 0.05 * spent)
    p.action.x = 0.24 * coil + 0.29 * stamp + 0.11 * brace + 0.15 * push + 0.30 * drop
    p.action.x += 0.17 * spent + 0.035 * pant
    p.action.y = 0.78 * rear + 0.45 * push + 0.92 * raise
    p.action.z = side * (0.07 * coil - 0.09 * rear + 0.06 * raise)
    p.lift = 0.37 * abs(p.tilt) + 0.22 * abs(p.action.z)
    p.lift += 0.18 * rear + 0.27 * hop
    return p
  }

  // The trunk carries the body, so both read their height from here.
  func ride(_ h: Float) -> Float {
    let b = h - Self.erupt
    guard b > 0 else { return 0 }
    let u = min(1, b / 9)
    let top = 0.98 * (1 - (1 - u) * (1 - u) * (1 - u)) + 0.02 * sin(h * 1.1) * smooth(b, 7, 11)
    let fall = min(1, max(0, (h - (Self.slam - 1.9)) / 1.9))
    return top * (1 - fall * fall)
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // Something moving under the feet. This is footing, not a hit.
    let rock = cage * (h < Self.erupt ? 1 : 0)
    p.lift = 0.035 * rock * (1 + sin(age * 0.23))
    p.yaw = side * 0.04 * rock * sin(age * 0.115)
    p.action.z = 0.035 * rock * sin(age * 0.23)
    guard h >= 0 else { return p }
    let flinch = strike(0, 3, 4, 7)
    let toss = strike(4, 9, 25, Self.slam)
    let squeeze = strike(10, 14, 16, 19) + 0.8 * strike(17, 20, 22, 26)
    let slam = strike(Self.slam - 1, Self.slam + 1, Self.slam + 4, 42)
    let home: Float = knockout ? 0 : smooth(h, 50, 65)
    let step = 4 * home * (1 - home)
    let held = strike(5, 9, 25, 28)
    p.position.y = (-0.16 * smooth(h, 5, 14) - 0.17 * smooth(h, 26, 38)) * (1 - home)
    p.position.x = side * 0.05 * toss
    p.tilt = 0.12 * flinch - 0.40 * toss + 0.24 * slam - 0.05 * step
    p.tilt += 0.03 * held * sin(h * 1.3)
    p.yaw += side * (0.55 * toss - 0.16 * slam - 0.12 * step)
    p.action.x = 0.22 * flinch + 0.20 * squeeze + 0.36 * slam
    p.action.y = 0.62 * squeeze
    p.action.z += side * (0.21 * toss - 0.08 * slam)
    let fly = ride(h)
    p.lift += fly + 0.37 * abs(p.tilt) * (1 - smooth(fly, 0, 0.4))
    p.lift += 0.17 * Self.arc(h, Self.slam + 2, 41) + 0.05 * Self.arc(h, 41, 48) + 0.08 * step
    p.flash = 0.30 * strike(3, 4.5, 6, 13) + 0.38 * strike(Self.slam - 1, Self.slam, 31, 38)
    if knockout {
      p.flash += smooth(h, 48, 69)
      p.lift += 0.57 * smooth(h, 49, 84)
      p.scale *= 1 - smooth(h, 60, 84)
    }
    return p
  }
}

extension BattleBeat {
  // Two blows and a standing thicket need longer than the usual 38 ticks.
  var ancientSpan: Float { knockout ? 90 : 78 }

  func poseAncient(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Ancient(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? move.caster() : move.receiver()
    p.position += V2(forward.y, -forward.x) * q.position.x + forward * q.position.y
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= q.scale
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

private func burr(_ i: Float, _ k: Float) -> Float {
  let x = sin(i * 12.9898 + k * 78.233) * 437.585
  return x - floor(x)
}

private func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
  a + (b - a) * min(1, max(0, t))
}

// Ink reads scene depth without writing it, so wood that crosses in front of
// other wood has to be painted in order. Every solid drops its faces in here.
private struct Thicket {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  static let sun = normalize(V(9, 19, -10))
  let view: V
  private var corners = [Vertex]()
  private var order = [(depth: Float, first: Int32)]()

  init(_ view: V) {
    self.view = view
    corners.reserveCapacity(36000)
    order.reserveCapacity(12000)
  }

  mutating func paint(_ ink: inout BattleInk) {
    order.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + corners.count)
    for f in order {
      let i = Int(f.first)
      ink.vertices.append(corners[i])
      ink.vertices.append(corners[i + 1])
      ink.vertices.append(corners[i + 2])
    }
  }

  private mutating func put(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ depth: Float? = nil) {
    order.append((depth ?? dot(view, a.position + b.position + c.position), Int32(corners.count)))
    corners.append(a)
    corners.append(b)
    corners.append(c)
  }

  // A flat facet. The outward hint settles the winding.
  mutating func facet(_ a: V, _ b: V, _ c: V, _ out: V, _ ca: V, _ cb: V, _ cc: V, _ alpha: Float = 1) {
    var n = cross(b - a, c - a)
    if dot(n, out) < 0 { n = -n }
    guard dot(n, view) > 0 else { return }
    let light = 0.40 + 0.72 * max(0, dot(normalize(n), Self.sun))
    put(
      Vertex(position: a, color: C(ca * light, alpha)),
      Vertex(position: b, color: C(cb * light, alpha)),
      Vertex(position: c, color: C(cc * light, alpha)))
  }

  // Both sides of a blade, the back one lit through.
  mutating func blade(_ a: V, _ b: V, _ c: V, _ ca: V, _ cb: V, _ cc: V, _ alpha: Float = 1) {
    var n = cross(b - a, c - a)
    guard length_squared(n) > 1e-14 else { return }
    if dot(n, view) < 0 { n = -n }
    let s = dot(normalize(n), Self.sun)
    let light = 0.52 + (s > 0 ? 0.62 * s : -0.34 * s)
    put(
      Vertex(position: a, color: C(ca * light, alpha)),
      Vertex(position: b, color: C(cb * light, alpha)),
      Vertex(position: c, color: C(cc * light, alpha)))
  }

  struct Bark {
    var seed: Float
    var girth: Float
    var sap: Float = 0  // light running in the furrows
    var pulse: Float = 0
    var old: Float = 0  // hardened, greyer, mossed over
    var thorns = 0
    var leaves = 0
    var bloom: Float = 0
    var taper: Float = 0.62
    var club: Float = 0
    var alpha: Float = 1
  }

  // Furrowed wood on any path. The growing end is always a point, knots stay
  // where they were formed, and the ridges wander around the limb.
  @discardableResult
  mutating func limb(
    _ grown: Float, _ bark: Bark, steps: Int, sides: Int = 12, _ at: (Float) -> V
  ) -> [V] {
    let g = min(1, grown)
    guard g > 0.02, bark.girth > 0.004 else { return [] }
    var centers = [V](), radii = [Float](), frames = [(V, V, V)]()
    for i in 0...steps { centers.append(at(g * Float(i) / Float(steps))) }
    var x = V.zero
    for i in 0...steps {
      let d = centers[min(steps, i + 1)] - centers[max(0, i - 1)]
      let z = length_squared(d) > 1e-10 ? normalize(d) : (frames.last?.2 ?? V(0, 1, 0))
      if i == 0 { x = abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0) }
      x = x - z * dot(x, z)
      x = length_squared(x) > 1e-8 ? normalize(x) : normalize(cross(z, V(0.3, 0.2, 0.9)))
      frames.append((x, cross(z, x), z))
      let s = g * Float(i) / Float(steps)
      let tip = powf(min(1, max(0, (g - s) / 0.26)), 0.72)
      let knot = 1 + 0.13 * sin(s * 21 + bark.seed) + 0.08 * sin(s * 47 + bark.seed * 3)
      let head = bark.club * smooth(s, 0.70, 0.84) * (1 - smooth(s, 0.93, 1.0))
      radii.append(bark.girth * ((1 - bark.taper * s) * knot * tip + head))
    }
    var points = [V](), ridges = [Float]()
    for i in 0...steps {
      let s = g * Float(i) / Float(steps)
      let (fx, fy, _) = frames[i]
      for j in 0..<sides {
        let a = 2 * Float.pi * Float(j) / Float(sides)
        let turn = a + 5.5 * s + bark.seed
        let ridge = 0.5 + 0.34 * sin(3 * turn) + 0.16 * sin(5 * turn + 9 * s + bark.seed)
        let r = radii[i] * (0.80 + 0.34 * ridge)
        points.append(centers[i] + (fx * cos(a) + fy * sin(a)) * r)
        ridges.append(ridge)
      }
    }
    var skin = [Vertex]()
    skin.reserveCapacity(points.count)
    for i in 0...steps {
      let s = g * Float(i) / Float(steps)
      let fresh = smooth(s, g - 0.17, g) * (1 - bark.club) * (1 - 0.8 * bark.old)
      for j in 0..<sides {
        let k = i * sides + j
        let across = points[i * sides + (j + 1) % sides] - points[i * sides + (j + sides - 1) % sides]
        let along = points[min(steps, i + 1) * sides + j] - points[max(0, i - 1) * sides + j]
        var n = cross(across, along)
        n = length_squared(n) > 1e-14 ? normalize(n) : frames[i].2
        if dot(n, points[k] - centers[i]) < 0 { n = -n }
        let ridge = ridges[k]
        let fleck = burr(Float(j) + bark.seed, floor(s * 60))
        var wood = mix(V(0.030, 0.011, 0.009), V(0.41, 0.19, 0.078), smooth(ridge, 0.10, 0.95))
        wood *= 0.80 + 0.36 * fleck
        wood = mix(wood, V(0.27, 0.40, 0.055) * (0.55 + 0.6 * ridge), 0.78 * fresh)
        let ash = V(0.27, 0.225, 0.165) * (0.28 + 0.85 * ridge)
        wood = mix(wood, ash, 0.52 * bark.old)
        let moss = smooth(n.y + 0.5 * fleck, 0.86, 1.34) * (0.30 + 0.70 * bark.old) * (1 - fresh)
        wood = mix(wood, V(0.115, 0.245, 0.028) * (0.7 + 0.6 * fleck), 0.85 * moss)
        let key = max(0, dot(n, Self.sun))
        let facing = max(0, dot(n, view))
        var rgb = wood * (V(0.21, 0.245, 0.27) * (1 + 0.55 * n.y) + V(1.22, 1.08, 0.90) * key)
        let rim = powf(1 - facing, 3)
        rgb += V(0.10, 0.12, 0.045) * (rim * (0.35 + 0.65 * max(0, n.y)))
        rgb += V(0.24, 0.62, 0.04) * (0.10 * (1 - ridge) * bark.sap)
        skin.append(Vertex(position: points[k], color: C(simd_min(rgb, V(repeating: 1)), bark.alpha)))
      }
    }
    for i in 0..<steps {
      for j in 0..<sides {
        let k = (j + 1) % sides
        let a = skin[i * sides + j], b = skin[i * sides + k]
        let c = skin[(i + 1) * sides + k], d = skin[(i + 1) * sides + j]
        let mid = (centers[i] + centers[i + 1]) * 2
        let out = a.position + b.position + c.position + d.position - mid
        var n = cross(c.position - a.position, d.position - b.position)
        if dot(n, out) < 0 { n = -n }
        guard dot(n, view) > 0 else { continue }
        put(a, b, c)
        put(a, c, d)
      }
    }

    // Hairlines cut into the surface. Three furrows carry the sap, the rest
    // are splits in the bark. Interpolated color alone is too soft for them.
    func surface(_ i: Int, _ turn: Float) -> (V, V, V) {
      let s = g * Float(i) / Float(steps)
      let a = turn - 5.5 * s - bark.seed
      let (fx, fy, fz) = frames[i]
      let out = fx * cos(a) + fy * sin(a)
      let ridge = 0.5 + 0.34 * sin(3 * turn) + 0.16 * sin(5 * turn + 9 * s + bark.seed)
      return (centers[i] + out * (radii[i] * (0.83 + 0.34 * ridge) + 0.002), out, cross(fz, out))
    }
    func line(_ i: Int, _ turn: Float, _ next: Float, _ w0: Float, _ w1: Float, _ c0: V, _ c1: V) {
      let (p, n, x) = surface(i, turn), (q, m, y) = surface(i + 1, next)
      guard dot(n, view) > 0.12, dot(m, view) > 0.12 else { return }
      let lift = view * 0.03
      let a = Vertex(position: p - x * w0, color: C(c0, bark.alpha))
      let b = Vertex(position: p + x * w0, color: C(c0, bark.alpha))
      let c = Vertex(position: q + y * w1, color: C(c1, bark.alpha))
      let d = Vertex(position: q - y * w1, color: C(c1, bark.alpha))
      let depth = dot(view, p + q + (p + q) * 0.5 + lift)
      put(a, b, c, depth)
      put(a, c, d, depth)
    }
    for i in 0..<steps {
      let s0 = g * Float(i) / Float(steps), s1 = g * Float(i + 1) / Float(steps)
      if bark.sap > 0.05 {
        for k in 0..<3 {
          let turn = Float.pi / 2 + Float(k) * 2.0944
          func glow(_ s: Float) -> Float {
            let wave = powf(0.5 + 0.5 * sin(s * 13 - bark.pulse + Float(k) * 1.3), 4)
            return min(1.2, bark.sap) * (0.16 + 0.84 * wave) * (1 - smooth(s, g - 0.10, g))
          }
          func hue(_ f: Float) -> V { mix(V(0.030, 0.075, 0.008), V(0.62, 1, 0.16), f) }
          let u = glow(s0), v = glow(s1)
          line(i, turn, turn, radii[i] * (0.022 + 0.050 * u), radii[i + 1] * (0.022 + 0.050 * v), hue(u), hue(v))
        }
      }
      for k in 0..<6 {
        let seed = Float(i * 6 + k) + bark.seed * 9
        guard burr(seed, 51) > 0.35 else { continue }
        let turn = Float(k) * 1.047 + 0.9 * burr(seed, 52)
        let dark = burr(seed, 53) > 0.42
        let c = dark ? V(0.022, 0.009, 0.007) : mix(V(0.50, 0.26, 0.115), V(0.42, 0.36, 0.27), bark.old)
        let w = radii[i] * (0.016 + 0.030 * burr(seed, 54))
        line(i, turn, turn + 0.30 * (burr(seed, 55) - 0.5), w, 0.001, c, c)
      }
    }

    func socket(_ s: Float, _ turn: Float) -> (V, V, V, Float) {
      let f = min(Float(steps) - 0.001, s / g * Float(steps))
      let i = Int(f), u = f - Float(i)
      let (fx, fy, fz) = frames[i]
      let radial = fx * cos(turn) + fy * sin(turn)
      let r = radii[i] + (radii[i + 1] - radii[i]) * u
      return (centers[i] + (centers[i + 1] - centers[i]) * u, radial, fz, r)
    }
    for i in 0..<bark.thorns {
      let k = Float(i)
      let s = 0.08 + 0.86 * (k + 0.5) / Float(bark.thorns)
      let out = smooth(g - s, 0.03, 0.16)
      guard out > 0.02 else { continue }
      let (c, radial, z, r) = socket(s, k * 2.39996 + bark.seed)
      guard c.y > -0.05 else { continue }
      let size = bark.girth * (0.80 + 0.55 * burr(k, bark.seed)) * out * (1 + 0.5 * bark.club * smooth(s, 0.7, 0.85))
      thorn(c + radial * (r * 0.82), radial, z, size, bark.old)
    }
    if bark.bloom > 0 {
      for i in 0..<bark.leaves {
        let k = Float(i)
        let s = 0.10 + 0.86 * (k + 0.4) / Float(bark.leaves)
        guard s < g - 0.02 else { continue }
        let open = smooth(bark.bloom * 1.6 - 0.6 * burr(k, bark.seed + 4), 0, 1)
        guard open > 0.02 else { continue }
        let (c, radial, z, r) = socket(s, k * 2.39996 + bark.seed * 1.7)
        guard c.y > 0.03 else { continue }
        let dir = normalize(radial + z * 0.35 + V(0, 0.45, 0))
        let foot = c + radial * (r * 0.9)
        if i % 4 == 1 {
          blossom(foot + dir * (0.035 * open), dir, 0.082 * open, k + bark.seed)
        } else {
          let size = (0.12 + 0.07 * burr(k, 7)) * open
          leaf(foot, dir, normalize(cross(dir, z) + V(1e-4, 0, 0)), size, burr(k, 9))
        }
      }
    }
    return centers
  }

  // A hooked thorn, dark where it leaves the bark and bone at the point.
  mutating func thorn(_ p: V, _ out: V, _ along: V, _ size: Float, _ old: Float) {
    let across = cross(out, along)
    let hook = p + out * size + along * (0.62 * size)
    let mid = p + out * (0.62 * size) + along * (0.14 * size)
    let base = V(0.13, 0.045, 0.022), horn = mix(V(0.74, 0.50, 0.24), V(0.60, 0.55, 0.42), old)
    let bone = V(1, 0.90, 0.63)
    let w = size * 0.27
    var low = [V](), high = [V]()
    for j in 0..<4 {
      let a = Float(j) * .pi / 2 + 0.6
      let d = along * cos(a) + across * sin(a)
      low.append(p + d * w)
      high.append(mid + d * (w * 0.52))
    }
    for j in 0..<4 {
      let k = (j + 1) % 4
      let o = low[j] + low[k] - p * 2 + out * (0.2 * w)
      facet(low[j], low[k], high[k], o, base, base, horn)
      facet(low[j], high[k], high[j], o, base, horn, horn)
      facet(high[j], high[k], hook, o, horn, horn, bone)
    }
  }

  // Creased down the middle, with the sides cupped up and the tip dropped.
  mutating func leaf(_ p: V, _ dir: V, _ across: V, _ size: Float, _ hue: Float, _ alpha: Float = 1) {
    let up = normalize(cross(across, dir))
    let dark = mix(V(0.030, 0.17, 0.022), V(0.055, 0.25, 0.018), hue)
    let lit = mix(V(0.20, 0.52, 0.045), V(0.50, 0.70, 0.075), hue)
    let rib = p + dir * (0.48 * size) - up * (0.035 * size)
    let tip = p + dir * size - up * (0.20 * size)
    for s: Float in [-1, 1] {
      let a = p + dir * (0.27 * size) + across * (s * 0.23 * size) + up * (0.075 * size)
      let b = p + dir * (0.62 * size) + across * (s * 0.24 * size) + up * (0.05 * size)
      blade(p, a, rib, dark, lit, dark, alpha)
      blade(a, b, rib, lit, lit, dark, alpha)
      blade(rib, b, tip, dark, lit, lit, alpha)
    }
  }

  mutating func petal(_ p: V, _ dir: V, _ across: V, _ size: Float, _ alpha: Float = 1) {
    let white = V(1, 0.93, 0.90), blush = V(0.98, 0.42, 0.52)
    let a = p + dir * (0.60 * size) + across * (0.36 * size)
    let b = p + dir * (0.60 * size) - across * (0.36 * size)
    let up = cross(across, dir)
    let tip = p + dir * size + up * (0.12 * size)
    blade(p, a, b, blush, white, white, alpha)
    blade(a, tip, b, white, white, white, alpha)
  }

  mutating func blossom(_ p: V, _ up: V, _ size: Float, _ seed: Float) {
    let x = normalize(cross(up, abs(up.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0)))
    let y = cross(up, x)
    for i in 0..<5 {
      let a = Float(i) * 1.25664 + seed
      let d = x * cos(a) + y * sin(a)
      petal(p, normalize(d + up * 0.42), cross(up, d), size)
    }
    let c = p + up * (0.13 * size)
    let gold = V(1, 0.66, 0.06)
    for i in 0..<4 {
      let a = Float(i) * .pi / 2, b = a + .pi / 2
      let l = c + (x * cos(a) + y * sin(a)) * (0.19 * size)
      let r = c + (x * cos(b) + y * sin(b)) * (0.19 * size)
      blade(l, r, c + up * (0.17 * size), gold * 0.7, gold * 0.7, gold)
    }
  }

  // A crumbled lump of loam. No two corners sit at the same distance.
  mutating func clod(_ p: V, _ x: V, _ y: V, _ z: V, _ lit: V, _ dark: V, _ seed: Float) {
    func corner(_ level: Int, _ j: Int) -> V {
      let k = Float(j % 5) + Float(level) * 5 + seed
      let a = (Float(j % 5) + Float(level) * 0.5 + 0.5 * burr(k, 61)) * 1.25664
      let r = 0.68 + 0.42 * burr(k, 62)
      let h: Float = level == 0 ? -0.34 : 0.40
      return p + (x * cos(a) + y * sin(a)) * r + z * (h + 0.26 * (burr(k, 63) - 0.5))
    }
    let crown = p + z * 0.72 + x * 0.12, keel = p - z * 0.78
    for j in 0..<5 {
      let a = corner(0, j), b = corner(0, j + 1), c = corner(1, j), d = corner(1, j + 1)
      let tone = 0.82 + 0.36 * burr(Float(j) + seed, 64)
      facet(a, b, keel, a + b + keel - p * 3, dark, dark, dark)
      facet(a, b, c, a + b + c - p * 3, dark * tone, dark, lit * tone)
      facet(b, d, c, b + d + c - p * 3, dark, lit * tone, lit * tone)
      facet(c, d, crown, c + d + crown - p * 3, lit * tone, lit, lit)
    }
  }

  // A long splinter of wood.
  mutating func chunk(_ p: V, _ x: V, _ y: V, _ z: V, _ lit: V, _ dark: V, _ alpha: Float) {
    let ring = [x, y, x * -0.72, y * -0.86]
    for s: Float in [-1, 1] {
      let peak = p + z * s + x * 0.16
      for i in 0..<4 {
        let a = p + ring[i], b = p + ring[(i + 1) % 4]
        facet(a, b, peak, (a + b) * 0.5 + peak * 0.5 - p * 1.5, dark, dark, s > 0 ? lit : dark, alpha)
      }
    }
  }

  // Turf that has been pushed up from below: grass on the back, torn loam on
  // the broken edge that faces the hole.
  mutating func slab(_ hinge: V, _ inward: V, _ width: Float, _ reach: Float, _ rise: Float, _ seed: Float) {
    let up = V(0, 1, 0)
    let across = cross(up, inward)
    let l = across * (width * 0.5)
    let lift = inward * (reach * (1 - 0.35 * min(1, rise * 3))) + up * rise
    let skew = l * (0.5 * (burr(seed, 3) - 0.5))
    let a = hinge - l * 1.15, b = hinge + l * 1.15
    let c = hinge + lift + l * 0.82 + skew + up * (0.18 * rise * burr(seed, 1))
    let d = hinge + lift - l * 0.82 + skew - up * (0.18 * rise * burr(seed, 2))
    let m = (c + d) * 0.5 + inward * (0.14 * reach)
    let thick = up * (-0.075 - 0.35 * rise) + inward * 0.012
    let grass = V(0.15, 0.255, 0.032) * (0.8 + 0.4 * burr(seed, 5)), edge = V(0.21, 0.31, 0.045)
    let loam = V(0.30, 0.135, 0.062), deep = V(0.055, 0.021, 0.013)
    let top = normalize(cross(across, lift)) * (cross(across, lift).y < 0 ? -1 : 1)
    facet(a, b, c, top, grass, grass, edge)
    facet(a, c, m, top, grass, edge, edge)
    facet(a, m, d, top, grass, edge, edge)
    for (p, q) in [(c, m), (m, d)] {
      facet(p, q, q + thick, inward, loam, loam, deep)
      facet(p, q + thick, p + thick, inward, loam, deep, deep)
    }
    // Turf still growing on the lip.
    let tufts = 5 + Int(min(9, width * 60))
    for i in 0..<tufts {
      let k = Float(i) + seed * 5
      let f = i < 5 ? (Float(i) + 0.5) / 5 : burr(k, 11)
      let crest = f < 0.5 ? c + (m - c) * (f * 2) : m + (d - m) * (f * 2 - 1)
      let p = i < 5 ? crest : a + (b - a) * (1 - f) + (crest - a - (b - a) * (1 - f)) * (0.1 + 0.75 * burr(k, 12)) + top * 0.004
      let tall = 0.055 + 0.055 * burr(k, 8)
      let w = across * 0.011
      let tip = p + up * tall + inward * (0.05 * burr(k, 9)) + across * (0.05 * (burr(k, 10) - 0.5))
      blade(p - w - inward * 0.02, p + w - inward * 0.02, tip, grass * 0.8, grass * 0.8, V(0.42, 0.58, 0.075))
    }
    facet(b, c, c + thick, across, grass, loam, deep)
    facet(a, d, d + thick, -across, grass, loam, deep)
  }
}

extension BattleInk {
  mutating func drawAncient(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Ancient(beat) else { return false }
    guard !beat.missed, m.h < m.span else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    // Take both performers' motion back out. The ground doesn't follow them.
    let own = m.caster()
    let left = V(axis.z, 0, -axis.x)
    let stand = root - left * own.position.x - axis * own.position.y
    let foe = m.receiver()
    let facing = axis * cos(foe.yaw) + side * sin(foe.yaw)
    let chest = (up * cos(foe.tilt) - facing * sin(foe.tilt)) * (0.52 * foe.scale)
    let under = target - chest + axis * foe.position.y + left * foe.position.x
    let floor: Float = 0.052
    let base = V(stand.x, floor, stand.z)
    let mark = V(under.x, floor, under.z)

    var wood = Thicket(view)
    var shade = [[V]]()
    ancientLight(m, base, mark, axis)
    ancientGather(&wood, m, base, axis, side)
    ancientLane(&wood, &shade, m, base, mark, axis, side)
    ancientCage(&wood, &shade, m, mark, axis, side)
    if m.h >= 0 {
      ancientTrunk(&wood, m, mark, axis, side)
      ancientHammer(&wood, &shade, m, mark, axis, side)
      ancientDebris(&wood, m, mark, axis, side)
    }
    for path in shade { ancientShadow(path, floor, 1 - m.sink) }
    wood.paint(&self)
    ancientMotes(m, base, mark, axis, side, view)
    return true
  }

  // An upright axis turns the gust fronts into pools that part the grass
  // around each breach. Keep a trace of the lane in it for the lens.
  private mutating func ancientLight(_ m: Ancient, _ base: V, _ mark: V, _ axis: V) {
    let up = V(0, 1, 0)
    let tint = C(0.42, 1, 0.13, 1)
    let stamp = m.envelope(54, 58, 62, 92)
    let head = base + (mark - base) * m.lane
    let run = m.envelope(56, 66, 108, 132)
    let own = C(base + up * 0.05, 0.40 * m.envelope(8, 36, 50, 64) + 0.7 * stamp)
    var middle = C(head, 0.60 * run)
    var under = C(mark + up * 0.05, 0.36 * m.cage * (m.h < 0 ? 1 : 0))
    if m.h >= 0 {
      middle = C(mark + up * (0.3 + m.ride(m.h)), 0.42 * m.strike(3, 6, 24, 30))
      let hit = m.strike(3, 5, 12, 26) + m.strike(Ancient.slam - 1, Ancient.slam + 1, 36, 54)
      under = C(mark + up * 0.04, 0.88 * min(1, hit))
    }
    bend(normalize(up + axis * 0.06), own, middle, under)
    var light = Impact(tint: tint)
    if stamp > 0, m.age >= 57, m.age < 71 {
      light = Impact(source: C(base + axis * 0.2, m.age - 56), impulse: C(up, 0.5), tint: tint)
    }
    let b = m.h - Ancient.erupt, s = m.h - Ancient.slam
    if b >= 0 && b < 15 {
      light = Impact(source: C(mark + up * 0.28, b + 1), impulse: C(up, 1.25), tint: tint)
    } else if s >= 0 && s < 17 {
      let gold = C(1, 0.78, 0.26, 1)
      light = Impact(source: C(mark + up * 0.12, s + 1), impulse: C(-up, 1.75), tint: gold)
    }
    illuminate(light)
  }

  // Loam opened around a limb. The slabs stand on the floor behind the hole.
  private mutating func ancientBreach(
    _ wood: inout Thicket, _ p: V, _ radius: Float, _ open: Float, _ seed: Float, count: Int = 7
  ) {
    guard open > 0.02 else { return }
    let up = V(0, 1, 0)
    let soil = V(0.034, 0.013, 0.008)
    let c = V(p.x, 0.050, p.z)
    let n = 14
    for i in 0..<n {
      func rim(_ j: Int, _ r: Float) -> V {
        let a = Float(j % n) * (2 * .pi / Float(n))
        return c + V(cos(a), 0, sin(a)) * (radius * r * open * (0.82 + 0.36 * burr(Float(j % n), seed)))
      }
      let a = rim(i, 1.15), b = rim(i + 1, 1.15), d = rim(i, 2.0), e = rim(i + 1, 2.0)
      quad(c, a, b, c, C(soil, 0.95 * open), C(soil, 0.95 * open))
      quad(a, b, e, d, C(soil, 0.95 * open), C(soil * 2, 0))
    }
    let rim = min(0.21, radius * 0.95)
    for i in 0..<count {
      let k = Float(i)
      let a = (k + 0.5 * burr(k, seed)) * (2 * .pi / Float(count)) + seed
      let out = V(cos(a), 0, sin(a))
      let size = radius * (0.85 + 0.5 * burr(k, seed + 2))
      wood.slab(
        c + out * (radius * 0.86 + rim) - up * 0.01, -out, size * 1.15 * 7 / Float(count), rim,
        min(count > 12 ? 0.085 : 0.15, radius * (0.42 + 0.65 * burr(k, seed + 6))) * open, seed + k * 3.1)
    }
  }

  // Cast along the scene's own sun, feathered on both sides.
  private mutating func ancientShadow(_ path: [V], _ floor: Float, _ power: Float) {
    guard path.count > 2, power > 0.01 else { return }
    let sun = Thicket.sun
    var spots = [(V, Float, Float)]()
    for (i, p) in path.enumerated() where p.y > -0.10 {
      let y = max(0, p.y)
      let q = V(p.x - sun.x / sun.y * y, floor, p.z - sun.z / sun.y * y)
      let u = Float(i) / Float(path.count - 1)
      spots.append((q, 0.15 * (1 - 0.7 * u) + 0.05 * y, 0.44 * power * (1 - smooth(y, 0.3, 2.6) * 0.75)))
    }
    guard spots.count > 1 else { return }
    let ink = V(0.018, 0.030, 0.026)
    var last: (V, V, V, Float)?
    for i in spots.indices {
      let d = spots[min(spots.count - 1, i + 1)].0 - spots[max(0, i - 1)].0
      let n = V(d.z, 0, -d.x)
      let w = length_squared(n) > 1e-8 ? normalize(n) * spots[i].1 : V(spots[i].1, 0, 0)
      let now = (spots[i].0 - w, spots[i].0, spots[i].0 + w, spots[i].2)
      if let p = last {
        for (a, b, c, d) in [(p.0, p.1, now.1, now.0), (p.2, p.1, now.1, now.2)] {
          let va = Vertex(position: a, color: C(ink, 0)), vb = Vertex(position: b, color: C(ink, p.3))
          let vc = Vertex(position: c, color: C(ink, now.3)), vd = Vertex(position: d, color: C(ink, 0))
          vertices.append(contentsOf: [va, vb, vc, vc, vd, va])
        }
      }
      last = now
    }
  }

  // Leaves drawn in low over the grass while rootlets feel their way up
  // around the feet. The stamp drives them back under.
  private mutating func ancientGather(
    _ wood: inout Thicket, _ m: Ancient, _ base: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let draw = m.envelope(5, 26, 44, 57)
    if draw > 0 {
      for i in 0..<16 {
        let k = Float(i)
        let u = (m.age * 0.026 + k * 0.382).truncatingRemainder(dividingBy: 1)
        let a = k * 0.83 + 2.7 * u + m.age * 0.014
        let out = axis * cos(a) + side * sin(a)
        let size = sin(.pi * u) * draw
        let p = base + out * (1.32 - 0.92 * u) + up * (0.06 + size * (0.18 + 0.42 * burr(k, 1)))
        let spin = k * 2 + m.age * 0.16
        let dir = normalize(cross(up, out) * cos(spin) + up * sin(spin) + out * 0.2)
        wood.leaf(p, dir, normalize(cross(dir, out)), 0.155 * size, burr(k, 4))
      }
      for i in 0..<8 {
        let k = Float(i)
        let a = k * 0.785 + 0.3
        let out = axis * cos(a) + side * sin(a)
        let turn = cross(up, out)
        let grown = m.envelope(9 + k * 1.6, 34 + k * 1.6, 50, 58)
        let foot = base + out * (0.56 + 0.10 * burr(k, 2))
        let sway = sin(m.age * 0.12 + k * 1.9)
        ancientBreach(&wood, foot, 0.050, grown, k + 20, count: 5)
        wood.limb(
          grown, .init(seed: k, girth: 0.042, sap: 0.8, pulse: m.age * 0.3, thorns: 3), steps: 11, sides: 7
        ) { s in
          foot + up * (0.46 * s - 0.05) + out * (0.16 * s - 0.44 * s * s * s)
            + turn * (0.16 * sin(3.6 * s + k) * s + 0.05 * sway * s * s)
        }
      }
    }
    let t = m.age - 57
    if m.h < 0, t > 0 { ancientSpray(&wood, base + axis * 0.1, axis, t, 0.80, count: 26, seed: 3) }
  }

  private func ancientBend(_ x: Float) -> Float { 0.31 * sin(2.45 * x + 0.35) }

  // Two roots chase each other down the lane, out of the turf and back in.
  // Each hoop keeps the place where it broke through.
  private mutating func ancientLane(
    _ wood: inout Thicket, _ shade: inout [[V]], _ m: Ancient, _ base: V, _ mark: V, _ axis: V, _ side: V
  ) {
    let grown = m.lane
    guard grown > 0.01 else { return }
    let up = V(0, 1, 0)
    let far = length(mark - base) - 0.62
    let near: Float = 0.42
    let sink = m.sink
    let hold = m.h < 0 ? m.kept : 1
    let sap = (0.62 + 0.38 * m.cage) * (1 - 0.92 * m.bloom)
    for r in 0..<2 {
      let hand: Float = r == 0 ? 1 : -1
      let hoops = r == 0 ? 3 : 2
      let lag: Float = r == 0 ? 0 : 0.10
      let pitch = (far - near) / (Float(hoops) + (r == 0 ? 0 : 0.6))
      for i in 0..<hoops {
        let k = Float(i)
        let from = near + (k + (r == 0 ? 0 : 0.45)) * pitch
        let to = from + pitch * 0.92
        let start = (from - near) / (far - near) * 0.80 + lag
        let g = smooth(grown, start, start + 0.24)
        guard g > 0.01 else { continue }
        let seed = k * 1.7 + Float(r) * 5
        let girth = (r == 0 ? 0.098 : 0.056) * (0.92 + 0.15 * k)
        // The whole hoop bucks as the head goes through, then keeps flexing.
        let buck = 1 + 0.30 * sin(.pi * smooth(grown, start, start + 0.36))
        let kick = m.strike(0, 3, 5, 12) + 0.7 * m.strike(Ancient.slam - 1, Ancient.slam + 1, 32, 42)
        let tall = (0.46 + 0.10 * k) * (r == 0 ? 1 : 0.66) * buck * (1 + 0.22 * kick)
          * (1 + 0.42 * m.strain + (0.035 + 0.09 * m.strain) * sin(m.time * 0.13 + seed) * (1 - m.bloom))
        let drop = up * (0.13 + (tall + 0.2) * sink)
        func spot(_ x: Float) -> V {
          base + axis * x + side * (hand * ancientBend(x) + (r == 0 ? 0 : 0.16)) - up * 0.052
        }
        var bark = Thicket.Bark(seed: seed, girth: girth * (1 - 0.35 * sink))
        bark.sap = sap * hold
        bark.pulse = m.time * 0.34 + seed
        bark.old = m.bloom
        bark.thorns = r == 0 ? 9 : 6
        bark.leaves = r == 0 ? 11 : 9
        bark.bloom = m.bloom * (1 - 0.6 * sink)
        bark.taper = 0.12
        let path = wood.limb(g * 1.0, bark, steps: 22, sides: r == 0 ? 12 : 9) { s in
          let lean = side * (0.13 * sin(.pi * s) * sin(seed * 2))
          return spot(from + (to - from) * s) + lean + up * (tall * powf(max(0, sin(.pi * s)), 0.72) + 0.13 * sin(.pi * s)) - drop
        }
        shade.append(path)
        let wide = girth * 0.95
        ancientBreach(&wood, spot(from + 0.02), wide, smooth(g, 0, 0.22) * (1 - sink), seed + 1, count: r == 0 ? 7 : 5)
        ancientBreach(&wood, spot(to - 0.02), wide, smooth(g, 0.72, 0.95) * (1 - sink), seed + 2, count: r == 0 ? 7 : 5)
        // Loam thrown at each breach. The clock is the head's own progress.
        if m.h < 0 {
          let t = (grown - start) * 66
          ancientSpray(&wood, spot(from), axis, t, r == 0 ? 0.62 : 0.42, count: r == 0 ? 11 : 6, seed: seed)
        }
      }
    }
  }

  // Seven claws. They wait half open for as long as the cartridge likes,
  // wind in around the body, and are blown outward by the hammer.
  private mutating func ancientCage(
    _ wood: inout Thicket, _ shade: inout [[V]], _ m: Ancient, _ mark: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    guard m.cage > 0.01 else { return }
    let ride = m.ride(m.h)
    let coil = m.coil, burst = m.burst
    let snap = m.strike(1, Ancient.erupt, 6, 11)
    let settle = 1 + 0.10 * sin((m.h - Ancient.slam) * 0.55) * m.strike(Ancient.slam, 32, 36, 52)
    for i in 0..<7 {
      let k = Float(i)
      let delay = 0.30 * burr(k, 11)
      let g = smooth(m.cage, delay, delay + 0.70)
      guard g > 0.01 else { continue }
      let a0 = k * 0.8976 + 0.25
      let breathe = sin(m.time * 0.105 + k * 1.3) * (1 - m.bloom) * (1 + 1.6 * m.strain)
      let base: Float = 0.80 + 0.12 * burr(k, 12)
      // The claws keep growing up around the body until they close.
      let tall: Float = (0.92 + 0.26 * burr(k, 13)) * (1 + 0.40 * m.strain)
      func ring(_ a: Float, _ r: Float, _ y: Float) -> V {
        mark + (axis * cos(a) + side * sin(a)) * r + up * (y - 0.052)
      }
      let wide = 1.45 + 0.35 * burr(k, 14), high = 0.78 + 0.62 * burr(k, 15)
      let hug = 0.44 + 0.05 * sin(m.h * 0.9 + k)
      let bark = Thicket.Bark(
        seed: k * 2.3 + 1, girth: (0.092 + 0.026 * burr(k, 16)) * (1 + 0.16 * coil) * (1 - 0.35 * m.sink),
        sap: (0.75 + 0.45 * coil) * (1 - 0.92 * m.bloom), pulse: m.time * 0.38 + k, old: m.bloom,
        thorns: 11, leaves: 14, bloom: m.bloom * (1 - 0.6 * m.sink), taper: 0.60)
      let path = wood.limb(g * (0.80 + 0.20 * smooth(m.h, 2, 10)), bark, steps: 26, sides: 12) { s in
        // Poised: out, up and hooked back over the prey.
        let hookR = base + 0.30 * sin(.pi * min(1, s * 1.15)) - 0.62 * s * s * s - 0.16 * snap * s
        let hookY = -0.12 + tall * (1.28 * s - 0.42 * s * s * s) + 0.10 * snap * s
        let poised = ring(a0 + 0.10 * breathe * s + 0.25 * s * s, hookR + 0.05 * breathe * s, hookY)
        guard m.h > 0 else { return poised }
        // Wound: up to the body, then around it and past the shoulder.
        let climb = smooth(s, 0, 0.42)
        let wrap = max(0, s - 0.30) / 0.70
        let coiled = ring(
          a0 + 0.55 * climb + 3.3 * wrap, base + (hug - base) * climb - 0.07 * wrap,
          -0.12 + (ride + 0.22 + 0.10 * k / 7) * climb + (0.52 + 0.14 * sin(k * 2.4)) * wrap)
        // Thrown: over backwards, with the tips curling up off the grass.
        let thrown = ring(
          a0 + 0.38 * sin(k * 3) * s, base + wide * 0.72 * s,
          -0.12 + settle * high * sin(2.25 * s) + 0.30 * powf(s, 5) * burr(k, 17))
        let live = poised + (coiled - poised) * coil
        return live + (thrown - live) * burst - up * (m.sink * (high + 0.35))
      }
      shade.append(path)
      let foot = ring(a0, base, 0.05)
      ancientBreach(&wood, foot, 0.125, smooth(g, 0, 0.3) * (1 - m.sink), k + 31)
      if m.h < 0 {
        ancientSpray(&wood, foot, axis * cos(a0) + side * sin(a0), (m.cage - delay) * 46, 0.52, count: 7, seed: k + 9)
      }
    }
  }

  // Three strands twisted into one trunk. It carries the body up and is
  // smashed back down through its own hole.
  private mutating func ancientTrunk(
    _ wood: inout Thicket, _ m: Ancient, _ mark: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let open = smooth(m.h, 2, 6)
    ancientBreach(&wood, mark, 0.27 + 0.13 * smooth(m.h, Ancient.slam - 1, Ancient.slam + 3), open * (1 - m.sink), 47, count: 15)
    guard m.trunk > 0.01, m.h < Ancient.slam + 1 else { return }
    let body = mark + axis * (0.14 * smooth(m.h, 5, 14))
    let top = m.ride(m.h) + 0.10
    let crush = smooth(m.h, Ancient.slam - 2.4, Ancient.slam)
    for i in 0..<4 {
      let k = Float(i)
      let bark = Thicket.Bark(
        seed: k * 3.7 + 2, girth: i == 3 ? 0.10 : 0.165, sap: 1.25, pulse: m.time * 0.55 + k * 2,
        thorns: 8, taper: 0.30)
      wood.limb(1, bark, steps: 20, sides: 12) { s in
        let a = k * 1.5708 + 4.4 * s + m.h * 0.11
        let flare = 0.15 + 0.16 * (1 - s) * (1 - s) + 0.24 * smooth(s, 0.70, 1) + 0.18 * crush * sin(.pi * s)
        let out = axis * cos(a) + side * sin(a)
        return body + out * flare + up * (-0.30 + (top + 0.30) * s + 0.16 * smooth(s, 0.8, 1))
      }
    }
  }

  // The last root stands up behind the prey, leans back until the caster
  // leaves the ground, and comes down with its feet.
  private mutating func ancientHammer(
    _ wood: inout Thicket, _ shade: inout [[V]], _ m: Ancient, _ mark: V, _ axis: V, _ side: V
  ) {
    let g = m.hammer
    guard g > 0.01 else { return }
    let up = V(0, 1, 0)
    let foot = mark + axis * 1.02 + side * (0.30 * m.side)
    let toward = normalize(mark - foot)
    let across = cross(up, toward)
    let cock = smooth(m.h, 14, 23)
    let swing = m.swing
    let jolt = m.strike(Ancient.slam, Ancient.slam + 1, Ancient.slam + 2, 40)
    let rise = smooth(m.h, Ancient.slam + 5, 48)
    let bark = Thicket.Bark(
      seed: 8.2, girth: 0.185 * (1 - 0.35 * m.sink), sap: 1.3 * (1 - 0.92 * m.bloom), pulse: m.time * 0.5,
      old: m.bloom, thorns: 20, leaves: 30, bloom: m.bloom * (1 - 0.6 * m.sink), taper: 0.48, club: 0.78)
    let reach = length(mark - foot)
    let path = wood.limb(g, bark, steps: 40, sides: 14) { s in
      // Raised: an S that leans away, its head hanging back over the lane.
      let up1 = 3.05 * s - (0.20 + 0.42 * cock) * smooth(s, 0.70, 1)
      let sway: Float = m.side > 0 ? 1 : 0.45
      let back = 0.26 * sin(.pi * s * 1.7) - sway * (0.10 + 0.52 * cock) * smooth(s, 0.25, 0.85) + 0.30 * cock * smooth(s, 0.80, 1)
      let raised = foot + toward * back + up * (up1 - 0.16) + across * (0.17 * sin(6.5 * s))
      // Struck: over the top in one bow, the knot driven onto the mark.
      let x = (reach + 0.10) * smooth(s, 0.05, 0.92)
      let bow = 1.42 * powf(sin(.pi * min(1, s * 0.86 + 0.02)), 0.9)
      let down = foot + toward * x + up * (bow - 0.16 + 0.42 * smooth(s, 0.75, 1)) - side * (0.30 * m.side * s * s)
      // Spent: the head springs off again and stays as a bower.
      let bowed = foot + toward * (reach * 1.28 * smooth(s, 0.04, 1)) + across * (0.16 * sin(5 * s))
        + up * (-0.16 + 2.0 * sin(2.35 * s) + 0.10 * s)
      let hit = raised + (down - raised) * swing
      let arcs = up * (1.25 * 4 * swing * (1 - swing) * s * s)
      let shake = up * (0.05 * jolt * sin(m.h * 1.9) * s)
      return hit + arcs + (bowed - hit) * rise + shake - up * (m.sink * 2.4)
    }
    shade.append(path)
    ancientBreach(&wood, foot, 0.24, smooth(m.h, 6, 11) * (1 - m.sink), 71, count: 9)
  }

  // Loam, turf and pebbles on one gravity. They stop where they land.
  private func ancientSpray(
    _ wood: inout Thicket, _ origin: V, _ axis: V, _ t: Float, _ force: Float, count: Int, seed: Float
  ) {
    guard t > 0, t < 46 else { return }
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i) + seed * 7.3
      let a = k * 2.39996
      let out = V(cos(a), 0, sin(a)) + axis * 0.22
      let time = t - 2.5 * burr(k, 1)
      let rise = (0.064 + 0.074 * burr(k, 2)) * sqrt(force)
      let life = rise / 0.0042
      guard time > 0, time < life + 12 else { continue }
      let air = min(time, life)
      let slide = max(0, time - life)
      let p = origin + out * (0.10 + (0.014 + 0.024 * burr(k, 3)) * force * (air + 2.5 * (1 - exp(-slide / 4))))
      let y = 0.03 + rise * air - 0.0042 * air * air
      let r = (0.027 + 0.052 * burr(k, 4) * burr(k, 5)) * force * (force > 1 ? 1.25 : 1) * (1 - smooth(slide, 6, 12))
      let spin = k + air * (0.12 + 0.18 * burr(k, 6))
      let x = (out * cos(spin) + up * sin(spin)) * r
      let z = (up * cos(spin) - out * sin(spin)) * r
      let grass = i % 4 == 0
      wood.clod(
        V(p.x, y + r * 0.4, p.z), x, cross(up, out) * (r * 0.8), z,
        grass ? V(0.30, 0.47, 0.05) : V(0.47, 0.245, 0.115), V(0.17, 0.072, 0.036), k)
    }
  }

  private func ancientDebris(
    _ wood: inout Thicket, _ m: Ancient, _ mark: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    let b = m.h - Ancient.erupt, t = m.h - Ancient.slam
    ancientSpray(&wood, mark, axis, b, 1.45, count: 64, seed: 5)
    ancientSpray(&wood, mark, axis, t, 1.28, count: 60, seed: 6)
    // The trunk goes to splinters under the blow.
    if t > 0 && t < 40 {
      for i in 0..<26 {
        let k = Float(i)
        let a = k * 2.39996
        let out = V(cos(a), 0, sin(a))
        let rise = 0.075 + 0.085 * burr(k, 21)
        let life = rise / 0.0031
        let air = min(t, life)
        let fade = 1 - smooth(t, life + 4, life + 14)
        guard fade > 0.02 else { continue }
        let speed = 0.026 + 0.034 * burr(k, 22)
        let p = mark + out * (0.18 + speed * air) + up * (0.05 + rise * air - 0.0031 * air * air)
        let spin = k * 1.7 + air * (0.16 + 0.22 * burr(k, 23))
        let dir = normalize(out * cos(spin) + up * sin(spin) + cross(up, out) * 0.3)
        let wide = normalize(cross(dir, V(0.2, 0.3, 0.9)))
        let size = (0.09 + 0.12 * burr(k, 24)) * fade
        wood.chunk(
          p, wide * (size * 0.20), cross(dir, wide) * (size * 0.17), dir * size,
          V(0.72, 0.47, 0.21), V(0.19, 0.078, 0.034), 1)
      }
    }
    // Torn leaves off the blow, then petals coming down off the bower.
    for i in 0..<34 {
      let k = Float(i)
      let late = i >= 18
      let born = late ? 46 + 16 * burr(k, 31) : Ancient.slam + 2 * burr(k, 31)
      let u = (m.h - born) / (late ? 34 : 38 + 10 * burr(k, 32))
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.39996
      let out = V(cos(a), 0, sin(a))
      let sway = cross(up, out) * (0.13 * sin(u * 9 + k))
      let p: V
      if late {
        p = mark + out * (0.25 + 0.75 * burr(k, 33)) + up * (1.55 - 1.42 * u + 0.25 * burr(k, 34)) + sway + axis * (0.35 * u)
      } else {
        let burstOut = 1 - (1 - u) * (1 - u) * (1 - u)
        p = mark + out * (0.25 + (1.15 + 0.6 * burr(k, 33)) * burstOut) + sway
          + up * (0.08 + 1.35 * burr(k, 34) * sin(.pi * powf(u, 0.55)) + 0.28 * sin(.pi * u))
      }
      let size = smooth(u, 0, 0.08) * (1 - smooth(u, 0.84, 1))
      let spin = u * (late ? 7 : 13) + k
      let dir = normalize(out * cos(spin) + up * sin(spin * 0.8) + side * 0.3)
      let across = normalize(cross(dir, up) + V(1e-4, 0, 0))
      if late && i % 3 != 0 {
        wood.petal(p, dir, across, 0.092 * size)
      } else {
        wood.leaf(p, dir, across, (0.13 + 0.07 * burr(k, 35)) * size, burr(k, 36))
      }
    }
  }

  // Sap light shaken loose from the furrows. Radiance only, so it goes last.
  private mutating func ancientMotes(
    _ m: Ancient, _ base: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    func mote(_ p: V, _ drift: V, _ size: Float, _ power: Float) {
      guard power > 0.02 else { return }
      let w = cross(drift, view)
      guard length_squared(w) > 1e-8 else { return }
      strip([p - drift * (size * 2.2), p, p + drift * (size * 1.1)], [.zero, normalize(w) * (size * 0.42), .zero], C(0.46, 1, 0.10, power * 1.3), 1)
    }
    let charge = m.cage * (1 - smooth(m.h, 3, 9))
    if charge > 0 {
      for i in 0..<14 {
        let k = Float(i)
        let u = (m.time * 0.013 + k * 0.618).truncatingRemainder(dividingBy: 1)
        let a = k * 2.39996 + u * 1.4
        let out = axis * cos(a) + side * sin(a)
        mote(mark + out * (0.95 - 0.35 * u) + up * (0.05 + 1.0 * u), up, 0.034, 0.75 * sin(.pi * u) * charge)
      }
    }
    for (start, force) in [(Ancient.erupt, Float(1)), (Ancient.slam, 0.85)] {
      let t = m.h - start
      guard t > 0, t < 26 else { continue }
      for i in 0..<30 {
        let k = Float(i) + start
        let a = k * 2.39996
        let out = axis * cos(a) + side * sin(a)
        let u = t / (15 + 11 * burr(k, 41))
        guard u < 1 else { continue }
        let go = normalize(out + up * (0.35 + 1.5 * burr(k, 42)))
        let far = (0.55 + 1.05 * burr(k, 43)) * (1 - (1 - u) * (1 - u)) * force
        let p = mark + up * 0.12 + out * 0.2 + go * far - up * (0.32 * u * u)
        mote(p, go, 0.036 * (1 - 0.5 * u), (1 - u) * 1.1)
      }
    }
  }
}
