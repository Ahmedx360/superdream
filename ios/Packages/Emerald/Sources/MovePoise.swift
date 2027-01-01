import simd

// Double Team and Agility.
//
// Double Team: the user shivers, then steps out of its own outline four times.
// The copies circle behind the opponent, all five run one full ring around it,
// lock in place and feint in turn, then fold back into the user one by one.
//
// Agility: three iron collars weigh the user down. It lets them drop, floats,
// then runs two laps around the opponent, the second a blur that winds the
// air into a rising coil. It brakes on its mark and the wind catches up late.
//
// Rigs plant their feet against the in-place pose, so long travel never goes
// through it. `runners` hands the moving bodies out under their own ids and
// Renderer draws the user's skinned mesh once for each of them.
private struct Poise {
  static let span: Float = 236
  static let reach: Float = 2.6  // between the two marks
  static let bodies = 5

  let double: Bool
  let side, t: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "double team": double = true
    case "agility": double = false
    default: return nil
    }
    side = beat.side
    t = beat.age * Self.span / beat.statusDuration
  }

  // Polar place around the opponent. Zero is the user's own mark and the
  // angle grows away from the lens. `turn` is the way the body faces.
  struct Step {
    var angle: Float = 0
    var radius: Float = Poise.reach
    var turn: Float = 0
    var lift: Float = 0
    var tilt: Float = 0
    var flash: Float = 0
    // x toward the lens, y along the lane, from the user's mark.
    var place: V2 {
      V2(-sin(angle) * radius, Poise.reach - cos(angle) * radius)
    }
  }

  static func arc(_ u: Float) -> Float { let x = min(1, max(0, u)); return 4 * x * (1 - x) }
  static func pulse(_ t: Float, _ at: Float, _ span: Float) -> Float { arc((t - at) / span) }
  static func hump(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // MARK: Double Team clock

  static func leaves(_ k: Int) -> Float { 28 + 9 * Float(4 - k) }
  static func lands(_ k: Int) -> Float { k == 0 ? 78 : leaves(k) + 14 + 4 * Float(k) }
  static func recalls(_ k: Int) -> Float { k == 0 ? 184 : 180 + 4 * Float(k) }
  static func merges(_ k: Int) -> Float { k == 0 ? 194 : recalls(k) + 10 + 3 * Float(k) }
  static func feints(_ k: Int) -> Float { 157 + 5 * Float(k) }
  static let ring: Float = 2.24

  private func path(_ k: Int, _ t: Float) -> Step {
    let f = Float(k)
    var s = Step()
    let out: Float
    if k == 0 {
      out = smooth(t, 58, 78)
    } else {
      let x = min(1, max(0, (t - Self.leaves(k)) / (Self.lands(k) - Self.leaves(k))))
      // Off the mark in a couple of ticks, a long brake.
      out = x * x * (6 - 8 * x + 3 * x * x)
    }
    let back = smooth(t, Self.recalls(k), Self.merges(k))
    let away = out * (1 - back)
    // Even out into a wheel for the run, then close up behind the opponent.
    let wheel = Self.hump(t, 88, 110, 134, 154)
    let u = min(1, max(0, (t - 94) / 58))
    let run = u * u * u * (10 - 15 * u + 6 * u * u)
    s.angle = f * (0.733 + 0.524 * wheel) * away + 2 * .pi * run
    s.radius = Self.reach + (Self.ring - Self.reach) * away
    let feint = Self.pulse(t, Self.feints(k), 11) * (1 - back)
    s.radius -= 0.24 * feint
    s.lift = 0.10 * feint
    return s
  }

  func body(_ k: Int, at t: Float) -> Step {
    var s = path(k, t)
    let speed = (path(k, t + 0.5).angle - path(k, t - 0.5).angle) * s.radius
    let rush = min(1, abs(speed) / 0.30)
    // Shoulders into the run, eyes on the opponent.
    s.turn = s.angle - (speed < 0 ? -1 : 1) * 0.98 * rush
    s.lift += rush * (0.045 + 0.07 * abs(sin(s.angle * 2.6 + Float(k))))
    s.tilt = 0.13 * rush + 0.12 * Self.pulse(t, Self.feints(k), 11)
    return s
  }

  // MARK: Agility clock

  static let drops: [Float] = [32, 44, 56]
  static let hangs: [Float] = [0.27, 0.58, 0.89]
  static let gravity: Float = 0.0105
  static func rests(_ i: Int) -> Float { 0.055 + 0.112 * Float(i) }
  static func thud(_ i: Int) -> Float { drops[i] + sqrt((hangs[i] - rests(i)) / gravity) }
  static let go: Float = 78
  static let stop: Float = 168

  static func laps(_ t: Float) -> Float {
    let q: Float = 0.86
    let x = min(1, max(0, (t - go) / (stop - go)))
    let s = x < q ? x * x / q : q + 2 * (x - q) - (x - q) * (x - q) / (1 - q)
    return 4 * .pi * s
  }
  static func pace(_ t: Float) -> Float { (laps(t + 0.5) - laps(t - 0.5)) / 0.28 }

  func runner(at t: Float) -> Step {
    var s = Step()
    s.angle = Self.laps(t)
    let near = 0.5 + 0.5 * cos(s.angle)
    s.radius = 1.48 + (Self.reach - 1.48) * near * near
    let head = smooth(t, 66, 76) * (1 - smooth(t, 159, 175))
    // Overrun the turn on the brakes, then square up.
    let slew = Self.hump(t, 158, 166, 168, 181)
    s.turn = s.angle - .pi / 2 * head + 0.42 * slew
    let pace = min(1, Self.pace(t))
    let stride = abs(sin(1.75 * s.angle))
    s.lift = pace * (0.035 + 0.13 * stride)
    s.tilt = 0.17 * smooth(t, 68, 75) * (1 - smooth(t, 150, 160))
      + 0.07 * pace * cos(3.5 * s.angle) - 0.22 * Self.hump(t, 157, 164, 167, 178)
    return s
  }

  // MARK: In-place poses

  func user() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if double {
      // A shiver that grows until one outline is not enough.
      let shake = Self.hump(t, 4, 26, 30, 60)
      let beat = sin(t * 1.02) * shake
      let load = Self.hump(t, 2, 22, 26, 36)
      p.position.x = 0.052 * beat
      p.yaw = 0.09 * beat
      p.action.x = 0.20 * load
      p.action.z = 0.05 * beat
      p.tilt = 0.07 * load
      for k in 1..<Self.bodies {
        // Kick of each departure, bump of each return.
        let kick = Self.pulse(t, Self.leaves(k) - 1, 9)
        let bump = Self.pulse(t, Self.merges(k) - 1, 9)
        p.position.x += 0.045 * kick - 0.035 * bump
        p.lift += 0.035 * kick + 0.05 * bump
        p.action.y += 0.22 * kick
        p.action.x += 0.10 * bump
        p.flash += 0.04 * bump
      }
      let steady = Self.hump(t, 80, 92, 176, 186)
      p.action.x += 0.10 * steady
      p.tilt += 0.05 * steady
      p.lift += 0.12 * Self.pulse(t, 219, 13)
      p.action.x += 0.14 * Self.pulse(t, 229, 7)
    } else {
      let weight = smooth(t, 4, 20)
      var light: Float = 0
      for (i, at) in Self.drops.enumerated() {
        light += smooth(t, at, at + 7) / 3
        // Each collar lost throws the body a little higher.
        let h = 15 + 2 * Float(i)
        p.lift += (0.055 + 0.055 * Float(i)) * Self.pulse(t, at + 2, h)
        p.action.y += 0.24 * Self.pulse(t, at + 1, 11)
        p.action.x += 0.10 * Self.pulse(t, at + h, 7)
      }
      let heavy = weight * (1 - light)
      p.action.x += (0.27 + 0.03 * sin(t * 0.42)) * heavy
      p.tilt = 0.12 * heavy - 0.05 * Self.pulse(t, Self.drops[2], 18)
      let coil = Self.hump(t, 66, 75, 77, 84)
      p.action.x += 0.24 * coil
      p.action.y += 0.40 * Self.hump(t, 80, 88, 152, 162)
      let brake = Self.hump(t, 158, 165, 168, 180)
      p.action.x += 0.22 * brake
      p.lift += 0.10 * Self.pulse(t, 187, 13) + 0.07 * Self.pulse(t, 202, 11)
      p.action.x += 0.10 * Self.pulse(t, 199, 6) + 0.08 * Self.pulse(t, 212, 6)
      p.flash = 0.10 * Self.hump(t, 60, 66, 70, 80)
    }
    return p
  }

  // The opponent only looks. Nothing here touches it.
  func onlooker() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if double {
      p.yaw = 0.34 * Self.hump(t, 32, 48, 60, 80) - 0.30 * Self.hump(t, 66, 82, 88, 100)
      let spin = Self.hump(t, 96, 108, 142, 156)
      p.yaw += 0.42 * spin * sin((t - 96) * 0.19)
      for k in 1..<Self.bodies {
        p.yaw += (k.isMultiple(of: 2) ? 0.26 : -0.26) * Self.pulse(t, Self.feints(k) + 2, 12)
      }
      p.action.x = 0.07 * spin
      p.tilt = -0.045 * spin
    } else {
      let whirl = smooth(t, 88, 124) * (1 - smooth(t, 170, 200))
      p.yaw = 0.36 * whirl * sin(Self.laps(t) * 0.5)
      p.tilt = -0.05 * whirl
      p.action.x = 0.09 * whirl
      p.yaw += 0.20 * Self.hump(t, 176, 186, 196, 212)
    }
    return p
  }
}

