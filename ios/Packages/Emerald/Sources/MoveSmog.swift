import simd

// Three breaths of Smog spill past the shoulders, then lift with the recoil.
// Sludge stretches from a sagging mouthful into a single heavy cast.
// The nose pancakes on the chest and the trailing mass feeds the splash.
private struct Smog {
  let gas, knockout: Bool
  let side, age, boil, hit, delay: Float
  static let coughs: [Float] = [90, 113, 136]

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "smog": gas = true
    case "sludge": gas = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
    // The announcement clock crawls while the cartridge finishes its own
    // animation. Undo that brake for everything that churns.
    var run = age
    if beat.scriptMove != 0, age > 182 {
      run = 182
      let ramp = min(20, age - 182) / 8
      for i in 0..<8 {
        run += ramp / (1 - 0.976 * smooth(182 + (Float(i) + 0.5) * ramp, 182, 202))
      }
      run += 41 * min(7, max(0, age - 202)) + max(0, age - 209)
    }
    boil = run
    let ready = (gas ? smooth(age, 120, 176) : smooth(age, 50, 116)) * (1 - smooth(age, 216, 262))
    delay = (gas ? 5 : 8) + (5 * (1 - ready)).rounded()
  }

  var time: Float { hit - delay }
  var churn: Float { boil + max(0, hit) }
  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var after: MoveTimeline { MoveTimeline(age: age, hit: time) }
  var hold: Float { 1 - smooth(age, 214, 258) }
  var end: Float { knockout ? 74 : BattleBeat.smogSpan - 2 }

  func arc(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private func planted(_ pose: Pose) -> Pose {
    var p = pose
    let toe = 0.30 * max(0, sin(p.tilt)) + 0.17 * max(0, -sin(p.tilt)) + 0.2 * abs(sin(p.action.z))
    p.lift = max(p.lift, toe * (1 + 0.3 * p.action.x))
    return p
  }

  // Position is (toward the near sideline, forward) in tiles.
  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let live = 1 - smooth(hit, 0, 5)
    if gas {
      let inhale = clock.envelope(.announce, 8, 56, 66, 86) * live
      var wind: Float = 0, blow: Float = 0
      for c in Self.coughs {
        wind += clock.envelope(.announce, c - 13, c - 5, c - 4, c) * live
        blow += clock.envelope(.announce, c - 3, c + 2, c + 5, c + 17) * live
      }
      let quake = inhale * smooth(age, 44, 60) * sin(age * 1.25)
      let squeeze = clock.envelope(.hit, 0, delay, delay + 5, delay + 20)
      let sigh = clock.envelope(.hit, 34, 41, 44, 56)
      p.position.y = -0.11 * inhale - 0.05 * wind + 0.15 * blow + 0.13 * squeeze
      p.tilt = -0.21 * inhale - 0.13 * wind + 0.29 * blow + 0.19 * squeeze + 0.07 * sigh + 0.012 * quake
      p.yaw = side * (0.10 * inhale - 0.07 * blow) + 0.014 * quake
      p.action.x = 0.19 * inhale + 0.09 * wind - 0.07 * blow + 0.10 * squeeze + 0.07 * sigh
      p.action.y = 0.35 * inhale + 0.95 * blow + 0.6 * squeeze
      p.lift = 0.045 * blow
    } else {
      let gulp = (clock.envelope(.announce, 8, 18, 20, 31) + clock.envelope(.announce, 28, 38, 40, 52)) * live
      let brew = smooth(age, 46, 104) * hold * live
      let rear = clock.envelope(.hit, 0, 3, 3, 6)
      let pour = clock.envelope(.hit, 3, 7, delay + 15, delay + 24)
      let empty = clock.envelope(.hit, delay + 23, delay + 28, delay + 31, delay + 42)
      let gargle = brew * sin(boil * 0.24)
      p.position.y = -0.07 * gulp - 0.10 * brew - 0.13 * rear + 0.25 * pour
      p.position.x = side * 0.022 * brew * sin(boil * 0.11)
      p.tilt = -0.20 * gulp - 0.13 * brew - 0.20 * rear + 0.27 * pour + 0.10 * empty + 0.016 * gargle
      p.yaw = side * (0.09 * gulp - 0.05 * brew) + 0.04 * pour * sin(hit * 0.24)
      p.action.x = 0.15 * gulp + (0.13 + 0.03 * sin(boil * 0.19)) * brew + 0.12 * rear
        + pour * (0.03 + 0.05 * sin(hit * 0.32)) + 0.13 * empty
      p.action.y = 0.25 * gulp + 0.55 * brew + pour
      p.lift = 0.03 * pour
    }
    return planted(p)
  }

  // Forward faces the attacker, so a negative y is a retreat. Nothing here
  // moves before the arrival that follows a confirmed HP write.
  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = time, c = after
    if gas {
      let choke = c.envelope(.hit, 0, 4, 9, 13)
      let reel = c.envelope(.hit, 9, 14, 17, 31)
      let sick = c.envelope(.hit, 16, 25, 40, 55)
      var cough: Float = 0
      for k in Self.hacks { cough += c.envelope(.hit, k - 3, k, k + 2, k + 8) }
      let shake = choke * sin(t * 0.6)
      let sway = sick * sin((t - 16) * 0.23)
      p.position.y = -0.36 * reel + 0.07 * cough
      p.position.x = side * 0.05 * sway
      p.tilt = 0.09 * choke - 0.27 * reel + 0.25 * cough + 0.06 * sick + 0.02 * shake
      p.yaw = side * (-0.17 * reel + 0.12 * sway) + 0.03 * shake
      p.action.x = 0.20 * choke + 0.10 * cough + 0.07 * sick
      p.action.y = 0.9 * cough
      p.action.z = side * 0.09 * sway
      p.lift = 0.15 * arc(t, 9, 20) + 0.03 * cough
      p.flash = 0.30 * c.envelope(.hit, 8, 10, 11, 17)
    } else {
      let slam = c.envelope(.hit, 0, 2, 4, 10)
      let flood = c.envelope(.hit, 1, 5, 14, 20)
      let home = knockout ? 0 : smooth(t, 32, 42)
      let mire = c.envelope(.hit, 14, 20, 27, 32)
      let tug = c.envelope(.hit, 18, 21, 28, 32) * sin((t - 18) * 0.46)
      let land = c.envelope(.hit, 40, 43, 44, 51)
      let shudder = flood * sin(t * 0.55)
      p.position.y = -0.30 * smooth(t, 0, 6) * (1 - home)
      p.position.x = side * (0.045 * tug + 0.018 * shudder)
      p.tilt = -0.24 * slam - 0.12 * flood + 0.13 * mire - 0.13 * arc(t, 31, 42) + 0.12 * land
      p.yaw = side * (0.14 * flood + 0.17 * tug)
      p.action.x = 0.17 * slam + 0.12 * flood + 0.19 * mire + 0.20 * land - 0.10 * arc(t, 30, 38)
      p.action.y = 0.3 * mire
      p.action.z = side * (0.10 * tug + 0.03 * shudder)
      p.lift = 0.33 * arc(t, 31, 42)
      p.flash = 0.34 * c.envelope(.hit, 0, 1, 3, 9)
    }
    if t < 0 { return Pose(position: .zero, yaw: 0) }
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return planted(p)
  }
  static let hacks: [Float] = [24, 34, 43]
}

