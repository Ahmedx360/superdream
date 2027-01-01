import simd

// Heal Bell and Refresh both act on the user and never touch the HP clock.
// Cues are authored on their own spans and stretched to whatever length the
// announcement is given, so the last frame is always the neutral stance.

// MARK: Heal Bell timing

private struct Carillon {
  static let span: Float = 268
  static let drop: Float = 92
  static let tolls: [Float] = [120, 148, 180]
  static let hop: Float = 219
  static let land: Float = 238
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * Self.span / max(1, beat.statusDuration) }
  init(at t: Float) { self.t = t }

  func env(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  func arc(_ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Rest at every key, so each extreme of the swing hangs for a moment.
  static func keyed(_ t: Float, _ keys: [(Float, Float)]) -> Float {
    guard let first = keys.first, t > first.0 else { return keys.first?.1 ?? 0 }
    for i in 1..<keys.count where t < keys[i].0 {
      let (a, b) = (keys[i - 1], keys[i])
      return a.1 + (b.1 - a.1) * smooth(t, a.0, b.0)
    }
    return keys.last!.1
  }
  // The third pull is the big one. It is also held back the longest.
  var swing: Float {
    Self.keyed(
      t, [(96, 0), (107, -0.27), (120, 0.46), (148, -0.60), (180, 0.86), (205, -0.42), (226, 0.2),
        (244, 0)])
  }
  // The clapper trails the bell, then catches the lip exactly on the toll.
  var tongue: Float {
    Self.keyed(
      t, [(98, 0), (110, -0.21), (120, 0.40), (134, 0.1), (148, -0.40), (164, -0.1), (180, 0.40),
        (194, 0.05), (205, -0.29), (226, 0.12), (244, 0)])
  }
  var weight: Float {
    let h = t - Self.drop
    var dip = h > 0 ? 0.105 * (1 - exp(-h * 0.35) * cos(h * 0.36)) : 0
    for (i, toll) in Self.tolls.enumerated() where t > toll {
      let k = t - toll
      dip += (0.018 + 0.013 * Float(i)) * exp(-k * 0.13) * sin(k * 0.55)
    }
    return dip * (1 - smooth(t, 238, 256))
  }

  var pose: Pose {
    let breathe = env(2, 22, 26, 44)
    let look = env(30, 58, 74, 90)
    let brace = env(98, 109, 111, 121)
    var press: Float = 0
    var open: Float = 0
    for (i, toll) in Self.tolls.enumerated() {
      let k = 0.52 + 0.24 * Float(i)
      press += k * env(toll + 5, toll + 11, toll + 12, toll + 23)
      open += k * env(toll - 9, toll, toll + 4, toll + 14)
    }
    let bask = env(186, 199, 208, 217)
    let coil = env(208, 217, 218, 222)
    let hop = arc(Self.hop, Self.land)
    let thud = env(Self.land - 3, Self.land + 2, Self.land + 3, Self.land + 16)
    let sway = swing * (1 - smooth(t, 206, 226))
    var p = Pose(position: .zero, yaw: 0.10 * look - 0.24 * sway)
    p.position.x = 0.115 * sway
    p.position.y = -0.05 * breathe - 0.06 * brace + 0.045 * open - 0.03 * bask
    p.tilt = 0.12 * breathe - 0.13 * look + 0.10 * brace - 0.115 * open + 0.06 * press - 0.12 * bask
    p.tilt += 0.10 * coil - 0.07 * hop + 0.08 * thud
    p.action.x = 0.13 * breathe + 0.10 * brace + 0.17 * press + 0.16 * coil + 0.19 * thud
    p.action.x -= 0.07 * hop
    p.action.y = 0.24 * look + 0.72 * open + 0.6 * bask + 0.7 * hop
    p.action.z = -0.085 * sway
    // Pitch and roll turn about the soles. Raise the root by the amount the
    // leading edge of the footprint would otherwise sink.
    let pitch = sin(p.tilt)
    p.lift = max(0.30 * pitch, -0.36 * pitch) + 0.40 * abs(sin(p.action.z)) + 0.30 * hop
    p.flash = 0.03 * press + 0.04 * bask
    return p
  }
}

// MARK: Refresh timing

private struct Rinse {
  static let span: Float = 236
  static let burst: Float = 124
  static let shake: ClosedRange<Float> = 162...200
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * Self.span / max(1, beat.statusDuration) }
  init(at t: Float) { self.t = t }

  func env(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  func arc(_ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  static func ooze(_ i: Int) -> Float { 8 + 11 * Float(i) }
  // Three and a half whips of the coat, widest on the second.
  static func whip(_ t: Float) -> Float {
    guard t > shake.lowerBound, t < shake.upperBound else { return 0 }
    let k = t - shake.lowerBound
    return sin(k * 0.58) * smooth(k, 0, 9) * (1 - smooth(k, 21, 38))
  }
  var fill: Float { smooth(t, 44, 92) }
  var wring: Float { env(100, 119, 121, Self.burst + 3) }
  var spin: Float { 0.034 * max(0, t - 40) + 0.00072 * max(0, t - 40) * max(0, t - 40) }

  var pose: Pose {
    // Queasy at first. Every blot that surfaces makes it shudder.
    let sag = env(2, 24, 50, 70)
    var retch: Float = 0
    for i in 0..<3 {
      let a = Self.ooze(i)
      retch += env(a, a + 5, a + 6, a + 13)
    }
    let steep = env(66, 90, 100, 114)
    let coil = env(102, 119, 121, 126)
    let leap = arc(Self.burst - 1, 153)
    let land = env(150, 154, 155, 166)
    let whip = Self.whip(t)
    let braced = env(160, 167, 188, 203)
    let proud = env(202, 212, 219, 234)
    var p = Pose(position: .zero, yaw: 0.10 * sag + 0.05 * sin(t * 0.9) * retch + 0.34 * whip)
    p.position.x = 0.03 * sin(t * 1.1) * retch - 0.05 * whip
    p.position.y = -0.05 * sag + 0.05 * leap - 0.03 * proud
    p.tilt = 0.17 * sag + 0.05 * retch - 0.10 * steep + 0.15 * coil - 0.17 * leap + 0.11 * land
    p.tilt += 0.09 * braced - 0.12 * proud
    p.action.x = 0.12 * sag + 0.07 * retch + 0.24 * coil + 0.20 * land + 0.06 * braced - 0.10 * leap
    p.action.y = 0.35 * steep + 0.95 * leap + 0.55 * proud
    p.action.z = 0.16 * Self.whip(t - 1.7)
    let pitch = sin(p.tilt)
    p.lift = max(0.30 * pitch, -0.36 * pitch) + 0.40 * abs(sin(p.action.z)) + 0.36 * leap
    p.lift += 0.035 * steep * (1 + sin(t * 0.21))
    p.flash = 0.10 * env(Self.burst - 2, Self.burst + 2, Self.burst + 4, 142) + 0.03 * proud
    return p
  }
}

extension BattleBeat {
  func poseClarity(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "heal bell":
      guard casting && !missed else { return true }
      motion = Carillon(self).pose
    case "refresh":
      guard casting && !missed else { return true }
      motion = Rinse(self).pose
    default: return false
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.yaw += motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action
    p.flash += motion.flash
    return true
  }
}

// MARK: Geometry

// The ink pass tests scene depth without writing it. Solid pieces are gathered
// here and handed over back to front, so a bell can hide its own yoke.
private final class Foundry {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  enum Skin { case solid, glass }
  let mark, axis, eye, wide, deep: V
  let up = V(0, 1, 0)
  let sun = simd_normalize(V(-0.42, 0.86, 0.36))
  private var corners = [BattleInk.Vertex]()
  // Depth in the high half, corner index in the low half.
  private var order = [UInt64]()

  init(_ beat: BattleBeat, _ motion: Pose, _ root: V, _ target: V, _ view: V, _ axis: V) {
    self.axis = axis
    let flank = cross(up, axis)
    var foot = root - axis * motion.position.y - flank * motion.position.x
    foot.y = 0.012
    mark = foot
    // The ray is given from the opponent. Rebuild a viewpoint good enough to
    // sort and cull by. No vertex is placed from it.
    eye = target + view * (4.6 + 1.2 * beat.side)
    // Stage directions for the close shot of the user, fixed for the whole
    // move so nothing swims when the lens settles.
    let a: Float = 0.24 * beat.side
    wide = V(cos(a), 0, -sin(a))
    deep = V(sin(a), 0, cos(a))
    corners.reserveCapacity(24000)
  }

  func out(_ a: Float) -> V { wide * cos(a) + deep * sin(a) }

  func add(_ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex, _ bias: Float) {
    order.append(key(a.position + b.position + c.position, bias, corners.count))
    corners.append(a)
    corners.append(b)
    corners.append(c)
  }

  private func key(_ sum: V, _ bias: Float, _ index: Int) -> UInt64 {
    let far = max(0, length(eye - sum / 3) + bias)
    return UInt64(UInt32(min(far, 400) * 1_000_000)) << 32 | UInt64(index)
  }

  // A parametric patch with smooth normals. `solid` drops the far skin,
  // `glass` keeps both and turns each normal to the viewer.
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
        let west = i > 0 ? i - 1 : loop ? nu - 1 : 0
        let east = i < nu ? i + 1 : loop ? 1 : nu
        let du = points[j * row + east] - points[j * row + west]
        let dv = points[min(nv, j + 1) * row + i] - points[max(0, j - 1) * row + i]
        var n = cross(du, dv)
        let size = length(n)
        if size > 1e-9 {
          n /= size
        } else {
          // A pole. Borrow the direction the neighbouring ring faces.
          let inner = points[(j == 0 ? min(nv, 1) : max(0, j - 1)) * row + i]
          let d = j == 0 ? p - points[min(nv, 2) * row + i] : p - inner
          n = length_squared(d) > 1e-12 ? normalize(d) : up
        }
        if skin == .glass, dot(n, eye - p) < 0 { n = -n }
        skinned.append(.init(position: p, color: paint(p, n, Float(i) / Float(nu), Float(j) / Float(nv))))
      }
    }
    var faces = [BattleInk.Vertex]()
    var keys = [UInt64]()
    faces.reserveCapacity(nu * nv * 6)
    keys.reserveCapacity(nu * nv * 2)
    let base = corners.count
    for j in 0..<nv {
      for i in 0..<nu {
        let a = skinned[j * row + i]
        let b = skinned[j * row + i + 1]
        let c = skinned[(j + 1) * row + i + 1]
        let d = skinned[(j + 1) * row + i]
        for (x, y, z) in [(a, b, c), (a, c, d)] {
          let face = cross(y.position - x.position, z.position - x.position)
          guard length_squared(face) > 1e-14 else { continue }
          if skin == .solid, dot(face, eye - x.position) <= 0 { continue }
          keys.append(key(x.position + y.position + z.position, bias, base + faces.count))
          faces.append(x)
          faces.append(y)
          faces.append(z)
        }
      }
    }
    corners.append(contentsOf: faces)
    order.append(contentsOf: keys)
  }

  // A round cord. The frame is carried along the path so it never flips.
  func cord(
    _ path: [V], sides: Int = 7, bias: Float = 0, _ radius: (Float) -> Float,
    _ paint: (V, V, Float) -> C
  ) {
    guard path.count > 2 else { return }
    let last = path.count - 1
    var sideways = [V]()
    var binormal = [V]()
    var prior = abs(normalize(path[1] - path[0] + up * 1e-5).y) > 0.9 ? wide : up
    for i in path.indices {
      var along = path[min(last, i + 1)] - path[max(0, i - 1)]
      along = length_squared(along) > 1e-12 ? normalize(along) : up
      let flat = prior - along * dot(prior, along)
      prior = length_squared(flat) > 1e-8 ? normalize(flat) : normalize(cross(along, deep + wide * 0.1))
      sideways.append(prior)
      binormal.append(cross(along, prior))
    }
    patch(
      sides, last, loop: true, bias: bias,
      { u, v in
        let i = min(last, Int((v * Float(last)).rounded()))
        let a = u * 2 * .pi
        return path[i] + (sideways[i] * cos(a) + binormal[i] * sin(a)) * radius(v)
      }, { p, n, _, v in paint(p, n, v) })
  }

  func ball(
    _ center: V, _ radii: V, _ q: simd_quatf = simd_quatf(angle: 0, axis: V(0, 1, 0)),
    detail: Int = 8, bias: Float = 0, bump: (V) -> Float = { _ in 1 }, _ paint: (V, V) -> C
  ) {
    patch(
      detail, max(4, detail * 2 / 3), loop: true, bias: bias,
      { u, v in
        let a = u * 2 * .pi
        let b = v * .pi
        let n = V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
        return center + q.act(n * radii * bump(n))
      }, { p, n, _, _ in paint(p, n) })
  }

  // Lacquer: a coloured body under a tight window of sky.
  func lacquer(_ p: V, _ n: V, _ hue: V, _ shade: V, _ alpha: Float = 1) -> C {
    let view = normalize(eye - p)
    let key = smooth(dot(n, sun), -0.45, 0.85)
    let rim = powf(1 - max(0, dot(n, view)), 3)
    let hot = smooth(dot(n, normalize(sun + view)), 0.90, 0.985)
    let c = shade + (hue - shade) * key + (hue + V(repeating: 0.25)) * (0.34 * rim) + V(repeating: 0.78 * hot)
    return C(simd_min(c, V(repeating: 1)), alpha)
  }

  // Polished bronze reflects a horizon: lit sky above, dark hills, then the
  // green of the clearing coming back up from below.
  func metal(_ p: V, _ n: V, _ tint: V = V(1, 1, 1), _ glow: Float = 0) -> V {
    let view = normalize(eye - p)
    let ray = n * (2 * dot(n, view)) - view
    let sky = smooth(ray.y, 0.02, 0.62)
    let soil = smooth(-ray.y, 0.04, 0.7)
    let dark = V(0.34, 0.135, 0.026)
    let gold = V(1.0, 0.66, 0.16)
    let cream = V(1, 0.95, 0.66)
    var c = dark + (gold - dark) * smooth(ray.y, -0.04, 0.34)
    c += (cream - c) * (sky * sky * 0.86)
    c += V(0.42, 0.40, 0.07) * (0.62 * soil)
    c += V(repeating: 0.8) * smooth(dot(ray, sun), 0.86, 0.99)
    c += V(1, 0.78, 0.34) * glow
    return simd_min(c * tint, V(repeating: 1))
  }

  func pour(_ ink: inout BattleInk) {
    order.sort()
    ink.vertices.reserveCapacity(ink.vertices.count + corners.count)
    let far = order.reversed()
    for piece in far {
      let i = Int(piece & 0xffff_ffff)
      ink.vertices.append(contentsOf: corners[i..<i + 3])
    }
    order.removeAll(keepingCapacity: true)
    corners.removeAll(keepingCapacity: true)
  }
}