extension BattleBeat {
  func posePoise(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Poise(self) else { return false }
    if missed && !casting { return true }
    let m = casting ? f.user() : f.onlooker()
    let near = V2(-forward.y, forward.x) * side
    if casting { p.position += near * m.position.x + forward * m.position.y }
    p.yaw += m.yaw * side
    p.tilt += m.tilt
    p.lift += m.lift
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    return true
  }

  // Bodies drawn in addition to the two fighters. They carry the slot whose
  // mesh, joints and expression they borrow.
  static let runnerIDs: Range<Int32> = 21000..<21005
  private static let borrowed: Int32 = 100_000

  static func runners(of slot: Int32, in poses: [Int32: Pose]) -> [Pose] {
    guard poses[runnerIDs.lowerBound] != nil else { return [] }
    return runnerIDs.compactMap { id in
      poses[id].flatMap { $0.graphic == borrowed + slot ? $0 : nil }
    }
  }

  func run(_ poses: inout [Int32: Pose], ally: Int32, foe: Int32) {
    guard !missed, let f = Poise(self), f.t < Poise.span else { return }
    let slot = side > 0 ? ally : foe
    guard let user = poses[slot], user.scale > 0 else { return }
    let axis = V2(0.8, -0.6) * side
    let near = V2(0.6, 0.8)
    func add(_ k: Int, _ s: Poise.Step) {
      var p = user
      p.graphic = Self.borrowed + slot
      p.position += near * s.place.x + axis * s.place.y
      p.yaw -= side * s.turn
      p.lift += s.lift
      p.tilt += s.tilt
      p.flash += s.flash
      poses[Self.runnerIDs.lowerBound + Int32(k)] = p
    }
    if f.double {
      for k in 0..<Poise.bodies {
        let from = k == 0 ? 58 : Poise.leaves(k)
        guard f.t > from, f.t < Poise.merges(k) else { continue }
        add(k, f.body(k, at: f.t))
        if k == 0 { poses[slot]!.scale = 0 }
      }
    } else if f.t > 66, f.t < 182 {
      add(0, f.runner(at: f.t))
      poses[slot]!.scale = 0
    }
  }
}

