import simd

// Charge. The user scuffs up static until the lawn stands on end, winds a
// copper coil out of the turf, and draws three loads of current through it
// into a ball held in a brass hoop overhead. Then it takes the ball in.
//
// The move acts on the user and never touches the HP clock. Cues are authored
// on one span and stretched to whatever length the announcement is given, so
// the first and last frames are always the neutral stance.
private struct Dynamo {
  static let span: Float = 248
  // Current sets out through the soil, then strikes the hoop.
  static let feeds: [Float] = [88, 114, 140]
  static let lag: Float = 18
  static let drop: Float = 193
  static let land: Float = 206
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * Self.span / max(1, beat.statusDuration) }

  func env(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  func arc(_ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  func jolt(_ i: Int) -> Float {
    let s = Self.feeds[i] + Self.lag
    return env(s, s + 3, s + 4, s + 17)
  }
  var jolts: Float { jolt(0) + jolt(1) + jolt(2) }
  // Three clear steps, each held until the next one arrives.
  var load: Float {
    var sum: Float = 0
    for i in 0..<3 { sum += smooth(t, Self.feeds[i] + Self.lag, Self.feeds[i] + Self.lag + 7) }
    return sum / 3
  }
  var fall: Float {
    let u = min(1, max(0, (t - Self.drop) / (Self.land - Self.drop)))
    return u * u
  }
  var roar: Float { env(158, 164, Self.drop, Self.drop + 7) }

  var pose: Pose {
    let scuff = env(5, 13, 42, 54)
    let step = sin((t - 5) * 0.52)
    let brace = env(48, 74, 190, 200)
    let look = env(84, 100, 186, 197)
    let rise = env(150, 166, 188, 198)
    let gulp = env(198, 205, 209, 217)
    let hop = arc(212, 227)
    let thud = env(224, 228, 229, 241)
    let shake = env(224, 229, 232, 245)
    let buzz = sin(t * 2.1) * (0.35 * jolts + 0.65 * roar)
    var p = Pose(position: .zero, yaw: 0)
    p.position.x = 0.050 * step * scuff + 0.005 * buzz
    p.position.y = -0.035 * scuff - 0.030 * brace + 0.05 * rise - 0.03 * gulp
    p.yaw = 0.14 * step * scuff + 0.13 * sin((t - 224) * 0.95) * shake
    p.tilt = 0.12 * scuff + 0.05 * brace - 0.09 * look - 0.09 * rise + 0.045 * jolts
    p.tilt += 0.14 * gulp - 0.07 * hop + 0.06 * thud
    p.action.x = 0.10 * scuff + 0.08 * brace + 0.10 * jolts + 0.24 * gulp - 0.07 * hop + 0.15 * thud
    p.action.y = 0.25 * look + 0.60 * rise + 0.55 * hop
    p.action.z = 0.045 * step * scuff + 0.006 * buzz
    // Pitch and roll turn about the soles. Lift the root by what the leading
    // edge of the footprint would otherwise sink.
    let pitch = sin(p.tilt)
    p.lift = max(0.30 * pitch, -0.36 * pitch) + 0.40 * abs(sin(p.action.z))
    p.lift += 0.045 * max(0, sin((t - 5) * 1.04)) * scuff + 0.25 * hop
    p.flash = 0.015 * jolts + 0.16 * env(203, 207, 209, 232)
    return p
  }
}

extension BattleBeat {
  func poseStatic(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard move.rawValue == "charge" else { return false }
    guard casting, !missed else { return true }
    let motion = Dynamo(self).pose
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.yaw += motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action
    p.flash += motion.flash
    return true
  }
}

private func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }
private func scatter(_ x: Float) -> Float {
  let s = sin(x * 12.9898 + 4.1) * 43758.547
  return s - floor(s)
}

// The ink pass tests scene depth without writing it. Pieces are gathered here
// and handed over back to front.
private final class Workbench {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  // Glow uses the flat middle of the trail brush: smooth, purely additive.
  enum Skin { case solid, glass, glow }
  static let glowBrush = C(0.5, -0.1, 1, 0)
  static let ice = V(0.30, 0.62, 1)
  static let violet = V(0.36, 0.24, 1)
  let mark, eye, wide, deep: V
  let up = V(0, 1, 0)
  let sun = simd_normalize(V(-0.42, 0.86, 0.36))
  private var corners = [BattleInk.Vertex]()
  // Depth in the high half, corner index in the low half.
  private var order = [UInt64]()

  init(_ beat: BattleBeat, _ motion: Pose, _ root: V, _ target: V, _ view: V, _ axis: V) {
    let flank = cross(up, axis)
    var foot = root - axis * motion.position.y - flank * motion.position.x
    foot.y = 0.012
    mark = foot
    // The ray is given from the opponent. Rebuild a viewpoint good enough to
    // sort, cull and face ribbons by.
    eye = target + view * (4.6 + 1.2 * beat.side)
    let a: Float = 0.24 * beat.side
    wide = V(cos(a), 0, -sin(a))
    deep = V(sin(a), 0, cos(a))
    corners.reserveCapacity(24000)
  }

  func out(_ a: Float) -> V { wide * cos(a) + deep * sin(a) }
  func around(_ a: Float, _ r: Float, _ y: Float) -> V { mark + out(a) * r + up * y }

  func add(_ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex, _ bias: Float = 0) {
    let far = max(0, length(eye - (a.position + b.position + c.position) / 3) + bias)
    order.append(UInt64(UInt32(min(far, 400) * 1_000_000)) << 32 | UInt64(corners.count))
    corners.append(a)
    corners.append(b)
    corners.append(c)
  }

