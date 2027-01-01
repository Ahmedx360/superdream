import simd

// Two grass moves with an edge on them. Razor Leaf opens a pair of leaf wings,
// deals them across the clearing in tightening pairs and finishes with a
// pair of leaf shears that closes on the target. Vine Whip is all weight and
// follow-through: a lash from the left, a lash from the right, then both vines
// over the top. Every vine is one curve with the tip running late.
private struct RazorCue {
  static let first: Float = 5
  static let second: Float = 16
  static let slam: Float = 31
  static let launch: Float = 21
  static let snip: Float = 30
  // Let each blade clear the crest before the next leaves the wing.
  private static let releases: [Float] = [1, 5.75, 10.25, 14.25]
  static let flight: Float = 6.5
  static let count = releases.count
  let vine, knockout: Bool
  let age, h, side, span: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "razor leaf": vine = false
    case "vine whip": vine = true
    default: return nil
    }
    age = beat.age
    h = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && h >= 0
    span = beat.razorSpan
  }

  var time: Float { age + max(0, h) }
  // An early result still finds the growth finished.
  var rush: Float { smooth(h, 0, 3) }
  var kept: Float { 1 - smooth(age, 228, 260) }
  func cue(_ a: Float, _ b: Float) -> Float { smooth(age, a, b) * kept * (1 - rush) + rush }
  func wait(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d)) * kept * (1 - rush)
  }
  func hit(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(h, a, b) * (1 - smooth(h, c, d))
  }
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Outermost leaf first, one wing and then the other.
  func start(_ i: Int) -> Float { Self.releases[i] }
  func arrival(_ i: Int) -> Float { start(i) + Self.flight }

  // Local x is the performer's left, y is forward.
  func caster() -> Pose { vine ? handler() : dealer() }
  func receiver() -> Pose { vine ? lashed() : sliced() }

  private func planted(_ q: Pose, _ hop: Float) -> Pose {
    var p = q
    p.lift += 0.37 * abs(p.tilt) + 0.20 * abs(p.action.z) + hop
    return p
  }

  private func dealer() -> Pose {
    let coil = wait(4, 28, 36, 60)
    let open = cue(38, 70) * (1 - smooth(h, 0, 8))
    let breathe = open * sin(age * 0.085)
    var p = Pose(position: .zero, yaw: 0)
    // Lead with the shoulder, roll the other wing through, then reset.
    for i in stride(from: 0, to: Self.count, by: 2) {
      let lead = start(i), follow = start(i + 1)
      let sweep = hit(lead - 1, lead + 0.4, follow, follow + 2.6)
      let turn = hit(lead - 1, lead, lead, follow) - hit(lead, follow, follow, follow + 2)
      p.yaw += 0.15 * turn
      p.position.y += 0.055 * sweep
      p.action.y += 0.29 * sweep
    }
    let cock = hit(14, 19, 20, 22.5)
    let hurl = hit(20, 23, 29, 44)
    let nod = hit(29, 30.5, 32, 42)
    let puff = hit(44, 50, 56, span - 3)
    p.position.y += -0.10 * coil - 0.05 * open - 0.17 * cock + 0.30 * hurl
    p.position.x = 0.05 * coil
    p.yaw += 0.26 * coil - 0.40 * cock + 0.14 * hurl
    p.tilt = 0.21 * coil - 0.13 * open + 0.012 * breathe - 0.24 * cock + 0.25 * hurl + 0.05 * nod - 0.05 * puff
    p.action.x = 0.27 * coil + 0.17 * cock + 0.10 * hurl + 0.12 * nod
    p.action.y += 0.62 * open + 0.90 * hurl + 0.30 * puff
    p.action.z = 0.03 * breathe - 0.08 * cock
    return planted(p, 0.13 * Self.arc(age, 32, 46) * (1 - rush) + 0.17 * Self.arc(h, 18, 25))
  }

  private func sliced() -> Pose {
    let brace = wait(96, 130, 228, 258)
    var p = Pose(position: .zero, yaw: 0)
    var stagger: Float = 0
    for i in 0..<Self.count {
      let t = h - arrival(i)
      guard h >= 0, t > 0 else { continue }
      let jolt = smooth(t, 0, 1.4) * (1 - smooth(t, 2, 8))
      let way: Float = i % 2 == 0 ? 1 : -1
      p.yaw += way * 0.17 * jolt
      p.action.z += way * 0.085 * jolt
      p.tilt -= 0.06 * jolt
      p.action.x += 0.06 * jolt
      p.flash += 0.065 * jolt
      stagger += smooth(t, 0, 5) / Float(Self.count)
    }
    // It has just enough time to look up at the shears.
    let dread = hit(22, 26, 28, 30)
    let t = h - Self.snip
    let pinch = smooth(t, -0.6, 1) * (1 - smooth(t, 3, 8))
    let u = min(1, max(0, (t - 2) / 14))
    let toss = 4 * u * (1 - u)
    let land = Self.arc(t, 14, 25)
    let home: Float = knockout ? 0 : smooth(h, 53, span - 2)
    let push = 0.13 * stagger + 0.55 * u * (2 - u)
    p.position.y = 0.04 * brace - push * (1 - home)
    p.tilt += 0.05 * brace - 0.10 * dread - 0.32 * toss + 0.16 * land
    p.yaw += side * (0.40 * toss - 0.10 * land)
    p.action.x += 0.08 * brace + 0.12 * dread + 0.26 * pinch + 0.24 * land
    p.action.y += 0.5 * pinch + 0.3 * toss
    p.action.z += 0.13 * toss
    p.flash += 0.36 * pinch
    let steps: Float = knockout ? 0 : 0.06 * (Self.arc(h, 53, 61) + Self.arc(h, 61, 69))
    return finish(planted(p, 0.34 * toss + steps))
  }

  private func handler() -> Pose {
    let coil = wait(4, 24, 32, 50)
    let up = wait(34, 54, 60, 70)
    let tap = wait(67, 74, 76, 88) + wait(89, 96, 98, 110)
    let load = cue(110, 146) * (1 - smooth(h, 1, 4))
    let one = hit(1, 4.5, 7, 13)
    let two = hit(11, 15.5, 18, 24)
    let rear = hit(20, 25, 26, 30)
    let drop = hit(28, Self.slam, 36, 48)
    let pant = hit(46, 52, 58, span - 2)
    let strain = load * sin(age * 0.12)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.07 * coil + 0.04 * tap - 0.14 * load + 0.17 * one + 0.17 * two - 0.13 * rear + 0.27 * drop
    p.position.x = -0.05 * one + 0.05 * two
    p.tilt = 0.18 * coil - 0.12 * up + 0.07 * tap - 0.17 * load + 0.006 * strain
    p.tilt += 0.18 * (one + two) - 0.28 * rear + 0.30 * drop + 0.10 * pant + 0.025 * pant * sin(h * 0.4)
    p.yaw = 0.10 * wait(67, 74, 76, 88) - 0.10 * wait(89, 96, 98, 110)
    p.yaw += -0.38 * one + 0.38 * two + 0.05 * strain * 0.3
    p.action.x = 0.25 * coil + 0.09 * tap + 0.13 * load + 0.12 * (one + two) + 0.31 * drop + 0.13 * pant
    p.action.y = 0.40 * up + 0.55 * (one + two) + 0.95 * rear + 0.5 * drop
    p.action.z = -0.07 * one + 0.07 * two
    return planted(p, 0.27 * Self.arc(h, 21, Self.slam))
  }

  private func lashed() -> Pose {
    let brace = wait(70, 78, 228, 258)
    let start = wait(73, 75, 77, 84) + wait(95, 97, 99, 106)
    var p = Pose(position: .zero, yaw: 0)
    for (at, way) in [(Self.first, Float(1)), (Self.second, -1)] {
      let t = h - at
      guard h >= 0, t > 0 else { continue }
      let jolt = smooth(t, 0, 2) * (1 - smooth(t, 4, 11))
      p.position.x += way * 0.21 * jolt
      p.yaw += way * 0.62 * jolt
      p.action.z += way * 0.17 * jolt
      p.action.x += 0.13 * smooth(t, 0, 1) * (1 - smooth(t, 1.5, 5))
      p.tilt -= 0.09 * jolt
      p.flash += 0.10 * smooth(t, 0, 0.8) * (1 - smooth(t, 1.6, 7))
      p.lift += 0.07 * Self.arc(t, 0, 7)
    }
    let t = h - Self.slam
    let sway = hit(20, 24, 27, 31)
    let crush = smooth(t, -0.4, 1) * (1 - smooth(t, 3.5, 8))
    let u = min(1, max(0, (t - 4) / 12))
    let toss = 4 * u * (1 - u)
    let land = Self.arc(t, 15, 26)
    let home: Float = knockout ? 0 : smooth(h, 54, span - 2)
    p.position.y = 0.03 * brace - 0.04 * start - 0.46 * u * (2 - u) * (1 - home)
    p.tilt += 0.05 * brace - 0.05 * start + 0.05 * sway + 0.15 * crush - 0.27 * toss + 0.14 * land
    p.yaw += side * 0.30 * toss
    p.action.x += 0.06 * brace + 0.10 * start + 0.62 * crush + 0.24 * land
    p.action.z += 0.05 * sway * sin(h * 0.8)
    p.action.y += 0.45 * toss
    p.flash += 0.12 * smooth(t, -0.2, 0.8) * (1 - smooth(t, 2, 9))
    let steps: Float = knockout ? 0 : 0.055 * (Self.arc(h, 54, 62) + Self.arc(h, 62, 70))
    return finish(planted(p, 0.31 * toss + steps + 0.03 * start))
  }

  private func finish(_ q: Pose) -> Pose {
    guard knockout else { return q }
    var p = q
    p.flash += smooth(h, 48, 69)
    p.lift += 0.57 * smooth(h, 49, 84)
    p.scale *= 1 - smooth(h, 60, 84)
    return p
  }
}