// MARK: - Mesh

// Ink tests scene depth but does not write it. Everything solid or milky is
// gathered here and painted from far to near.
private final class Loom {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  let view: V
  let sun = simd_normalize(V(0.38, 0.86, -0.12) + V(0, 0, 0.3))
  private var corners = [Vertex]()
  private var order = [(Float, Int)]()
  // BattleStage lengthens the lane between the fighters. Pieces that belong
  // to one of them carry that fighter's place on the lane, as -100 - s in
  // brush.w, and travel with it whole instead of taking the stretch.
  private var hold: Float = 0

  func fix(to p: V?) {
    hold = p.map { -100 - (($0.x - 10) * 0.8 - ($0.z - 15) * 0.6) } ?? 0
  }

  init(_ view: V) {
    self.view = view
    corners.reserveCapacity(18000)
    order.reserveCapacity(6000)
  }

  func add(_ a: Vertex, _ b: Vertex, _ c: Vertex, bias: Float = 0) {
    guard max(a.color.w, b.color.w, c.color.w) > 0.004 else { return }
    order.append((dot(view, a.position + b.position + c.position) / 3 + bias, corners.count))
    for var v in [a, b, c] {
      // Dust keeps its own seed there, and is small enough to stay round.
      if hold != 0, v.brush.z != 11 { v.brush.w = hold }
      corners.append(v)
    }
  }

  func pour(_ ink: inout BattleInk) {
    order.sort { $0.0 < $1.0 }
    ink.vertices.reserveCapacity(ink.vertices.count + corners.count)
    for (_, i) in order {
      ink.vertices.append(corners[i])
      ink.vertices.append(corners[i + 1])
      ink.vertices.append(corners[i + 2])
    }
  }

  // Smooth grid. One-sided sheets are culled, the rest face the lens.
  func patch(
    _ nu: Int, _ nv: Int, solid: Bool, bias: Float = 0, _ place: (Float, Float) -> V,
    _ paint: (V, Float, Float) -> C
  ) {
    let row = nu + 1
    var p = [V]()
    p.reserveCapacity(row * (nv + 1))
    for j in 0...nv {
      for i in 0...nu { p.append(place(Float(i) / Float(nu), Float(j) / Float(nv))) }
    }
    var skin = [Vertex]()
    skin.reserveCapacity(p.count)
    for j in 0...nv {
      for i in 0...nu {
        let du = p[j * row + min(nu, i + 1)] - p[j * row + max(0, i - 1)]
        let dv = p[min(nv, j + 1) * row + i] - p[max(0, j - 1) * row + i]
        var n = cross(du, dv)
        n = length_squared(n) > 1e-14 ? normalize(n) : V(0, 1, 0)
        if !solid, dot(n, view) < 0 { n = -n }
        skin.append(
          Vertex(position: p[j * row + i], color: paint(n, Float(i) / Float(nu), Float(j) / Float(nv))))
      }
    }
    for j in 0..<nv {
      for i in 0..<nu {
        let a = skin[j * row + i], b = skin[j * row + i + 1]
        let c = skin[(j + 1) * row + i + 1], d = skin[(j + 1) * row + i]
        if solid, dot(cross(c.position - a.position, d.position - b.position), view) <= 0 { continue }
        add(a, b, c, bias: bias)
        add(a, c, d, bias: bias)
      }
    }
  }

  // A cupped blade of moving air: bright leading lip, clear trailing hem.
  func vane(
    _ points: [V], _ across: [V], _ hue: V, _ deep: V, _ alpha: (Float) -> Float
  ) {
    let n = points.count - 1
    guard n > 1 else { return }
    let across4 = 5
    patch(
      n, across4, solid: false,
      { u, v in
        let i = Int((u * Float(n)).rounded())
        let w = v * 2 - 1
        let along = points[min(n, i + 1)] - points[max(0, i - 1)]
        let side = across[i]
        let cup = cross(along, side)
        let bow = length_squared(cup) > 1e-14 ? normalize(cup) * (length(side) * 0.30 * (1 - w * w)) : .zero
        return points[i] + side * w + bow
      },
      { n, u, v in
        let lit = smooth(dot(n, sun), -0.35, 0.95)
        let lip = smooth(v, 0.74, 0.96)
        let hem = smooth(v, 0, 0.42)
        let tone = deep + (hue - deep) * (0.25 + 0.75 * lit)
        let rgb = tone + (V(0.95, 0.98, 1) - tone) * (0.72 * lip)
        return C(rgb, alpha(u) * hem * (0.46 + 0.46 * lip))
      })
  }

  // Thin round hoop in the plane of two axes.
  func hoop(
    _ center: V, _ x: V, _ y: V, _ thick: Float, _ alpha: Float, segments: Int = 40,
    from: Float = 0, span: Float = 2 * .pi, _ hue: V, _ deep: V
  ) {
    guard alpha > 0.01, thick > 0.0005 else { return }
    let z = normalize(cross(x, y))
    patch(
      segments, 6, solid: true,
      { u, v in
        let a = from + u * span, b = -v * 2 * .pi
        let out = x * cos(a) + y * sin(a)
        // Open hoops thin out to a point at either end.
        let w = span > 6.2 ? 1 : sin(.pi * u)
        return center + out + (normalize(out) * cos(b) + z * sin(b)) * (thick * w)
      },
      { n, _, _ in
        let lit = smooth(dot(n, sun), -0.4, 0.9)
        let gloss = powf(max(0, dot(n, normalize(sun + view))), 18)
        return C(simd_min(deep + (hue - deep) * lit + V(repeating: 0.7 * gloss), V(repeating: 1)), alpha)
      })
  }