  func pour(_ ink: inout BattleInk) {
    order.sort()
    ink.vertices.reserveCapacity(ink.vertices.count + corners.count)
    for piece in order.reversed() {
      let i = Int(piece & 0xffff_ffff)
      ink.vertices.append(contentsOf: corners[i..<i + 3])
    }
    order.removeAll(keepingCapacity: true)
    corners.removeAll(keepingCapacity: true)
  }

  // A parametric patch with smooth normals. `solid` drops the far skin.
  func patch(
    _ nu: Int, _ nv: Int, loop: Bool = false, skin: Skin = .solid, bias: Float = 0,
    _ place: (Float, Float) -> V, _ paint: (V, V, Float, Float) -> C
  ) {
    let row = nu + 1
    var points = [V]()
    points.reserveCapacity(row * (nv + 1))
    for j in 0...nv {
      for i in 0...nu {
        points.append(place(loop && i == nu ? 0 : Float(i) / Float(nu), Float(j) / Float(nv)))
      }
    }
    var skinned = [BattleInk.Vertex]()
    skinned.reserveCapacity(points.count)
    for j in 0...nv {
      for i in 0...nu {
        let p = points[j * row + i]
        var n = up
        if skin != .glow {
          let west = i > 0 ? i - 1 : loop ? nu - 1 : 0
          let east = i < nu ? i + 1 : loop ? 1 : nu
          let du = points[j * row + east] - points[j * row + west]
          let dv = points[min(nv, j + 1) * row + i] - points[max(0, j - 1) * row + i]
          n = cross(du, dv)
          let size = length(n)
          if size > 1e-9 {
            n /= size
          } else {
            // A pole. Continue the way the neighbouring rings are heading.
            let inner = points[(j == 0 ? min(nv, 2) : max(0, j - 2)) * row + i]
            n = length_squared(p - inner) > 1e-12 ? normalize(p - inner) : up
          }
          if skin == .glass, dot(n, eye - p) < 0 { n = -n }
        }
        skinned.append(
          .init(
            position: p, color: paint(p, n, Float(i) / Float(nu), Float(j) / Float(nv)),
            brush: skin == .glow ? Self.glowBrush : .zero))
      }
    }
    for j in 0..<nv {
      for i in 0..<nu {
        let a = skinned[j * row + i]
        let b = skinned[j * row + i + 1]
        let c = skinned[(j + 1) * row + i + 1]
        let d = skinned[(j + 1) * row + i]
        for (x, y, z) in [(a, b, c), (a, c, d)] {
          if max(x.color.w, y.color.w, z.color.w) < 0.003 { continue }
          let face = cross(y.position - x.position, z.position - x.position)
          guard length_squared(face) > 1e-15 else { continue }
          if skin == .solid, dot(face, eye - x.position) <= 0 { continue }
          add(x, y, z, bias)
        }
      }
    }
  }

  // Polished metal in a clearing: umber ground below, a bright band of open
  // sky over the treeline, then the dark canopy straight above.
  // `arc` is how strongly the discharge is mirrored in it.
  func metal(_ p: V, _ n: V, _ dark: V, _ body: V, _ lit: V, _ arc: Float) -> C {
    let view = normalize(eye - p)
    let ray = n * (2 * dot(n, view)) - view
    var c = mix(dark, body, smooth(ray.y, -0.25, 0.28))
    c = mix(c, lit, 0.90 * smooth(ray.y, 0.24, 0.50) * (1 - smooth(ray.y, 0.58, 0.88)))
    c = mix(c, mix(dark, body, 0.42), smooth(ray.y, 0.70, 0.99))
    c += body * (0.30 * smooth(-ray.y, 0.30, 0.8))
    c += V(0.80, 0.66, 0.50) * smooth(dot(ray, sun), 0.955, 0.992)
    let edge = powf(1 - min(1, max(0, dot(n, view))), 2)
    c += V(0.16, 0.38, 0.95) * (arc * (0.05 + 0.75 * edge))
    return C(simd_min(c, V(repeating: 1)), 1)
  }

  // A soft round light facing the viewer.
  func halo(_ center: V, _ size: Float, _ hue: V, _ power: Float, sides: Int = 24, bias: Float = 0) {
    guard power > 0.004, size > 0.002 else { return }
    let view = normalize(eye - center)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    patch(
      sides, 4, loop: true, skin: .glow, bias: bias,
      { u, v in
        let a = u * 2 * .pi
        return center + (x * cos(a) + y * sin(a)) * (size * v)
      },
      { _, _, _, v in
        let k = (1 - v) * (1 - v)
        return C(hue, power * k)
      })
  }

  // A camera-facing ribbon whose light dies at both edges.
  func ribbon(
    _ path: [V], skin: Skin, bias: Float = 0, _ width: (Float) -> Float, _ paint: (Float) -> C
  ) {
    guard path.count > 1 else { return }
    let last = path.count - 1
    let brush = skin == .glow ? Self.glowBrush : C.zero
    var prior = [BattleInk.Vertex]()
    for i in path.indices {
      let f = Float(i) / Float(last)
      let run = path[min(last, i + 1)] - path[max(0, i - 1)]
      var edge = cross(run, eye - path[i])
      edge = length_squared(edge) > 1e-12 ? normalize(edge) * width(f) : .zero
      let c = paint(f)
      let rim = skin == .glow ? C(c.x, c.y, c.z, 0) : c
      let now = [
        BattleInk.Vertex(position: path[i] - edge, color: rim, brush: brush),
        BattleInk.Vertex(position: path[i], color: c, brush: brush),
        BattleInk.Vertex(position: path[i] + edge, color: rim, brush: brush),
      ]
      if i > 0, max(c.w, prior[1].color.w) > 0.004 {
        if skin == .glow {
          for k in 0..<2 {
            add(prior[k], prior[k + 1], now[k + 1], bias)
            add(prior[k], now[k + 1], now[k], bias)
          }
        } else {
          add(prior[0], prior[2], now[2], bias)
          add(prior[0], now[2], now[0], bias)
        }
      }
      prior = now
    }
  }