extension BattleBeat {
  // Display ticks from the HP write to the last trace of either move.
  static let smogSpan: Float = 68

  func poseSmog(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Smog(self) else { return false }
    if missed && !casting { return true }
    let d = casting ? f.caster() : f.receiver()
    p.position += V2(forward.y, -forward.x) * d.position.x + forward * d.position.y
    p.tilt += d.tilt
    p.yaw += d.yaw
    p.lift += d.lift
    p.scale *= d.scale
    p.action += d.action
    p.flash += d.flash
    return true
  }
}

// MARK: - Volumes

// Ink writes no depth. Every body is a grid with smooth normals whose facets
// are sorted far to near. Muck is lit like wet clay under varnish. Gas is lit
// like a cumulus and thins toward its silhouette, so it never shows an edge.
private struct Murk {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  struct Node {
    var p: V
    var heat: Float = 0
    var alpha: Float = 1
    var shade: Float = 1
    var gloss: Float = 1
  }
  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  let view, sun, half, kick: V
  let gas: Bool
  private var faces = [Face]()
  private var nodes = [Node](), normals = [V](), lit = [Vertex]()

  init(_ view: V, gas: Bool) {
    self.view = view
    self.gas = gas
    sun = normalize(V(0.39, 0.82, -0.43) + view * 0.30)
    half = normalize(sun + view)
    let flank = normalize(cross(V(0, 1, 0), view) + V(0.0001, 0, 0))
    kick = normalize(view * 0.60 + V(0, 0.38, 0) - flank * 0.70)
    faces.reserveCapacity(12000)
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + faces.count * 3)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }

  // du x dv faces out of a closed body. A sheet is lit from the lens side.
  mutating func skin(
    _ nu: Int, _ nv: Int, sheet: Bool = false, _ at: (Float, Float) -> Node
  ) {
    let w = nu + 1
    nodes.removeAll(keepingCapacity: true)
    normals.removeAll(keepingCapacity: true)
    lit.removeAll(keepingCapacity: true)
    for j in 0...nv {
      for i in 0..<nu { nodes.append(at(Float(i) / Float(nu), Float(j) / Float(nv))) }
      nodes.append(nodes[j * w])
    }
    for j in 0...nv {
      for i in 0...nu {
        let l = i > 0 ? i - 1 : nu - 1, r = i < nu ? i + 1 : 1
        let lo = max(0, j - 1)
        let hi = min(nv, j + 1)
        // A pole borrows the turn of the neighbouring ring.
        let ring = length_squared(nodes[j * w + r].p - nodes[j * w + l].p) > 1e-9 ? j : j == 0 ? 1 : nv - 1
        var n = cross(nodes[ring * w + r].p - nodes[ring * w + l].p, nodes[hi * w + i].p - nodes[lo * w + i].p)
        n = length_squared(n) > 1e-16 ? normalize(n) : view
        if sheet && dot(n, view) < 0 { n = -n }
        normals.append(n)
      }
    }
    if !sheet {
      for j in [0, nv] where length_squared(nodes[j * w].p - nodes[j * w + nu / 2].p) < 1e-9 {
        var sum = V.zero
        for i in 0..<nu { sum += normals[j * w + i] }
        guard length_squared(sum) > 1e-8 else { continue }
        for i in 0...nu { normals[j * w + i] = normalize(sum) }
      }
    }
    for i in nodes.indices { lit.append(gas ? vapour(nodes[i], normals[i]) : varnish(nodes[i], normals[i])) }
    for j in 0..<nv {
      for i in 0..<nu {
        let a = j * w + i
        facet(a, a + 1, a + w + 1, sheet)
        facet(a, a + w + 1, a + w, sheet)
      }
    }
  }

  private mutating func facet(_ i: Int, _ j: Int, _ k: Int, _ sheet: Bool) {
    let a = lit[i], b = lit[j], c = lit[k]
    let n = cross(b.position - a.position, c.position - a.position)
    guard length_squared(n) > 1e-17, sheet || dot(n, view) > (gas ? 0 : -0.3) * length(n),
      a.color.w + b.color.w + c.color.w > 0.004 else { return }
    faces.append(Face(a: a, b: b, c: c, depth: dot(view, a.position + b.position + c.position)))
  }

  private func vapour(_ s: Node, _ n: V) -> Vertex {
    let day = smooth(dot(n, sun), -0.55, 0.95)
    let top = V(0.39, 0.18, 0.48)
    let belly = V(0.040, 0.016, 0.060)
    var rgb = belly + (top - belly) * day * day
    // Sulphur sinks. It stains every underside and glows where it is dense.
    rgb += V(0.075, 0.072, 0.008) * max(0, 0.35 - n.y)
    rgb += (V(0.62, 0.66, 0.045) - rgb) * min(1, max(0, s.heat))
    rgb *= s.shade
    let soft = smooth(dot(n, view), 0.04, 0.88)
    return Vertex(position: s.p, color: C(simd_clamp(rgb, .zero, V(repeating: 1)), min(1, max(0, s.alpha * soft))))
  }

  private func varnish(_ s: Node, _ n: V) -> Vertex {
    let facing = max(0, dot(n, view))
    let rim = (1 - facing) * (1 - facing)
    let day = smooth(dot(n, sun), -0.45, 0.95)
    let deep = V(0.016, 0.006, 0.026)
    let body = V(0.177, 0.031, 0.236)
    var rgb = deep + (body - deep) * day
    rgb += V(0.20, 0.32, 0.030) * (0.39 * rim * (0.3 + 0.7 * day))
    let film = 0.5 + 0.5 * sin(6.8 * n.y + 4.1 * n.x + 2.6 * n.z)
    rgb += V(0.05, 0.16, 0.10) * (film * film * rim * 0.6)
    rgb += (V(0.36, 0.50, 0.045) - rgb) * min(1, max(0, s.heat))
    rgb *= s.shade
    let spark = smooth(dot(n, half), 0.945, 0.992)
    let sheen = 0.10 * smooth(dot(n, half), 0.70, 0.97)
    let back = 0.17 * smooth(dot(n, kick), 0.90, 0.985)
    rgb += (V(0.96, 0.92, 1) * (0.58 * spark) + V(0.68, 0.60, 0.74) * sheen + V(0.42, 0.50, 0.62) * back)
      * (min(1, s.shade) * s.gloss)
    return Vertex(position: s.p, color: C(simd_clamp(rgb, .zero, V(repeating: 1)), min(1, max(0, s.alpha))))
  }

  static func frame(_ z: V) -> (V, V) {
    let x = normalize(cross(abs(z.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0), z))
    return (x, cross(z, x))
  }

  // A cauliflower head: one round body with seven slowly turning florets.
  mutating func billow(
    _ p: V, _ r: Float, seed: Float, roll: Float, alpha: Float, heat: Float = 0, flat: Float = 1,
    detail: Int = 18
  ) {
    guard r > 0.01, alpha > 0.01 else { return }
    var buds = [(V, Float)]()
    for i in 0..<15 {
      let k = Float(i), h = 1 - 2 * (k + 0.5) / 15
      let a = k * 2.39996 + seed * 3.1, w = sqrt(1 - h * h)
      let q = V(cos(a) * w, h, sin(a) * w), c = cos(roll), s = sin(roll)
      buds.append((V(q.x * c - q.y * s, q.x * s + q.y * c, q.z), 0.75 + 0.45 * sin(k * 5.3 + seed)))
    }
    skirt(p, r * 1.62, alpha * 0.55, heat, seed + roll * 0.4)
    skin(detail, detail * 2 / 3) { u, v in
      let a = u * 2 * Float.pi, h = v * .pi
      let w = v == 0 || v == 1 ? 0 : sin(h)
      let n = V(cos(a) * w, -cos(h), -sin(a) * w)
      var bump: Float = 0
      for (b, size) in buds { bump = max(bump, size * exp(-(2 - 2 * dot(n, b)) * 4.2)) }
      let q = V(n.x, n.y * flat, n.z) * (r * (0.80 + 0.29 * bump))
      return Node(p: p + q, heat: heat * (1 - 0.5 * bump), alpha: alpha * 0.86, shade: 0.74 + 0.30 * bump)
    }
  }

  // Loose vapour around a dense body, broken up by the smoke brush.
  mutating func skirt(_ p: V, _ r: Float, _ alpha: Float, _ heat: Float, _ age: Float) {
    let x = normalize(cross(V(0, 1, 0), view)), y = cross(view, x)
    let hue = V(0.140, 0.080, 0.158) + (V(0.42, 0.44, 0.04) - V(0.140, 0.080, 0.158)) * min(1, heat)
    func corner(_ u: Float, _ v: Float) -> Vertex {
      Vertex(position: p + (x * u + y * v) * r, color: C(hue, alpha), brush: C(u, v, 11, age))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    let depth = 3 * dot(view, p) - 1.5 * r
    faces.append(Face(a: a, b: b, c: c, depth: depth))
    faces.append(Face(a: c, b: d, c: a, depth: depth))
  }

  // A rolling crest with a long, translucent heel. Bend its spine back
  // into the light, carrying the bright fold around the swollen end.
  mutating func wisp(
    _ p: V, _ direction: V, _ r: Float, roll: Float, alpha: Float, heat: Float
  ) {
    guard r > 0.01, alpha > 0.01 else { return }
    let z = normalize(direction)
    let (x, y) = Self.frame(z)
    let bend = x * cos(roll) + y * sin(roll)
    skirt(p, 1.85 * r, 0.46 * alpha, heat * 0.4, roll)
    skin(16, 12) { u, v in
      let a = u * 2 * Float.pi
      let h = v * Float.pi
      let s = -cos(h)
      let phase = a - roll + 2.4 * s
      let edge = v == 0 || v == 1 ? Float(0) : sin(h)
      let fold = 0.5 + 0.5 * cos(phase)
      let width = edge * (0.86 + 0.24 * s + 0.14 * sin(3 * phase) + 0.12 * fold)
      let spine = z * (1.62 * s) + bend * (0.84 * s * s - 0.25)
      let offset = (x * cos(a) + y * (0.82 * sin(a))) * width
      let glow = fold * fold * edge
      return Node(
        p: p + (spine + offset) * r, heat: heat * glow,
        alpha: alpha * smooth(v, 0, 0.53) * (0.78 + 0.22 * fold),
        shade: 0.82 + 0.46 * glow)
    }
  }

  mutating func rope(_ steps: Int, _ sides: Int, _ path: (Float) -> (p: V, r: Float, heat: Float, alpha: Float)) {
    let knots = (0...steps).map { path(Float($0) / Float(steps)) }
    guard knots.contains(where: { $0.r > 0.003 && $0.alpha > 0.01 }) else { return }
    var frames = [(V, V)]()
    var x = V(0.31, 0.2, 0.93)
    for i in knots.indices {
      let chord = knots[min(i + 1, steps)].p - knots[max(0, i - 1)].p
      if length_squared(chord) > 1e-10 {
        let z = normalize(chord)
        if abs(dot(normalize(x), z)) > 0.98 { x = Self.frame(z).0 }
        let y = normalize(cross(z, x))
        x = cross(y, z)
        frames.append((x, y))
      } else {
        frames.append(frames.last ?? (V(1, 0, 0), V(0, 0, 1)))
      }
    }
    skin(sides, steps) { u, v in
      let i = Int((v * Float(steps)).rounded())
      let a = u * 2 * Float.pi, k = knots[i]
      return Node(p: k.p + (frames[i].0 * cos(a) + frames[i].1 * sin(a)) * k.r, heat: k.heat, alpha: k.alpha)
    }
  }

  mutating func drop(_ p: V, _ flight: V, _ r: Float, stretch: Float = 1, heat: Float = 0, sides: Int = 8) {
    guard r > 0.003, length_squared(flight) > 1e-9 else { return }
    let z = normalize(flight), (x, y) = Self.frame(z)
    let taper = min(0.82, 0.95 * max(0, stretch - 1))
    skin(sides, max(4, sides / 2 + 1)) { u, v in
      let a = u * 2 * .pi, h = v * .pi
      let w = v == 0 || v == 1 ? 0 : sin(h) * (1 - taper + taper * v)
      return Node(p: p + ((x * cos(a) + y * sin(a)) * w - z * (cos(h) * stretch)) * r, heat: heat)
    }
  }

  // A thick pool with a rolled lip.
  mutating func pool(
    _ c: V, _ axis: V, _ span: V2, _ thick: Float, _ phase: Float, _ power: Float, seed: Float,
    heat: Float = 0, sides: Int = 34
  ) {
    guard power > 0.01 else { return }
    let left = cross(V(0, 1, 0), axis), size = 0.25 + 0.75 * power
    skin(sides, sides < 16 ? 6 : 10, sheet: true) { u, r in
      let a = u * 2 * Float.pi
      let lobe = 1 + 0.09 * sin(2 * a + seed) + 0.07 * sin(3 * a - 1.7 * seed) + 0.04 * sin(7 * a + 2 * sin(a) + seed)
      let s = r * lobe * size
      let lip = sqrt(max(0, 1 - r * r * r * r))
      let wave = sides < 16 ? 0 : 0.17 * sin(9 * r * lobe - phase) * (1 - r)
      let y = 0.012 + thick * power * (lip * (0.72 + 0.28 * r) + wave)
      return Node(
        p: c + axis * (cos(a) * span.y * s) + left * (sin(a) * span.x * s) + V(0, y, 0),
        heat: heat * (0.5 + 0.5 * sin(4 * a + 7 * r - phase)) * (1 - r),
        alpha: smooth(power, 0, 0.2) * (1 - 0.6 * smooth(r, 0.93, 1)), gloss: 0.32)
    }
  }

  // An uneven blister on the muck. It swells, tears and falls back.
  mutating func blister(_ p: V, _ r: Float, _ u: Float) {
    guard u > 0, u < 1.4 else { return }
    let swell = smooth(u, 0, 0.9)
    if u < 1 { drop(p, V(0, 1, 0), r * swell, heat: 0.34 * swell, sides: 10) }
    guard u >= 1 else { return }
    let s = (u - 1) / 0.4
    for i in 0..<5 {
      let a = Float(i) * 1.257 + p.x * 9
      let out = V(cos(a), 0.9, sin(a))
      drop(p + out * (r * (0.8 + s)) - V(0, r * 1.6 * s * s, 0), out - V(0, 2 * s, 0), 0.24 * r * (1 - s), stretch: 1.4, heat: 0.3, sides: 5)
    }
  }
}