  // A clear film with a brighter rim, in any plane.
  func film(_ center: V, _ x: V, _ y: V, _ hue: V, _ alpha: Float) {
    guard alpha > 0.01 else { return }
    func at(_ u: Float, _ v: Float) -> Vertex {
      Vertex(position: center + x * u + y * v, color: C(hue, alpha), brush: C(u, v, 12, 0))
    }
    add(at(-1, -1), at(1, -1), at(1, 1), bias: -0.05)
    add(at(-1, -1), at(1, 1), at(-1, 1), bias: -0.05)
  }

  // Low rolling breath of dust.
  func puff(_ p: V, _ right: V, _ up: V, _ size: Float, _ alpha: Float, _ seed: Float) {
    guard alpha > 0.01 else { return }
    func at(_ u: Float, _ v: Float) -> Vertex {
      Vertex(
        position: p + right * (size * u) + up * (size * 0.72 * v),
        color: C(0.74, 0.69, 0.60, alpha), brush: C(u, v, 11, seed))
    }
    add(at(-1, -1), at(1, -1), at(1, 1))
    add(at(-1, -1), at(1, 1), at(-1, 1))
  }

  // Flat mark on the turf. It only darkens, so it suits every arena floor.
  func shade(_ points: [V], _ widths: [V], _ alpha: (Float) -> Float) {
    let n = points.count - 1
    guard n > 0 else { return }
    func at(_ i: Int, _ s: Float) -> Vertex {
      Vertex(
        position: points[i] + widths[i] * s,
        color: C(0.075, 0.06, 0.055, s == 0 ? alpha(Float(i) / Float(n)) : 0))
    }
    for i in 0..<n {
      for s: Float in [-1, 1] {
        add(at(i, 0), at(i + 1, 0), at(i + 1, s), bias: -8)
        add(at(i, 0), at(i + 1, s), at(i, s), bias: -8)
      }
    }
  }

  func footprint(_ p: V, _ radius: Float, _ alpha: Float) {
    guard alpha > 0.01 else { return }
    let hub = Vertex(position: p, color: C(0.05, 0.045, 0.06, alpha))
    func at(_ i: Int, _ k: Float) -> Vertex {
      let a = Float(i) * .pi / 10
      return Vertex(
        position: p + V(cos(a), 0, sin(a)) * (radius * k),
        color: C(0.05, 0.045, 0.06, k < 1 ? alpha * 0.72 : 0))
    }
    for i in 0..<20 {
      add(hub, at(i, 0.55), at(i + 1, 0.55), bias: -9)
      add(at(i, 0.55), at(i, 1), at(i + 1, 1), bias: -9)
      add(at(i, 0.55), at(i + 1, 1), at(i + 1, 0.55), bias: -9)
    }
  }

  // Folded sliver, bright on whichever face catches the sun.
  func sliver(_ p: V, _ q: simd_quatf, _ size: Float, _ hue: V, _ deep: V, _ alpha: Float) {
    let l = q.act(V(0, size, 0)), w = q.act(V(size * 0.30, 0, 0)), f = q.act(V(0, 0, size * 0.13))
    for (a, b) in [(p - w, p + f), (p + f, p + w)] {
      var n = normalize(cross(l, b - a))
      if dot(n, view) < 0 { n = -n }
      let gloss = powf(max(0, dot(n, normalize(sun + view))), 7)
      let rgb = simd_min(
        deep + (hue - deep) * smooth(dot(n, sun), -0.3, 0.8) + V(repeating: 0.8 * gloss), V(repeating: 1))
      let c = C(rgb, alpha)
      add(.init(position: p - l, color: c), .init(position: a, color: c), .init(position: b, color: c))
      add(.init(position: a, color: c), .init(position: p + l, color: c), .init(position: b, color: c))
    }
  }

  // Forged collar with a bevelled section and four lugs.
  func collar(_ center: V, _ x: V, _ z: V, _ up: V, _ alpha: Float, seam: Float) {
    let section: [(Float, Float)] = [
      (0.052, -0.030), (0.052, 0.030), (0.034, 0.050), (-0.034, 0.050), (-0.052, 0.030),
      (-0.052, -0.030), (-0.034, -0.050), (0.034, -0.050),
    ]
    let round = length(x)
    for (e, c) in section.enumerated() {
      let d = section[(e + 1) % section.count]
      patch(
        44, 1, solid: true,
        { u, v in
          let a = -u * 2 * .pi
          let out = x * cos(a) + z * sin(a)
          let lug = powf(max(0, cos(2 * a + 0.5) * cos(2 * a + 0.5)), 22) * 0.022
          let o = c.0 + (d.0 - c.0) * v, y = c.1 + (d.1 - c.1) * v
          return center + out * (1 + (o + (o > 0 ? lug : 0)) / round) + up * (y * (1 + 9 * lug))
        },
        { n, u, _ in
          let lit = smooth(dot(n, sun), -0.35, 0.95)
          let gloss = powf(max(0, dot(n, normalize(sun + view))), 11)
          let wear = 0.5 + 0.5 * sin(u * 97 + sin(u * 41) * 2)
          var rgb = V(0.035, 0.040, 0.058) + V(0.20, 0.215, 0.26) * lit * (0.82 + 0.18 * wear)
          rgb += V(0.62, 0.66, 0.70) * (gloss * (0.6 + 0.4 * wear))
          // The catch lets go in a line of light that runs around the band.
          let run = exp(-powf((u - 0.5) * 9 * (1.15 - seam), 2)) * seam
          rgb += V(0.35, 0.95, 0.85) * run
          return C(simd_min(rgb, V(repeating: 1)), alpha)
        })
    }
  }
}