  // The jagged line a discharge takes: three octaves of kinks that vanish at
  // the two electrodes.
  func strike(_ a: V, _ b: V, _ seed: Float, amp: Float, bow: V = .zero, steps: Int = 14) -> [V] {
    let run = b - a
    let along = length_squared(run) > 1e-10 ? normalize(run) : up
    let x = normalize(cross(along, abs(along.y) > 0.9 ? wide : up))
    let y = cross(along, x)
    func kink(_ f: Float, _ knots: Float, _ salt: Float) -> Float {
      let k = f * knots
      let i = floor(k)
      let l = scatter(seed * 3.7 + salt + i)
      let r = scatter(seed * 3.7 + salt + i + 1)
      return (l + (r - l) * (k - i)) * 2 - 1
    }
    return (0...steps).map { i in
      let f = Float(i) / Float(steps)
      let hold = min(1, 5 * f * (1 - f))
      let u = kink(f, 3, 11) + 0.62 * kink(f, 7, 37) + 0.34 * kink(f, 14, 71)
      let w = kink(f, 3, 131) + 0.62 * kink(f, 7, 173) + 0.34 * kink(f, 14, 211)
      return a + run * f + (x * u + y * w) * (amp * hold) + bow * (4 * f * (1 - f))
    }
  }

  // A discharge: broad violet air, blue sheath, thin pale channel. `knot`
  // is where the bright climbing node sits, off the line when negative.
  func bolt(_ path: [V], _ size: Float, _ power: Float, knot: Float = -9, taper: Bool = false) {
    guard power > 0.01 else { return }
    func swell(_ f: Float) -> Float {
      let d = (f - knot) / 0.11
      return (1 + 0.9 * exp(-d * d)) * (taper ? 1 - 0.9 * f : 1)
    }
    // Light never stops at a square end.
    func ends(_ f: Float) -> Float { min(1, 0.15 + 9 * f) * min(1, 0.1 + 9 * (1 - f)) }
    ribbon(path, skin: .glow, bias: 0.02, { 6.2 * size * (0.8 + 0.2 * swell($0)) }) { f in
      C(Self.violet, 0.62 * power * ends(f) * (taper ? 1 - f : 1))
    }
    ribbon(path, skin: .glow, bias: 0.01, { 2.7 * size * swell($0) }) { f in
      C(Self.ice, 1.7 * power * ends(f) * (taper ? 1 - 0.7 * f : 1))
    }
    ribbon(path, skin: .solid, { 0.72 * size * swell($0) }) { f in
      C(mix(V(0.66, 0.86, 1), V(repeating: 1), 0.5 * swell(f) - 0.3), min(1, 1.35 * power))
    }
  }
}

extension BattleInk {
  mutating func drawStatic(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard beat.move.rawValue == "charge" else { return false }
    let m = Dynamo(beat)
    guard !beat.missed, m.t > 4, m.t < 246 else { return true }
    let w = Workbench(beat, m.pose, root, target, view, axis)
    let t = m.t
    let up = w.up
    let chest = root + up * 0.58
    let hoop = Hoop(m, w)
    let ball = mix(hoop.center, chest, smooth(m.fall, 0.1, 1))
    // Down in the grass behind the body by the time it lands, so skin catches
    // a rim of light and never a white disc.
    var lamp = ball - w.deep * (0.45 * smooth(t, Dynamo.drop + 4, Dynamo.land - 2))
    lamp.y += (0.05 - lamp.y) * smooth(t, Dynamo.land - 5, Dynamo.land - 1)

    // Light on the bodies and the grass. With no direction the pressure ring
    // stays off. The hot spot sits inside the ball, then inside the chest.
    let taken = m.env(Dynamo.land - 3, Dynamo.land + 1, Dynamo.land + 3, 234)
    if m.load > 0.01 || taken > 0 {
      let held = m.load * (1 - smooth(t, 200, 206))
      illuminate(
        Impact(
          // Energy also sets the size of the lens ripple. Keep that ripple
          // well inside the ball, where it only stirs the filaments.
          source: C(lamp, 1.05),
          impulse: C(0, 0, 0, 0.30 * held + 0.16 * m.jolts * held + 0.34 * taken),
          tint: C(0.34, 0.62, 1, 1)))
    }
    // The lawn strains inward with each load and is thrown flat at the end.
    let wave = min(1, max(0, (t - Dynamo.land) / 26))
    let draw = m.env(12, 60, 188, 200)
    bend(
      -axis, C(w.mark + up * 0.1, 0.22 * draw + 0.25 * m.jolts),
      C(w.mark + axis * (0.4 + 1.6 * wave) + up * 0.1, 0.60 * 4 * wave * (1 - wave) * (1 - wave)))

    scuffs(m, w)
    dusk(w, 0.38 * m.env(34, 92, 200, 236))
    w.pour(&self)
    roots(m, w)
    w.pour(&self)
    coil(m, w)
    hoop.draw(m, w)
    globe(m, w, ball, hoop)
    columns(m, w, hoop)
    lint(m, w)
    aftershock(m, w, chest)
    w.pour(&self)
    return true
  }