extension BattleInk {
  mutating func drawSmog(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Smog(beat) else { return false }
    guard !beat.missed, f.age > 3 || f.hit >= 0, f.hit < f.end else { return true }
    let up = V(0, 1, 0), left = cross(up, axis)
    let p = f.caster(), q = f.receiver()
    let base = root - axis * p.position.y - left * p.position.x - up * p.lift
    // The chest point arrives already displaced. Take the reaction out again
    // so anything spilled stays where it was spilled.
    let turn = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw
    let spine = V(sin(turn), 0, cos(turn)) * sin(q.tilt) + up * cos(q.tilt)
    let foot = target + axis * q.position.y + left * q.position.x - up * q.lift - spine * (0.52 * q.scale)
    let mouth = root + axis * (0.60 * cos(p.tilt) + 0.56 * sin(p.tilt)) + up * (0.56 * cos(p.tilt) - 0.60 * sin(p.tilt))
    var murk = Murk(view, gas: f.gas)
    if f.gas {
      vapours(f, base, mouth, foot, target, axis, left, &murk)
    } else {
      sludge(f, base, mouth, foot, target, axis, left, &murk)
    }
    murk.paint(&self)
    return true
  }

  // MARK: Smog

  private mutating func vapours(
    _ f: Smog, _ base: V, _ mouth: V, _ foot: V, _ target: V, _ axis: V, _ left: V, _ murk: inout Murk
  ) {
    let up = V(0, 1, 0), t = f.time, h = f.hit, churn = f.churn
    let tint = C(0.42, 0.40, 0.09, 1)
    let bank = smooth(f.age, 122, 176) * f.hold
    let here = max(f.hold, smooth(h, 0, 4))
    let core = foot + up * 0.44
    if t >= 9 {
      illuminate(Impact(source: C(core, t - 8), impulse: C(normalize(axis + up * 0.5), 0.86), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    let gale = f.after.envelope(.hit, 9, 12, 16, 34)
    bend(axis, C(foot + left * 0.6, 0.30 * bank + 0.7 * gale), C(foot - left * 0.6, 0.30 * bank + 0.7 * gale),
      C(base + axis * 0.7, 0.55 * f.clock.envelope(.announce, 10, 40, 58, 84)))

    // Bad air is drawn out of the turf and swallowed, thread by thread.
    for i in 0..<11 {
      let k = Float(i)
      let start = 6 + 3.7 * k
      let head = smooth(f.age, start, start + 30), tail = smooth(f.age, start + 19, start + 52)
      guard head > tail + 0.01, h < 5 else { continue }
      let a = k * 2.39996 + 0.5
      let from = base + axis * (0.75 + 0.72 * cos(a)) + left * (0.95 * sin(a)) + up * 0.05
      murk.rope(24, 9) { u in
        let s = tail + (head - tail) * u
        let wind = a + 4.4 * s
        let swirl = (axis * cos(wind) + left * sin(wind)) * (0.26 * s * (1 - s) * 2)
        let p = from + (mouth - from) * (s * s * (3 - 2 * s)) + swirl + up * (0.24 * sin(.pi * s))
        return (p, (0.092 - 0.052 * s) * sin(.pi * min(1, u * 1.02)) + 0.002, 0.45 * s, 0.50 * smooth(u, 0, 0.25))
      }
      for j in 0..<8 {
        let u = (Float(j) + 0.5) / 8, s = tail + (head - tail) * u
        let wind = a + 4.4 * s
        let swirl = (axis * cos(wind) + left * sin(wind)) * (0.52 * s * (1 - s))
        murk.skirt(
          from + (mouth - from) * (s * s * (3 - 2 * s)) + swirl + up * (0.24 * sin(.pi * s)),
          (0.17 - 0.07 * s) * sin(.pi * u) + 0.02, 0.42 * sin(.pi * u), 0.5 * s, k + 0.05 * churn)
      }
    }
    // The swallowed load leaks from the lips, lit from behind.
    let full = f.clock.envelope(.announce, 48, 70, 84, 92) * (1 - smooth(h, 0, 4))
    for i in 0..<3 where full > 0.02 {
      let k = Float(i)
      murk.billow(
        mouth + left * (0.10 * (k - 1)) + up * (0.07 * abs(k - 1) + 0.02 * sin(churn * 0.7 + k)), 0.115 * full,
        seed: k, roll: churn * 0.09, alpha: 0.85 * full, heat: 0.55, detail: 12)
    }

    // Each breath forks at the body. The low one slips along the turf,
    // the next climbs one shoulder and the last rolls through the gap.
    let breeze = f.age + max(0, h)
    let from = base + axis * 0.76 + up * 0.53
    for (i, launch) in Smog.coughs.enumerated() {
      let k = Float(i)
      for j in 0..<4 {
        let flank: Float = j % 2 == 0 ? 1 : -1
        let wake: Float = j < 2 ? 0 : 1
        let lag = 6 * wake + (flank == 1 ? k : 4 - k)
        let sent = min(1, max(0, (f.age - launch - lag) / 51))
        let go = sent + (1 - sent) * smooth(h, 0, f.delay)
        guard go > 0 else { continue }
        let travel = go * (2 - go)
        let part = smooth(go, 0.34, 0.87)
        let seed = 2.3 * k + 1.4 * flank + 0.83 * wake
        let roll = seed + (breeze - launch) * (0.044 + 0.009 * k)
        let squeeze = smooth(t, k, 6 + k)
        let release = max(0, t - 8 - lag * 0.4)
        let lift = 1 - exp(-release / (7 + k))
        let fade = 1 - smooth(release, 5 + 3 * k, 26 + 4 * k - 5 * wake)
        guard fade > 0 else { continue }

        let depth = 0.40 - 0.32 * k - 0.52 * wake + 0.17 * sin(roll)
        var width = 0.66 + 0.16 * cos(seed) + 0.10 * cos(roll)
        width += 0.15 * wake - 0.25 * squeeze + (0.68 + 0.23 * sin(seed)) * lift
        let drift = axis * (depth + lift * (0.38 + 0.37 * flank)) + left * (flank * width)
        let front = smooth(dot(drift, murk.view), -0.18, 0.55)
        let rise = (i == 1 ? Float(0.51) : 0.13 * k) + 0.11 * sin(roll + flank)
        var height = 0.20 + (rise + 0.13 * squeeze) * (1 - 0.78 * front)
        height += lift * (0.20 + 0.32 * k) * (1 - 0.72 * front)
        let lane = from + (core - from) * travel
        let curl = left * (0.16 * sin(seed + 4 * go)) + up * (0.12 + 0.13 * cos(seed))
        let spot = lane + curl * f.arc(go, 0, 1) + (drift + up * (height - 0.44)) * part
        let pitch = 0.35 * sin(roll) + 0.38 * lift - 0.18 * wake
        let direction = axis + left * (flank * (0.18 + 0.54 * part + lift)) + up * pitch
        let r =
          (0.10 + 0.22 * smooth(go, 0, 0.63) + 0.09 * lift) * (1 + 0.16 * sin(seed) - 0.23 * wake)
        let density = here * fade * smooth(go, 0, 0.12) * (0.84 - 0.23 * wake - 0.18 * front * part)
        let heat = 0.12 + 0.52 * f.arc(t, 2 + wake, 15 + wake)
        murk.wisp(spot, direction, r, roll: roll, alpha: density, heat: heat)
      }
    }
    guard t > 8 else { return }

    // The victim brings some of it back up.
    let clear = 1 - smooth(h, f.end - 7, f.end)
    for (n, hack) in Smog.hacks.enumerated() where !f.knockout {
      for i in 0..<4 {
        let k = Float(i), s = t - hack - 1.3 * k
        guard s > 0, s < 17 else { continue }
        let go = 1 - exp(-s / 6)
        let lips = foot - axis * 0.40 + up * 0.50
        let p = lips - axis * (0.52 * go * (1 - 0.13 * k)) + up * (0.012 * s + 0.05 * sin(k * 2)) + left * (0.07 * sin(k * 2.4 + Float(n)) * go)
        murk.billow(
          p, (0.050 + 0.085 * go) * (1 - 0.12 * k), seed: k + Float(n), roll: 0.09 * s,
          alpha: 0.88 * clear * smooth(s, 0, 1.5) * (1 - smooth(s, 6, 17)),
          heat: 0.5 * (1 - go), detail: 14)
      }
    }
  }

  // MARK: Sludge

  private mutating func sludge(
    _ f: Smog, _ base: V, _ mouth: V, _ foot: V, _ target: V, _ axis: V, _ left: V, _ murk: inout Murk
  ) {
    let up = V(0, 1, 0), t = f.time, h = f.hit, churn = f.churn
    let tint = C(0.34, 0.20, 0.36, 1)
    let inset: Float = f.side > 0 ? 0.40 : 0.30
    let mark = target - axis * inset - up * 0.02
    let contact = foot + up * 0.50 - axis * inset
    // The mess lands around the spot the target is shoved to.
    let seat = foot + axis * 0.17
    if t >= 0 {
      illuminate(Impact(source: C(mark, t + 1), impulse: C(normalize(axis - up * 0.3), 1.05), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // A mouthful wells up, sags and strings onto the grass.
    let brew = smooth(f.age, 40, 112) * f.hold
    let spill = base + axis * 0.94
    let held = (brew + (0.75 - brew) * smooth(h, 0, 3)) * (1 - smooth(h, 2, 4.8))
    if held > 0.02 {
      let r = 0.225 * sqrt(held)
      let pull = f.arc(h, 0, 5)
      let c = mouth + axis * (0.42 * r - 0.10 * pull) - up * (0.05 * held)
      gob(c, r, churn, &murk)
      for i in 0..<3 {
        let k = Float(i)
        let cycle = churn * (0.0135 + 0.002 * k) + 0.37 * k, u = cycle - floorf(cycle)
        let hip = c + axis * (0.40 * r * (k - 1)) + left * (0.45 * r * sin(k * 2.2 + 1)) - up * (0.86 * r)
        let reach = max(0.03, min(hip.y - base.y - 0.03, 0.08 + 0.75 * u * u)), snap = smooth(u, 0.74, 0.86)
        let grip = smooth(held, 0.4, 0.8)
        murk.rope(9, 7) { s in
          (hip - up * (reach * s * (1 - snap)), s == 1 ? 0 : (0.016 + 0.042 * (1 - s) * (1 - s)) * grip, 0.08, 1)
        }
        murk.drop(hip - up * reach, up, (0.030 + 0.026 * u) * grip * (1 - smooth(u, 0.94, 1)), stretch: 1.25)
      }
    }
    let leak = smooth(f.age, 78, 150) * f.hold * (1 - smooth(h, 1, 23))
    murk.pool(
      spill, axis, V2(0.20, 0.16), 0.07, churn * 0.12, leak, seed: 0.8, heat: 0.12, sides: 26)

    // Release from the reared pose. Once airborne, the cast is independent
    // of the mouth lunging forward underneath it.
    let origin = base + axis * 0.42 + up * 0.66
    let flight = f.delay - 2
    let head = min(1, max(0, (h - 2) / flight))
    if head > 0, t < 9 {
      let bow = up * 0.36 + left * 0.09
      let center = origin + (mark - origin) * head + bow * (4 * head * (1 - head))
      let tangent = contact - origin + bow * (4 - 8 * head)
      let crush = smooth(t, 0, 2.5)
      let size = smooth(h, 2, 3.5) * (1 - smooth(t, 3, 9))
      let stretch = 1.12 + 0.38 * f.arc(head, 0, 1) - 0.78 * crush
      murk.drop(
        center, tangent, (0.225 + 0.085 * crush) * size, stretch: stretch, heat: 0.06, sides: 20)
      let hip = center - normalize(tangent) * (0.16 * stretch) + left * 0.065
      murk.drop(hip, tangent, 0.125 * size * (1 - crush), stretch: 1.45, sides: 12)
    }
    // The heel tears into successively smaller beads. The last two fall
    // short of the chest and skip across opposite edges of the spill.
    for i in 0..<3 {
      let k = Float(i)
      let delay = 0.85 + 0.76 * k
      let elapsed = h - 2 - delay
      guard elapsed > 0 else { continue }
      let duration = flight + 1 + 0.85 * k
      let u = min(1, elapsed / duration)
      let flank: Float = i == 1 ? -1 : 1
      let end = i == 0 ? mark : seat - axis * (0.36 + 0.12 * k) + left * (0.38 * flank)
      let bow = up * (0.29 - 0.055 * k) + left * (flank * 0.12)
      let center = origin + (end - origin) * u + bow * (4 * u * (1 - u))
      let tangent = end - origin + bow * (4 - 8 * u)
      let r = (0.125 - 0.029 * k) * smooth(elapsed, 0, 1)
      let land = elapsed - duration
      let stretch = 1.12 + 0.90 * f.arc(u, 0, 0.84)
      murk.drop(center, tangent, r * (1 - smooth(land, -0.4, 1.5)), stretch: stretch, sides: 12)
      if i > 0, land > 0 {
        let ray = normalize(axis + left * (0.78 * flank))
        let skid = 1 - exp(-land / 4)
        let power = smooth(land, 0, 2) * (1 - smooth(t, 20, 36))
        murk.pool(
          end + ray * (0.60 * skid), ray, V2(1.45, 2 + 2 * skid) * r,
          r * (1.2 - 0.7 * skid), land * 0.25, power, seed: k, sides: 14)
      }
    }
    if t > -1 { bend(axis, C(seat + left * 0.5, 0.7 * f.after.envelope(.hit, 0, 3, 14, 40)), C(seat - left * 0.5, 0.7 * f.after.envelope(.hit, 0, 3, 14, 40)), C(spill, 0.4 * leak)) } else { bend(axis, C(spill, 0.5 * leak)) }
    guard t > 0 else { return }

    // A scalloped sheet folds back off the chest and drains downward.
    let flow = smooth(t, 0, 2) * (1 - smooth(t, 7, 15))
    if flow > 0.02 {
      murk.skin(54, 9, sheet: true) { u, v in
        let a = u * 2 * Float.pi
        let beat = 0.5 + 0.5 * sin(6 * a + 2.1 * sin(2 * a) + 0.10 * t)
        let ray = left * cos(a) + up * (sin(a) * 0.86)
        let reach = 0.15 + (0.26 + 0.20 * beat) * smooth(t, 0, 5)
        var p = mark + ray * (reach * v) - axis * (0.34 * v * v * (0.5 + 0.8 * beat) - 0.05)
        p -= up * (0.30 * v * v * smooth(t, 1, 8))
        p.y = max(foot.y + 0.03, p.y)
        let tear = smooth(v, 0.62 + 0.34 * beat, 0.74 + 0.34 * beat)
        return .init(p: p, heat: 0.16 * v * beat, alpha: flow * (1 - tear), shade: 0.95)
      }
    }
    // The rim pulls out into fingers. Pinch each one behind its tip
    // and continue that exact parabola as a free drop.
    for i in 0..<9 {
      let k = Float(i)
      let s = t - 0.45 * Float(i % 3)
      guard s > 0 else { continue }
      let a = k * 0.698 + 0.21 * sin(k * 2)
      let ray = left * cos(a) + up * sin(a)
      let root = contact + ray * 0.12
      let low = max(0, -sin(a))
      let v = ray * (0.083 + 0.022 * cos(k * 4)) - axis * (0.022 + 0.024 * low) + up * 0.032
      let pinch = 4 + 1.3 * sin(k * 2)
      let r = 0.068 + 0.018 * cos(k * 5)
      let split = smooth(s, pinch - 1, pinch + 2)
      if split < 1 {
        murk.rope(10, 8) { u in
          let q = u * (1 - split)
          var p = root + v * (s * q) - up * (0.5 * Self.sludgeGravity * s * s * q * q)
          p.y = max(foot.y + 0.035, p.y)
          let neck = r * (1.15 - 0.80 * u) * (1 - split) * smooth(s, 0, 2)
          return (p, u == 0 || u == 1 ? 0 : neck, 0.07 * u, 1)
        }
      }
      flick(root, v, r, s, foot.y, 1 - smooth(t, 22, 38), k, &murk)
    }

    // The falling sheet spreads once around the feet. Its lip flattens
    // as the target pulls free.
    let spread = smooth(t, 2, 14)
    let dry = 1 - smooth(t, 30, min(49, f.end - f.delay))
    let depth = 0.10 + 0.095 * f.arc(t, 3, 25)
    murk.pool(
      seat, axis, V2(0.84, 0.70), depth, t * 0.32, spread * dry, seed: 4.2, heat: 0.07, sides: 44)
    for i in 0..<4 {
      let k = Float(i), a = k * 2.39996
      let spot = seat + axis * (0.43 * cos(a)) + left * (0.54 * sin(a)) + up * (0.76 * depth)
      murk.blister(spot, 0.080 + 0.025 * sin(k * 4), (t - 13 - 3 * k) / 8)
    }
    // Strings hold the body until the leap parts them.
    if !f.knockout {
      let bond = smooth(t, 14, 19)
      for i in 0..<6 where t < 42 && bond > 0.02 {
        let k = Float(i), a = k * 1.047 + 0.3
        let ray = axis * cos(a) + left * sin(a)
        let low = seat + ray * 0.40 + up * 0.10
        let high = target + ray * 0.22 - up * (0.20 - 0.03 * k)
        let snap = smooth(t, 34 + 0.5 * k, 37 + 0.5 * k)
        murk.rope(14, 7) { u in
          let sag = up * (0.10 * sin(.pi * u) * (1 - smooth(t, 30, 35)))
          let waist = 1 - 0.80 * smooth(t, 22, 35) * sin(.pi * u)
          let keep = (1 - snap) + snap * smooth(abs(u - 0.5), 0.5 * snap, 0.5 * snap + 0.12)
          return (low + (high - low) * u - sag, 0.046 * waist * keep * bond * (1 - smooth(t, 37, 42)) * (u == 0 || u == 1 ? 0.2 : 1), 0.06, 1)
        }
      }
    }
    // What clings to the coat runs down it and is thrown off on landing.
    let cling = smooth(t, 2, 6) * (1 - smooth(t, 23, 33))
    for i in 0..<7 where cling > 0.02 {
      let k = Float(i), a = (k - 3) * 0.45
      let slide = 0.012 * max(0, t - 8) * (0.7 + 0.5 * abs(sin(k * 3)))
      let deep: Float = f.side > 0 ? 0.30 : 0.26
      let p = target - axis * (deep * cos(a)) + left * (0.31 * sin(a)) + up * (0.17 - 0.09 * abs(k - 3) + 0.08 * sin(k * 4) - slide)
      let run = min(0.13 + 0.25 * slide, max(0.02, p.y - foot.y - 0.03))
      murk.drop(p, up, (0.066 + 0.024 * cos(k * 2)) * cling, stretch: 1.3, sides: 10)
      murk.rope(6, 6) { s in (p - up * (run * s), s == 1 ? 0 : 0.046 * (1 - 0.8 * s) * cling, 0.05, 1) }
    }
    if !f.knockout {
      for i in 0..<6 {
        let k = Float(i), s = t - 41 - 0.35 * k, a = k * 2.39996
        guard s > 0 else { continue }
        let ray = axis * cos(a) + left * sin(a)
        flick(
          foot + ray * 0.22 + up * 0.36, ray * 0.055 + up * 0.055, 0.046, s, foot.y,
          1 - smooth(t, 45, f.end - f.delay), k, &murk)
      }
    }
  }

  // The held mouthful, with one slow bubble blown out of its front.
  private func gob(_ p: V, _ r: Float, _ churn: Float, _ murk: inout Murk) {
    var sites = [(V, Float)]()
    for i in 0..<8 {
      let k = Float(i), h = 1 - 2 * (k + 0.5) / 8, a = k * 2.39996, w = sqrt(1 - h * h)
      let cycle = churn * 0.019 + 0.381 * k, u = cycle - floorf(cycle)
      sites.append((V(cos(a) * w, h, sin(a) * w), 0.34 * smooth(u, 0, 0.8) * (1 - smooth(u, 0.85, 0.93))))
    }
    murk.skin(34, 22) { u, v in
      let a = u * 2 * Float.pi, h = v * .pi
      let w = v == 0 || v == 1 ? 0 : sin(h)
      let n = V(cos(a) * w, -cos(h), -sin(a) * w)
      var bump = 0.06 * sin(4 * n.x + 0.08 * churn) * sin(3.4 * n.z - 0.06 * churn), warm: Float = 0
      for (d, lift) in sites {
        let dome = exp(-(2 - 2 * dot(n, d)) * 9)
        bump += lift * dome
        warm += lift * dome * dome
      }
      let sag = 0.24 * max(0, -n.y) * max(0, -n.y)
      return .init(p: p + n * (r * (1 + bump + sag)), heat: 1.3 * warm, shade: 0.92 + 0.4 * bump)
    }
  }

  private static var sludgeGravity: Float { 0.0135 }

  // A thrown scrap follows gravity and ends as its own small puddle.
  private func flick(
    _ from: V, _ v: V, _ r: Float, _ s: Float, _ floor: Float, _ dry: Float, _ seed: Float, _ murk: inout Murk
  ) {
    let up = V(0, 1, 0)
    let g = Self.sludgeGravity
    let stop = (v.y + sqrt(v.y * v.y + 2 * g * max(0, from.y - floor))) / g
    let time = min(s, stop)
    let p = from + v * time - up * (0.5 * g * time * time)
    let flatten = smooth(s, stop - 0.5, stop + 2)
    if flatten < 1 {
      let now = v - up * (g * time)
      murk.drop(
        p, now, r * smooth(s, 0, 1.5) * (1 - flatten) * dry,
        stretch: 1.1 + 4 * length(now), heat: 0.08, sides: 10)
    }
    if flatten > 0 {
      let flat = V(v.x, 0, v.z)
      let ray = length_squared(flat) > 1e-8 ? normalize(flat) : V(1, 0, 0)
      let slide = 1 - exp(-max(0, s - stop) / 3)
      let center = V(p.x, floor, p.z) + flat * (3.5 * slide)
      murk.pool(
        center, ray, V2(1.8, 2.2 + slide) * r, 0.6 * r, seed, flatten * dry, seed: seed,
        sides: 11)
    }
  }
}