// MARK: - Drawing

extension BattleInk {
  // Fixed frame of the performance, recovered from the live sockets.
  private struct Ground {
    let f: Poise
    let mark, foe, axis, near, view, right, vertical: V
    let up = V(0, 1, 0)

    init(_ f: Poise, _ root: V, _ view: V, _ right: V, _ vertical: V, _ axis: V) {
      self.f = f
      self.axis = axis
      near = cross(axis, V(0, 1, 0)) * f.side
      let p = f.user()
      var m = root - near * p.position.x - axis * p.position.y
      m.y = 0.014
      mark = m
      foe = m + axis * Poise.reach
      self.view = view
      self.right = right
      self.vertical = vertical
    }
    func at(_ s: Poise.Step, _ height: Float = 0) -> V {
      mark + near * s.place.x + axis * s.place.y + up * (height + s.lift)
    }
    // Outward from the opponent at an angle.
    func ray(_ a: Float) -> V { -(axis * cos(a) + near * sin(a)) }
    func along(_ a: Float) -> V { axis * sin(a) - near * cos(a) }
  }

  mutating func drawPoise(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Poise(beat) else { return false }
    guard !beat.missed, f.t < Poise.span - 2 else { return true }
    let g = Ground(f, root, view, right, vertical, axis)
    let loom = Loom(view)
    if f.double { doubleTeam(g, loom) } else { agility(g, loom) }
    return true
  }

  private static func hash(_ x: Float) -> Float {
    let y = sin(x * 127.1 + 3.7) * 43758.547
    return y - floor(y)
  }

  // Blades of air shed by a body along the path it has just run.
  private func wake(
    _ g: Ground, _ loom: Loom, _ history: Float, _ hue: V, _ deep: V, _ power: Float,
    _ lanes: [(out: Float, height: Float, width: Float)], _ step: (Float) -> Poise.Step
  ) {
    guard power > 0.02 else { return }
    let count = 34
    let track = (0...count).map { step(g.f.t - history * (1 - Float($0) / Float(count))) }
    // Measured along the path, so a standing start still ends in a point.
    var length: Float = 0
    var run: [Float] = [0]
    for i in 1...count {
      length += simd_length(track[i].place - track[i - 1].place)
      run.append(length)
    }
    let strength = power * smooth(length, 0.6, 1.7)
    guard strength > 0.02 else { return }
    for (n, lane) in lanes.enumerated() {
      let trim = 0.06 * Float(n)
      var points = [V](), across = [V]()
      for (i, s) in track.enumerated() {
        let u = run[i] / length
        let settle = 1 - u
        let ray = g.ray(s.angle)
        let curl = sin(s.angle * 3.1 + Float(n) * 2.1) * 0.10 * settle
        let h = lane.height + s.lift * 0.6 + curl + 0.10 * settle * settle
        points.append(g.at(Poise.Step(angle: s.angle, radius: s.radius), h) + ray * (lane.out * (1 + 0.5 * settle)))
        let taper = powf(sin(.pi * min(1, 0.03 + 0.97 * u * (1 - trim))), 0.7)
        let lean = 0.55 + 0.5 * settle
        across.append((g.up * cos(lean) + ray * (sin(lean) * (lane.out < 0 ? -1 : 1))) * (lane.width * taper))
      }
      loom.vane(points, across, hue, deep) { u in
        let s = run[Int((u * Float(count)).rounded())] / length
        return strength * smooth(s, 0, 0.55) * (1 - smooth(s, 0.90, 1))
      }
    }
  }

  // A heel dug in: two dark scrapes, a breath of dust thrown on ahead.
  private func skid(
    _ g: Ground, _ loom: Loom, _ from: Poise.Step, _ to: Poise.Step, _ h: Float, _ force: Float,
    _ seed: Float, life: Float = 64
  ) {
    guard h > -7, h < life else { return }
    let reach = smooth(h, -7, 0)
    let fade = 1 - smooth(h, life * 0.45, life)
    for s: Float in [-1, 1] {
      var points = [V](), widths = [V]()
      for i in 0...12 {
        let u = Float(i) / 12 * reach
        let a = from.angle + (to.angle - from.angle) * u
        let r = from.radius + (to.radius - from.radius) * u + 0.17 * s
        points.append(g.foe + g.ray(a) * r)
        widths.append(g.ray(a) * (0.052 * force * sin(.pi * (0.12 + 0.8 * Float(i) / 12))))
      }
      loom.shade(points, widths) { 0.50 * fade * smooth($0, 0, 0.5) }
    }
    guard h > 0, h < 26 else { return }
    let ahead = g.along(to.angle) * (to.angle >= from.angle ? 1 : -1)
    let ray = g.ray(to.angle)
    for i in 0..<7 {
      let k = Float(i)
      let u = min(1, h / (17 + 8 * Self.hash(seed + k)))
      let out = u * (2 - u)
      let fan = (k / 6 - 0.5) * 1.9
      let dir = ahead * cos(fan) + ray * sin(fan)
      let size = (0.07 + 0.15 * out) * force
      let p = g.foe + ray * to.radius + dir * (0.24 + 0.55 * out * force) + g.up * (size * 0.6 + 0.09 * out)
      loom.puff(p, g.right, g.vertical, size, 0.40 * smooth(u, 0, 0.15) * (1 - smooth(u, 0.3, 1)), seed * 3 + k * 1.7 + 0.04 * h)
    }
  }