  // Tints everything beyond it exactly once: an upright pane in front of the
  // user that turns forward along the ground under the lens.
  private func dusk(_ w: Workbench, _ alpha: Float) {
    guard alpha > 0.003 else { return }
    let near: Float = 2.6
    let sill: Float = 0.15
    func v(_ x: Float, _ y: Float, _ z: Float) -> Vertex {
      Vertex(position: w.mark + w.wide * x + w.up * y + w.deep * z, color: C(0.014, 0.028, 0.105, alpha))
    }
    for i in 0..<8 {
      let a = -16 + Float(i) * 4
      let b = a + 4
      w.add(v(a, sill, near), v(b, sill, near), v(b, 14, near))
      w.add(v(a, sill, near), v(b, 14, near), v(a, 14, near))
      w.add(v(a, sill, near), v(b, sill, near), v(b, sill, 14))
      w.add(v(a, sill, near), v(b, sill, 14), v(a, sill, 14))
    }
  }

  // MARK: Ground

  // Branching current in the soil. It lights at the twigs and runs inward,
  // so the eye is led to the user and never away.
  private func roots(_ m: Dynamo, _ w: Workbench) {
    for (n, feed) in Dynamo.feeds.enumerated() {
      let u = (m.t - feed) / Dynamo.lag
      let ember = 1 - smooth(m.t, feed + Dynamo.lag + 2, feed + Dynamo.lag + 30)
      guard u > 0, ember > 0.01 else { continue }
      let count = 4 + n
      for i in 0..<count {
        let k = Float(i) + Float(n) * 10
        let heading = (Float(i) + 0.35 * scatter(k)) * 2 * .pi / Float(count) + Float(n) * 0.6
        limb(w, terminal(w, heading), heading, 1.25 + 0.30 * scatter(k + 2), 0, k, 0, u, ember)
      }
    }
  }

  private func limb(
    _ w: Workbench, _ from: V, _ heading: Float, _ reach: Float, _ start: Float, _ seed: Float,
    _ depth: Int, _ u: Float, _ ember: Float
  ) {
    let steps = depth == 0 ? 12 : 7
    var path = [V]()
    var p = from
    var turn = heading
    var twigs = [(V, Float, Float)]()
    for i in 0...steps {
      path.append(p)
      let f = Float(i) / Float(steps)
      if depth < 2, i > 1, i < steps, (i + depth) % (depth == 0 ? 3 : 4) == 0 {
        let way: Float = (i / 3) % 2 == 0 ? 1 : -1
        twigs.append((p, turn + way * (0.55 + 0.35 * scatter(seed + f * 9)), f))
      }
      turn = heading + 1.0 * (scatter(seed * 5.3 + Float(i)) - 0.5)
      p += w.out(turn) * (reach / Float(steps))
      p.y = max(0.14, p.y - 0.05) + 0.02 * scatter(seed + Float(i) * 2)
    }
    // Distance to the coil, in reaches of the main limb. The front travels
    // from two at the finest twig to zero at the copper.
    let front = 1.75 * (1 - u)
    let share = reach / 1.3
    let thin: Float = depth == 0 ? 1 : depth == 1 ? 0.66 : 0.42
    func glow(_ f: Float) -> Float {
      let d = start + f * share - front
      guard d > 0 else { return 0 }
      return (0.42 + 1.1 * exp(-d * 4.5)) * ember * (1 - smooth(f, 0.75, 1))
    }
    func width(_ f: Float) -> Float { thin * (1 - 0.72 * f) }
    if depth < 2 {
      w.ribbon(path, skin: .glow, bias: 0.02, { 0.115 * width($0) }) { C(Workbench.violet, 1.0 * glow($0)) }
    }
    w.ribbon(path, skin: .glow, bias: 0.01, { 0.048 * width($0) }) { C(Workbench.ice, 2.2 * glow($0)) }
    w.ribbon(path, skin: .solid, { 0.0125 * width($0) }) { C(0.80, 0.94, 1, min(1, 1.2 * glow($0))) }
    for (i, twig) in twigs.enumerated() {
      limb(w, twig.0, twig.1, reach * 0.50, start + twig.2 * share, seed * 1.7 + Float(i) + 3, depth + 1, u, ember)
    }
  }

  // Every shuffle of the feet snaps against the grass, a little louder each
  // time, until the coil takes over.
  private func scuffs(_ m: Dynamo, _ w: Workbench) {
    for i in 0..<7 {
      let k = Float(i)
      let start = 9 + 6.04 * k
      let u = (m.t - start) / 9
      guard u > 0, u < 1 else { continue }
      let way: Float = i % 2 == 0 ? 1 : -1
      let loud = 0.55 + 0.45 * k / 6
      let foot = w.mark + w.wide * (0.17 * way) + w.deep * 0.12 + w.up * 0.10
      for j in 0..<4 {
        let q = Float(j)
        let s = scatter(k * 5 + q)
        let a = (way > 0 ? 0 : .pi) + (q - 1.5) * 0.62 + 0.3 * s - 0.4 * way
        let tip = foot + w.out(a) * ((0.44 + 0.34 * s) * loud) + w.up * (0.03 + 0.24 * scatter(s * 7))
        let beat = floor(m.t / 3)
        w.bolt(
          w.strike(foot, tip, beat + k * 9 + q * 3, amp: 0.045, bow: w.up * 0.07, steps: 8),
          0.0145 * loud, 1.5 * (1 - u) * smooth(u, 0, 0.12), taper: true)
      }
      w.halo(foot, 0.24 * loud, Workbench.ice, 0.9 * (1 - u) * smooth(u, 0, 0.15), sides: 14)
    }
  }