extension BattleInk {
  mutating func drawClarity(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "heal bell":
      let m = Carillon(beat)
      guard !beat.missed, m.t > 8, m.t < 264 else { return true }
      healBell(m, Foundry(beat, m.pose, root, target, view, axis))
    case "refresh":
      let m = Rinse(beat)
      guard !beat.missed, m.t > 6, m.t < 232 else { return true }
      refresh(m, Foundry(beat, m.pose, root, target, view, axis), root)
    default: return false
    }
    return true
  }

  // MARK: Heal Bell

  // Two vines climb out of the turf either side of the user, knot overhead and
  // flower into a bronze bell with three small chimes on each arm: one for
  // every partner in the party. Each toll throws down a ring that knocks the
  // burrs of old ailments loose, and they open into blossom as they fall.
  private mutating func healBell(_ m: Carillon, _ stage: Foundry) {
    let f = stage
    let t = m.t
    let leave = smooth(t, 236, 261)
    let sag = m.weight
    let hues: [V] = [
      V(1, 0.36, 0.45), V(1, 0.62, 0.20), V(0.98, 0.87, 0.24),
      V(0.34, 0.86, 0.45), V(0.28, 0.70, 1), V(0.70, 0.50, 1),
    ]
    let plane = f.mark - f.deep * 0.24
    let height: Float = 2.36
    func arch(_ side: Float, _ u: Float) -> V {
      let a = u * .pi / 2
      let bow = powf(max(0, cos(a)), 0.72)
      let lift = height * powf(sin(a), 0.86) - sag * smooth(u, 0.2, 1)
      let sway = 0.035 * m.swing * smooth(u, 0.3, 1)
      let weave = 0.05 * sin(u * 9 + side) * (1 - u)
      return plane + f.wide * (side * 1.02 * bow + sway) + f.deep * weave + f.up * lift
    }

    // Vines, tendrils and leaves.
    for side: Float in [-1, 1] {
      let start: Float = side < 0 ? 10 : 15
      let grow = smooth(t, start, 63) * (1 - smooth(t, 240, 262))
      guard grow > 0.01 else { continue }
      var path = [V]()
      for i in 0...26 { path.append(arch(side, grow * Float(i) / 26)) }
      // The leading tip travels rolled up like a fern and opens as it arrives.
      let curl = (1 - smooth(grow, 0.80, 1)) * smooth(grow, 0, 0.2)
      if curl > 0.02 {
        let end = path[path.count - 1]
        let along = normalize(end - path[path.count - 2])
        let inward = normalize(cross(f.deep, along)) * side
        var p = end
        for i in 1...14 {
          let k = Float(i) / 14
          let a = k * 7.4 * curl
          p += (along * cos(a) + inward * sin(a)) * (0.052 * curl * (1 - 0.62 * k))
          path.append(p)
        }
      }
      f.cord(path, sides: 7, { v in 0.037 * (1 - 0.62 * v) + 0.006 }) { p, n, v in
        f.lacquer(p, n, V(0.40, 0.74, 0.16) + V(0.32, 0.18, 0.08) * v, V(0.04, 0.22, 0.07))
      }
      // A thinner runner twines round the stem.
      var twine = [V]()
      for i in 0...40 {
        let u = Float(i) / 40
        let at = arch(side, grow * u * 0.985)
        let a = u * grow * 21 + side
        twine.append(at + (f.deep * cos(a) + f.wide * sin(a) * 0.8 + f.up * sin(a) * 0.35) * (0.055 * (1 - 0.4 * u)))
      }
      f.cord(twine, sides: 5, { v in 0.013 * (1 - 0.5 * v) }) { p, n, _ in
        f.lacquer(p, n, V(0.70, 0.92, 0.34), V(0.10, 0.36, 0.10))
      }
      for i in 0..<9 {
        let k = Float(i)
        let u = 0.10 + 0.097 * k
        let open = smooth(grow, u + 0.02, u + 0.17)
        guard open > 0.02 else { continue }
        let at = arch(side, u)
        let along = normalize(arch(side, u + 0.02) - arch(side, u - 0.02))
        let outer = normalize(cross(along, f.deep)) * (i.isMultiple(of: 2) ? 1 : -1)
        let flutter = 0.12 * sin(t * 0.09 + k * 2 + side)
        let reach = normalize(outer * (0.9 * open) + along * (1.15 - 0.7 * open) + f.deep * (0.5 * cos(k * 2.3) + flutter))
        let span = (0.20 + 0.05 * cos(k * 1.9)) * open
        leaf(f, at, reach, normalize(f.deep + f.up * 0.4), span, 1)
      }
    }

    // Six chimes. Each joins in after the last toll, one after another.
    let knot = arch(1, 1)
    for i in 0..<6 {
      let k = Float(i)
      let side: Float = i < 3 ? -1 : 1
      let u: Float = 0.42 + 0.17 * Float(i < 3 ? i : 5 - i)
      let born = 62 + 4 * k
      let ring = Self.chime(i)
      let grow = Self.pop(t, born, 15) * (1 - smooth(t, 234 + 1.5 * k, 246 + 1.5 * k))
      guard grow > 0.01 else { continue }
      var swing = 0.10 * m.swing
      if t > ring { swing += 0.62 * exp(-(t - ring) * 0.072) * sin((t - ring) * 0.44) }
      for toll in Carillon.tolls where t > toll {
        swing += 0.13 * exp(-(t - toll) * 0.12) * sin((t - toll) * 0.6 + k)
      }
      let hang = arch(side, u)
      let q = simd_quatf(angle: swing, axis: f.deep)
      let size = 0.205 * grow
      let top = hang + q.act(-f.up * (0.085 * grow))
      f.cord([hang, (hang + top) * 0.5 + f.deep * 0.006, top], sides: 5, { _ in 0.011 }) { p, n, _ in
        f.lacquer(p, n, V(0.62, 0.86, 0.30), V(0.08, 0.30, 0.09))
      }
      let lit = t > ring ? exp(-(t - ring) * 0.09) : 0
      let hue = hues[i]
      Self.bell(f, top, q, size, rings: 16, clapper: swing * 0.9, lean: f.wide) { p, n, _, v in
        // Glazed china: ivory shoulders running down to a coloured lip.
        let dip = smooth(v, 0.18, 0.52)
        let glaze = V(1, 0.96, 0.86) + (hue - V(1, 0.96, 0.86)) * dip
        return f.lacquer(p, n, glaze + V(repeating: 0.3 * lit), glaze * V(0.46, 0.44, 0.56))
      }
    }

    // The bud on the knot swells, then lets the bell fall to the end of its yoke.
    let bud = Self.pop(t, 58, 24)
    let fall = smooth(t, 82, Carillon.drop)
    let gone = smooth(t, 236, 252)
    let scale = 0.54 * (0.42 * bud * (1 - fall) + fall) * (1 - gone)
    let q = simd_quatf(angle: m.swing, axis: f.deep)
    let crown = knot + q.act(-f.up * (0.05 + 0.06 * fall))
    var tone: Float = 0
    for (i, toll) in Carillon.tolls.enumerated() where t > toll - 1 {
      tone += (0.36 + 0.16 * Float(i)) * exp(-max(0, t - toll) * 0.075)
    }
    if scale > 0.01 {
      if fall > 0.2 {
        // Yoke ring.
        var hoop = [V]()
        for i in 0...12 {
          let a = Float(i) * .pi / 6
          hoop.append(crown + q.act(f.wide * (0.055 * cos(a)) + f.up * (0.035 + 0.06 * sin(a))))
        }
        f.cord(hoop, sides: 6, { _ in 0.016 }) { p, n, _ in C(f.metal(p, n), 1) }
      }
      // A struck bell rings in four lobes. Let the lip breathe with the note.
      let shimmer = 0.016 * tone * sin(t * 1.9)
      Self.bell(
        f, crown, q, scale, rings: 40, clapper: m.tongue, lean: f.wide, lobes: shimmer
      ) { p, n, u, v in
        // A burnished field between two mouldings, for the hearts to sit on.
        let band = smooth(v, 0.29, 0.32) * (1 - smooth(v, 0.485, 0.515))
        let tint = V(1, 1, 1) - V(0.56, 0.66, 0.56) * band
        return C(f.metal(p, n, tint, 0.42 * tone), 1)
      }
    }
    if fall > 0.5 { hearts(f, crown, q, scale, tone) }
    budPetals(f, m, knot, q, bud: bud, open: smooth(t, 80, 98), gone: gone)

    // Every toll, a big hollow bell of sound drops from the lip to the turf.
    var light = Impact(tint: C(1, 0.82, 0.36, 1))
    var fronts = [C](repeating: .zero, count: 3)
    for (i, toll) in Carillon.tolls.enumerated() {
      let h = t - toll
      guard h > 0 else { continue }
      let power = 0.62 + 0.19 * Float(i)
      if h < 15 {
        light.source = C(f.mark + Self.cast(f, i, 0) + f.up * 1.78, h + 1)
        light.impulse = C(-f.up, 0.30 + 0.16 * Float(i))
      }
      toneBell(f, i, h, power, crown)
      let wash = smooth(h, 20, 58)
      if wash > 0 && wash < 1 {
        fronts[i] = C(f.mark + f.axis * (0.35 + 1.5 * wash) + f.up * 0.12, power * 0.62 * 4 * wash * (1 - wash))
      }
    }
    if leave > 0 && leave < 1 { fronts[0] = C(f.mark + f.up * 0.1, 0.30 * 4 * leave * (1 - leave)) }
    illuminate(light)
    bend(f.axis, fronts[0], fronts[1], fronts[2])
    burrs(f, m)
    f.pour(&self)

    // Notes come last so they sail in front of the arch.
    for i in 0..<6 {
      let ring = Self.chime(i)
      let u = (t - ring) / 52
      guard u > 0, u < 1 else { continue }
      let k = Float(i)
      let side: Float = i < 3 ? -1 : 1
      let from = arch(side, 0.42 + 0.17 * Float(i < 3 ? i : 5 - i)) - f.up * 0.26
      let ease = 1 - (1 - u) * (1 - u)
      let drift = f.wide * (side * (0.10 + 0.30 * ease) + 0.05 * sin(u * 9 + k)) + f.deep * (0.42 * ease)
      let at = from + drift + f.up * (0.40 * ease - 0.05)
      let size = 0.165 * Self.pop(t, ring, 11) * (1 - smooth(u, 0.72, 1))
      let q = simd_quatf(angle: 0.42 * sin(u * 8 + k * 1.3), axis: f.deep)
        * simd_quatf(angle: 0.7 * cos(u * 6 + k), axis: f.up)
      note(f, at, q, size, hues[i], pair: i == 2 || i == 5)
    }
    f.pour(&self)

    // Thin bright lips on the falling rings.
    for (i, toll) in Carillon.tolls.enumerated() {
      let h = t - toll
      let u = h / 30
      guard u > 0, u < 1 else { continue }
      let (r, y) = Self.front(u)
      var line = [V]()
      var widths = [V]()
      for j in 0...48 {
        let a = Float(j) * .pi / 24 + Float(i)
        line.append(f.mark + Self.cast(f, i, u) + f.out(a) * (r + 0.02) + f.up * y)
        widths.append((f.up * 0.8 + f.out(a) * 0.6) * (0.085 * (1 - u * 0.4)))
      }
      strip(line, widths, C(1, 0.74, 0.28, (0.55 + 0.2 * Float(i)) * smooth(h, 1, 6) * (1 - smooth(u, 0.7, 1))), 1)
    }
  }

  private static func chime(_ i: Int) -> Float { 184 + 5 * Float(i) }

  // Overshoot, then settle.
  private static func pop(_ t: Float, _ start: Float, _ span: Float) -> Float {
    let u = (t - start) / span
    guard u > 0 else { return 0 }
    return u >= 2.4 ? 1 : 1 - exp(-4.2 * u) * cos(4.4 * u)
  }

  // Radius and height of a falling ring at u, following a bell's own flare.
  private static func front(_ u: Float) -> (Float, Float) {
    let v = u * u * (1.7 - 0.7 * u)
    return (0.36 + 0.26 * smooth(v, 0, 0.3) + 0.24 * v + 0.44 * powf(v, 5), 1.74 * (1 - v) + 0.05)
  }

  // Each ring leaves the lip wherever the swing had carried it, then centres
  // itself over the user on the way down.
  private static func cast(_ f: Foundry, _ i: Int, _ u: Float) -> V {
    let swing = Carillon(at: Carillon.tolls[i]).swing
    return (f.wide * (0.56 * sin(swing) + 0.035 * swing) - f.deep * 0.24) * (1 - smooth(u, 0, 0.55))
  }

  private static let casting: [V2] = [
    V2(0.02, 0), V2(0.15, -0.006), V2(0.25, -0.04), V2(0.315, -0.11), V2(0.345, -0.19),
    V2(0.378, -0.215), V2(0.382, -0.245), V2(0.357, -0.27), V2(0.366, -0.36), V2(0.388, -0.46),
    V2(0.42, -0.56), V2(0.462, -0.645), V2(0.50, -0.69), V2(0.505, -0.725), V2(0.525, -0.775),
    V2(0.595, -0.87), V2(0.672, -0.945), V2(0.70, -0.985), V2(0.685, -1.0), V2(0.62, -0.975),
    V2(0.50, -0.85), V2(0.38, -0.60), V2(0.31, -0.25), V2(0.02, -0.12),
  ]

  private static func bell(
    _ f: Foundry, _ top: V, _ q: simd_quatf, _ size: Float, rings: Int, clapper: Float,
    lean: V, lobes: Float = 0, _ glaze: (V, V, Float, Float) -> C
  ) {
    let rows = casting.count - 1
    let small = rings < 24
    f.patch(
      rings, rows, loop: true,
      { u, v in
        let c = casting[Int((v * Float(rows)).rounded())]
        let a = u * 2 * .pi
        let r = c.x * (1 + lobes * 4 * smooth(-c.y, 0.2, 1) * cos(2 * a))
        return top + q.act(V(cos(a) * r, c.y, sin(a) * r) * size)
      },
      { p, n, u, v in
        // Rows past the lip are the inside of the casting.
        if v > 0.80 {
          let deep = smooth(v, 0.80, 0.9)
          let base = glaze(p, n, u, 0.7)
          let dim = V(base.x, base.y, base.z) * (0.62 - 0.42 * deep)
          return C(dim, 1)
        }
        return glaze(p, n, u, v)
      })
    let tip = q * simd_quatf(angle: clapper, axis: cross(lean, V(0, 1, 0)))
    let bob = top + tip.act(V(0, -0.97, 0) * size)
    f.ball(bob, V(repeating: 0.125 * size), detail: small ? 6 : 10) { p, n in
      C(f.metal(p, n, V(0.86, 0.74, 0.72)), 1)
    }
  }

  private mutating func leaf(_ f: Foundry, _ root: V, _ along: V, _ face: V, _ size: Float, _ alpha: Float) {
    let flat = face - along * dot(face, along)
    let up = length_squared(flat) > 1e-6 ? normalize(flat) : f.up
    let side = cross(along, up)
    let g = f
    f.patch(
      4, 6, skin: .glass,
      { u, v in
        let x = u * 2 - 1
        let w = 0.36 * sin(.pi * powf(v, 0.72)) * (1 - 0.15 * v)
        let bow = 0.22 * v * v - 0.18 * abs(x) * w * 2
        return root + (along * v + side * (x * w) - up * bow) * size
      },
      { p, n, u, v in
        let vein = 1 - smooth(abs(u - 0.5), 0, 0.2)
        let hue = V(0.33, 0.74, 0.17) + V(0.42, 0.22, 0.12) * vein
        return g.lacquer(p, n, hue, V(0.03, 0.27, 0.09), alpha)
      })
  }

  // Eight cast hearts stand proud of the waist of the bell.
  private mutating func hearts(_ f: Foundry, _ top: V, _ q: simd_quatf, _ size: Float, _ tone: Float) {
    for i in 0..<8 {
      let a = (Float(i) + 0.5) * .pi / 4
      let turn = q * simd_quatf(angle: -a + .pi / 2, axis: V(0, 1, 0)) * simd_quatf(angle: 0.17, axis: V(1, 0, 0))
      let seat = top + q.act(V(cos(a) * 0.372, -0.375, sin(a) * 0.372) * size)
      f.patch(
        16, 3, loop: true, bias: -0.03,
        { u, v in
          let b = u * 2 * .pi
          let s = sin(b)
          let x = 16 * s * s * s
          let y = 13 * cos(b) - 5 * cos(2 * b) - 2 * cos(3 * b) - cos(4 * b)
          let r = sin(v * .pi / 2)
          return seat + turn.act(V(x * r * 0.0080, (y * r + 1.5) * 0.0080, 0.062 * cos(v * .pi / 2))) * size
        }, { p, n, _, _ in C(f.metal(p, n, V(1, 0.88, 0.84), 0.12 + 0.5 * tone), 1) })
    }
  }

  // Six blush petals hold the bell shut, then roll back into a ruff.
  private mutating func budPetals(
    _ f: Foundry, _ m: Carillon, _ knot: V, _ q: simd_quatf, bud: Float, open: Float, gone: Float
  ) {
    let size = 0.46 * bud * (1 - gone)
    guard size > 0.01 else { return }
    let g = f
    let kick = 0.12 * exp(-max(0, m.t - 98) * 0.1) * sin(max(0, m.t - 98) * 0.5)
    for i in 0..<6 {
      let a0 = Float(i) * .pi / 3 + 0.3
      f.patch(
        5, 7, skin: .glass,
        { u, v in
          let x = u * 2 - 1
          let spread = (0.62 - 0.10 * open) * sin(.pi * powf(0.10 + 0.86 * v, 0.62))
          let a = a0 + x * spread
          let shut = V2(0.40 * sin(.pi * powf(v, 0.62)) + 0.01, 0.02 - 0.92 * v)
          let turn = 2.35 * v * (1 + kick)
          let roll = V2(0.10 + 0.46 * v - 0.10 * v * v, 0.04 + 0.16 * sin(turn) - 0.06 * v * v)
          let c = shut + (roll - shut) * open
          return knot + q.act(V(cos(a) * c.x, c.y - 0.05, sin(a) * c.x) * size)
        },
        { p, n, u, v in
          let edge = smooth(v, 0.25, 1)
          let green = 1 - smooth(v, 0, 0.26 + 0.3 * (1 - open))
          var hue = V(1, 0.80, 0.80) + (V(1, 0.45, 0.58) - V(1, 0.80, 0.80)) * edge
          hue += (V(0.52, 0.82, 0.28) - hue) * (0.85 * green)
          return g.lacquer(p, n, hue, hue * V(0.62, 0.36, 0.52))
        })
    }
  }

  // The toll itself: a translucent bell the size of the clearing, with a
  // fluted bronze hem running down ahead of it.
  private mutating func toneBell(_ f: Foundry, _ i: Int, _ h: Float, _ power: Float, _ crown: V) {
    let life: Float = i == 2 ? 58 : 38
    guard h < life else { return }
    let u = min(1, h / 30)
    let fade = smooth(h, 2, 11) * (1 - smooth(h, life - 24, life))
    let g = f
    let spin = Float(i) * 0.9 + h * 0.012
    // Swell slightly on the turf before letting go.
    let bloom = 1 + 0.16 * smooth(h, 28, life)
    f.patch(
      44, 13, loop: true, skin: .glass, bias: 0.02,
      { a, v in
        let (r, y) = Self.front(max(0.001, u * v))
        let flute = 1 + 0.022 * v * cos(12 * (a * 2 * .pi + spin))
        return g.mark + Self.cast(g, i, u * v) + g.out(a * 2 * .pi) * (r * flute * bloom) + g.up * y
      },
      { p, n, a, v in
        let view = normalize(g.eye - p)
        let rim = powf(1 - abs(dot(n, view)), 2.1)
        let hem = smooth(v, 0.55, 1)
        let rib = 0.5 + 0.5 * cos(12 * (a * 2 * .pi + spin))
        let scroll = smooth(sin(v * 30) * cos(6 * (a * 2 * .pi + spin)), 0.45, 0.8) * smooth(v, 0.5, 0.6) * (1 - smooth(v, 0.8, 0.9))
        let hue = V(1, 0.74, 0.30) + (V(1, 0.97, 0.74) - V(1, 0.74, 0.30)) * (0.5 * rim + 0.4 * rib * hem)
        // Mostly light, little coverage: it must not grey out a dark coat.
        let alpha = (0.012 + 0.44 * rim + 0.12 * hem * rib + 0.26 * scroll) * power * fade
        return C(hue * 3.2, min(0.30, alpha * 0.36 * smooth(v, 0, 0.12)))
      })
    guard h < 40 else { return }
    let (r, y) = Self.front(u)
    let rest = 1 - smooth(h, 29, 40)
    var hem = [V]()
    for j in 0...60 {
      let a = Float(j % 60) * .pi / 30
      let flute = 1 + 0.030 * cos(12 * a + 12 * spin)
      hem.append(f.mark + Self.cast(f, i, u) + f.out(a) * (r * flute * bloom) + f.up * (y + 0.024 * cos(12 * a + 12 * spin + 1.4)))
    }
    let thick = (0.024 + 0.010 * Float(i)) * smooth(h, 0, 4) * rest
    if thick > 0.002 { f.cord(hem, sides: 6, { _ in thick }) { p, n, _ in C(g.metal(p, n, V(1, 1, 1), 0.18), 1) } }
  }

  // Spiny little clots shaken off the coat. Halfway down they split open.
  private mutating func burrs(_ f: Foundry, _ m: Carillon) {
    let t = m.t
    let g = f
    for i in 0..<9 {
      let k = Float(i)
      let toll = Carillon.tolls[i / 3]
      let height = 0.34 + 0.27 * Float(i % 3) + 0.06 * cos(k * 3)
      // The ring reaches this height on its way down.
      let free = toll + 25 - 9 * height
      let a = k * 2.4 + 0.5
      // Hidden inside the coat until the note shakes it loose.
      let show = smooth(t, free - 5, free + 4)
      let away = 1 - smooth(t, 240 + k, 256 + k)
      guard show * away > 0.01 else { continue }
      let h = t - free
      let u = min(1, max(0, h / 34))
      let reach: Float = 0.24
      let far = 0.92 + 0.20 * cos(k * 1.7)
      let radius = reach + (far - reach) * (1 - (1 - u) * (1 - u))
      let y = height * (1 - u * u) + 0.95 * u * (1 - u) + 0.045 * u
      let at = f.mark + f.out(a) * radius + f.up * y
      let q = simd_quatf(angle: h > 0 ? h * 0.21 * (1 - 0.5 * u) : 0, axis: normalize(g.out(a + 1.5) + g.up * 0.3))
      let bloom = smooth(u, 0.40, 0.82)
      if bloom < 1 {
        let size = 0.082 * show * (1 - bloom)
        f.ball(
          at, V(repeating: size), q, detail: 14,
          bump: { n in 0.72 + 0.62 * powf(abs(sin(n.x * 5.2 + 1) * cos(n.y * 4.6) * sin(n.z * 5 + k)), 0.8) }
        ) { p, n in
          let clean = smooth(u, 0.1, 0.5)
          return g.lacquer(
            p, n, V(0.36, 0.27, 0.46) + V(0.5, 0.5, 0.3) * clean, V(0.075, 0.04, 0.13) + V(0.3, 0.2, 0.2) * clean)
        }
      }
      guard bloom > 0 else { continue }
      // Lies down flat on the grass as it lands.
      let flat = smooth(u, 0.66, 1)
      let tilt = simd_quatf(angle: 0.35 * cos(k * 3) , axis: g.wide)
      let pose = simd_slerp(q, tilt, flat)
      let tint = i % 3 == 0 ? V(1, 0.97, 0.90) : i % 3 == 1 ? V(1, 0.68, 0.76) : V(0.78, 0.84, 1)
      flower(f, at + g.up * (0.03 * flat), pose, 0.135 * bloom * away, tint)
    }
  }

  private mutating func flower(_ f: Foundry, _ at: V, _ q: simd_quatf, _ size: Float, _ tint: V) {
    let g = f
    for i in 0..<5 {
      let a = Float(i) * 2 * .pi / 5
      let d = V(cos(a), 0, sin(a))
      let s = V(-sin(a), 0, cos(a))
      f.patch(
        3, 4, skin: .glass,
        { u, v in
          let x = u * 2 - 1
          let w = 0.44 * sin(.pi * powf(0.04 + 0.90 * v, 0.8))
          let notch = 0.10 * (1 - abs(x)) * smooth(v, 0.8, 1)
          return at + q.act((d * (v - notch) + s * (x * w) + V(0, 0.42 * v * v - 0.1 * abs(x) * v, 0)) * size)
        },
        { p, n, _, v in
          g.lacquer(p, n, tint * (0.80 + 0.2 * smooth(v, 0.1, 0.6)), tint * V(0.62, 0.50, 0.66))
        })
    }
    f.ball(at + q.act(V(0, 0.10 * size, 0)), V(0.22, 0.15, 0.22) * size, q, detail: 6, bias: -0.02) { p, n in
      g.lacquer(p, n, V(1, 0.80, 0.18), V(0.72, 0.33, 0.04))
    }
  }

  private mutating func note(
    _ f: Foundry, _ at: V, _ q: simd_quatf, _ size: Float, _ hue: V, pair: Bool
  ) {
    guard size > 0.004 else { return }
    let g = f
    let shade = hue * V(0.38, 0.30, 0.50)
    let frame = simd_quatf(simd_float3x3(columns: (g.wide, g.up, g.deep)))
    func at3(_ v: V) -> V { at + (q * frame).act(v * size) }
    let paint: (V, V) -> C = { p, n in g.lacquer(p, n, hue, shade) }
    let heads: [Float] = pair ? [-0.52, 0.42] : [-0.1]
    for x in heads {
      let turn = q * frame * simd_quatf(angle: 0.42, axis: V(0, 0, 1))
      f.ball(at3(V(x, -0.62, 0)), V(0.34, 0.25, 0.20) * size, turn, detail: 12, paint)
      let stem = (0...3).map { at3(V(x + 0.29, -0.55 + 0.48 * Float($0), 0)) }
      f.cord(stem, sides: 6, { _ in 0.062 * size }) { p, n, _ in paint(p, n) }
    }
    if pair {
      let beam = (0...4).map { at3(V(-0.23 + 0.235 * Float($0), 0.84 + 0.02 * Float($0), 0)) }
      f.cord(beam, sides: 6, { _ in 0.125 * size }) { p, n, _ in paint(p, n) }
    } else {
      let flag = (0...8).map { j -> V in
        let k = Float(j) / 8
        return at3(V(0.19 + 0.52 * sin(k * 2.2), 0.90 - 0.86 * k, 0.05 * sin(k * 6)))
      }
      f.cord(flag, sides: 6, { v in (0.12 * (1 - v) + 0.02) * size }) { p, n, _ in paint(p, n) }
    }
  }

  // MARK: Refresh

  // Three blots (venom, burn, static) well up on the coat. A ring of clean
  // water climbs round the user, winds the stains out of it, wrings itself
  // tight and lets go. Then the user shakes the rest off.
  private mutating func refresh(_ m: Rinse, _ stage: Foundry, _ root: V) {
    let f = stage
    let t = m.t
    let g = f
    let aqua = C(0.30, 0.86, 1, 1)
    var light = Impact(tint: aqua)
    if t >= Rinse.burst, t < Rinse.burst + 15 {
      light.source = C(f.mark + f.up * 0.7, t - Rinse.burst + 1)
      light.impulse = C(f.up, 0.72)
    } else if t >= 153, t < 167 {
      light.source = C(f.mark, t - 152)
      light.impulse = C(-f.up, 0.40)
    }
    illuminate(light)
    let well = m.env(40, 60, 108, Rinse.burst)
    let wave = smooth(t, Rinse.burst, 158)
    let patter = smooth(t, 166, 206)
    bend(
      f.axis, C(f.mark + f.up * 0.08, 0.34 * well),
      C(f.mark + f.axis * (0.4 + 1.5 * wave) + f.up * 0.12, 0.78 * 4 * wave * (1 - wave)),
      C(f.mark + f.axis * (0.5 + 0.8 * patter) + f.up * 0.12, 0.26 * 4 * patter * (1 - patter)))

    bow(f, m)
    column(f, m)
    crown(f, m)
    stains(f, m)
    f.pour(&self)

    // Drops. Clear beads drawn as small lenses facing the viewer.
    var drops = [(at: V, along: V, size: Float, stretch: Float)]()
    func ballistic(_ from: V, _ speed: V, _ h: Float, _ size: Float) {
      let p = from + speed * h - g.up * (0.0031 * h * h)
      guard h > 0, p.y > 0.02 else { return }
      let v = speed - g.up * (0.0062 * h)
      drops.append((p, v, size, min(2.1, 1 + length(v) * 11)))
    }
    // Loosened by the rising wall, thrown by the burst, flicked by each whip.
    for i in 0..<34 {
      let k = Float(i)
      let a = k * 2.39996
      let speed = 0.021 + 0.017 * abs(sin(k * 7.1))
      let lift = 0.055 + 0.045 * abs(cos(k * 3.7))
      ballistic(
        f.mark + f.out(a) * 0.72 + f.up * (0.45 + 0.6 * abs(sin(k * 2.2))),
        f.out(a) * speed + f.up * lift, t - Rinse.burst - Float(i % 5), 0.030 + 0.024 * abs(sin(k * 4.3)))
    }
    for i in 0..<66 {
      let k = Float(i)
      let start = Rinse.shake.lowerBound + 3 + 0.46 * k
      let h = t - start
      guard h > 0, h < 40 else { continue }
      let whip = Rinse.whip(start + 1.2) - Rinse.whip(start - 1.2)
      let hand: Float = whip < 0 ? -1 : 1
      let a = k * 2.39996
      let tangent = f.deep * cos(a) - f.wide * sin(a)
      let vigor = 0.45 + 0.55 * min(1, abs(whip) * 1.4)
      let throwOut = (tangent * (hand * 0.030) + f.out(a) * 0.024) * vigor
      ballistic(
        f.mark + f.out(a) * 0.40 + f.up * (0.36 + 0.62 * abs(sin(k * 1.31))),
        throwOut + f.up * ((0.030 + 0.030 * abs(cos(k * 2.7))) * vigor), h, 0.020 + 0.021 * abs(sin(k * 5.7)))
    }
    drops.sort { length_squared($0.at - g.eye) > length_squared($1.at - g.eye) }
    for d in drops { droplet(g, d.at, d.along, d.size, d.stretch) }

    // Two clean glints once everything has settled.
    for i in 0..<3 {
      let start = 203 + 6 * Float(i)
      let u = (t - start) / 20
      guard u > 0, u < 1 else { continue }
      let at = root + f.wide * [0.36, -0.30, 0.10][i] + f.up * [0.92, 0.66, 1.22][i] + f.deep * 0.38
      sparkle(g, at, 0.21 * sin(.pi * smooth(u, 0, 1)), 0.5 * u)
    }
  }

  // Wall of moving water. Grows from a turf ring, spins up, then wrings.
  private mutating func column(_ f: Foundry, _ m: Rinse) {
    let t = m.t
    let rise = m.fill
    let gone = smooth(t, Rinse.burst - 1, Rinse.burst + 7)
    guard t > 38, gone < 1 else { return }
    let g = f
    let spin = m.spin
    let swell = smooth(t, 38, 52)
    let top = 0.10 + 1.66 * rise
    func wall(_ a: Float, _ v: Float) -> V {
      let y = top * v
      let waist = 1 - 0.27 * m.wring * sin(.pi * min(1, v * 0.95 + 0.02)) + 0.85 * gone * (0.4 + v)
      let flute = 0.030 * sin(5 * a - 5 * spin + 5 * y) + 0.016 * sin(9 * a - 7 * spin - 7 * y)
      let lip = 0.13 * smooth(v, 0.82, 1) * (1 - 0.5 * m.wring)
      let foot = 0.16 * (1 - smooth(y, 0, 0.26))
      let ragged = 0.075 * smooth(v, 0.7, 1) * sin(4 * a - 4 * spin) * rise
      return g.mark + g.out(a) * ((0.76 + flute + lip + foot) * waist * (0.86 + 0.14 * swell)) + g.up * (y + ragged)
    }
    f.patch(
      54, 18, loop: true, skin: .glass,
      { u, v in wall(u * 2 * .pi, v) },
      { p, n, u, v in
        let a = u * 2 * .pi
        let view = normalize(g.eye - p)
        let rim = powf(1 - abs(dot(n, view)), 1.8)
        let glint = smooth(dot(n, normalize(view + g.sun)), 0.93, 0.995)
        // Threads of foam wound with the flow, bunching as the wall tightens.
        let thread = powf(0.5 + 0.5 * sin(6 * a - 6 * spin + 9 * v * (1 + m.wring)), 7)
        let foam = smooth(v, 0.86, 1) + 0.8 * (1 - smooth(v, 0, 0.10))
        let deep = V(0.03, 0.40, 0.74)
        let clear = V(0.38, 0.88, 1)
        let c = deep + (clear - deep) * min(1, 0.35 + rim + thread * 0.5) + V(0.6, 0.35, 0.2) * min(1, glint + 0.8 * foam + 0.5 * thread)
        let alpha = 0.08 + 0.50 * rim + 0.10 * thread + 0.22 * glint + 0.50 * foam
        return C(simd_min(c, V(repeating: 1)), min(0.9, alpha) * swell * (1 - gone))
      })
    // Threads of foam wound up the wall, crowding together as it wrings.
    for i in 0..<6 {
      let k = Float(i)
      let from = 0.04 + 0.05 * cos(k * 2.7)
      let to = 0.97 - 0.16 * abs(sin(k * 1.9))
      var line = [V]()
      for j in 0...30 {
        let v = from + (to - from) * Float(j) / 30
        line.append(wall(k * .pi / 3 + spin - (1.7 + 1.5 * m.wring) * v, v))
      }
      let thick = (0.016 + 0.006 * sin(k * 3)) * swell * rise * (1 - gone)
      guard thick > 0.001 else { continue }
      f.cord(line, sides: 5, bias: -0.01, { v in thick * sin(.pi * (0.03 + 0.94 * v)) }) { p, n, _ in
        g.lacquer(p, n, V(0.86, 0.99, 1), V(0.26, 0.74, 0.95), 0.9)
      }
    }
    // Beads of foam ride the lip.
    for i in 0..<18 {
      let k = Float(i)
      let a = k * .pi / 9 + spin * 0.8
      let p = wall(a, 1) + g.up * (0.02 * sin(k * 3 + t * 0.2))
      let size = (0.030 + 0.020 * abs(sin(k * 2.7))) * swell * (1 - gone)
      f.ball(p, V(repeating: size), detail: 6) { p, n in g.lacquer(p, n, V(0.90, 0.99, 1), V(0.30, 0.70, 0.92), 0.92) }
    }
  }

  // The release. Water stands up in fingers, bows outward and falls.
  private mutating func crown(_ f: Foundry, _ m: Rinse) {
    let h = m.t - Rinse.burst + 2
    guard h > 0, h < 46 else { return }
    let g = f
    let open = 1 - exp(-h * 0.085)
    let stand = smooth(h, 0, 9) * (1 - smooth(h, 17, 45))
    let fade = 1 - smooth(h, 30, 46)
    let fingers: Float = 11
    func sheet(_ a: Float, _ v: Float) -> V {
      let tooth = 0.5 + 0.5 * cos(fingers * a + 0.6 * sin(3 * a))
      let tall = 0.44 + 0.72 * powf(tooth, 1.5) * (0.8 + 0.2 * sin(2 * a + 1))
      let r = 0.62 + 0.58 * open + (0.20 + 0.36 * open) * v * v
      // The tips keep going while the skirt is already coming down.
      let droop = 0.34 * smooth(h, 13, 44) * v * v
      let pinch = 0.05 * tooth * v
      return g.mark + g.out(a) * (r + pinch) + g.up * max(0.015, tall * v * stand - droop * stand + 0.02)
    }
    f.patch(
      132, 9, loop: true, skin: .glass,
      { u, v in sheet(u * 2 * .pi, v) },
      { p, n, u, v in
        let view = normalize(g.eye - p)
        let rim = powf(1 - abs(dot(n, view)), 1.6)
        let glint = smooth(dot(n, normalize(view + g.sun)), 0.92, 0.99)
        let foam = smooth(v, 0.80, 1) + 0.6 * (1 - smooth(v, 0, 0.16))
        let c = V(0.06, 0.48, 0.80) + V(0.32, 0.42, 0.20) * min(1, 0.4 + rim) + V(0.6, 0.35, 0.2) * min(1, glint + foam)
        return C(simd_min(c, V(repeating: 1)), min(0.9, 0.15 + 0.5 * rim + 0.6 * glint + 0.5 * foam) * fade)
      })
    // A fat bead hangs off every finger, then lets go.
    for i in 0..<Int(fingers) {
      let a = Float(i) * 2 * .pi / fingers
      let q = sheet(a, 1)
      let loose = max(0, h - 16)
      let p = q + g.out(a) * (0.012 * loose) + g.up * (0.040 * loose - 0.0022 * loose * loose)
      guard p.y > 0.03 else { continue }
      let size = (0.050 + 0.016 * sin(Float(i) * 2.3)) * smooth(h, 2, 9) * fade
      f.ball(p, V(1, 1.18, 1) * size, detail: 8) { p, n in
        g.lacquer(p, n, V(0.72, 0.96, 1), V(0.05, 0.42, 0.76), 0.88)
      }
    }
  }

  private static let ailments: [(V, V)] = [
    (V(0.72, 0.26, 0.92), V(0.20, 0.03, 0.34)),
    (V(1, 0.42, 0.10), V(0.46, 0.06, 0.02)),
    (V(1, 0.86, 0.12), V(0.56, 0.30, 0.02)),
  ]

  private mutating func stains(_ f: Foundry, _ m: Rinse) {
    let t = m.t
    let g = f
    for i in 0..<3 {
      let k = Float(i)
      let (hue, shade) = Self.ailments[i]
      let born = Rinse.ooze(i)
      let grow = Self.pop(t, born, 13)
      guard grow > 0 else { continue }
      let a0: Float = [0.95, 2.35, 1.6][i]
      let y0: Float = [0.42, 0.62, 0.90][i]
      let loose = smooth(t, 58 + 5 * k, 82 + 5 * k)
      let h = t - Rinse.burst
      func path(_ s: Float) -> V {
        let pull = smooth(s, 58 + 5 * k, 82 + 5 * k)
        let turn = Rinse(at: s).spin - Rinse(at: 58 + 5 * k).spin
        let a = a0 + max(0, turn) * 0.92 + k * 0.9 * pull
        let r = 0.44 + 0.18 * pull - 0.17 * m.wring
        let y = y0 + (0.50 + 0.32 * k - y0) * pull + 0.46 * smooth(s, 84, 118)
        return g.mark + g.out(a) * r + g.up * y
      }
      if h < 0 {
        // Clots with a wet, wandering surface, drawn out as the wall takes hold.
        let throb = 1 + 0.10 * sin(t * 0.24 + k * 2)
        let size = 0.128 * grow * throb * (1 - 0.30 * loose)
        let head = path(t)
        f.ball(
          head, V(1, 1.08, 1) * size, detail: 14, bias: -0.03,
          bump: { n in 1 + 0.16 * sin(n.x * 5 + t * 0.13 + k) * cos(n.y * 4 - t * 0.09) + 0.08 * sin(n.z * 8 + t * 0.2) }
        ) { p, n in g.lacquer(p, n, hue, shade) }
        // Satellites that budded off the main clot.
        for j in 0..<3 {
          let b = Float(j) * 2.1 + k
          let near = g.out(a0 + (Float(j) - 1) * 0.36) * 0.43 + g.up * (y0 + 0.15 * sin(b * 2))
          let p = g.mark + near + (path(t - 5 - 4 * Float(j)) - g.mark - near) * loose
          f.ball(p, V(repeating: 0.045 * Self.pop(t, born + 5 + 2 * Float(j), 10)), detail: 7, bias: -0.03) { p, n in
            g.lacquer(p, n, hue, shade)
          }
        }
        if loose > 0.05 {
          var tail = [V]()
          for j in 0...34 { tail.append(path(t - 26 * loose * (1 - Float(j) / 34))) }
          f.cord(tail, sides: 7, bias: -0.02, { v in 0.066 * loose * powf(v, 2.4) + 0.004 }) { p, n, v in
            let c = g.lacquer(p, n, hue, shade)
            return C(c.x, c.y, c.z, smooth(v, 0, 0.45))
          }
        }
        continue
      }
      // Spun clear. The clot goes glassy in the air and pops into good water.
      let u = h / 32
      let from = path(Rinse.burst)
      let side: Float = [-0.92, 0.88, -0.22][i]
      let goal = g.mark + g.wide * side + g.deep * 0.34 + g.up * ([1.12, 1.34, 1.74][i] as Float)
      let ease = 1 - (1 - min(1, u)) * (1 - min(1, u))
      let at = from + (goal - from) * ease + g.up * (0.22 * sin(.pi * min(1, u)))
      let clean = smooth(u, 0.18, 0.92)
      if u < 1 {
        let c0 = V(0.62, 0.94, 1)
        let c1 = V(0.10, 0.52, 0.86)
        let wobble = 0.24 * (1 - u) * sin(h * 0.8)
        f.ball(at, V(1 + wobble, 1 - wobble, 1 + wobble) * 0.125, detail: 14, bias: -0.05) { p, n in
          g.lacquer(p, n, hue + (c0 - hue) * clean, shade + (c1 - shade) * clean, 1 - 0.35 * clean)
        }
      } else if u < 1.9 {
        // Popped skin: a ring of beads and a star.
        let w = (u - 1) / 0.9
        for j in 0..<12 {
          let b = Float(j) * .pi / 6 + k
          let d = g.wide * cos(b) + g.up * sin(b)
          let p = at + d * (0.13 + 0.30 * (1 - (1 - w) * (1 - w))) - g.up * (0.16 * w * w)
          let size = 0.030 * (1 - w) * (j.isMultiple(of: 2) ? 1.3 : 0.8)
          f.ball(p, V(repeating: size), detail: 6, bias: -0.05) { p, n in
            g.lacquer(p, n, V(0.84, 0.98, 1), V(0.18, 0.60, 0.92))
          }
        }
        star(f, at, 0.20 * sin(.pi * powf(w, 0.6)), 0.9 * w + k, hue)
      }
    }
  }

  // Cut four-point star with bevelled arms.
  private mutating func star(_ f: Foundry, _ at: V, _ size: Float, _ turn: Float, _ hue: V) {
    guard size > 0.004 else { return }
    let q = simd_quatf(angle: turn, axis: f.deep)
    func ring(_ i: Int) -> V {
      let a = Float(i) * .pi / 4
      return q.act(f.wide * cos(a) + f.up * sin(a)) * (i.isMultiple(of: 2) ? size : 0.30 * size)
    }
    let peak = Vertex(position: at + f.deep * (0.28 * size), color: C(1, 1, 1, 1))
    for i in 0..<8 {
      let tint = i.isMultiple(of: 2) ? V(0.99, 1, 1) : V(0.55, 0.88, 1)
      let c = C(simd_min(tint * 0.9 + hue * 0.1, V(repeating: 1)), 1)
      f.add(
        Vertex(position: at + ring(i), color: c), Vertex(position: at + ring((i + 1) % 8), color: c), peak, -0.1)
    }
  }

  private mutating func sparkle(_ g: Foundry, _ at: V, _ size: Float, _ turn: Float) {
    let f = g
    star(f, at, size, turn, V(0.8, 0.98, 1))
    f.pour(&self)
  }

  // A low bow in the hanging mist, swept across from one foot to the other.
  private mutating func bow(_ f: Foundry, _ m: Rinse) {
    let show = smooth(m.t, 172, 198)
    let fade = 1 - smooth(m.t, 212, 231)
    guard show > 0, fade > 0 else { return }
    let g = f
    let bands: [V] = [
      V(0.52, 0.40, 1), V(0.24, 0.62, 1), V(0.28, 0.92, 0.56), V(1, 0.93, 0.32), V(1, 0.60, 0.22), V(1, 0.32, 0.36),
    ]
    f.patch(
      36, 10, skin: .glass, bias: 0.4,
      { u, v in
        let a = .pi * (1 - u * show)
        let r = 1.16 + 0.27 * v
        return g.mark - g.deep * 0.42 + g.wide * (cos(a) * r) + g.up * (sin(a) * r * 1.12 - 0.02)
      },
      { _, _, u, v in
        let x = v * 5
        let i = min(4, Int(x))
        let c = bands[i] + (bands[i + 1] - bands[i]) * smooth(x - Float(i), 0.25, 0.75)
        let edge = smooth(v, 0, 0.16) * (1 - smooth(v, 0.84, 1))
        let ends = smooth(u * show, 0, 0.14) * (1 - smooth(u * show, 0.86, 1)) * (show < 1 ? 1 - smooth(u, 0.8, 1) : 1)
        return C(c, 0.62 * edge * ends * fade)
      })
  }

  private mutating func droplet(_ g: Foundry, _ p: V, _ along: V, _ size: Float, _ stretch: Float) {
    let view = normalize(g.eye - p)
    var a = along - view * dot(along, view)
    a = length_squared(a) > 1e-10 ? normalize(a) : g.up
    let b = cross(view, a)
    let n = 8
    let dark = C(0.05, 0.44, 0.80, 0.86)
    let lit = C(0.74, 0.96, 1, 0.94)
    let core = Vertex(position: p + (a * 0.2 + g.up * 0.25 - g.wide * 0.2) * size, color: C(1, 1, 1, 0.98))
    func rim(_ i: Int) -> Vertex {
      let r = Float(i % n) * 2 * .pi / Float(n)
      let tail: Float = cos(r) < 0 ? stretch : 1
      let q = (a * (cos(r) * tail) + b * (sin(r) * (cos(r) < -0.5 ? 0.75 : 1))) * size
      let k = smooth(dot(normalize(q), g.sun), -0.6, 0.8)
      return Vertex(position: p + q, color: dark + (lit - dark) * k)
    }
    for i in 0..<n {
      vertices.append(rim(i))
      vertices.append(rim(i + 1))
      vertices.append(core)
    }
  }
}