  // Slivers thrown out of a point. They tumble, glint and drop.
  private func shed(
    _ g: Ground, _ loom: Loom, _ p: V, _ drift: V, _ h: Float, _ count: Int, _ seed: Float,
    _ hue: V, _ deep: V, _ size: Float
  ) {
    guard h > 0, h < 40 else { return }
    for i in 0..<count {
      let k = seed + Float(i) * 1.37
      let life = 22 + 16 * Self.hash(k)
      let u = h / life
      guard u < 1 else { continue }
      let a = Float(i) * 2.39996 + seed
      let out = V(cos(a), 0, sin(a)) * (0.020 + 0.018 * Self.hash(k + 9))
      let glide = 14 * (1 - exp(-h / 14))
      let at = p + (out + drift) * glide + g.up * (h * (0.034 + 0.022 * Self.hash(k + 5)) - 0.0019 * h * h)
      guard at.y > 0.03 else { continue }
      let q = simd_quatf(angle: k + h * (0.16 + 0.14 * Self.hash(k + 2)), axis: normalize(V(cos(a * 3), 0.6, sin(a * 2))))
      loom.sliver(at, q, size * (0.7 + 0.6 * Self.hash(k + 4)) * smooth(u, 0, 0.1) * (1 - smooth(u, 0.7, 1)), hue, deep, 1)
    }
  }

  // MARK: Double Team

  private mutating func doubleTeam(_ g: Ground, _ loom: Loom) {
    let t = g.f.t
    let hue = V(0.66, 0.68, 1.0), deep = V(0.30, 0.20, 0.78)
    let tint = C(0.62, 0.62, 1, 1)
    var light = Impact(tint: tint)
    var fronts = [C.zero, C.zero, C.zero]

    // The outline the copies step through stands behind the user, square to
    // the direction they leave in.
    loom.fix(to: g.mark)
    for k in 1..<Poise.bodies {
      let go = t - Poise.leaves(k)
      if go > -5, go < 24 {
        let u = smooth(go, -5, 5), fade = 1 - smooth(go, 7, 24)
        let c = g.mark - g.near * (0.30 + 0.022 * max(0, go)) + g.up * 0.70
        let w = 0.30 + 0.38 * u + 0.012 * max(0, go)
        let x = g.axis * w, y = g.up * (w * 1.02)
        loom.film(c, x, y, V(0.70, 0.74, 1), 0.62 * u * fade)
        loom.hoop(c, x * 0.93, y * 0.93, 0.021 * (0.4 + 0.6 * fade), u * fade, hue, deep)
      }
      // And folds shut behind them.
      let home = t - Poise.merges(k)
      if home > -9, home < 10 {
        let u = smooth(home, -9, 5)
        let c = g.mark - g.near * 0.26 + g.up * 0.70
        let w = 0.94 - 0.42 * u
        let a = smooth(home, -9, -3) * (1 - smooth(home, 3, 10))
        loom.hoop(c, g.axis * w, g.up * (w * 0.98), 0.024, a, hue, deep)
      }
      shed(g, loom, g.mark + g.up * 0.55 - g.near * 0.30, -g.near * 0.022, home, 7, Float(k) * 5.1, hue, deep, 0.085)
      if home > 0, home < 13, k.isMultiple(of: 2) {
        light.source = C(g.mark + g.up * 0.45, home + 1)
        light.impulse = C(g.up, 0.11 + 0.02 * Float(k))
      }
    }

    loom.fix(to: nil)
    // The ring the five of them wear into the ground.
    let worn = Poise.hump(t, 104, 134, 164, 204)
    if worn > 0 {
      for lane: Float in [-0.17, 0.02, 0.19] {
        var points = [V](), widths = [V]()
        for i in 0...72 {
          let a = Float(i) * .pi / 36
          points.append(g.foe + g.ray(a) * (Poise.ring + lane + 0.02 * sin(a * 5 + lane * 20)))
          widths.append(g.ray(a) * (0.055 + 0.02 * sin(a * 7 + lane * 31)))
        }
        loom.shade(points, widths) { u in worn * (0.26 + 0.12 * sin(u * 37.7 + lane * 9)) }
      }
    }

    for k in 0..<Poise.bodies {
      let from = k == 0 ? 58 : Poise.leaves(k)
      let end = Poise.merges(k)
      guard t > from, t < end + 14 else { continue }
      let f = g.f
      let s = f.body(k, at: t)
      if t < end { loom.footprint(g.at(Poise.Step(angle: s.angle, radius: s.radius)), 0.50, 0.34 / (1 + 4 * s.lift)) }
      let hold = max(from, t - 15)
      wake(
        g, loom, t - hold, hue, deep, 0.92 * (1 - smooth(t, end, end + 14)),
        [(0.40, 0.24, 0.20), (0.33, 0.72, 0.13), (-0.38, 0.40, 0.15)]
      ) { f.body(k, at: $0) }
      let land = Poise.lands(k)
      if k > 0 {
        skid(g, loom, f.body(k, at: land - 13), f.body(k, at: land - 3), t - land + 5, 0.9, Float(k) * 7)
      }
      skid(g, loom, f.body(k, at: 138), f.body(k, at: 149), t - 148, 1.05, Float(k) * 11 + 2, life: 46)
      // Each feint is a short crescent of pushed air at the feet, never at
      // the opponent's face.
      let jab = (t - Poise.feints(k) - 4) / 15
      if jab > 0, jab < 1 {
        let c = g.foe + g.ray(s.angle) * (1.62 - 0.52 * jab) + g.up * 0.22
        let w = 0.24 + 0.26 * jab
        loom.hoop(
          c, g.along(s.angle) * w, (-g.ray(s.angle) * 0.92 + g.up * 0.3) * (w * 0.8), 0.030 * (1 - jab * 0.5),
          (1 - jab) * 0.95, segments: 22, from: 0.35, span: .pi - 0.7, hue, deep)
      }
    }
    let rush = Poise.hump(t, 98, 116, 132, 150)
    if rush > 0 {
      let a = g.f.body(0, at: t).angle
      fronts[0] = C(g.foe + g.ray(a) * Poise.ring, 0.12 * rush)
      fronts[1] = C(g.foe + g.ray(a + 2.5) * Poise.ring, 0.12 * rush)
    }
    let lead = Poise.hump(t, 28, 38, 66, 80)
    if lead > 0 { fronts[2] = C(g.at(g.f.body(4, at: t), 0), 0.10 * lead) }
    bend(g.axis, fronts[0], fronts[1], fronts[2])
    illuminate(light)
    loom.pour(&self)
  }