  // MARK: Copper

  private static let turns: Float = 3.5
  private func winding(_ w: Workbench, _ s: Float, _ height: Float) -> V {
    let a = s * Self.turns * 2 * .pi + 0.4
    return w.around(a, 0.66 + 0.46 * s, height + 0.13 * s)
  }

  // Where the outermost turn passes a given bearing.
  private func terminal(_ w: Workbench, _ angle: Float) -> V {
    let turn = ((angle - 0.4) / (2 * .pi)).truncatingRemainder(dividingBy: 1)
    let whole = Self.turns - 1
    var a = (turn < 0 ? turn + 1 : turn) + floor(whole)
    if a < whole { a += 1 }
    return winding(w, a / Self.turns, 0.20)
  }

  // A shallow dish of round copper bar. It feeds out of the turf from the
  // inside turn, and at the end the same bar runs back into the ground.
  private func coil(_ m: Dynamo, _ w: Workbench) {
    let t = m.t
    let head = smooth(t, 30, 82)
    let tail = smooth(t, 211, 236)
    guard head - tail > 0.01, head > 0 else { return }
    let squash = m.env(Dynamo.land - 1, Dynamo.land + 2, Dynamo.land + 3, 218)
    let height = 0.03 + 0.15 * smooth(t, 44, 84) - 0.07 * squash - 0.09 * smooth(t, 214, 236)
    let steps = max(6, Int(150 * (head - tail)))
    let hot = 0.35 * m.load * (1 - smooth(t, 206, 226)) + 0.75 * m.jolts
    let run = t * 0.045
    w.patch(
      7, steps, loop: true,
      { u, v in
        let s = tail + (head - tail) * v
        let c = winding(w, s, height)
        let along = normalize(winding(w, s + 0.002, height) - winding(w, s - 0.002, height))
        let side = normalize(cross(w.up, along))
        let over = cross(along, side)
        let a = u * 2 * .pi
        let end = min(s - tail, head - s) * 60
        let r = 0.037 * sqrt(min(1, max(0, end)))
        return c + (side * cos(a) + over * sin(a)) * r
      },
      { p, n, _, v in
        let s = tail + (head - tail) * v
        // Bright bands of current chase inward along the bar.
        let k = s * Self.turns + run
        let band = powf(0.5 + 0.5 * cos(2 * .pi * k), 6)
        return w.metal(
          p, n, V(0.13, 0.018, 0.006), V(0.66, 0.155, 0.035), V(1, 0.60, 0.33), hot * (0.35 + 0.95 * band))
      })
    if hot > 0.02 {
      let lit = (0...90).map { winding(w, tail + (head - tail) * Float($0) / 90, height + 0.02) }
      w.ribbon(lit, skin: .glow, bias: 0.05, { _ in 0.11 }) { f in
        let band = powf(0.5 + 0.5 * cos(2 * .pi * (f * Self.turns + run)), 4)
        return C(Workbench.ice, hot * (0.20 + 0.75 * band))
      }
    }
    // The live end spits while the bar is moving.
    for (s, power) in [(head, m.env(30, 36, 76, 84)), (tail, m.env(211, 215, 230, 237))] where power > 0.02 {
      let tip = winding(w, s, height)
      w.halo(tip, 0.17, V(1, 0.62, 0.30), 1.2 * power, sides: 14, bias: -0.05)
      for i in 0..<4 {
        let beat = floor(t / 4)
        let k = scatter(beat * 3 + Float(i))
        let end = tip + w.out(k * 6.28) * (0.10 + 0.16 * k) + w.up * (0.05 + 0.22 * scatter(k * 9))
        w.bolt(w.strike(tip, end, beat + Float(i) * 7, amp: 0.025, steps: 6), 0.007, 0.9 * power, taper: true)
      }
    }
  }

  // The hoop lifts off the coil, closes over the head, and at the end drops
  // round the user like a quoit.
  private struct Hoop {
    let center: V
    let radius, bar, lift: Float
    let x, z, up: V

    init(_ m: Dynamo, _ w: Workbench) {
      let t = m.t
      lift = smooth(t, 60, 92)
      let grown = smooth(t, 54, 70)
      let wind = m.env(184, 192, 192, 197)
      let settle = exp(-max(0, t - 90) * 0.09) * sin(max(0, t - 90) * 0.33)
      var y: Float = 0.17 + 2.03 * lift + 0.05 * settle + 0.012 * sin(t * 0.10) * lift + 0.09 * wind
      y += (0.17 - y) * m.fall
      let bounce = m.arc(Dynamo.land, Dynamo.land + 9)
      y += 0.10 * bounce
      center = w.mark + w.up * y
      radius = 0.92 - 0.37 * lift + 0.33 * m.fall - 0.03 * wind
      bar = 0.062 * grown * (1 - smooth(t, Dynamo.land + 3, Dynamo.land + 15))
      // A slow gyroscopic nod keeps the ellipse alive.
      let nod = (0.055 * sin(t * 0.075) + 0.10 * settle) * lift * (1 - m.fall)
      up = normalize(w.up + w.wide * nod + w.deep * (0.10 * lift * (1 - m.fall)))
      x = normalize(cross(up, w.deep))
      z = cross(x, up)
    }