extension BattleBeat {
  // Four cuts or three lashes, then something to look at afterwards.
  var razorSpan: Float { knockout ? 90 : 72 }

  func poseRazor(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let cue = RazorCue(self) else { return false }
    if missed && !casting { return true }
    let q = casting ? cue.caster() : cue.receiver()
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

private func fleck(_ i: Float, _ k: Float) -> Float {
  let x = sin(i * 12.9898 + k * 78.233) * 437.585
  return x - floor(x)
}

private func blend(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
  a + (b - a) * min(1, max(0, t))
}

private func unit(_ v: SIMD3<Float>, _ other: SIMD3<Float>) -> SIMD3<Float> {
  length_squared(v) > 1e-10 ? normalize(v) : other
}

// Ink reads scene depth without writing it. Solids are sorted here and
// painted back to front, with the additive light laid over them afterwards.
private struct Greenery {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  static let sun = normalize(V(9, 19, -10))
  let view: V
  private var corners = [Vertex]()
  private var order = [(depth: Float, first: Int32)]()

  init(_ view: V) {
    self.view = view
    corners.reserveCapacity(24000)
    order.reserveCapacity(8000)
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

  mutating func put(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ bias: Float = 0) {
    order.append((dot(view, a.position + b.position + c.position) + 3 * bias, Int32(corners.count)))
    corners.append(a)
    corners.append(b)
    corners.append(c)
  }

  mutating func puff(_ p: V, _ right: V, _ up: V, _ r: Float, _ tint: V, _ power: Float, _ seed: Float) {
    guard power > 0.01 else { return }
    func at(_ x: Float, _ y: Float) -> Vertex {
      Vertex(position: p + right * (x * r) + up * (y * r), color: C(tint, power), brush: C(x, y, 11, seed))
    }
    put(at(-1, -1), at(1, -1), at(1, 1))
    put(at(-1, -1), at(1, 1), at(-1, 1))
  }

  struct Leaf {
    var stem: V
    var tip: V  // unit, stem to point
    var face: V  // unit, out of the upper surface
    var size: Float
    var hue: Float = 0.5
    var sickle: Float = 0  // sideways sweep of the blade
    var droop: Float = 0.12
    var width: Float = 0.27
    var dry: Float = 0
    var shine: Float = 1
    var alpha: Float = 1
  }

  private static let columns: [Float] = [-1, -0.86, -0.56, -0.26, 0, 0.26, 0.56, 0.86, 1]
  private static let coarse: [Float] = [-1, -0.80, 0, 0.80, 1]

  // Folded along the rib, toothed towards the point, waxy on top and matte
  // underneath. The outer sliver is the edge and stays bright.
  mutating func leaf(_ l: Leaf, fine: Bool = true) {
    guard l.size > 0.012, l.alpha > 0.01 else { return }
    let rows = fine ? 24 : 7
    let xs = fine ? Self.columns : Self.coarse
    let n = xs.count
    let across = unit(cross(l.tip, l.face), V(1, 0, 0))
    let out = cross(across, l.tip)
    let size = l.size
    func rib(_ s: Float) -> V {
      l.stem + l.tip * (size * s) + across * (size * l.sickle * (s * s - 0.35 * s))
        + out * (size * l.droop * (1.3 * s * (1 - s) - 0.7 * s * s * s))
    }
    var grid = [V]()
    grid.reserveCapacity((rows + 1) * n)
    for i in 0...rows {
      let s = Float(i) / Float(rows)
      let body = powf(max(0, sin(.pi * powf(s, 0.72))), 0.85) * (1 - 0.32 * s)
      let saw = fine ? 1 - (s * 8 - floor(s * 8)) : 0.5
      let c = rib(s)
      for x in xs {
        let ax = abs(x)
        let w = size * l.width * body * (1 + (fine ? 0.24 : 0) * (saw - 0.5) * smooth(ax, 0.6, 1))
        grid.append(c + across * (w * x) + out * (0.42 * w * ax) + l.tip * (0.30 * w * ax))
      }
    }
    var skin = [Vertex]()
    skin.reserveCapacity(grid.count)
    let half = normalize(Self.sun + view)
    for i in 0...rows {
      let s = Float(i) / Float(rows)
      for j in 0..<n {
        let ax = abs(xs[j])
        let du = grid[min(rows, i + 1) * n + j] - grid[max(0, i - 1) * n + j]
        let dv = grid[i * n + min(n - 1, j + 1)] - grid[i * n + max(0, j - 1)]
        var m = unit(cross(du, dv), out)
        if dot(m, out) < 0 { m = -m }
        let top = dot(m, view) > 0
        if !top { m = -m }
        let vein = powf(0.5 + 0.5 * cos(2 * .pi * (s * 8 - 1.3 * ax)), 6) * smooth(ax, 0.05, 0.3)
        var c = blend(V(0.022, 0.135, 0.026), V(0.105, 0.36, 0.030), 0.30 * l.hue + 0.45 * s + 0.35 * ax)
        c = blend(c, V(0.30, 0.56, 0.09), 0.50 * vein)
        if !top { c = blend(c, V(0.27, 0.44, 0.17), 0.62) }
        c = blend(c, V(0.46, 0.33, 0.075) * (0.7 + 0.5 * ax), l.dry)
        let edge = smooth(ax, 0.80, 1) * (1 - 0.85 * l.dry)
        c = blend(c, V(0.66, 0.86, 0.36), edge * (fine ? 0.95 : 0.55))
        let key = dot(m, Self.sun)
        var rgb = c * (V(0.46, 0.50, 0.50) + V(0.90, 0.82, 0.66) * max(0, key))
        // Light coming through a blade held against the sun.
        rgb += V(0.13, 0.24, 0.015) * (max(0, -key) * (1 - l.dry))
        let gloss = powf(max(0, dot(m, half)), 22) * (top ? 0.60 : 0.10) * l.shine * (1 - 0.8 * l.dry)
        rgb += V(0.93, 1, 0.80) * gloss
        skin.append(Vertex(position: grid[i * n + j], color: C(simd_min(rgb, V(repeating: 1)), l.alpha)))
      }
    }
    for i in 0..<rows {
      for j in 0..<(n - 1) {
        let a = skin[i * n + j], b = skin[i * n + j + 1]
        let c = skin[(i + 1) * n + j + 1], d = skin[(i + 1) * n + j]
        put(a, b, c)
        put(a, c, d)
      }
    }
    // The rib, with a cut stalk at the back.
    let lean = unit(cross(l.tip, view), across)
    let ribs = fine ? 9 : 3
    var last: (V, Float)?
    for i in 0...ribs {
      let s = -0.17 + 1.10 * Float(i) / Float(ribs)
      let p = s < 0 ? l.stem + l.tip * (size * s) : rib(s)
      let r = size * 0.020 * (1 - 0.8 * max(0, s))
      if let (q, k) = last {
        let pale = blend(V(0.56, 0.74, 0.27), V(0.42, 0.29, 0.10), l.dry)
        let lit = C(pale, l.alpha), dark = C(pale * 0.50, l.alpha)
        let a = Vertex(position: q - lean * k, color: dark), b = Vertex(position: q + lean * k, color: lit)
        let c = Vertex(position: p + lean * r, color: lit), d = Vertex(position: p - lean * r, color: dark)
        put(a, b, c, 0.010)
        put(a, c, d, 0.010)
      }
      last = (p, r)
    }
  }

  // A sliver cut off something green: two facets that catch different light.
  mutating func clip(_ p: V, _ along: V, _ across: V, _ size: Float, _ hue: Float, _ alpha: Float = 1) {
    let up = unit(cross(along, across), V(0, 1, 0))
    let a = p - along * size, b = p + along * size
    let l = p - across * (0.30 * size), r = p + across * (0.30 * size) + along * (0.2 * size)
    let ridge = p + up * (0.16 * size)
    let dark = blend(V(0.055, 0.19, 0.022), V(0.13, 0.30, 0.025), hue)
    let lit = blend(V(0.26, 0.55, 0.055), V(0.66, 0.84, 0.17), hue)
    func v(_ q: V, _ c: V) -> Vertex { Vertex(position: q, color: C(c, alpha)) }
    put(v(a, dark), v(l, dark), v(b, dark))
    put(v(a, dark), v(b, lit), v(ridge, lit))
    put(v(a, dark), v(ridge, lit), v(b, lit))
    put(v(a, lit), v(r, lit), v(b, lit))
  }

  struct Stalk {
    var girth: Float
    var seed: Float
    var leaves = 0
    var taper: Float = 0.62
  }

  // A smooth, juicy stem with swollen joints and one pale stripe.
  mutating func stalk(_ grown: Float, _ v: Stalk, steps: Int, sides: Int = 10, _ at: (Float) -> V) -> [V] {
    let g = min(1, grown)
    guard g > 0.03 else { return [] }
    var centers = [V]()
    centers.reserveCapacity(steps + 1)
    for i in 0...steps { centers.append(at(g * Float(i) / Float(steps))) }
    var frames = [(V, V, V)](), radii = [Float]()
    var x = V.zero
    for i in 0...steps {
      let z = unit(centers[min(steps, i + 1)] - centers[max(0, i - 1)], frames.last?.2 ?? V(0, 1, 0))
      if i == 0 { x = abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0) }
      x = unit(x - z * dot(x, z), unit(cross(z, V(0.3, 0.2, 0.9)), V(1, 0, 0)))
      frames.append((x, cross(z, x), z))
      let s = g * Float(i) / Float(steps)
      let tip = powf(min(1, max(0, (g - s) / 0.16)), 0.65)
      let joint = powf(0.5 + 0.5 * cos(s * 2 * .pi * 9 + v.seed), 14)
      radii.append(v.girth * ((1 - v.taper * s) * (1 + 0.24 * joint)) * tip * (0.35 + 0.65 * smooth(s, 0, 0.05)))
    }
    let half = normalize(Self.sun + view)
    var skin = [Vertex]()
    skin.reserveCapacity((steps + 1) * sides)
    for i in 0...steps {
      let s = g * Float(i) / Float(steps)
      let joint = powf(0.5 + 0.5 * cos(s * 2 * .pi * 9 + v.seed), 14)
      let (fx, fy, _) = frames[i]
      for j in 0..<sides {
        let a = 2 * Float.pi * Float(j) / Float(sides)
        let m = fx * cos(a) + fy * sin(a)
        let stripe = powf(0.5 + 0.5 * cos(a * 2 + s * 9 + v.seed), 5)
        var c = blend(V(0.075, 0.255, 0.030), V(0.17, 0.42, 0.045), smooth(s, 0, 1))
        c = blend(c, V(0.46, 0.66, 0.13), 0.62 * stripe)
        c = blend(c, V(0.035, 0.13, 0.022), 0.62 * joint)
        c = blend(c, V(0.52, 0.70, 0.12), 0.6 * smooth(s, g - 0.14, g))
        c *= 0.42 + 0.58 * smooth(s, 0.03, 0.20)
        let key = max(0, dot(m, Self.sun))
        var rgb = c * (V(0.34, 0.38, 0.40) * (1 + 0.4 * m.y) + V(1.05, 0.96, 0.78) * key)
        rgb += V(0.90, 1, 0.80) * (0.42 * powf(max(0, dot(m, half)), 26))
        rgb += V(0.13, 0.20, 0.05) * powf(1 - max(0, dot(m, view)), 3)
        skin.append(Vertex(position: centers[i] + m * radii[i], color: C(simd_min(rgb, V(repeating: 1)), 1)))
      }
    }
    for i in 0..<steps {
      for j in 0..<sides {
        let k = (j + 1) % sides
        let a = 2 * Float.pi * (Float(j) + 0.5) / Float(sides)
        let m = frames[i].0 * cos(a) + frames[i].1 * sin(a)
        guard dot(m, view) > -0.25 else { continue }
        let p = skin[i * sides + j], q = skin[i * sides + k]
        let r = skin[(i + 1) * sides + k], t = skin[(i + 1) * sides + j]
        put(p, q, r)
        put(p, r, t)
      }
    }
    // Leaves sit on the joints and trail against the way the stem is moving.
    for i in 0..<v.leaves {
      let k = Float(i)
      let s = 0.20 + 0.72 * (k + 0.5) / Float(v.leaves)
      let open = smooth(g - s, 0.02, 0.16)
      guard open > 0.05 else { continue }
      let f = min(Float(steps) - 0.001, s / g * Float(steps))
      let n = Int(f)
      let c = centers[n] + (centers[n + 1] - centers[n]) * (f - Float(n))
      let turn = k * 2.39996 + v.seed
      let m = frames[n].0 * cos(turn) + frames[n].1 * sin(turn)
      let dir = normalize(m + frames[n].2 * 0.55 + V(0, 0.18, 0))
      let size = (0.17 + 0.07 * fleck(k, v.seed)) * open
      leaf(
        Leaf(
          stem: c + m * (radii[n] * 0.8) + dir * (0.03 * open), tip: dir,
          face: unit(cross(dir, cross(frames[n].2, dir)), m), size: size, hue: fleck(k, 9), droop: 0.3, width: 0.32),
        fine: false)
    }
    return centers
  }
}

// Everything the drawing needs to know about where the two of them stand.
private struct RazorStage {
  typealias V = BattleInk.V
  static let floor: Float = 0.052
  let cue: RazorCue
  let root, base, mark, axis, side, view, right, vertical: V
  let up = V(0, 1, 0)
  // Plane of the leaf wings, turned most of the way to the lens.
  let wingFace, wingUp, wingRight, hub: V

  init(_ cue: RazorCue, root: V, target: V, view: V, right: V, vertical: V, axis: V) {
    self.cue = cue
    self.root = root
    self.view = view
    self.right = right
    self.vertical = vertical
    self.axis = axis
    side = cross(V(0, 1, 0), axis)
    let own = cue.caster(), foe = cue.receiver()
    let stand = root - side * own.position.x - axis * own.position.y
    let facing = axis * cos(foe.yaw) + side * sin(foe.yaw)
    let chest = (V(0, 1, 0) * cos(foe.tilt) - facing * sin(foe.tilt)) * (0.52 * foe.scale)
    let under = target - chest + axis * foe.position.y + side * foe.position.x
    base = V(stand.x, Self.floor, stand.z)
    mark = V(under.x, Self.floor, under.z)
    let flat = unit(V(view.x, 0, view.z), axis)
    let sign: Float = dot(axis, flat) < 0 ? -1 : 1
    let n = normalize(flat + axis * (0.45 * sign) + V(0, 0.22, 0))
    wingFace = n
    wingRight = normalize(cross(V(0, 1, 0), n))
    wingUp = cross(n, wingRight)
    hub = root + V(0, 0.80, 0) - flat * 0.06 - axis * 0.10
  }

  // MARK: Razor Leaf

  struct Blade {
    var center, tip, face: V
    var size, sickle: Float
    var spin: Float = 0
    var alpha: Float = 1
  }

  func chest(_ i: Int) -> V {
    let hand: Float = i % 2 == 0 ? 1 : -1
    // High and low cuts narrow towards the same seam.
    let spread = 0.18 - 0.035 * Float(i / 2)
    return mark + up * (0.58 + hand * spread) + side * (hand * spread) - axis * 0.10
  }

  func blade(_ i: Int, _ h: Float) -> Blade {
    let hand: Float = i % 2 == 0 ? 1 : -1
    let row = Float(i / 2)
    let sprout = Float(1 - i / 2) * 9 + (hand > 0 ? 0 : 2.5)
    let g = cue.cue(12 + sprout, 44 + sprout)
    let pop = g + 0.16 * sin(.pi * g) * g
    let sway = sin(cue.age * 0.085 - row * 0.5) * 0.045
    let theta = hand * (1.18 - 0.46 * row + sway + (1 - g) * 0.7)
    let d = wingUp * cos(theta) + wingRight * sin(theta)
    let full: Float = 0.78 - 0.04 * row
    let t = h - cue.start(i)
    let draw = smooth(t, -1.5, 0) * (1 - smooth(t, 0, 1.5))
    let held = hub + d * ((0.30 + 0.5 * full) * pop) - wingFace * (0.03 * row) - axis * (0.12 * draw)
    var b = Blade(
      center: held, tip: d, face: unit(wingFace + wingRight * (hand * 0.34), wingFace),
      size: full * pop, sickle: -hand * 0.30)
    guard h >= 0, t > 0 else { return b }
    let to = chest(i)
    let u = min(1, t / RazorCue.flight)
    let exit = min(1, max(0, (h - cue.arrival(i)) / 4))
    let bank = 4 * u * (1 - u)
    // Follow one descending arc. Carry its tangent through the cut and
    // let the smaller leaves settle into the grass before the shears arrive.
    let bow = vertical * (0.55 + 0.09 * hand - 0.08 * row) + side * (0.18 * hand)
    let tangent = (to - held - bow * 4) / RazorCue.flight
    let rest = mark + axis * (0.76 + 0.28 * row) + side * (hand * 0.46) + up * 0.12
    let carry = tangent * (4 * exit * (1 - exit) * (1 - exit))
    b.center = blend(held, to, u) + bow * bank + carry + (rest - to) * smooth(exit, 0, 1)
    // Rotate in the image plane, even for the leaf that starts pointing
    // away from the target. Roll the face separately to catch the light.
    let path = to - held + bow * (4 * (1 - 2 * u))
    let forward = dot(axis, right) < 0 ? -right : right
    let startAngle = atan2f(dot(d, vertical), dot(d, forward))
    let pitch = atan2f(dot(path, vertical), dot(path, forward))
    let turn = smooth(u, 0, 0.62)
    let angle = startAngle + (pitch - startAngle) * turn - (pitch + .pi / 2) * smooth(exit, 0, 1)
    let depth = dot(d, view) * (1 - turn)
    let direction = forward * cos(angle) + vertical * sin(angle)
    b.tip = unit(direction * sqrt(max(0, 1 - depth * depth)) + view * depth, d)
    let roll = hand * (0.34 + 0.82 * sin(.pi * u) - 0.24 * exit)
    let n = view * cos(roll) + cross(view, b.tip) * sin(roll)
    b.face = unit(blend(b.face, n, smooth(u, 0, 0.4)), view)
    b.spin = smooth(u, 0, 0.30) * (1 - smooth(exit, 0, 1))
    b.alpha = 1 - smooth(exit, 0.32, 1)
    return b
  }

  var bite: V { mark + up * 0.56 + view * 0.45 }

  // The shears: pivot, pointing direction, plane and half opening.
  struct Shears {
    var pivot, point, face: V
    var open, size: Float
  }
  func shears(_ h: Float) -> Shears {
    let g = cue.cue(52, 92)
    let whet = cue.age - 104
    // Two dry snips while it waits, then a slow working of the blades.
    let snips = RazorCue.arc(whet, 0, 12) + RazorCue.arc(whet, 12, 24)
    let work = 0.5 + 0.5 * sin(whet * 0.09)
    var open: Float = 0.20 + 0.30 * snips + 0.13 * smooth(whet, 26, 50) * work
    let cock = smooth(h, 13, 19)
    open += (0.80 - open) * cock
    let at = hub + wingUp * (0.62 * g + 0.08 * cock) - axis * (0.25 * cock)
    let point = unit(wingUp + wingRight * (0.10 * sin(cue.time * 0.05)) - axis * (0.55 * cock), up)
    var s = Shears(pivot: at, point: point, face: wingFace, open: open, size: 0.80 * (g + 0.14 * sin(.pi * g) * g))
    guard h > RazorCue.launch else { return s }
    let u = min(1, (h - RazorCue.launch) / (RazorCue.snip - 2.5 - RazorCue.launch))
    let v = smooth(u, 0, 1)
    // Present the open V on a shallow diagonal. The hinge keeps moving
    // through the close, putting the middle of the edges on the same mark.
    let n = normalize(view + up * 0.46)
    let direction: Float = dot(axis, right) < 0 ? -1 : 1
    let ahead = normalize(right * direction - cross(n, right) * 0.42)
    let close = smooth(h, RazorCue.snip - 2.5, RazorCue.snip)
    let to = bite - ahead * (0.78 - 0.20 * close)
    s.pivot = blend(at, to, v) + up * (0.34 * 4 * v * (1 - v))
    let roll = 1.85 * (1 - smooth(u, 0, 0.95)) * direction
    let e = ahead * cos(roll) + cross(n, ahead) * sin(roll)
    let pitch = smooth(u, 0, 0.35)
    s.point = unit(blend(point, e, pitch), e)
    s.face = unit(blend(wingFace, n, pitch), n)
    s.point = unit(s.point - s.face * dot(s.point, s.face), e)
    // Carry the curved tips just past one another and hold for the recoil.
    s.open = 0.80 + 0.12 * u - 1.07 * close
    s.size = 0.80 + 0.40 * smooth(u, 0, 0.8)
    return s
  }

  // MARK: Vine Whip

  var shoulder: V {
    let own = cue.caster()
    return root + up * (0.56 * cos(own.tilt)) + axis * (0.56 * sin(own.tilt) - 0.06)
  }

  private func v(_ f: Float, _ s: Float, _ u: Float) -> V { axis * f + side * s + up * u }

  // Swing between two shapes about the shoulder, so the vine keeps its length.
  private func sweep(_ a: V, _ b: V, _ w: Float, _ over: V) -> V {
    if w <= 0 { return a }
    if w >= 1 { return b }
    let ra = length(a), rb = length(b)
    let m = a * (1 - w) + b * w + over * (2.6 * w * (1 - w) * (ra + rb) * 0.5)
    return unit(m, over) * (ra + (rb - ra) * w)
  }
  // The root leads and the tip runs late, then arrives with everything.
  static func swing(_ h: Float, _ at: Float, _ s: Float) -> Float {
    let from = at - 5 + 2.3 * s
    let u = min(1, max(0, (h - from) / (at - from)))
    return powf(u, 1.7)
  }

  func vine(_ hand: Float, _ s: Float, _ age: Float, _ h: Float) -> V {
    let foot = side * (hand * 0.08 * (1 - smooth(s, 0, 0.36)))
    let sway = sin(age * 0.071 + hand * 1.3 - 2.6 * s)
    // Reared like a snake, the head nodding over.
    let idle = v(
      -0.12 * sin(.pi * s) + 0.52 * s * s * s + 0.07 * sway * s,
      hand * (0.10 + 0.52 * sin(1.7 * s)) + 0.11 * sway * s,
      1.28 * s - 0.42 * powf(s, 5))
    // A dry crack on the ground in front.
    let drop = Self.floor + 0.05 - (root.y + 0.56)
    let tapped = v(1.18 * s, hand * (0.24 + 0.62 * sin(.pi * min(1, 1.1 * s))), 0.56 * sin(.pi * min(1, s * 1.05)) + drop * s)
    let at: Float = hand > 0 ? 75 : 97
    let tap = age < at ? Self.swing(age, at, s) : 1 - smooth(age, at + 3 + 2 * s, at + 14 + 3 * s)
    var p = sweep(idle, tapped, tap, up)
    // Hold tension with a slow bend from the shoulder.
    let shiver = 0.032 * sin(age * 0.12 - 2 * s) * s
    let loaded = v(
      -0.62 * sin(1.9 * s) + 0.34 * powf(s, 4) + shiver, hand * (0.46 * sin(1.5 * s)),
      1.30 * sin(1.75 * s) - 0.10 * s + shiver)
    let tension = smooth(age, 112 + 8 * s, 142 + 12 * s) * cue.kept
    let load = tension + (1 - tension) * smooth(h, 0, 2 + s)
    p = blend(p, loaded, load)
    guard h >= 0 else { return p + foot }

    let aim = mark + up * 0.46 - shoulder
    let hit = hand > 0 ? RazorCue.first : RazorCue.second
    // Let the shoulder unwind first. The last quarter curls around
    // the flank and keeps sweeping as the base starts to pull away.
    let u = min(1, s / 0.76)
    let wrap = max(0, (s - 0.76) / 0.24)
    let follow = smooth(h, hit, hit + 3)
    let curl = wrap * (2.55 + 0.58 * follow)
    let bow = 0.36 * u + 0.28 * sin(.pi * u)
    let flank = bow + 0.36 * (cos(curl) - 1) - 0.13 * sin(.pi * wrap)
    let reach = aim * u + axis * (0.42 * sin(curl))
    let lift = 0.19 * sin(.pi * u) - 0.06 * sin(.pi * wrap)
    let lash = reach + side * (hand * flank) + up * lift
    let recoil = smooth(h, hit + 1 + 2.4 * s, hit + 8 + 2.7 * s)
    let first = Self.swing(h, hit, s) * (1 - recoil)
    p = sweep(p, lash, first, side * hand)
    let through = follow * (1 - recoil) * s
    p += v(0.12, -hand * 0.32, -0.19) * through
    let spring = RazorCue.arc(h - hit - 2 * s, 7, 13)
    p += v(-0.13, hand * 0.06, -0.05) * (spring * spring * s)

    // Over the top. They come down across the back, the ends on the turf.
    let far = length(V(aim.x, 0, aim.z))
    let ground = Self.floor + 0.05 - shoulder.y
    // Each tip hits turf a tick apart. Send one low bend back toward the shoulder.
    let landing = RazorCue.slam + (hand > 0 ? 0 : 1)
    let elapsed = h - landing - 3 * (1 - s)
    let bounce = RazorCue.arc(elapsed, 0, 4)
    let ripple = 0.20 * bounce * bounce * sin(.pi * s)
    let slammed = v(
      (far + 0.55) * s, hand * (0.34 * sin(.pi * powf(s, 0.8)) + 0.08 * s),
      ground * s * s + 0.72 * powf(max(0, sin(.pi * powf(s, 0.92))), 0.8) * (1 - 0.35 * s) + ripple)
    p = sweep(p, slammed, Self.swing(h, landing, s), up)
    // Peel off the turf from the shoulder out. Leave the tips trailing
    // in separate shallow hooks, then let them settle before withdrawal.
    let slack = v(
      1.66 * sin(1.82 * s), hand * (0.44 * sin(2.8 * s) + 0.06 * s),
      ground * smooth(s, 0, 0.56) + 0.08 * sin(.pi * min(1, s / 0.56)))
    let gather = smooth(h, 36 + 3 * s, 48 + 3 * s)
    let rebound = RazorCue.arc(h - 4 * s, 37, 52)
    p = blend(p, slack, gather) + v(-0.12, hand * 0.14, 0.24) * (s * rebound * rebound)
    return p + foot
  }
}

extension BattleInk {
  mutating func drawRazor(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let cue = RazorCue(beat) else { return false }
    guard !beat.missed, cue.h < cue.span - 1, cue.h >= 0 || (cue.age > 3 && cue.age < 261) else { return true }
    let stage = RazorStage(cue, root: root, target: target, view: view, right: right, vertical: vertical, axis: axis)
    var green = Greenery(view)
    if cue.vine {
      vineWhip(&green, stage)
    } else {
      razorLeaf(&green, stage)
    }
    return true
  }

  // MARK: Shared pieces

  private mutating func razorShadow(_ path: [V], _ width: Float, _ power: Float) {
    guard path.count > 1, power > 0.01 else { return }
    let sun = Greenery.sun
    let dark = V(0.018, 0.030, 0.026)
    var last: (V, V, V, Float)?
    let spots = path.map { p -> V in
      let y = max(0, p.y)
      return V(p.x - sun.x / sun.y * y, RazorStage.floor, p.z - sun.z / sun.y * y)
    }
    for i in spots.indices {
      let d = spots[min(spots.count - 1, i + 1)] - spots[max(0, i - 1)]
      let y = max(0, path[i].y)
      let w = unit(V(d.z, 0, -d.x), V(1, 0, 0)) * (width * (1 + 0.6 * y))
      let end: Float = i == 0 || i == spots.count - 1 ? 0 : 1
      let now = (spots[i] - w, spots[i], spots[i] + w, power * end * (1 - 0.6 * smooth(y, 0.2, 1.6)))
      if let p = last {
        for (a, b, c, d) in [(p.0, p.1, now.1, now.0), (p.2, p.1, now.1, now.2)] {
          let va = Vertex(position: a, color: C(dark, 0)), vb = Vertex(position: b, color: C(dark, p.3))
          let vc = Vertex(position: c, color: C(dark, now.3)), vd = Vertex(position: d, color: C(dark, 0))
          vertices.append(contentsOf: [va, vb, vc, vc, vd, va])
        }
      }
      last = now
    }
  }

  // Slivers thrown on one gravity that turn into falling leaves at the top.
  private func razorClips(
    _ green: inout Greenery, _ p: V, _ way: V, _ t: Float, count: Int, force: Float, seed: Float, size: Float = 0.055
  ) {
    guard t > 0, t < 34 else { return }
    let up = V(0, 1, 0)
    for i in 0..<count {
      let k = Float(i) + seed * 13.7
      let a = k * 2.39996
      let out = V(cos(a), 0, sin(a)) * (0.35 + 0.65 * fleck(k, 1))
      let go = out + way * (0.55 * fleck(k, 2)) + up * (0.35 + 1.15 * fleck(k, 3))
      let reach = 1 - exp(-t / 7)
      let sway = V(-out.z, 0, out.x) * (0.10 * sin(t * 0.33 + k) * smooth(t, 6, 14))
      var q = p + go * (0.62 * force * reach) + sway
      q.y -= 0.00125 * t * t
      let rest = RazorStage.floor + 0.012
      let fade = 1 - smooth(t, 22 + 6 * fleck(k, 4), 33)
      let landed = q.y < rest
      if landed { q.y = rest }
      let spin = k + (landed ? 9 : t * (0.22 + 0.30 * fleck(k, 5)))
      let long = landed
        ? unit(out, V(1, 0, 0)) : normalize(out * cos(spin) + up * sin(spin) + V(0.02, 0.02, 0.03))
      let wide = unit(cross(long, landed ? up : unit(way + up * 0.4, up)), V(0, 0, 1))
      green.clip(q, long, wide, size * (0.6 + 0.8 * fleck(k, 6)) * fade, fleck(k, 7))
    }
  }

  // One stroke of light, thin and gone quickly. Drawn just off the body.
  private mutating func razorCut(_ p: V, _ along: V, _ reach: Float, _ t: Float, _ life: Float, _ view: V, _ wide: Float) {
    guard t >= 0, t < life else { return }
    let grow = smooth(t, -0.6, 1.6), fade = 1 - smooth(t, 0.28 * life, life)
    let w = unit(cross(along, view), V(0, 1, 0))
    var points = [V](), widths = [V]()
    for i in 0...12 {
      let x = Float(i) / 6 - 1
      points.append(p + along * (reach * x * grow) + w * (0.10 * reach * (1 - x * x)))
      widths.append(w * (wide * (1 - x * x) * (0.3 + 0.7 * fade)))
    }
    strip(points, widths, C(0.45, 1, 0.16, 1.25 * fade), 1)
  }

  private mutating func razorGlint(_ p: V, _ right: V, _ up: V, _ size: Float, _ power: Float) {
    guard power > 0.02 else { return }
    for (d, w, l) in [(right, up, Float(1)), (up, right, 0.72)] {
      strip(
        [p - d * (size * l), p - d * (0.4 * size * l), p, p + d * (0.4 * size * l), p + d * (size * l)],
        [.zero, w * (size * 0.05), w * (size * 0.13), w * (size * 0.05), .zero], C(0.62, 1, 0.34, power), 1)
    }
  }

  // MARK: Razor Leaf

  private mutating func razorLeaf(_ green: inout Greenery, _ s: RazorStage) {
    let cue = s.cue, h = cue.h
    let tint = C(0.50, 1, 0.18, 1)
    var light = Impact(tint: tint)
    var lane = C.zero, struck = C.zero
    let open = cue.cue(20, 60) * (1 - smooth(h, 14, 24))
    let own = C(s.base + s.up * 0.05, 0.42 * open)

    for i in 0..<RazorCue.count {
      guard h < cue.arrival(i) + 9 else { continue }
      let b = s.blade(i, h)
      let flying = b.spin
      green.leaf(
        .init(
          stem: b.center - b.tip * (0.5 * b.size), tip: b.tip, face: b.face, size: b.size,
          hue: fleck(Float(i), 3), sickle: b.sickle, alpha: b.alpha))
      razorShadow(
        [-0.55, -0.2, 0.2, 0.55].map { b.center + b.tip * (b.size * $0) }, 0.10, 0.36 * b.alpha * min(1, b.size * 2.2))
      if flying > 0.02 { lane = C(b.center, 0.75 * flying) }
      let t = h - cue.arrival(i)
      let p = s.chest(i)
      if t >= 0, t < 9 {
        light = Impact(source: C(p, t + 1), impulse: C(s.axis, 0.42), tint: tint)
        struck = C(p, 0.5 * (1 - smooth(t, 2, 9)))
      }
    }
    razorShears(&green, s, &light, &lane, &struck)
    bend(normalize(s.axis + s.up * 0.12), own, lane, struck)
    illuminate(light)
    green.paint(&self)
    razorLight(s)
  }

  private mutating func razorShears(
    _ green: inout Greenery, _ s: RazorStage, _ light: inout Impact, _ lane: inout C, _ struck: inout C
  ) {
    let cue = s.cue, h = cue.h
    let after = h - RazorCue.snip
    let shears = s.shears(min(h, RazorCue.snip))
    guard shears.size > 0.03 else { return }
    let left = cross(shears.face, shears.point)
    for hand: Float in [-1, 1] {
      let angle = shears.open * hand
      var tip = shears.point * cos(angle) + left * sin(angle)
      var face = unit(shears.face + left * (hand * 0.10), shears.face)
      var stem = shears.pivot + shears.face * (0.022 * hand)
      var size = shears.size, dry: Float = 0, alpha: Float = 1
      if after > 1.5 {
        // Sprung apart by the bite. Fan out and turn point-down on the descent.
        let u = min(1, (after - 1.5) / 12)
        let rest = s.mark + s.side * (hand * s.cue.side * 0.98) - s.axis * (0.30 + 0.16 * hand)
        let since = max(0, after - 13.5)
        let shake = 0.14 * sin(since * 0.68) * exp(-since / 5)
        let wilt = smooth(h, cue.span - 25, cue.span - 6), gone = smooth(h, cue.span - 14, cue.span - 1)
        let down = normalize(-s.up - s.side * (hand * s.cue.side * (0.34 + 0.5 * wilt) + shake) + s.axis * 0.22)
        let spread = u * (2 - u)
        let from = stem + tip * (0.5 * size)
        let foot = rest - down * (0.24 * size)
        let across = cross(face, tip)
        let turn = atan2f(dot(down, across), dot(down, tip)) * smooth(u, 0, 0.94)
        let wheel = tip * cos(turn) + across * sin(turn)
        let stuck = smooth(u, 0.62, 1)
        tip = unit(blend(wheel, down, stuck), down)
        let show = unit(s.view - down * dot(s.view, down) + s.side * (hand * 0.4), face)
        face = unit(blend(face, show, stuck), show)
        let middle = blend(from, foot, spread) + s.up * (0.54 * 4 * u * (1 - u) - 0.45 * gone)
        dry = 0.75 * wilt
        size *= 1 - 0.25 * gone
        alpha = 1 - smooth(h, cue.span - 7, cue.span - 1)
        stem = middle - tip * (0.5 * size)
        if u >= 1 {
          razorClips(
            &green, V(rest.x, RazorStage.floor + 0.02, rest.z), s.up, since, count: 3, force: 0.4,
            seed: 91 + hand)
        }
      }
      green.leaf(
        .init(
          stem: stem, tip: tip, face: face, size: size, hue: 0.2 + 0.3 * hand, sickle: -hand * 0.20, droop: 0.05,
          width: 0.20, dry: dry, alpha: alpha))
      razorShadow([0, 0.35, 0.7, 1].map { stem + tip * (size * $0) }, 0.13, 0.34 * alpha * min(1, size * 1.6))
      // Finger loops, wound from the stalks.
      let loop = 1 - smooth(after, 0, 1.5)
      if loop > 0.05 {
        let back = -(shears.point * cos(angle) + left * sin(angle))
        let out = cross(shears.face, back) * hand
        let r = 0.115 * shears.size * loop
        _ = green.stalk(1, .init(girth: 0.024 * shears.size, seed: hand, taper: 0.45), steps: 22, sides: 7) { x in
          let a = max(0, x - 0.22) / 0.78 * 6.1
          let start = shears.pivot + back * (min(x, 0.22) / 0.22 * 0.16 * shears.size)
          return start + (out * (1 - cos(a)) + back * sin(a)) * r + shears.face * (0.02 * x)
        }
      }
    }
    if h > RazorCue.launch && after < 0 { lane = C(shears.pivot, 0.9) }
    if h >= 0, after >= 0 {
      let bite = s.bite
      razorClips(&green, bite, s.axis, after, count: 5, force: 0.75, seed: 7, size: 0.075)
      if after < 18 {
        light = Impact(source: C(bite - s.axis * 0.2, after + 1), impulse: C(s.axis, 0.95), tint: C(0.62, 1, 0.24, 1))
      }
      struck = C(s.mark + s.up * 0.1, 0.95 * (1 - smooth(after, 4, 22)))
    }
  }

  private mutating func razorLight(_ s: RazorStage) {
    let cue = s.cue, h = cue.h
    // A gleam runs along both wings, tip to tip, while they are held open.
    let held = cue.cue(74, 90) * (1 - smooth(h, 0, 2))
    if held > 0 {
      for i in 0..<RazorCue.count {
        let row = Float(i / 2)
        let u = (cue.age * 0.0155 - 0.085 * row).truncatingRemainder(dividingBy: 1)
        let flash = sin(.pi * min(1, max(0, u / 0.16)))
        guard flash > 0 else { continue }
        let b = s.blade(i, h)
        razorGlint(b.center + b.tip * (0.46 * b.size) + s.view * 0.05, s.right, s.vertical, 0.17, 0.95 * flash * held)
      }
    }
    // Each dry snip sparks where the points meet.
    for at: Float in [116, 128] where h < 0 {
      let flash = smooth(cue.age, at - 1.5, at) * (1 - smooth(cue.age, at + 1, at + 8)) * cue.kept
      let k = s.shears(h)
      razorGlint(k.pivot + k.point * (0.86 * k.size) + s.view * 0.08, s.right, s.vertical, 0.34, 1.2 * flash)
    }
    guard h >= 0 else { return }
    for i in 0..<RazorCue.count where h >= cue.start(i) && h < cue.arrival(i) + 3 {
      let from = max(cue.start(i), h - 2.8)
      guard h > from + 0.2 else { continue }
      var points = [V](), widths = [V]()
      for j in 0...10 {
        let f = Float(j) / 10
        points.append(s.blade(i, from + (h - from) * f).center)
      }
      for j in 0...10 {
        let d = points[min(10, j + 1)] - points[max(0, j - 1)]
        widths.append(unit(cross(d, s.view), s.up) * (0.045 * Float(j) / 10))
      }
      let fade = 1 - smooth(h - cue.arrival(i), 0, 3)
      strip(points, widths, C(0.42, 0.95, 0.16, 0.52 * fade), 1)
    }
    // One incision along the actual closed blades, clear of the recoil.
    let t = h - RazorCue.snip
    if t >= 0, t < 9 {
      let edge = s.shears(RazorCue.snip).point
      razorCut(s.bite + s.view * 0.06, edge, 0.83, t, 9, s.view, 0.052)
    }
  }

  // MARK: Vine Whip

  private mutating func vineWhip(_ green: inout Greenery, _ s: RazorStage) {
    let cue = s.cue, h = cue.h
    let tint = C(0.62, 1, 0.26, 1)
    let grown = cue.cue(8, 46) * (1 - smooth(h, 50, cue.span - 3))
    guard grown > 0.01 else { return }
    let origin = s.shoulder
    var light = Impact(tint: tint)
    var lane = C.zero, struck = C.zero

    let hits: [(at: Float, hand: Float)] = [(RazorCue.first, 1), (RazorCue.second, -1)]
    // Two shallow furrows left by the vines, closing again at the end.
    let scar = smooth(h, RazorCue.slam - 0.5, RazorCue.slam + 1) * (1 - smooth(h, cue.span - 20, cue.span - 3))
    if scar > 0 {
      for hand: Float in [-1, 1] {
        var path = [V]()
        for j in 0...12 {
          let f = Float(j) / 12
          path.append(s.mark + s.axis * (-0.42 + 1.15 * f) + s.side * (hand * (0.17 + 0.06 * sin(f * 5))))
        }
        for (r, c, a) in [(Float(0.105), V(0.075, 0.050, 0.030), Float(0.75)), (0.035, V(0.030, 0.018, 0.012), 0.8)] {
          for j in 0..<12 {
            func w(_ j: Int) -> Float { r * sin(.pi * (Float(j) + 0.4) / 12.8) * (0.8 + 0.4 * fleck(Float(j), hand)) }
            for sign: Float in [-1, 1] {
              let p = path[j], q = path[j + 1]
              let x = s.side * (sign * w(j)), y = s.side * (sign * w(j + 1))
              for (v, k) in [(p, a), (q, a), (q + y, Float(0)), (q + y, 0), (p + x, 0), (p, a)] {
                vertices.append(Vertex(position: v, color: C(c, k * scar)))
              }
            }
          }
        }
      }
    }

    for hand: Float in [1, -1] {
      func at(_ x: Float, _ back: Float) -> V {
        var p = origin + s.vine(hand, x, cue.age - (h < 0 ? back : 0), h < 0 ? h : max(0, h - back))
        p.y = max(p.y, RazorStage.floor + 0.045 - 0.02 * x)
        return p
      }
      let path = green.stalk(
        grown, .init(girth: 0.078, seed: 1.4 + hand, leaves: 2, taper: 0.72), steps: 54, sides: 11
      ) { at($0, 0) }
      razorShadow(stride(from: 0, to: path.count, by: 3).map { path[$0] }, 0.085, 0.46)
      // Air dragged along by the outer half, only as thick as it is fast. A
      // few true positions in between, so that it bends the way the vine went.
      let spots: [Float] = h < 0 && cue.age < 60 ? [] : [0, 0.22, 0.44, 0.66, 0.88, 1.10]
      let rows = spots.map { back in (0...18).map { at(grown * (0.34 + 0.66 * Float($0) / 18), back) } }
      if let now = rows.first, let old = rows.last, length(now[18] - old[18]) > 0.14 {
        let c = V(0.48, 0.80, 0.24)
        for k in 0..<5 {
          for j in 0..<18 {
            func at(_ n: Int, _ m: Int) -> Vertex {
              let fast = smooth(length(now[m] - old[m]), 0.14, 0.70)
              let alpha =
                0.19 * fast * smooth(Float(m), 0, 8) * (1 - smooth(Float(m), 14, 18))
                * powf(1 - Float(n) / 5, 1.5)
              return Vertex(position: rows[n][m], color: C(c, alpha))
            }
            green.put(at(k, j), at(k, j + 1), at(k + 1, j + 1), -0.05)
            green.put(at(k, j), at(k + 1, j + 1), at(k + 1, j), -0.05)
          }
        }
      }
      if h < 0 {
        // Where the dry crack lands.
        let t = cue.age - (hand > 0 ? 75 : 97)
        let p = origin + s.vine(hand, 1, hand > 0 ? 75 : 97, -1)
        let ground = V(p.x, RazorStage.floor, p.z)
        if t >= 0, t < 30 {
          vineDust(&green, s, ground, t, 0.44, count: 3)
          razorClips(
            &green, ground + s.up * 0.03, s.axis, t, count: 3, force: 0.52, seed: 20 + hand)
          lane = C(ground, 0.7 * (1 - smooth(t, 3, 20)))
          if t < 9 { light = Impact(source: C(ground + s.up * 0.05, t + 1), impulse: C(s.up, 0.42), tint: tint) }
        }
      }
    }

    for (at, hand) in hits {
      let t = h - at
      guard h >= 0, t >= 0 else { continue }
      let p = s.mark + s.up * 0.50 + s.side * (hand * 0.34) - s.axis * 0.06
      razorClips(&green, p, s.side * -hand, t, count: 4, force: 0.72, seed: 40 + hand, size: 0.065)
      if t < 13 {
        light = Impact(source: C(p, t + 1), impulse: C(normalize(s.side * -hand + s.axis * 0.4), 0.42), tint: tint)
        struck = C(p, 0.40 * (1 - smooth(t, 3, 13)))
      }
    }
    let t = h - RazorCue.slam
    if t >= 0 {
      let ground = s.mark
      vineDust(&green, s, ground, t, 0.84, count: 7)
      razorClips(
        &green, ground + s.up * 0.10, s.axis, t, count: 9, force: 1.05, seed: 3, size: 0.075)
      if t < 18 {
        light = Impact(source: C(ground + s.up * 0.22, t + 1), impulse: C(normalize(s.axis - s.up), 0.44), tint: C(0.66, 0.95, 0.24, 1))
      }
      struck = C(ground + s.up * 0.05, 0.5 * (1 - smooth(t, 5, 28)))
    }
    if h >= 0 {
      let reach = smooth(h, RazorCue.slam - 3, RazorCue.slam)
      lane = C(s.base + (s.mark - s.base) * (0.35 + 0.5 * reach), 0.55 * cue.hit(0, 3, 38, 52))
    }
    let gather = C(s.base + s.up * 0.05, 0.34 * cue.wait(6, 30, 44, 62) + 0.30 * cue.cue(116, 150) * (1 - smooth(h, 0, 6)))
    bend(normalize(s.axis + s.up * 0.3), gather, lane, struck)
    illuminate(light)
    green.paint(&self)

    // The crack itself: broken rings flung off the end of the vine.
    if h >= 0 {
      for (at, hand) in hits {
        let p = s.mark + s.up * 0.52 + s.side * (hand * 0.36) - s.axis * 0.10
        vineCrack(s, p, normalize(s.side * hand * 0.5 + s.view), h - at, 0.72)
      }
      vineCrack(s, s.mark + s.up * 0.55, normalize(s.up + s.view * 0.7), h - RazorCue.slam, 1.30)
    }
  }

  private func vineDust(_ green: inout Greenery, _ s: RazorStage, _ p: V, _ t: Float, _ force: Float, count: Int) {
    guard t > 0, t < 30 else { return }
    for i in 0..<count {
      let k = Float(i)
      let a = (k + 0.6 * fleck(k, 51)) * 2 * .pi / Float(count)
      let out = V(cos(a), 0, sin(a))
      let life = 19 + 10 * fleck(k, 52)
      let u = t / life
      guard u < 1 else { continue }
      let far = (0.14 + (0.34 + 0.62 * fleck(k, 53)) * (1 - exp(-t / 6))) * force
      let r = (0.09 + 0.17 * sqrt(u)) * (0.55 + 0.45 * force) * (0.8 + 0.5 * fleck(k, 54))
      let q = p + out * far + s.up * (0.45 * r + 0.12 * u * force)
      green.puff(q, s.right, s.vertical, r, V(0.50, 0.47, 0.33), 0.46 * smooth(t, 0, 1.5) * (1 - u) * (1 - 0.4 * u), k + 0.045 * t)
    }
  }

  private mutating func vineCrack(_ s: RazorStage, _ p: V, _ face: V, _ t: Float, _ size: Float) {
    guard t >= 0, t < 7 else { return }
    let x = normalize(cross(s.up + s.axis * 0.01, face)), y = cross(face, x)
    let u = t / 7
    let r = size * (0.18 + 0.56 * u * (2 - u))
    for i in 0..<3 {
      var points = [V](), widths = [V]()
      for j in 0...18 {
        let f = Float(j) / 18
        let a = Float(i) * 2.0944 + 0.5 * u + f * (1.75 - 0.5 * u)
        let d = x * cos(a) + y * sin(a)
        points.append(p + d * (r * (1 + 0.05 * sin(a * 3))))
        widths.append(d * (0.055 * size * sin(.pi * f) * (1 - u)))
      }
      strip(points, widths, C(0.56, 1, 0.28, 1.05 * (1 - u) * (1 - u)), 1)
    }
  }
}