  // MARK: Agility

  private mutating func agility(_ g: Ground, _ loom: Loom) {
    let t = g.f.t
    let f = g.f
    let hue = V(0.42, 0.98, 0.84), deep = V(0.02, 0.40, 0.47)
    var light = Impact(tint: C(0.36, 1, 0.82, 1))
    var fronts = [C.zero, C.zero, C.zero]

    // MARK: Collars
    loom.fix(to: g.mark)
    let gone = smooth(t, 104, 110)
    let sink = smooth(t, 86, 106)
    for i in 0..<3 {
      let k = Float(i)
      let show = smooth(t, 3 + 4 * k, 15 + 4 * k)
      guard show > 0, gone < 1 else { continue }
      let fall = max(0, t - Poise.drops[i])
      let rest = Poise.rests(i)
      let h = t - Poise.thud(i)
      var y = max(rest, Poise.hangs[i] - Poise.gravity * fall * fall)
      if h > 0 { y += 0.065 * Poise.arc(h / 9) + 0.018 * Poise.arc((h - 9) / 5) }
      // A coin settling: the wobble quickens as it dies.
      let ring = h > 0 ? exp(-h * 0.13) * (1 - smooth(h, 18, 30)) : 0
      let sag = 0.05 * sin(t * 0.21 + k) * (1 - smooth(fall, 0, 4))
      let phase = 1.1 * h + 0.03 * h * h + k * 2
      let blown = smooth(t, Poise.go, Poise.go + 9) * (1 - smooth(t, Poise.go + 9, 104))
      let lean = V(cos(phase), 0, sin(phase)) * (0.17 * ring + 0.12 * blown) + g.axis * sag
      let up = normalize(g.up + lean)
      let x = normalize(cross(up, g.near)), z = cross(x, up)
      let r = (0.60 + 0.045 * k) * (1.55 - 0.55 * show)
      let c = V(g.mark.x, 0.014 + y + 0.05 * (ring + blown) - 0.48 * sink * sink, g.mark.z)
      let seam = Poise.hump(t, Poise.drops[i] - 9, Poise.drops[i] - 1, Poise.drops[i], Poise.drops[i] + 8)
      loom.collar(c, x * r, z * r, up, show * (1 - gone), seam: seam)

      if h > 0, h < 50 {
        let power = 0.8 + 0.14 * k
        // Short dents under the rim, then a skirt of dust.
        for j in 0..<9 {
          let a = Float(j) * 0.698 + 0.3 * sin(Float(j) * 5 + k)
          let out = V(cos(a), 0, sin(a))
          let l = 0.16 + 0.20 * Self.hash(Float(j) + k * 9)
          let p0 = g.mark + out * (r - 0.03), p1 = p0 + out * (l * smooth(h, 0, 3)) + cross(out, g.up) * 0.05
          loom.shade([p0, (p0 + p1) * 0.5 + cross(g.up, out) * 0.03, p1],
                     [cross(out, g.up) * 0.034, cross(out, g.up) * 0.026, .zero]) { _ in 0.6 * (1 - smooth(h, 26, 50)) }
        }
        let u = h / 20
        if u < 1 {
          for j in 0..<18 {
            let a = Float(j) * 0.349 + k
            let e = u * (2 - u)
            let size = (0.10 + 0.17 * e) * power
            let p = g.mark + V(cos(a), 0, sin(a)) * (r + 0.05 + 0.42 * e * power) + g.up * (size * 0.45)
            loom.puff(p, g.right, g.vertical, size, 0.26 * smooth(u, 0, 0.12) * (1 - smooth(u, 0.3, 1)), Float(j) * 2.1 + 0.05 * h)
          }
        }
        if h < 13 {
          light.source = C(g.mark + g.up * 0.10, h + 1)
          light.impulse = C(-g.up, 0.16 + 0.05 * k)
        }
      }
    }

    // MARK: Run
    loom.fix(to: nil)
    let pace = min(1, Poise.pace(t))
    let s = f.runner(at: t)
    if t > 66, t < 182 { loom.footprint(g.at(Poise.Step(angle: s.angle, radius: s.radius)), 0.48, 0.34 / (1 + 4 * s.lift)) }
    if t > Poise.go, t < 196 {
      let history = min(t - Poise.go, 9 + 14 * smooth(t, 100, 140))
      wake(
        g, loom, history, hue, deep, 0.96 * (1 - smooth(t, 171, 183)),
        [(0.42, 0.20, 0.20), (0.34, 0.58, 0.16), (0.24, 0.98, 0.10), (-0.40, 0.32, 0.16), (-0.30, 0.78, 0.10)]
      ) { f.runner(at: $0) }
    }
    // Kicked grit at every footfall on the way round.
    for n in 0..<14 {
      let a = Float(n) * 0.898 + 0.1
      guard a < 12.3 else { continue }
      let at = Self.footfall(a)
      let h = t - at
      guard h > 0, h < 18 else { continue }
      let e = Poise.Step(angle: a, radius: f.runner(at: at).radius)
      let u = h / 18
      for j in 0..<3 {
        let q = Float(j)
        let size = 0.09 + (0.13 + 0.03 * q) * u * (2 - u)
        let p = g.at(e) - g.along(a) * (0.12 + (0.32 + 0.1 * q) * u) + g.ray(a) * (0.14 * (q - 1)) + g.up * (size * 0.7 + 0.12 * u)
        loom.puff(p, g.right, g.vertical, size, 0.17 * (1 - smooth(u, 0.15, 1)), q * 3 + Float(n) + 0.05 * h)
      }
    }

    // MARK: Coil
    // The laps wind the air up around the opponent. It stands open, so the
    // face stays clear, and goes on climbing after the runner has stopped.
    loom.fix(to: g.foe)
    let wind = smooth(t, 104, 150)
    let leave = smooth(t, 172, 216)
    if wind > 0, leave < 1 {
      let spin = 0.62 * Poise.laps(t) + 0.05 * max(0, t - Poise.stop)
      for n in 0..<3 {
        let k = Float(n)
        var points = [V](), across = [V]()
        let count = 38
        for i in 0...count {
          let u = Float(i) / Float(count)
          let climb = (0.10 + 1.55 * u) * wind + 0.95 * leave * (0.4 + 0.6 * u)
          let r = 0.98 + 0.26 * u + 0.30 * leave + 0.03 * sin(u * 9 + k * 2)
          let a = spin + k * 2.094 - 3.0 * u
          let ray = g.ray(a)
          points.append(g.foe + ray * r + g.up * climb)
          let w = 0.15 * powf(sin(.pi * min(1, 0.02 + 0.98 * u)), 0.8) * (1 - 0.5 * leave)
          across.append((g.up * 0.82 + ray * 0.57) * w)
        }
        loom.vane(points, across, hue, deep) { u in
          0.85 * wind * (1 - leave) * smooth(u, 0, 0.25) * (1 - smooth(u, 0.75, 1))
        }
      }
      for n in 0..<26 {
        let k = Float(n)
        let life = 40 + 22 * Self.hash(k)
        let h = t - 108 - 62 * Self.hash(k + 31)
        let u = h / life
        guard u > 0, u < 1 else { continue }
        let a = spin * 0.8 + k * 2.4
        let r = 0.86 + 0.44 * Self.hash(k + 4) + 0.35 * leave
        let p = g.foe + g.ray(a) * r + g.up * (0.05 + 1.75 * u * (0.6 + 0.6 * Self.hash(k + 8)))
        let q = simd_quatf(angle: k + 0.21 * h, axis: normalize(V(cos(k), 0.7, sin(k * 2))))
        loom.sliver(p, q, 0.062 * Poise.arc(u), hue, deep, 1)
      }
    }

    // MARK: Brakes
    loom.fix(to: nil)
    let h = t - Poise.stop
    skid(g, loom, f.runner(at: Poise.stop - 9), f.runner(at: Poise.stop), h + 2, 1.35, 4, life: 60)
    loom.fix(to: g.mark)
    // The slipstream does not stop. It overruns the user and rolls away.
    for i in 0..<4 {
      let k = Float(i)
      let u = (h + 3 - 4 * k) / 27
      guard u > 0, u < 1 else { continue }
      let e = u * (2 - u)
      let w = 0.42 + 0.17 * k + 0.44 * e
      let c = g.mark - g.near * (0.18 + 1.35 * e) + g.up * (0.12 + 0.05 * k)
      // A bow wave standing on the turf, open toward where it came from.
      loom.hoop(
        c, g.axis * w, (g.up * 0.86 - g.near * 0.5) * w, 0.036 * (1 - 0.55 * u), smooth(u, 0, 0.12) * (1 - smooth(u, 0.45, 1)),
        segments: 34, from: 0.05, span: .pi - 0.1, hue, deep)
    }
    if h > 0, h < 13 {
      light.source = C(g.mark + g.up * 0.12, h + 1)
      light.impulse = C(normalize(-g.near - g.up * 0.4), 0.26)
    }
    shed(g, loom, g.mark + g.up * 0.18, -g.near * 0.034, h, 14, 2.3, hue, deep, 0.075)

    // Two easy bounces on the toes, light enough to leave only rings.
    for (i, at) in [Float(200), 213].enumerated() {
      let u = (t - at) / 21
      guard u > 0, u < 1 else { continue }
      let r = 0.34 + (0.52 - 0.12 * Float(i)) * u * (2 - u)
      loom.hoop(
        g.mark + g.up * 0.035, g.axis * r, g.near * (r * f.side), 0.020 * (1 - u * 0.6), 0.85 * (1 - u), hue, deep)
    }

    if pace > 0.1 { fronts[0] = C(g.at(s, 0), 0.14 * pace) }
    let gust = smooth(h, 2, 34)
    if gust > 0, gust < 1 { fronts[2] = C(g.mark - g.near * (1.8 * gust) + g.up * 0.2, 0.30 * Poise.arc(gust)) }
    bend(pace > 0.1 ? g.along(s.angle) : -g.near, fronts[0], fronts[1], fronts[2])
    illuminate(light)
    loom.pour(&self)
  }

  // Inverse of the lap clock. It is quadratic up to the brakes.
  private static func footfall(_ a: Float) -> Float {
    let q: Float = 0.86
    let s = a / (4 * .pi)
    let x = s < q ? sqrt(s * q) : 1 - sqrt(max(0, (1 - s) * (1 - q)))
    return Poise.go + (Poise.stop - Poise.go) * x
  }
}