    func rim(_ a: Float) -> V { x * cos(a) + z * sin(a) }

    func draw(_ m: Dynamo, _ w: Workbench) {
      guard bar > 0.002 else { return }
      let hot = 0.40 * m.load + 0.8 * m.jolts + 0.25 * m.roar
      // Three bound collars. Each takes on light with its own load.
      let collar: (Float) -> Float = { a in
        powf(max(0, 0.5 + 0.5 * cos(3 * a)), 24)
      }
      w.patch(
        9, 96, loop: true,
        { u, v in
          let a = v * 2 * .pi
          let b = u * 2 * .pi
          let wound = 1 + 0.42 * collar(a) * (1 + 0.14 * cos(a * 48))
          let r = rim(a)
          return center + r * radius + (r * cos(b) + up * sin(b)) * (bar * wound)
        },
        { p, n, _, v in
          let a = v * 2 * .pi
          let k = collar(a)
          let which = min(2, Int((v * 3).rounded()) % 3)
          let lit = smooth(m.t, Dynamo.feeds[which] + Dynamo.lag, Dynamo.feeds[which] + Dynamo.lag + 8)
          let brass = w.metal(p, n, V(0.15, 0.060, 0.008), V(0.66, 0.36, 0.055), V(1, 0.84, 0.44), hot)
          let wire = w.metal(p, n, V(0.10, 0.012, 0.006), V(0.48, 0.085, 0.020), V(1, 0.52, 0.28), hot + 0.7 * lit)
          let c = mix(V(brass.x, brass.y, brass.z), V(wire.x, wire.y, wire.z), smooth(k, 0.1, 0.5))
          return C(c, 1)
        })
      if hot > 0.02 {
        let ring = (0...60).map { center + rim(Float($0) / 60 * 2 * .pi) * radius }
        w.ribbon(ring, skin: .glow, bias: 0.04, { _ in 0.17 }) { _ in C(Workbench.violet, 0.75 * hot) }
      }
    }
  }

  // MARK: Discharge

  // Stored charge, held off the brass by its own arcs. One size per load.
  private func globe(_ m: Dynamo, _ w: Workbench, _ center: V, _ hoop: Hoop) {
    let gone = 1 - smooth(m.t, Dynamo.land - 3, Dynamo.land + 2)
    let r = (0.33 * m.load + 0.035 * m.jolts) * (1 - 0.45 * m.fall) * gone
    guard r > 0.006 else { return }
    let t = m.t
    let q = simd_quatf(angle: 0.05 * t, axis: normalize(V(0.3, 1, 0.2)))
    w.halo(center, r * 2.5, Workbench.violet, 1.0, sides: 32, bias: 0.3)
    w.halo(center, r * 1.7, Workbench.ice, 1.1, sides: 32, bias: 0.2)
    w.patch(
      32, 18, loop: true,
      { u, v in
        let a = u * 2 * .pi
        let b = v * .pi
        let n = V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
        let s = q.act(n) * 3.1
        let wobble = 0.045 * sin(s.x * 2 + t * 0.21) * sin(s.y * 2.3 - t * 0.17) * (1 + 1.5 * m.jolts)
        return center + n * (r * (1 + wobble))
      },
      { p, n, _, _ in
        // Fine filaments crawl over a deep blue body.
        let s = q.act(n) * 4.2
        let warp = V(
          sin(s.y * 1.7 + t * 0.09), sin(s.z * 1.9 - t * 0.07), sin(s.x * 1.8 + t * 0.08))
        let g = s + warp * 0.9
        let vein = 1 - abs(sin(g.x * 1.3 + g.y) * cos(g.z * 1.2 - g.y * 0.6))
        let mu = max(0, dot(n, normalize(w.eye - p)))
        var c = mix(V(0.20, 0.16, 0.86), V(0.16, 0.50, 1), smooth(mu, 0.15, 0.85))
        c = mix(c, V(0.86, 0.97, 1), smooth(vein, 0.72, 0.98) * (0.45 + 0.55 * mu))
        c = mix(c, V(0.62, 0.72, 1), 0.8 * powf(1 - mu, 3))
        return C(c, 1)
      })
    guard m.fall < 0.9 else { return }
    for i in 0..<6 {
      let k = Float(i)
      let beat = floor((t + k * 1.7) / 5)
      let a = k * 1.047 + 0.4 * sin(t * 0.045 + k * 2)
      let from = center + hoop.rim(a) * (r * 0.92)
      let to = hoop.center + hoop.rim(a + 0.15) * (hoop.radius - 0.04)
      w.bolt(
        w.strike(from, to, beat * 7 + k, amp: 0.030, steps: 7), 0.0085,
        (0.35 + 0.65 * scatter(beat + k * 3)) * smooth(m.load, 0.05, 0.3))
    }
  }

