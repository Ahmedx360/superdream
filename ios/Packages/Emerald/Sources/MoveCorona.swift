import simd

// Morning Sun and Moonlight both act on the user and never touch the HP
// clock. Cues are authored on their own spans and stretched to whatever length
// the announcement is given, so the last frame is always the neutral stance.

private protocol Heavenly {
  static var span: Float { get }
  var t: Float { get }
}

extension Heavenly {
  func env(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  func arc(_ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Overshoot, then settle.
  func pop(_ start: Float, _ span: Float) -> Float {
    let u = (t - start) / span
    guard u > 0 else { return 0 }
    return u >= 2.4 ? 1 : 1 - exp(-4.2 * u) * cos(4.4 * u)
  }
}

// MARK: Morning Sun timing

private struct Daybreak: Heavenly {
  static let span: Float = 256
  static let dawn: Float = 124
  static let beats: [Float] = [142, 160, 178]
  static let seed: Float = 217
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * Self.span / max(1, beat.statusDuration) }

  var rise: Float { smooth(t, 32, 110) }
  var fold: Float { smooth(t, 190, 209) }
  var pulse: Float {
    var p: Float = 0
    for b in Self.beats { p += smooth(t, b - 4, b) * (1 - smooth(t, b, b + 15)) }
    return p
  }

  var pose: Pose {
    let curl = env(3, 28, 48, 74)
    let look = env(62, 86, 94, 110)
    let stretch = env(100, Self.dawn, 184, 206)
    let bask = env(134, 150, 178, 198)
    let gulp = env(205, 215, 218, 225)
    let hop = arc(223, 240)
    let thud = env(237, 241, 242, 253)
    let breath = sin(t * 0.13)
    var p = Pose(position: .zero, yaw: 0.06 * look - 0.10 * curl)
    p.position.y = -0.055 * curl + 0.03 * stretch - 0.02 * gulp
    p.tilt = 0.15 * curl - 0.10 * look - 0.125 * stretch + 0.09 * gulp - 0.06 * hop + 0.07 * thud
    p.action.x = (0.19 + 0.025 * breath) * curl + 0.18 * gulp + 0.17 * thud - 0.06 * hop
    p.action.x += 0.05 * pulse
    p.action.y = 0.30 * look + 0.80 * stretch + 0.55 * hop
    p.action.z = 0.030 * sin((t - 134) * 0.115) * bask
    // Pitch and roll turn about the soles. Raise the root by the amount the
    // leading edge of the footprint would otherwise sink.
    let pitch = sin(p.tilt)
    p.lift = max(0.30 * pitch, -0.36 * pitch) + 0.40 * abs(sin(p.action.z)) + 0.27 * hop
    p.flash = 0.05 * pulse + 0.17 * env(213, 218, 222, 244)
    return p
  }
}

// MARK: Moonlight timing

private struct Moonrise: Heavenly {
  static let span: Float = 268
  static let full: Float = 122
  static let tears: [Float] = [150, 168, 186]
  static let fall: Float = 17
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * Self.span / max(1, beat.statusDuration) }

  var night: Float { env(4, 46, 222, 262) }
  var grow: Float { smooth(t, 50, Self.full) }
  var wane: Float { smooth(t, 206, 244) }
  // Zero is full. The shadow leaves on one side and returns on the other.
  var phase: Float { 0.34 + 1.70 * (1 - grow) - 2.8 * wane }
  var pool: Float { smooth(t, 106, 142) * (1 - smooth(t, 220, 250)) }

  var pose: Pose {
    let bow = env(4, 26, 40, 62)
    let gaze = env(44, 78, 118, 140)
    let open = env(Self.full - 8, 136, 192, 214)
    var drink: Float = 0
    for d in Self.tears { drink += env(d - 1, d + 4, d + 5, d + 16) }
    let float = env(150, 176, 200, 224)
    let land = env(220, 225, 226, 240)
    let calm = env(228, 240, 246, 264)
    let sway = sin((t - 110) * 0.062)
    var p = Pose(position: .zero, yaw: 0.07 * sway * open)
    p.position.y = -0.045 * bow - 0.03 * open
    p.position.x = 0.03 * sway * open
    p.tilt = 0.12 * bow - 0.13 * gaze - 0.085 * open + 0.06 * drink + 0.055 * land - 0.04 * calm
    p.action.x = 0.13 * bow + 0.10 * drink + 0.11 * land + 0.05 * calm
    p.action.y = 0.30 * gaze + 0.58 * open
    p.action.z = 0.045 * sway * open
    let pitch = sin(p.tilt)
    p.lift = max(0.30 * pitch, -0.36 * pitch) + 0.40 * abs(sin(p.action.z))
    p.lift += float * (0.115 + 0.022 * sin(t * 0.12))
    p.flash = 0.07 * drink + 0.05 * float
    return p
  }
}