  // Standing discharges climb from the outer turn of the coil to the hoop.
  // They keep to the sides and back of the user, clear of its face.
  private static let posts: [(angle: Float, load: Int)] = [
    (3.42, 0), (5.98, 0), (4.62, 1), (2.90, 1), (0.22, 2), (4.02, 2), (5.30, 2),
  ]
  private func columns(_ m: Dynamo, _ w: Workbench, _ hoop: Hoop) {
    let t = m.t
    let cut = 1 - smooth(t, Dynamo.drop, Dynamo.drop + 6)
    guard cut > 0.01, hoop.lift > 0.5 else { return }
    for (i, post) in Self.posts.enumerated() {
      let k = Float(i)
      let struck = Dynamo.feeds[post.load] + Dynamo.lag
      guard t > struck else { continue }
      // Grow up to the hoop in four ticks, blaze, then burn steadily.
      let grow = min(1, (t - struck) / 4)
      let blaze = 1 - smooth(t, struck + 3, struck + 20)
      let beat = floor((t + k * 1.9) / 6)
      let flicker = 0.82 + 0.18 * sin(t * 0.9 + k * 2.1)
      let power = cut * flicker * (0.50 + 0.55 * blaze + 0.45 * m.roar)
      let a = post.angle + 0.10 * sin(t * 0.04 + k * 1.7)
      let foot = terminal(w, a)
      let head = hoop.center + hoop.rim(a) * (hoop.radius + hoop.bar * 0.7)
      let bow = w.out(a) * (0.26 + 0.05 * sin(t * 0.07 + k))
      let path = w.strike(foot, head, beat * 5 + k * 13, amp: 0.075, bow: bow, steps: 20)
      let climb = ((t - struck) / 21 + k * 0.29).truncatingRemainder(dividingBy: 1)
      let size = 0.0155 + 0.008 * blaze + 0.004 * m.roar
      let reach = max(2, Int(Float(path.count) * grow))
      w.bolt(Array(path.prefix(reach)), size, power, knot: grow < 1 ? 0.5 : climb * 1.3 - 0.15, taper: grow < 1)
      guard grow == 1 else { continue }
      w.halo(foot, 0.20, Workbench.ice, 1.0 * power, sides: 12, bias: -0.03)
      w.halo(head, 0.17, Workbench.ice, 1.0 * power, sides: 12, bias: -0.03)
      // Side branches reach out and fail.
      for j in 0..<3 {
        let s = scatter(beat * 11 + k * 3 + Float(j) * 7)
        let at = path[4 + min(12, Int(s * 13))]
        let away = w.out(a + (s - 0.5) * 2.6) * (0.20 + 0.26 * s) + w.up * (0.30 * scatter(s * 31) - 0.04)
        w.bolt(w.strike(at, at + away, s * 97, amp: 0.045, steps: 7), size * 0.55, 0.75 * power, taper: true)
      }
    }
    // Brush discharge off the brass once it is full.
    let brush = m.roar + 0.5 * m.jolt(1)
    guard brush > 0.02 else { return }
    for i in 0..<11 {
      let k = Float(i)
      let beat = floor((t + k * 2.3) / 6)
      let s = scatter(beat * 13 + k)
      let a = (k + 0.5 * s) * 2 * .pi / 11
      let from = hoop.center + hoop.rim(a) * (hoop.radius + hoop.bar)
      let to = from + hoop.rim(a) * (0.22 + 0.34 * s) + w.up * (0.10 + 0.24 * scatter(s * 17))
      let path = w.strike(from, to, beat * 3 + k * 19, amp: 0.05, steps: 8)
      w.bolt(path, 0.0095, 0.9 * brush, taper: true)
      w.bolt(
        w.strike(path[4], path[4] + (to - from) * 0.45 + hoop.up * (0.16 * (s - 0.3)), s * 41, amp: 0.03, steps: 5),
        0.006, 0.7 * brush, taper: true)
    }
  }

  // MARK: Static cling

  // Clippings and dandelion seeds leave the lawn, hang on the field with one
  // end toward the body, twitch with every load and drift home afterwards.
  private func lint(_ m: Dynamo, _ w: Workbench) {
    let t = m.t
    for i in 0..<38 {
      let k = Float(i)
      let start = 12 + 44 * scatter(k)
      let rise = smooth(t, start, start + 46)
      let blown = max(0, t - Dynamo.land)
      let settle = smooth(blown, 5 + 6 * scatter(k + 4), 28 + 7 * scatter(k + 5))
      let grown = smooth(t, start, start + 10) * (1 - smooth(settle, 0.86, 1))
      guard grown > 0.01 else { continue }
      let a = k * 2.39996 + 0.006 * (t - start) * (1 + scatter(k + 1)) + 0.25 * sin(t * 0.03 + k)
      let front = smooth(sin(a), 0.2, 0.9)
      let push = 0.75 * (1 - exp(-blown * 0.14)) * (0.5 + scatter(k + 2))
      let r = 0.88 + 0.55 * scatter(k + 3) - 0.07 * m.jolts + push
      // Those that pass in front stay low.
      let tall = (0.30 + 1.45 * scatter(k + 6)) * (1 - 0.68 * front)
      let y = 0.07 + tall * rise * (1 - settle) + 0.035 * sin(t * 0.08 + k * 3) * rise + 0.05 * m.jolts * rise
      let p = w.around(a, r, y)
      let heart = w.mark + w.up * 0.7
      var along = normalize(heart - p)
      let loose = max(1 - rise, smooth(blown, 0, 8))
      let spin = t * 0.09 + k * 2
      along = normalize(mix(along, w.out(spin) + w.up * sin(spin * 0.7), 0.75 * loose))
      let shiver = 0.10 * m.jolts * sin(t * 1.9 + k * 5)
      along = normalize(along + w.up * shiver)
      if i % 4 == 0 {
        seed(w, p, normalize(mix(w.up, -along, 0.35)), (0.15 - 0.03 * front) * grown)
      } else {
        clipping(w, p, along, (0.105 + 0.06 * scatter(k + 7)) * grown, k)
      }
    }
  }

  // A cut blade: creased down the middle, curled along its length.
  private func clipping(_ w: Workbench, _ p: V, _ along: V, _ size: Float, _ k: Float) {
    let side = normalize(cross(along, abs(along.y) > 0.9 ? w.wide : w.up))
    let turn = k * 1.7
    let across = side * cos(turn) + cross(along, side) * sin(turn)
    let over = cross(along, across)
    let fresh = V(0.44 + 0.22 * scatter(k), 0.70, 0.14)
    w.patch(
      2, 5, skin: .glass,
      { u, v in
        let s = u * 2 - 1
        let f = v * 2 - 1
        return p + (along * f + across * (s * 0.17 * (1 - f * f * f * f) * (1.1 - 0.4 * v))
          + over * (0.22 * f * f + 0.07 * abs(s))) * size
      },
      { _, n, u, v in
        let key = smooth(abs(dot(n, w.sun)), 0, 0.95)
        let rib = 1 - smooth(abs(u - 0.5), 0, 0.3)
        return C(mix(V(0.09, 0.25, 0.05), fresh, 0.25 + 0.75 * key) + V(0.10, 0.12, 0.05) * rib, 1)
      })
  }

  // One dandelion seed, tuft uppermost.
  private func seed(_ w: Workbench, _ p: V, _ axis: V, _ size: Float) {
    let x = normalize(cross(axis, abs(axis.y) > 0.9 ? w.wide : w.up))
    let z = cross(x, axis)
    let crown = p + axis * (0.42 * size)
    w.ribbon([p - axis * (0.50 * size), p, crown], skin: .solid, { _ in 0.014 * size + 0.0006 }) { _ in
      C(0.80, 0.80, 0.66, 1)
    }
    let husk = (0...4).map { p - axis * ((0.44 + 0.26 * Float($0) / 4) * size) }
    w.ribbon(husk, skin: .solid, bias: -0.002, { 0.055 * size * sin(.pi * (0.12 + 0.8 * $0)) }) { _ in
      C(0.42, 0.25, 0.10, 1)
    }
    for i in 0..<13 {
      let a = Float(i) * 0.4833
      let away = x * cos(a) + z * sin(a)
      let lift: Float = i % 2 == 0 ? 0.42 : 0.24
      let hair = [crown, crown + (away * 0.30 + axis * lift * 0.75) * size, crown + (away * 0.60 + axis * lift) * size]
      w.ribbon(hair, skin: .solid, { (0.026 - 0.012 * $0) * size }) { f in C(0.86, 0.88, 0.84, 0.80 - 0.50 * f) }
    }
  }

  // MARK: Aftermath

  // The ball is in. A low ring of light runs out through the grass, and what
  // will not fit leaks back to earth in ever smaller hops.
  private func aftershock(_ m: Dynamo, _ w: Workbench, _ chest: V) {
    let t = m.t
    let u = (t - Dynamo.land) / 26
    if u > 0, u < 1 {
      let r = 0.70 + 1.75 * (1 - (1 - u) * (1 - u))
      let fade = (1 - u) * (1 - u)
      for (span, hue, power) in [(Float(0.34), Workbench.violet, Float(1.1)), (0.13, Workbench.ice, 2.4)] {
        w.patch(
          60, 4, loop: true, skin: .glow,
          { q, v in
            let a = q * 2 * .pi
            let jag = 0.035 * sin(a * 11 + t * 0.4) + 0.025 * sin(a * 23 - t * 0.7)
            return w.around(a, r + jag + span * (v - 0.5), 0.14 + 0.12 * sin(.pi * v) * (1 - u))
          },
          { _, _, _, v in C(hue, power * fade * sin(.pi * v)) })
      }
      for i in 0..<12 {
        let k = Float(i)
        let beat = floor((t + k) / 4)
        let a = k * 0.5236 + 0.3 * scatter(beat + k)
        let foot = w.around(a, r, 0.16)
        let tip = w.around(a + 0.22 * (scatter(beat * 3 + k) - 0.5), r + 0.10, 0.16 + 0.42 * (1 - u) * scatter(beat + k * 5))
        w.bolt(w.strike(foot, tip, beat + k * 7, amp: 0.04, steps: 6), 0.009, fade * 1.1, taper: true)
      }
    }
    // Leaks: each leaves the body, lands on the lawn and leaves a spark there.
    for i in 0..<9 {
      let k = Float(i)
      let start = 209 + 3.6 * k
      let v = (t - start) / (11 - 0.4 * k)
      guard v > 0, v < 1 else { continue }
      let weak = 1 - 0.075 * k
      let a = [3.3, 6.0, 4.5, 2.8, 0.1, 5.3, 3.8, 6.2, 3.1][i] as Float
      let beat = floor((t + k) / 4)
      let from = w.mark + w.out(a) * 0.30 + w.up * (chest.y * (0.7 + 0.5 * scatter(k)))
      let to = w.around(a + 0.3 * sin(k), 0.78 + 0.34 * scatter(k + 3), 0.13)
      let power = sin(.pi * min(1, v * 1.4 + 0.1)) * weak
      let bow = w.up * (0.24 * weak) + w.out(a) * 0.10
      w.bolt(w.strike(from, to, beat * 3 + k * 5, amp: 0.045, bow: bow, steps: 12), 0.012 * weak, max(0, power))
      w.halo(to, 0.16 * weak, Workbench.ice, max(0, 1.3 * power), sides: 12)
    }
  }
}