extension BattleBeat {
  func poseCorona(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "morning sun":
      guard casting && !missed else { return true }
      motion = Daybreak(self).pose
    case "moonlight":
      guard casting && !missed else { return true }
      motion = Moonrise(self).pose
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
// here and handed over back to front.
private final class Firmament {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  // Glow uses the flat middle of the trail brush: smooth, purely additive.
  enum Skin { case solid, glass, glow }
  static let glowBrush = C(0.5, -0.1, 1, 0)
  let mark, axis, eye, wide, deep: V
  let side: Float
  let up = V(0, 1, 0)
  var sun = simd_normalize(V(-0.42, 0.86, 0.36))
  private var corners = [BattleInk.Vertex]()
  // Depth in the high half, corner index in the low half.
  private var order = [UInt64]()

  init(_ beat: BattleBeat, _ motion: Pose, _ root: V, _ target: V, _ view: V, _ axis: V) {
    self.axis = axis
    side = beat.side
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

  func at(_ x: Float, _ y: Float, _ z: Float) -> V { mark + wide * x + up * y + deep * z }
  func out(_ a: Float) -> V { wide * cos(a) + deep * sin(a) }

  private func key(_ sum: V, _ bias: Float, _ index: Int) -> UInt64 {
    let far = max(0, length(eye - sum / 3) + bias)
    return UInt64(UInt32(min(far, 400) * 1_000_000)) << 32 | UInt64(index)
  }

  func add(_ a: BattleInk.Vertex, _ b: BattleInk.Vertex, _ c: BattleInk.Vertex, _ bias: Float = 0) {
    order.append(key(a.position + b.position + c.position, bias, corners.count))
    corners.append(a)
    corners.append(b)
    corners.append(c)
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
    let brush = skin == .glow ? Self.glowBrush : C.zero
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
        if skin != .solid, dot(n, eye - p) < 0 { n = -n }
        skinned.append(
          .init(position: p, color: paint(p, n, Float(i) / Float(nu), Float(j) / Float(nv)), brush: brush))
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
          guard length_squared(face) > 1e-14 else { continue }
          if skin == .solid, dot(face, eye - x.position) <= 0 { continue }
          add(x, y, z, bias)
        }
      }
    }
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

  // Wound so that the outside is the lit side.
  func ball(
    _ center: V, _ radii: V, _ q: simd_quatf = simd_quatf(angle: 0, axis: V(0, 1, 0)),
    detail: Int = 8, bias: Float = 0, bump: (V) -> Float = { _ in 1 }, _ paint: (V, V, V) -> C
  ) {
    func dir(_ u: Float, _ v: Float) -> V {
      let a = u * 2 * .pi
      let b = v * .pi
      return V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
    }
    patch(
      detail, max(4, detail * 2 / 3), loop: true, bias: bias,
      { u, v in
        let n = dir(u, v)
        return center + q.act(n * radii * bump(n))
      }, { p, n, u, v in paint(p, n, dir(u, v)) })
  }

  // Lacquer: a coloured body under a tight window of sky.
  func lacquer(_ p: V, _ n: V, _ hue: V, _ shade: V, _ alpha: Float = 1) -> C {
    let view = normalize(eye - p)
    let key = smooth(dot(n, sun), -0.45, 0.85)
    let rim = powf(1 - min(1, max(0, dot(n, view))), 3)
    let hot = smooth(dot(n, normalize(sun + view)), 0.90, 0.985)
    let c = shade + (hue - shade) * key + (hue + V(repeating: 0.25)) * (0.30 * rim) + V(repeating: 0.6 * hot)
    return C(simd_min(c, V(repeating: 1)), alpha)
  }

  // Petals pass some of the light through instead of throwing it back.
  func petal(_ n: V, _ hue: V, _ shade: V) -> C {
    let key = smooth(abs(dot(n, sun)), 0.05, 0.98)
    return C(simd_min(mix(shade, hue, 0.22 + 0.78 * key), V(repeating: 1)), 1)
  }

  // Polished gold reflects a horizon: lit sky above, umber hills below.
  func gold(_ p: V, _ n: V, _ glow: Float) -> V {
    let view = normalize(eye - p)
    let ray = n * (2 * dot(n, view)) - view
    let sky = smooth(ray.y, 0.02, 0.62)
    let soil = smooth(-ray.y, 0.05, 0.7)
    let dark = V(0.34, 0.075, 0.005)
    let body = V(0.95, 0.42, 0.035)
    var c = dark + (body - dark) * smooth(ray.y, -0.12, 0.32)
    c += (V(1, 0.80, 0.33) - c) * (sky * sky * 0.8)
    c += V(0.30, 0.10, 0.008) * (0.6 * soil)
    c += V(repeating: 0.7) * smooth(dot(ray, sun), 0.88, 0.99)
    c += (V(1, 0.56, 0.10) - c * 0.55) * glow
    return simd_min(c, V(repeating: 1))
  }

  // A soft round light. The rim may be shaped by angle.
  func halo(
    _ center: V, _ x: V, _ y: V, _ hue: V, _ power: Float, sides: Int = 28, rows: Int = 5, inner: Float = 0,
    bias: Float = 0, _ rim: (Float) -> Float = { _ in 1 }
  ) {
    guard power > 0.003 else { return }
    patch(
      sides, rows, loop: true, skin: .glow, bias: bias,
      { u, v in
        let a = u * 2 * .pi
        let r = inner + (rim(a) - inner) * v
        return center + (x * cos(a) + y * sin(a)) * r
      },
      { _, _, _, v in
        let k = (1 - v) * (1 - v)
        return C(hue, power * k * (0.35 + 0.65 * k))
      })
  }

  // Four fine spokes and a small bloom. Every edge falls to black.
  func glint(_ p: V, _ size: Float, _ hue: V, _ power: Float, turn: Float = 0) {
    guard size > 0.002, power > 0.004 else { return }
    let view = normalize(eye - p)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    let hot = BattleInk.Vertex(position: p, color: C(hue + V(repeating: 0.8), power * 1.9), brush: Self.glowBrush)
    for i in 0..<4 {
      let a = turn + Float(i) * .pi / 2
      let along = x * cos(a) + y * sin(a)
      let across = cross(view, along)
      let reach = size * (i % 2 == 0 ? 0.62 : 1)
      let tip = BattleInk.Vertex(position: p + along * reach, color: C(hue, 0), brush: Self.glowBrush)
      let l = BattleInk.Vertex(position: p + (along + across) * (size * 0.075), color: C(hue, power * 0.2), brush: Self.glowBrush)
      let r = BattleInk.Vertex(position: p + (along - across) * (size * 0.075), color: C(hue, power * 0.2), brush: Self.glowBrush)
      add(hot, l, tip)
      add(hot, tip, r)
    }
    if size > 0.06 { halo(p, x * (size * 0.42), y * (size * 0.42), hue, power * 0.7, sides: 7, rows: 2) }
  }

  // A clear bead, painted by the soap-film brush.
  func bead(_ p: V, _ size: Float, _ hue: V, _ power: Float) {
    guard size > 0.002 else { return }
    let view = normalize(eye - p)
    let x = normalize(cross(up, view))
    let y = cross(view, x)
    func corner(_ a: Float, _ b: Float) -> BattleInk.Vertex {
      .init(position: p + (x * a + y * b) * size, color: C(hue, power), brush: C(a, b, 12, 0))
    }
    let (a, b, c, d) = (corner(-1, -1), corner(1, -1), corner(1, 1), corner(-1, 1))
    add(a, b, c)
    add(a, c, d)
  }

  // Tints everything beyond it exactly once: an upright pane in front of the
  // user that turns forward along the ground under the lens.
  func wash(_ hue: V, _ alpha: Float) {
    guard alpha > 0.003 else { return }
    let near: Float = 2.15
    let sill: Float = 0.15
    for i in 0..<8 {
      let a = -16 + Float(i) * 4
      func v(_ x: Float, _ y: Float, _ z: Float) -> BattleInk.Vertex {
        .init(position: at(x, y, z), color: C(hue, alpha))
      }
      let b = a + 4
      add(v(a, sill, near), v(b, sill, near), v(b, 14, near))
      add(v(a, sill, near), v(b, 14, near), v(a, 14, near))
      add(v(a, sill, near), v(b, sill, near), v(b, sill, 14))
      add(v(a, sill, near), v(b, sill, 14), v(a, sill, 14))
    }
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
}

private func mix(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> { a + (b - a) * t }
private func scatter(_ x: Float) -> Float {
  let s = sin(x * 12.9898 + 4.1) * 43758.547
  return s - floor(s)
}

extension BattleInk {
  mutating func drawCorona(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "morning sun":
      let m = Daybreak(beat)
      guard !beat.missed, m.t > 3, m.t < 253 else { return true }
      morningSun(m, Firmament(beat, m.pose, root, target, view, axis), root)
    case "moonlight":
      let m = Moonrise(beat)
      guard !beat.missed, m.t > 4, m.t < 265 else { return true }
      moonlight(m, Firmament(beat, m.pose, root, target, view, axis), root)
    default: return false
    }
    return true
  }

  // MARK: Shared pieces

  // The sky behind the user: a bowed curtain that melts away at every edge,
  // and sooner on the side where the opponent stands.
  private func curtain(_ f: Firmament, _ radius: Float, _ skin: Firmament.Skin = .glass, _ paint: (Float, Float) -> C) {
    f.patch(
      30, 14, skin: skin, bias: 3,
      { u, v in
        let a = (u - 0.5) * 2.7
        return f.at(sin(a) * radius * 1.35, 0.06 + 3.7 * v, 0.55 - cos(a) * radius)
      },
      { _, _, u, v in
        let x = (u - 0.5) * 2 * f.side
        var c = paint(u, v)
        let edge = x > 0 ? 1 - smooth(x, 0.10, 0.66) : 1 - smooth(-x, 0.42, 1)
        c.w *= edge * (1 - smooth(v, 0.50, 1)) * smooth(v, 0.01, 0.20)
        return c
      })
  }

  // A low flower on a short stem: cupped petals round a beaded eye.
  private func flower(
    _ f: Firmament, _ foot: V, size: Float, open: Float, petals: Int, lean: V,
    _ tip: V, _ heart: V, _ shade: V, _ eye: V
  ) {
    guard size > 0.01 else { return }
    let head = foot + f.up * (1.05 * size) + lean * (0.35 * size)
    var stem = [V]()
    for i in 0...3 {
      let u = Float(i) / 3
      stem.append(foot + f.up * (1.05 * size * u) + lean * (0.35 * size * u * u))
    }
    f.cord(stem, sides: 5, { _ in 0.045 * size }) { p, n, _ in
      f.lacquer(p, n, V(0.42, 0.74, 0.22), V(0.05, 0.24, 0.12))
    }
    let axis = normalize(f.up + lean * 0.55 + f.deep * 0.35)
    let x = normalize(cross(axis, f.deep))
    let y = cross(x, axis)
    for i in 0..<petals {
      let a0 = (Float(i) + 0.5) * 2 * .pi / Float(petals)
      let out = x * cos(a0) + y * sin(a0)
      let across = cross(axis, out)
      f.patch(
        2, 6, skin: .glass,
        { u, v in
          let s = u * 2 - 1
          let w = (0.60 / Float(petals) * 4.6) * powf(sin(.pi * powf(0.07 + 0.86 * v, 0.80)), 0.8) * (0.4 + 0.6 * open)
          let lift = 0.86 * (1 - open) * v + open * (0.30 * v - 0.36 * v * v) + 0.12 * s * s * w
          let reach = v * (0.22 + 0.62 * open) + 0.04
          return head + (out * reach + across * (s * w * 0.72) + axis * lift) * size
        },
        { p, n, u, v in
          let vein = 1 - smooth(abs(u - 0.5), 0, 0.17)
          let c = mix(mix(heart, tip, smooth(v, 0.10, 0.62)), heart, 0.32 * vein * (1 - v))
          return f.petal(n, c * (0.90 + 0.10 * v), mix(shade, heart, 0.35 * (1 - v)))
        })
    }
    f.ball(head + axis * (0.07 * size), V(repeating: 0.15 * size), detail: 7, bias: -0.02) { p, n, _ in
      f.lacquer(p, n, eye, eye * V(0.62, 0.42, 0.4))
    }
  }

  // MARK: Morning Sun

  private mutating func morningSun(_ m: Daybreak, _ f: Firmament, _ root: V) {
    let t = m.t
    let up = f.up
    let gone = smooth(t, 226, 252)
    let warm = smooth(t, 44, Daybreak.dawn) * (1 - smooth(t, 204, 246))
    let chill = m.env(4, 30, 46, 112)
    let chest = root + up * 0.58
    // The disc comes up through the turf behind the user, then folds to a
    // seed and is taken in between the shoulders.
    let home = f.at(-0.10 * f.side, -0.66 + 2.08 * m.rise + 0.07 * smooth(t, 110, 190), -0.95)
    let dive = smooth(t, 203, Daybreak.seed)
    let sun = mix(home, chest, dive) + up * (0.52 * 4 * dive * (1 - dive))
    let disc = (0.50 + 0.022 * m.pulse) * (1 - 0.86 * m.fold) * (1 - smooth(t, 214, 219))
    let face = normalize(f.deep + up * 0.20)
    let x = f.wide
    let y = cross(face, x)

    // Light on the bodies. Without a direction the pressure ring stays off.
    var light = Impact()
    if t > 34 {
      // Kept inside the disc: the hot spot is hidden and bodies get a rim.
      let arrive = m.env(Daybreak.seed - 5, Daybreak.seed + 2, Daybreak.seed + 5, 246)
      light = Impact(
        source: C(sun - f.deep * 0.1, 1.5),
        impulse: C(0, 0, 0, (2.3 * warm + 0.8 * m.pulse) * (1 - m.fold) + 1.0 * arrive),
        tint: C(1, 0.60, 0.20, 1))
    }
    illuminate(light)
    let wave = smooth(t, Daybreak.dawn - 6, 172)
    let quake = m.env(28, 48, 76, 110)
    bend(
      -f.axis, C(f.at(0, 0.1, -0.6), 0.45 * quake),
      C(f.mark + f.axis * (1.9 * wave) + up * 0.1, 0.70 * 4 * wave * (1 - wave)))

    // Blue hour, rose, then clear gold.
    f.wash(V(0.07, 0.10, 0.27), 0.46 * chill)
    curtain(f, 2.0) { u, v in
      C(mix(V(0.36, 0.26, 0.52), V(0.13, 0.15, 0.40), smooth(v, 0.05, 0.5)), 0.46 * chill)
    }
    // Colour climbs from the grass as light, so the wood stays readable.
    curtain(f, 1.95, .glow) { u, v in
      let heat = smooth(t, 44, 116)
      let band = 1 + 0.18 * sin(u * 23 + v * 9) + 0.12 * sin(u * 51 - v * 17)
      let low = exp(-max(0, v - 0.08) * (9 - 4.5 * heat))
      let high = exp(-(v - 0.30) * (v - 0.30) * 16)
      let c = V(1, 0.56, 0.15) * (low * 0.95) + V(0.95, 0.26, 0.24) * (high * 0.42 * (1 - 0.45 * heat) * band)
      return C(c, 0.95 * warm * (0.9 + 0.25 * m.pulse))
    }
    f.pour(&self)

    // Long soft shafts turn slowly behind the disc.
    let shine = smooth(t, 96, 130) * (1 - m.fold)
    if shine > 0.01 {
      for i in 0..<14 {
        let k = Float(i)
        let a = k * 0.4488 + 0.0035 * t + 0.10 * sin(k * 5)
        let w: Float = 0.075 + 0.055 * abs(sin(k * 2.7))
        let reach = (1.75 + 0.75 * abs(cos(k * 1.9))) * shine
        let power = (0.62 + 0.24 * sin(k * 3 + t * 0.05) + 0.25 * m.pulse) * shine
        f.patch(
          4, 5, skin: .glow, bias: 1,
          { u, v in
            let b = a + (u - 0.5) * 2 * w
            return sun - face * 0.16 + (x * cos(b) + y * sin(b)) * (0.42 + (reach - 0.42) * v)
          }, { _, _, u, v in C(1, 0.66, 0.22, power * (1 - v) * (1 - v) * sin(.pi * u)) })
      }
    }
    if disc > 0.01 {
      let flare = 0.55 * smooth(t, 60, 120) + 0.35 * m.pulse + 0.5 * m.env(114, 124, 126, 148)
      f.halo(sun - face * 0.12, x, y, V(1, 0.55, 0.16), (0.7 + flare) * smooth(t, 34, 70), sides: 48, inner: disc * 0.8, bias: 0.6) { a in
        disc * (2.0 + 0.10 * sin(a * 9 + t * 0.06) + 0.08 * sin(a * 14 - t * 0.09))
      }
    }
    sunburst(f, m, sun, x, y, face, disc)
    // The turf glows where the disc is coming through.
    let spill = m.env(34, 58, 96, 140)
    f.halo(f.at(-0.10 * f.side, 0.15, -0.80), f.wide, f.deep * 0.62, V(1, 0.56, 0.14), 1.5 * spill, sides: 32) { a in
      1.15 + 0.10 * sin(a * 7 + t * 0.05)
    }
    f.pour(&self)

    fingers(f, m, warm)
    dew(f, m, chest)
    // The seed lands and rings outward once.
    let ring = (t - Daybreak.seed) / 24
    if ring > 0, ring < 1 {
      f.halo(chest + f.deep * 0.34, x, up, V(1, 0.68, 0.24), 1.1 * (1 - ring), sides: 32) { _ in 0.35 + 0.65 * ring }
      let r = 0.30 + 1.20 * smooth(ring, 0, 1)
      f.patch(
        48, 4, loop: true, skin: .glow,
        { u, v in f.mark + f.out(u * 2 * .pi) * (r + 0.16 * (v - 0.5)) + up * (0.13 + 0.10 * sin(.pi * v) * (1 - ring)) },
        { _, _, _, v in C(1, 0.70, 0.24, 1.2 * (1 - ring) * sin(.pi * v)) })
    }
    // Marigolds keep a little of the morning after it has gone.
    for i in 0..<9 {
      let k = Float(i)
      let a = k * 0.698 + 0.35 + 0.16 * sin(k * 7)
      let start = 128 + 6.5 * abs(k - 4) + 3 * scatter(k)
      let size = (0.145 + 0.045 * scatter(k + 3)) * m.pop(start, 20) * (1 - smooth(t, 232 + k, 243 + k))
      let foot = f.mark + f.out(a) * (0.92 + 0.30 * scatter(k + 8)) + up * 0.05
      let nod = f.out(a) * (0.35 + 0.12 * sin(t * 0.06 + k))
      flower(
        f, foot, size: size, open: smooth(t, start + 8, start + 34), petals: 8, lean: nod,
        V(1, 0.62, 0.05), V(0.95, 0.22, 0.012), V(0.62, 0.14, 0.008), V(0.34, 0.08, 0.01))
    }
    for i in 0..<16 {
      let k = Float(i)
      let u = (t - 214 - 0.7 * k) / (22 + 12 * scatter(k))
      guard u > 0, u < 1 else { continue }
      let a = k * 2.4
      let p = chest + f.out(a) * (0.30 + 0.75 * u) + up * (0.9 * u - 0.55 * u * u + 0.35 * (scatter(k + 5) - 0.5))
      f.glint(p, 0.15 * sin(.pi * u), V(1, 0.72, 0.28), 0.9 * (1 - gone), turn: k + u)
    }
    f.pour(&self)
  }

  // A gilded sun: a live, granulated face inside two rows of beaten rays.
  private func sunburst(_ f: Firmament, _ m: Daybreak, _ sun: V, _ x: V, _ y: V, _ face: V, _ disc: Float) {
    guard disc > 0.008 else { return }
    let t = m.t
    let spin = 0.0042 * t
    let bright = 0.10 + 0.22 * smooth(t, 90, 126) + 0.26 * m.pulse
    for layer in 0..<2 {
      let count = 12
      for i in 0..<count {
        let k = Float(i)
        let a = (k + (layer == 0 ? 0.5 : 0)) * 2 * .pi / Float(count) + spin
        // Open from the bottom, up both sides, to the crown.
        let fromFoot = abs(atan2(cos(a), -sin(a))) / .pi
        let start = 84 + 24 * fromFoot + (layer == 0 ? 7 : 0)
        let open = m.pop(start, 17) * (1 - smooth(t, 188 + 9 * (1 - fromFoot), 199 + 9 * (1 - fromFoot)))
        guard open > 0.02 else { continue }
        let out = x * cos(a) + y * sin(a)
        let across = cross(face, out)
        let long = (layer == 0 ? 0.84 : 0.70) * open * (1 + 0.10 * m.pulse) * disc / 0.5
        let base = disc * (layer == 0 ? 0.86 : 0.90)
        let half: Float = layer == 0 ? 0.092 : 0.118
        // Rays stand up out of the plane while they unfold.
        let hinge = (1 - min(1, open)) * 1.2
        let away = out * cos(hinge) + face * sin(hinge)
        let wavy: Float = layer == 0 ? 0.050 : 0
        f.patch(
          4, layer == 0 ? 14 : 5, skin: .glass, bias: layer == 0 ? 0.10 : 0.04,
          { u, v in
            let s = u * 2 - 1
            let w = half * (layer == 0 ? powf(1 - v, 0.62) * (0.82 + 0.6 * v) : (1 - v))
            let sway = wavy * sin(v * 8.6 - 0.5) * smooth(v, 0.05, 0.4)
            let ridge = 0.075 * (1 - abs(s)) * (1 - 0.8 * v)
            return sun + away * (base + long * 0.62 * v) + across * (s * w + sway) + face * (ridge - (layer == 0 ? 0.05 : 0))
          },
          { p, n, u, v in
            let c = f.gold(p, n, bright * (1 - 0.6 * v) + 0.10)
            let edge = smooth(abs(u - 0.5) * 2, 0.55, 1)
            return C(mix(c, V(0.62, 0.15, 0.01), 0.45 * edge), 1)
          })
      }
    }
    // A turned rim, then the face.
    f.patch(
      56, 8, loop: true, bias: -0.02,
      { u, v in
        let a = u * 2 * .pi
        let b = v * 2 * .pi
        let bead = 1 + 0.16 * cos(a * 36)
        let r = disc * (0.99 + 0.062 * bead * cos(b))
        return sun + (x * cos(a) + y * sin(a)) * r + face * (0.045 + disc * 0.075 * bead * sin(b))
      }, { p, n, _, _ in C(f.gold(p, n, bright), 1) })
    let q = simd_quatf(angle: 0.006 * t, axis: V(0, 1, 0))
    f.ball(sun, V(repeating: disc * 0.95), detail: 48, bias: -0.06) { p, n, d in
      let s = q.act(d) * 7
      let swirl = sin(s.x * 1.3 + 2.1 * sin(s.y * 0.9 + t * 0.03)) + sin(s.y * 1.7 - 1.8 * sin(s.z * 1.1 - t * 0.04))
      let grain = sin(s.x * 4.1 + swirl) * sin(s.y * 4.7 - swirl * 1.3) * sin(s.z * 4.3)
      let mu = max(0, dot(n, normalize(f.eye - p)))
      let limb = 1 - powf(mu, 0.62)
      var c = mix(V(1, 0.66, 0.15), V(1, 0.36, 0.025), min(1, 1.25 * limb))
      c = mix(c, V(0.82, 0.12, 0.006), smooth(limb, 0.42, 1) * 0.9)
      c = mix(c, V(0.93, 0.22, 0.012), 0.66 * smooth(swirl, 0.25, 1.5))
      c = mix(c, V(1, 0.90, 0.42), 0.55 * smooth(-swirl, 0.7, 1.7) * mu)
      c += V(0.03, 0.11, 0.09) * grain
      c = mix(c, V(1, 0.88, 0.40), 0.30 * m.pulse * mu)
      return C(simd_clamp(c, V.zero, V(repeating: 1)), 1)
    }
  }

  // First light reaches across the grass on both sides of the user, who
  // leaves a gap in it.
  private func fingers(_ f: Firmament, _ m: Daybreak, _ warm: Float) {
    let reach = smooth(m.t, 96, 138)
    guard reach > 0.01, warm > 0.01 else { return }
    for i in 0..<9 {
      let k = Float(i) - 4
      if i == 4 { continue }
      let a = .pi / 2 + k * 0.27
      let power = warm * (0.46 + 0.12 * sin(k * 4 + m.t * 0.04) + 0.22 * m.pulse)
      f.patch(
        4, 8, skin: .glow,
        { u, v in
          let b = a + (u - 0.5) * (0.17 + 0.03 * sin(k * 3))
          return f.at(0, 0.14, -0.9) + f.out(b) * (0.55 + 2.9 * reach * v)
        }, { _, _, u, v in C(1, 0.68, 0.20, power * sin(.pi * u) * smooth(v, 0, 0.18) * (1 - v)) })
    }
  }

  // Cold beads sit in the grass. Daylight turns them gold and they climb.
  private func dew(_ f: Firmament, _ m: Daybreak, _ chest: V) {
    let t = m.t
    for i in 0..<18 {
      let k = Float(i)
      let a = k * 2.39996 + 0.5
      let r = 0.56 + 0.86 * scatter(k)
      let seat = f.mark + f.out(a) * r + f.up * (0.17 + 0.05 * scatter(k + 9))
      let form = m.pop(6 + 1.6 * k, 16)
      let u = min(1, max(0, (t - 126 - 3.1 * k) / 40))
      guard form > 0, u < 1 else { continue }
      let gild = smooth(t, 98, 128)
      let lift = u * u * (3 - 2 * u)
      let spin = a + 3.9 * lift
      let ring = r * (1 - lift) + 0.24 * lift
      let height = seat.y + (chest.y + 0.12 - seat.y) * lift + 0.55 * sin(.pi * lift)
      let p = V(chest.x, height, chest.z) * lift + V(f.mark.x, height, f.mark.z) * (1 - lift) + f.out(spin) * ring
      let size = (0.036 + 0.017 * scatter(k + 2)) * form * (1 - 0.5 * smooth(u, 0.7, 1))
      let hue = mix(V(0.62, 0.82, 1), V(1, 0.72, 0.20), gild)
      f.ball(p, V(repeating: size * 0.92), detail: 9) { q, n, _ in
        let view = normalize(f.eye - q)
        let spec = smooth(dot(n, normalize(f.sun + view)), 0.90, 0.97)
        // Light gathers on the far side of a clear bead.
        let cup = smooth(-dot(n, f.sun), -0.35, 0.85)
        let clear = mix(V(0.16, 0.30, 0.42), V(0.78, 0.92, 1), cup) + V(repeating: 0.9 * spec)
        return C(simd_min(mix(clear, f.gold(q, n, 0.34), gild), V(repeating: 1)), 0.88 + 0.12 * gild)
      }
      let wink = powf(max(0, sin(t * 0.09 + k * 2.1)), 6)
      f.glint(p + f.up * (size * 0.4), size * (1.4 + 3 * u + 2.4 * wink), hue, 0.55 * wink * form + 0.7 * smooth(u, 0, 0.2), turn: 0)
      if u > 0.02 {
        var line = [V]()
        for j in 0...8 {
          let w = max(0, u - 0.17 * Float(j) / 8)
          let l = w * w * (3 - 2 * w)
          let g = r * (1 - l) + 0.24 * l
          let h = seat.y + (chest.y + 0.12 - seat.y) * l + 0.55 * sin(.pi * l)
          line.append(V(chest.x, h, chest.z) * l + V(f.mark.x, h, f.mark.z) * (1 - l) + f.out(a + 3.9 * l) * g)
        }
        f.patch(
          2, 8, skin: .glow,
          { s, v in
            let j = Int((v * 8).rounded())
            let d = line[max(0, j - 1)] - line[min(8, j + 1)]
            let w = cross(d, f.eye - line[j])
            let e = length_squared(w) > 1e-10 ? normalize(w) : f.up
            return line[j] + e * ((s - 0.5) * 0.055)
          }, { _, _, s, v in C(1, 0.66, 0.20, 1.1 * (1 - v) * sin(.pi * s)) })
      }
    }
  }

  // MARK: Moonlight

  private struct Lunar {
    static let craters: [(V, Float)] = {
      var out = [(V, Float)]()
      let hand: [(Float, Float, Float)] = [
        (0.42, 0.30, 0.30), (-0.30, -0.44, 0.34), (0.16, -0.62, 0.22), (-0.62, 0.10, 0.20),
        (0.58, -0.28, 0.19), (-0.12, 0.62, 0.21), (0.10, 0.08, 0.15), (-0.40, 0.46, 0.14),
        (0.30, -0.24, 0.12), (0.72, 0.18, 0.15), (-0.08, -0.22, 0.11), (0.28, 0.66, 0.13),
        (-0.66, -0.32, 0.16), (-0.24, 0.20, 0.10), (0.48, -0.58, 0.11), (-0.46, -0.12, 0.09),
        (0.02, 0.38, 0.09), (-0.02, -0.86, 0.13), (0.24, 0.44, 0.07), (0.44, 0.02, 0.08),
      ]
      for (x, y, r) in hand {
        out.append((normalize(V(x, y, sqrt(max(0.02, 1 - x * x - y * y)))), r))
      }
      return out
    }()

    // Local normal and pigment for a direction on the sphere.
    static func surface(_ d: V) -> (V, Float) {
      var n = d
      var tone: Float = 1
      let s = d * 2.6
      let sea = sin(s.x * 1.4 + 1.3 * sin(s.y * 1.2 + 0.6)) + sin(s.y * 1.6 - 1.1 * sin(s.x * 1.5 + 2)) + 0.35 * sin(s.x * 5 + s.y * 4)
      tone -= 0.30 * smooth(sea, 0.15, 1.15)
      for (c, r) in craters {
        let along = dot(d, c)
        guard along > cos(r * 1.5) else { continue }
        let radial = d - c * along
        let q = acos(min(1, along)) / r
        guard q > 0.001 else { continue }
        let bowl = smooth(q, 0.25, 0.80) * (1 - smooth(q, 0.86, 1.0))
        let rim = smooth(q, 0.94, 1.08) * (1 - smooth(q, 1.12, 1.5))
        // The very middle of a crater is flat and has no outward direction.
        if q > 0.2 { n += normalize(radial) * (0.62 * rim - 0.85 * bowl) }
        tone += 0.10 * rim - 0.15 * (1 - smooth(q, 0.6, 0.95))
      }
      return (normalize(n), tone)
    }
  }

  private mutating func moonlight(_ m: Moonrise, _ f: Firmament, _ root: V) {
    let t = m.t
    let up = f.up
    let night = m.night
    let lit = m.grow * (1 - m.wane)
    let come = smooth(t, 22, 104)
    let leave = smooth(t, 206, 248)
    let shown = smooth(t, 22, 52) * (1 - smooth(t, 224, 246))
    let moon = f.at(
      -f.side * (0.98 - 0.62 * come + 0.45 * leave),
      1.42 + 0.72 * come + 0.16 * leave + 0.02 * sin(t * 0.045), -0.62)
    let radius: Float = 0.34 + 0.15 * smooth(t, 34, 118) - 0.20 * leave
    f.sun = normalize(moon - f.at(0, 0.3, 0) + f.deep * 1.3)

    var tears: Float = 0
    for d in Moonrise.tears { tears += m.env(d - 1, d + 3, d + 4, d + 20) }
    illuminate(
      Impact(
        source: C(moon - f.deep * 0.1, 1.5), impulse: C(0, 0, 0, 2.5 * lit + 0.9 * tears),
        tint: C(0.46, 0.66, 1, 1)))
    let hush = smooth(t, 104, 158)
    bend(f.axis, C(f.mark + f.axis * (1.7 * hush) + up * 0.1, 0.42 * 4 * hush * (1 - hush)), C(f.mark + up * 0.1, 0.22 * tears))

    // Night closes over the clearing.
    f.wash(V(0.018, 0.035, 0.145), 0.60 * night)
    curtain(f, 2.0) { u, v in
      let c = mix(V(0.10, 0.20, 0.42), V(0.020, 0.028, 0.135), smooth(v, 0.05, 0.55))
      let milky = max(0, 1 - abs(v - 0.30 - 0.5 * (u - 0.35)) * 6) * (0.6 + 0.4 * sin(u * 37 + v * 21))
      return C(c + V(0.10, 0.12, 0.24) * (milky * m.grow), 0.82 * night)
    }
    f.pour(&self)
    for i in 0..<46 {
      let k = Float(i)
      let a = (scatter(k) - 0.5) * 2.0
      let h = 0.75 + 2.1 * scatter(k + 60)
      let on = m.pop(24 + 58 * scatter(k + 30), 10) * (1 - smooth(t, 214 + 30 * scatter(k + 11), 226 + 30 * scatter(k + 11)))
      let p = f.at(sin(a) * 2.6, h, 0.62 - cos(a) * 1.95)
      let fade = (1 - smooth(abs(a), 0.70, 1.0)) * (1 - smooth(h, 2.0, 2.85))
      let big: Float = i % 7 == 0 ? 0.13 : 0.055
      let hue = i % 5 == 0 ? V(1, 0.82, 0.60) : V(0.66, 0.80, 1)
      f.glint(p, big * on, hue, fade * (0.75 + 0.35 * sin(t * 0.17 + k * 3)), turn: 0)
    }
    f.pour(&self)

    // Halo, moon, then the light it lets down.
    let face = normalize(f.deep + up * 0.10)
    let x = f.wide
    let y = cross(face, x)
    f.halo(moon - face * 0.1, x, y, V(0.42, 0.62, 1), shown * (0.35 + 0.75 * lit + 0.25 * tears), sides: 40, inner: radius * 0.86) { _ in radius * 2.5 }
    if lit > 0.02 {
      // The ring that ice crystals draw round a full moon.
      let r = radius * (1.75 + 0.12 * (1 - lit))
      f.patch(
        48, 4, loop: true, skin: .glow,
        { u, v in moon - face * 0.12 + (x * cos(u * 2 * .pi) + y * sin(u * 2 * .pi)) * (r + 0.20 * (v - 0.5)) },
        { _, _, _, v in C(mix(V(1, 0.80, 0.62), V(0.50, 0.74, 1), v), 0.13 * lit * sin(.pi * v)) })
    }
    f.pour(&self)
    let sky = V(sin(m.phase), 0.16, cos(m.phase))
    let sunward = normalize(x * (-f.side * sky.x) + up * sky.y + f.deep * sky.z)
    let turn = 0.10 * sin(t * 0.012)
    // Only the half that faces the lens, on rings that crowd toward the limb.
    let toward = normalize(f.eye - moon)
    let ex = normalize(cross(up, toward))
    let ey = cross(toward, ex)
    func ball(_ u: Float, _ v: Float) -> V {
      let a = -u * 2 * .pi
      let b = v * 1.64
      return (ex * cos(a) + ey * sin(a)) * sin(b) + toward * cos(b)
    }
    f.patch(
      72, 26, loop: true, skin: .glass,
      { u, v in moon + ball(u, v) * (radius * smooth(shown, 0, 0.6)) },
      { p, _, u, v in
        let n = ball(u, v)
        let q = simd_quatf(angle: turn, axis: up)
        let (bump, tone) = Lunar.surface(q.act(V(dot(n, x), n.y, dot(n, f.deep))))
        let l = q.inverse.act(bump)
        let world = x * l.x + up * l.y + f.deep * l.z
        let day = smooth(dot(world, sunward), -0.02, 0.74) * smooth(dot(n, sunward), -0.12, 0.22)
        let mu = max(0, dot(n, toward))
        let ash = V(0.045, 0.075, 0.19) * (0.6 + 0.6 * tone) + V(0.08, 0.17, 0.40) * powf(max(0, 1 - mu), 2.5)
        var c = mix(V(0.30, 0.37, 0.58), V(0.97, 0.95, 0.86), smooth(tone, 0.62, 1.08))
        c = mix(ash, c, day)
        return C(simd_min(c * (1 + 0.06 * tears * day), V(repeating: 1)), smooth(shown, 0, 0.5))
      })
    f.pour(&self)

    let beam = m.env(110, 142, 198, 226)
    if beam > 0.01 {
      for shell in 0..<2 {
        let k = Float(shell)
        f.patch(
          30, 8, loop: true, skin: .glow,
          { u, v in
            let a = u * 2 * .pi
            let r = (radius * 0.80 + (1.02 - radius * 0.80) * v) * (1 - 0.38 * k)
            let c = mix(moon, f.mark + up * 0.12, v)
            return c + f.out(a) * r
          },
          { p, n, u, v in
            let edge = smooth(abs(dot(n, normalize(f.eye - p))), 0.05, 0.9)
            let curtain = 0.62 + 0.38 * sin(u * 2 * .pi * 5 + t * 0.03 + k * 2)
            return C(0.46, 0.66, 1, beam * (0.19 + 0.09 * tears) * curtain * edge * smooth(v, 0, 0.22) * (1 - 0.45 * v))
          })
      }
    }
    pool(f, m, moon, radius, tears)
    f.pour(&self)
    moonflowers(f, m)
    moonTears(f, m, moon, radius, root)
    moths(f, m)
    f.pour(&self)
  }

  // Dew gathers into one still sheet. It mirrors the moon until a drop lands.
  private func pool(_ f: Firmament, _ m: Moonrise, _ moon: V, _ radius: Float, _ tears: Float) {
    let size = 1.18 * m.pool
    guard size > 0.03 else { return }
    let t = m.t
    func rim(_ a: Float) -> Float { size * (1 + 0.045 * sin(3 * a + 0.7) + 0.03 * sin(5 * a - 1)) }
    func swell(_ r: Float) -> Float {
      var s = 0.05 * sin(r * 16 - t * 0.13)
      for d in Moonrise.tears {
        let h = t - d - 7
        guard h > 0, h < 46 else { continue }
        let front = 0.20 + 0.030 * h
        let k = (r - front) / 0.13
        s += 1.05 * exp(-k * k) * cos(k * 3.2) * (1 - h / 46)
      }
      return s
    }
    f.patch(
      48, 24, loop: true, skin: .glass, bias: 0.4,
      { u, v in
        let a = u * 2 * .pi
        let r = rim(a) * v
        return f.mark + f.out(a) * r + f.up * (0.125 + 0.018 * swell(r) * (1 - v))
      },
      { p, _, u, v in
        let a = u * 2 * .pi
        let slope = swell(v * size) + 0.04 * sin(p.x * 21 + t * 0.05) * sin(p.z * 17)
        let n = normalize(f.up - f.out(a) * (0.26 * slope))
        let view = normalize(f.eye - p)
        let ray = n * (2 * dot(n, view)) - view
        // The image sits between the feet and the lens, stretched along the
        // sheet the way a mirror lays it down, and shivers with each ring.
        let q = p - f.at(-0.16 * f.side, 0, 0.56)
        let lane = dot(q, f.wide) + 0.10 * slope
        let depth = dot(q, f.deep) * 0.60 + 0.16 * slope
        let miss = sqrt(lane * lane + depth * depth)
        let lit = m.grow * (1 - m.wane)
        let image = (1 - smooth(miss, 0.09, 0.26)) * lit
        let bloom = exp(-miss * miss * 7) * lit
        let sky = smooth(ray.y, 0.1, 0.9)
        var c = mix(V(0.030, 0.085, 0.25), V(0.004, 0.014, 0.065), sky)
        c += V(0.07, 0.15, 0.30) * bloom + V(0.46, 0.50, 0.50) * image
        c += V(0.32, 0.50, 0.78) * max(0, slope) * (0.45 + 0.5 * bloom)
        c += V(0.05, 0.11, 0.22) * smooth(v, 0.78, 0.92)
        return C(simd_min(c, V(repeating: 1)), 0.86 * smooth(m.pool, 0, 0.2) * (1 - smooth(v, 0.86, 1)))
      })
  }

  private func moonflowers(_ f: Firmament, _ m: Moonrise) {
    let t = m.t
    for i in 0..<11 {
      let k = Float(i)
      let a = k * 0.5712 + 0.2 + 0.13 * sin(k * 5)
      let start = 126 + 3.4 * k
      let size = (0.18 + 0.06 * scatter(k + 40)) * m.pop(start, 20) * (1 - smooth(t, 236 + 1.2 * k, 250 + 1.2 * k))
      let open = smooth(t, start + 8, start + 34) * (1 - 0.85 * smooth(t, 220 + k, 238 + k))
      let foot = f.mark + f.out(a) * (1.24 + 0.14 * scatter(k + 13)) + f.up * 0.05
      let nod = f.out(a) * (0.30 + 0.10 * sin(t * 0.05 + k)) - f.wide * 0.1
      flower(
        f, foot, size: size, open: open, petals: 5, lean: nod,
        V(0.86, 0.90, 1), V(0.40, 0.46, 0.96), V(0.26, 0.32, 0.74), V(1, 0.90, 0.52))
      f.halo(foot + f.up * size, f.wide, f.up, V(0.42, 0.60, 1), 0.38 * open * min(1, size * 6), sides: 12, rows: 2) { _ in 0.30 }
    }
  }

  // Three beads of quicksilver gather on the lower limb, let go, and run
  // down over the user as a bright hoop that becomes a ripple.
  private func moonTears(_ f: Firmament, _ m: Moonrise, _ moon: V, _ radius: Float, _ root: V) {
    let t = m.t
    for (i, land) in Moonrise.tears.enumerated() {
      let crown = V(root.x, root.y + 1.12, root.z) + f.deep * 0.10
      let lip = moon - f.up * (radius * 0.98) + f.deep * (radius * 0.28)
      let swell = smooth(t, land - Moonrise.fall - 20, land - Moonrise.fall)
      let u = min(1, max(0, (t - land + Moonrise.fall) / Moonrise.fall))
      if swell > 0.01, u < 1 {
        let p = mix(lip, crown, u * u)
        let size = 0.082 * swell * (i == 2 ? 1.25 : 1)
        let long = 1 + 0.9 * smooth(u, 0, 0.5) + 0.35 * swell * (1 - smooth(u, 0, 0.2))
        f.patch(
          16, 14, loop: true, bias: -0.4,
          { s, v in
            // A round belly under a long, thinning tail.
            let b = v * .pi
            let r = sin(b) * powf(sin(b / 2), 1.0 + 1.6 * (long - 1))
            let a = s * 2 * .pi
            return p + (f.wide * (cos(a) * r) + f.deep * (sin(a) * r) + f.up * (cos(b) * long * (b < .pi / 2 ? 1.5 : 1))) * size
          }
        ) { q, n, _, _ in
          let view = normalize(f.eye - q)
          let ray = n * (2 * dot(n, view)) - view
          var c = mix(V(0.14, 0.25, 0.60), V(0.80, 0.90, 1), smooth(ray.y, -0.25, 0.55))
          c += V(0.4, 0.5, 0.6) * powf(1 - min(1, max(0, dot(n, view))), 2.5)
          c += V(repeating: 0.9) * smooth(dot(ray, f.sun), 0.80, 0.97)
          return C(simd_min(c, V(repeating: 1)), 1)
        }
        f.glint(p - f.up * (size * 0.5) + f.deep * size, 0.20 * swell, V(0.62, 0.80, 1), 0.6, turn: 0)
      }
      let h = (t - land) / 30
      guard h > 0, h < 1 else { continue }
      let drop = smooth(h, 0, 0.62)
      let center = mix(crown, f.mark + f.up * 0.16, drop)
      let r = 0.10 + 0.56 * smooth(h, 0, 0.30) + 0.42 * smooth(h, 0.4, 1)
      let power = smooth(h, 0, 0.08) * (1 - smooth(h, 0.62, 1))
      f.patch(
        56, 5, loop: true, skin: .glow,
        { s, v in
          let a = s * 2 * .pi
          let flute = 0.030 * sin(a * 7 + Float(i)) * (1 - drop)
          return center + f.out(a) * (r + 0.02 * v) + f.up * (flute + 0.22 * v * (1 - 0.6 * drop))
        }, { _, _, _, v in C(0.52, 0.74, 1, 1.25 * power * powf(1 - v, 2.2) * smooth(v, -0.001, 0.12)) })
      // A crown splash of small beads.
      for j in 0..<12 {
        let k = Float(j)
        let a = k * .pi / 6 + Float(i)
        let e = h * 1.5
        guard e < 1 else { continue }
        let p = crown + f.out(a) * (0.12 + 0.62 * e) + f.up * (0.75 * e * (0.6 + 0.5 * scatter(k)) - 1.25 * e * e)
        f.bead(p, 0.034 * (1 - 0.5 * e) * (0.7 + 0.6 * scatter(k + 7)), V(0.70, 0.86, 1), 1 - smooth(e, 0.7, 1))
      }
      f.halo(crown, f.wide, f.up, V(0.60, 0.78, 1), 0.6 * (1 - smooth(h, 0, 0.42)), sides: 20) { _ in 0.42 + 0.3 * h }
    }
  }

  // Pale moths wake with the flowers and spiral up toward the light.
  private func moths(_ f: Firmament, _ m: Moonrise) {
    let t = m.t
    for i in 0..<5 {
      let k = Float(i)
      let start = 146 + 9 * k
      let u = (t - start) / (108 - 6 * k)
      guard u > 0, u < 1 else { continue }
      func path(_ u: Float) -> V {
        let a = k * 1.2566 + 0.4 + (i % 2 == 0 ? 1 : -1) * 4.4 * u
        let r = 1.18 - 0.30 * sin(.pi * u) + 0.06 * sin(u * 17 + k)
        return f.mark + f.out(a) * r + f.up * (0.30 + (1.15 + 0.22 * k) * u + 0.07 * sin(u * 21 + k * 2))
      }
      let p = path(u)
      var ahead = path(u + 0.01) - p
      ahead = length_squared(ahead) > 1e-10 ? normalize(ahead + f.up * 0.004) : f.wide
      let flat = normalize(cross(f.up, ahead))
      let top = cross(ahead, flat)
      let size = 0.125 * smooth(u, 0, 0.10) * (1 - smooth(u, 0.86, 1))
      let flap = 0.25 + 0.95 * (0.5 + 0.5 * sin(t * 0.52 + k * 1.7))
      for side: Float in [-1, 1] {
        for hind in [false, true] {
          let out = flat * (side * cos(flap)) + top * sin(flap)
          f.patch(
            5, 5, skin: .glass,
            { s, v in
              let sweep: Float = hind ? -0.95 : 0.42
              let a = sweep + (s - 0.5) * (hind ? 1.0 : 1.15)
              let scallop = 1 - 0.10 * cos((s - 0.5) * 12)
              let tail = hind ? 0.75 * powf(1 - s, 4) : 0
              let r = v * ((hind ? 0.72 : 1.05) * scallop * (0.62 + 0.38 * sin(.pi * s)) + tail)
              return p + (out * cos(a) + ahead * sin(a)) * (r * size)
            },
            { q, n, s, v in
              let eye = 1 - smooth(length(V2((s - 0.5) * 1.5, v - 0.60)), 0.09, 0.17)
              var c = mix(V(0.80, 0.96, 0.92), V(0.46, 0.74, 0.92), smooth(v, 0.55, 1))
              c = mix(c, V(0.98, 0.72, 0.38), eye)
              c = mix(c, V(0.30, 0.40, 0.72), smooth(v, 0.86, 0.98) * 0.7)
              return f.petal(n, c * 0.72, c * V(0.16, 0.24, 0.42))
            })
        }
      }
      f.ball(p, V(size * 0.13, size * 0.13, size * 0.42), simd_quatf(from: V(0, 0, 1), to: ahead), detail: 7, bias: -0.02) { q, n, _ in
        f.lacquer(q, n, V(0.96, 0.96, 0.92), V(0.42, 0.48, 0.70))
      }
      f.halo(p, f.wide, f.up, V(0.42, 0.72, 0.95), 0.30 * smooth(u, 0, 0.1) * (1 - smooth(u, 0.86, 1)), sides: 10, rows: 2) { _ in size * 2.4 }
      for j in 1..<5 {
        let e = u - 0.022 * Float(j)
        guard e > 0 else { continue }
        f.glint(path(e) - f.up * (0.02 * Float(j)), 0.05 * (1 - Float(j) / 6), V(0.55, 0.85, 1), 0.5, turn: k)
      }
    }
  }
}
