import simd

// Snore saws logs. Two sleepy breaths carve a pair of small timber Zs, the
// third drags them back in and holds until the cartridge reports damage.
// Sleep Talk mumbles a dream into being, lets it spin through what it might
// do, then swallows whichever answer it stops on. Neither move names the
// attack that gets called, since only the next caption knows it.

private func hump(_ x: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
  smooth(x, a, b) * (1 - smooth(x, c, d))
}
private func bow(_ u: Float) -> Float {
  let x = min(1, max(0, u))
  return 4 * x * (1 - x)
}

// MARK: - Clocks and body language

private struct Timber {
  static let slam: Float = 10
  static let crack: Float = 17
  let age, hold, hit: Float
  let knockout: Bool

  init(_ beat: BattleBeat) {
    age = beat.performanceAge
    hold = 1 - smooth(beat.age, 212, 260)
    // A miss still snores. Blow while the defender is out of the lane.
    hit = beat.missed ? max(-1, age - 60) : beat.impact
    knockout = beat.knockout && !beat.missed
  }
  init(age: Float) {
    self.age = age
    hold = 1
    hit = -1
    knockout = false
  }

  // Each breath is deeper. An early HP write turns into one last gulp.
  var lungs: Float {
    let first = 0.50 * hump(age, 22, 52, 56, 74)
    let second = 0.72 * hump(age, 82, 114, 118, 136)
    let held = max(first, second, smooth(age, 142, 178)) * hold
    return (held + (1 - held) * smooth(hit, 0, 3)) * (1 - smooth(hit, 3, 8))
  }
  var draw: Float {
    max(0.55 * hump(age, 20, 36, 46, 58), 0.75 * hump(age, 80, 96, 108, 120), smooth(age, 140, 160))
      * hold * (1 - smooth(hit, 0, 5))
  }

  func cast() -> Pose {
    let live = hold * (1 - smooth(hit, 0, 5))
    let doze = smooth(age, 4, 24) * live
    let wheeze = hump(age, 54, 64, 68, 84) + 1.25 * hump(age, 116, 126, 130, 146)
    let air = lungs
    let strain = smooth(age, 164, 184) * live
    let shake = sin(age * 1.7) * strain
    let blast = hump(hit, 2.5, 6, 11, 22)
    let skid = smooth(hit, 4, 13) * (1 - smooth(hit, 44, 62))
    let slump = hump(hit, 19, 30, 46, 65)
    let nod = hump(hit, 32, 38, 40, 50)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.10 * air + 0.07 * wheeze * live + 0.10 * blast - 0.27 * skid
    p.position.x = 0.016 * shake
    p.tilt = 0.10 * doze - 0.27 * air + 0.15 * wheeze * live + 0.27 * blast + 0.10 * slump
    p.tilt += 0.06 * nod
    p.yaw = 0.09 * doze * sin(age * 0.045) + 0.035 * shake
    p.action.x = 0.10 * doze - 0.10 * air + 0.11 * wheeze * live + 0.17 * blast + 0.14 * slump
    p.action.x += 0.06 * nod
    p.action.y = 0.62 * air + 0.40 * wheeze * live + blast
    p.action.z = 0.06 * doze * sin(age * 0.045 + 1) + 0.022 * shake + 0.05 * slump
    p.scale = 1 + 0.115 * air - 0.03 * blast
    p.lift = max(0.42 * p.tilt, -0.40 * p.tilt) + 0.14 * abs(p.action.z)
    p.lift += 0.13 * bow((hit - 4) / 9)
    p.flash = 0.10 * hump(hit, 2, 4, 5, 13)
    return p
  }

  func receive() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = hit - Self.slam
    guard t > 0 else { return p }
    let home = knockout ? 0 : smooth(t, 36, 51)
    let press = hump(t, 0, 2, 4, 9)
    let u = (t - 4) / 13
    let air = bow(u)
    let away = 0.09 * smooth(t, 0, 2) + 0.55 * smooth(t, 3, 17) + 0.09 * smooth(t, 17, 23)
    let land = hump(t, 15, 18, 19, 26)
    let ring = sin(t * 2.15) * hump(t, 0, 1.5, 7, 19)
    let daze = hump(t, 18, 25, 31, 43)
    let sway = sin((t - 18) * 0.31) * daze
    p.position.y = away * (1 - home)
    p.position.x = 0.045 * ring + 0.06 * sway
    p.tilt = 0.10 * press - 0.36 * air + 0.17 * land + 0.05 * daze - 0.07 * bow(home)
    p.yaw = 0.11 * ring - 0.20 * air + 0.13 * sway
    p.action.x = 0.23 * press + 0.24 * land - 0.06 * air + 0.05 * daze
    p.action.y = 0.6 * air
    p.action.z = 0.07 * ring + 0.10 * sway
    p.lift = max(0.42 * p.tilt, -0.40 * p.tilt) + 0.12 * abs(p.action.z)
    p.lift += 0.30 * air + 0.10 * bow(home)
    p.flash = 0.40 * hump(t, 0, 1.5, 3, 10)
    if knockout {
      p.flash += smooth(hit, 40, 66)
      p.lift += 0.57 * smooth(hit, 41, 82)
      p.scale *= 1 - smooth(hit, 56, 84)
    }
    return p
  }
}

private struct Murmur {
  static let mumbles: [Float] = [16, 27, 39, 52, 76, 101]
  static let stop: Float = 132
  static let pop: Float = 154
  static let gulp: Float = 170
  let t: Float

  init(_ beat: BattleBeat) { t = beat.age * 215 / max(1, beat.statusDuration) }

  // A click wheel running down. Every notch takes longer than the last.
  var notch: Float {
    let u = min(1, max(0, (t - 56) / (Self.stop - 56)))
    let s = 14 * (1 - (1 - u) * (1 - u))
    let whole = s.rounded(.down)
    return whole + smooth(s - whole, 0.18, 0.86)
  }

  var pose: Pose {
    let doze = smooth(t, 3, 24) * (1 - smooth(t, 166, 173))
    var talk: Float = 0
    var turn: Float = 0
    for (i, start) in Self.mumbles.enumerated() {
      let syllable = hump(t, start - 5, start, start + 2, start + 11)
      talk += syllable
      turn += (i.isMultiple(of: 2) ? 1 : -1) * syllable
    }
    let watch = hump(t, 60, 82, 128, 150)
    let hope = hump(t, 146, 158, 163, 171)
    let jolt = hump(t, 168, 173, 176, 187)
    let u = (t - 170) / 16
    let land = hump(t, 183, 188, 190, 199)
    let drift = sin(t * 0.075) * doze
    var p = Pose(position: .zero, yaw: 0.10 * drift + 0.09 * turn)
    p.position.y = 0.030 * talk - 0.05 * watch - 0.04 * hope
    p.position.x = 0.045 * drift
    p.tilt = 0.12 * doze + 0.055 * talk - 0.15 * watch - 0.15 * hope - 0.10 * jolt + 0.08 * land
    p.action.x = 0.11 * doze + 0.045 * talk - 0.10 * jolt + 0.16 * land
    p.action.y = 0.36 * talk + 0.6 * hope + jolt
    p.action.z = 0.075 * drift - 0.03 * turn
    p.scale = 1 + 0.05 * jolt
    p.lift = max(0.42 * p.tilt, -0.40 * p.tilt) + 0.14 * abs(p.action.z) + 0.20 * bow(u)
    p.flash = 0.44 * hump(t, 168, 171, 173, 188)
    return p
  }
}

extension BattleBeat {
  // Ticks of performance after the HP write, for `active` and `resolve`.
  static let snoreSpan: Float = 72

  func poseDrowse(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let m: Pose
    switch move.rawValue {
    case "snore":
      if missed && !casting { return true }
      let f = Timber(self)
      m = casting ? f.cast() : f.receive()
    case "sleep talk":
      guard casting, !missed else { return true }
      m = Murmur(self).pose
    default: return false
    }
    let axis = casting ? forward : -forward
    p.position += V2(-axis.y, axis.x) * (side * m.position.x) + axis * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.scale *= m.scale
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    return true
  }
}

// MARK: - Solids

// The ink pass tests depth without writing it. Collect every solid of a
// frame, drop the faces turned away and submit the rest from back to front.
private struct Workshop {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  let eye: V
  var faces = [(depth: Float, a: Vertex, b: Vertex, c: Vertex)]()
  // Round scraps that overlap are ordered whole, by their centres.
  var plane: Float?

  init(eye: V) {
    self.eye = eye
    faces.reserveCapacity(4096)
  }

  mutating func sheet(_ a: Vertex, _ b: Vertex, _ c: Vertex, bias: Float = 0) {
    let mid = (a.position + b.position + c.position) / 3
    faces.append((plane ?? length(mid - eye) - bias, a, b, c))
  }
  mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ out: V, bias: Float = 0) {
    var n = cross(b.position - a.position, c.position - a.position)
    if dot(n, out) < 0 { n = -n }
    guard dot(n, eye - a.position) > 0 else { return }
    sheet(a, b, c, bias: bias)
  }
  mutating func quad(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ d: Vertex, _ out: V, bias: Float = 0) {
    face(a, b, c, out, bias: bias)
    face(a, c, d, out, bias: bias)
  }
  // Warm sun from the meadow's key light, violet bounce, a thin sky rim.
  func lit(_ p: V, _ n: V, _ dark: V, _ light: V, gloss: Float = 0, alpha: Float = 1) -> Vertex {
    let look = normalize(eye - p)
    let key = smooth(dot(n, V(0.39, 0.84, -0.37)), -0.62, 0.86)
    let rim = 1 - smooth(dot(n, look), 0.02, 0.5)
    let shine = smooth(dot(n, normalize(look + V(-0.35, 0.95, 0.1))), 0.90, 0.99) * gloss
    let hue = dark + (light - dark) * key + (light * 0.35 + V(0.04, 0.06, 0.12)) * (0.5 * rim)
    return Vertex(
      position: p, color: C(simd_clamp(hue + shine, .zero, V(repeating: 1)), alpha))
  }

  // Revolve a profile given as (height, radius, tint) around an axis.
  mutating func lathe(
    _ center: V, _ axis: V, _ size: Float, sides: Int, rows: Int, gloss: Float = 0.4,
    bias: Float = 0, _ profile: (Float) -> (Float, Float, V)
  ) {
    let pole = normalize(axis)
    let x = normalize(cross(abs(pole.y) > 0.9 ? V(1, 0, 0) : V(0, 1, 0), pole))
    let y = cross(pole, x)
    var last = [Vertex]()
    var bulge = [V]()
    for j in 0...rows {
      let u = Float(j) / Float(rows)
      let (h, r, tint) = profile(u)
      let (h0, r0, _) = profile(max(0, u - 0.02))
      let (h1, r1, _) = profile(min(1, u + 0.02))
      var row = [Vertex]()
      var ns = [V]()
      for i in 0...sides {
        let a = Float(i % sides) * (2 * .pi / Float(sides))
        let radial = x * cos(a) + y * sin(a)
        let raw = radial * (h1 - h0) - pole * (r1 - r0)
        let n = length_squared(raw) > 1e-9 ? normalize(raw) : radial
        ns.append(n)
        row.append(lit(center + (pole * h + radial * r) * size, n, tint * 0.42, tint, gloss: gloss))
      }
      if j > 0 {
        for i in 0..<sides {
          let out = ns[i] + ns[i + 1] + bulge[i] + bulge[i + 1]
          quad(last[i], last[i + 1], row[i + 1], row[i], out, bias: bias)
        }
      }
      last = row
      bulge = ns
    }
  }

  // Sweep a round section along a curve.
  mutating func tube(_ count: Int, _ path: (Float) -> V, _ radius: (Float) -> Float, _ dark: V, _ light: V) {
    var across = V(0, 1, 0)
    var last = [Vertex]()
    for j in 0...count {
      let u = Float(j) / Float(count)
      let run = path(min(1, u + 0.01)) - path(max(0, u - 0.01))
      guard length_squared(run) > 1e-10 else { return }
      let z = normalize(run)
      if abs(dot(z, across)) > 0.97 { across = abs(z.x) > 0.8 ? V(0, 0, 1) : V(1, 0, 0) }
      let y = normalize(cross(z, across))
      across = cross(y, z)
      let p = path(u)
      let r = radius(u)
      var row = [Vertex]()
      var ns = [V]()
      for i in 0...6 {
        let a = Float(i % 6) * (.pi / 3)
        let n = across * cos(a) + y * sin(a)
        ns.append(n)
        row.append(lit(p + n * r, n, dark, light, gloss: 0.4))
      }
      if j > 0 {
        for i in 0..<6 { quad(last[i], last[i + 1], row[i + 1], row[i], ns[i] + ns[i + 1]) }
      }
      last = row
    }
  }

  // Extrude a star-shaped outline with a raised centre on both sides.
  mutating func medallion(
    _ rim: [V2], _ c: V, _ q: simd_quatf, _ size: Float, depth: Float, crown: Float,
    dark: V, light: V, gloss: Float = 0.4, glow: Float = 0
  ) {
    let white = V(1, 0.98, 0.86)
    func at(_ p: V2, _ z: Float) -> V { c + q.act(V(p.x, p.y, z)) * size }
    let count = rim.count
    for i in 0..<count {
      let a = rim[i]
      let b = rim[(i + 1) % count]
      let edge = b - a
      let side = q.act(normalize(V(edge.y, -edge.x, 0)))
      func ink(_ p: V, _ n: V) -> Vertex {
        var v = lit(p, n, dark, light, gloss: gloss)
        let rgb = V(v.color.x, v.color.y, v.color.z)
        v.color = C(rgb + (white - rgb) * glow, 1)
        return v
      }
      let mid = at((a + b) * 0.5, 0) - c
      quad(ink(at(a, -depth), side), ink(at(b, -depth), side), ink(at(b, depth), side),
        ink(at(a, depth), side), dot(side, mid) < 0 ? -side : side)
      for s: Float in [-1, 1] {
        let pa = at(a, s * depth), pb = at(b, s * depth), top = at(.zero, s * crown)
        var n = normalize(cross(pb - pa, top - pa))
        if dot(n, q.act(V(0, 0, s))) < 0 { n = -n }
        face(ink(pa, n), ink(pb, n), ink(top, n), n)
      }
    }
  }
}

// MARK: - Drawing

extension BattleInk {
  mutating func drawDrowse(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let snoring = beat.move.rawValue == "snore"
    guard snoring || beat.move.rawValue == "sleep talk" else { return false }
    guard !beat.missed else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * beat.side
    let eye = target + view * (snoring ? 5 : 4.4 + 1.35 * beat.side)
    if snoring {
      let f = Timber(beat)
      let p = f.cast()
      let base = root - near * p.position.x - axis * p.position.y - up * p.lift
      // Undo world(victim, [0, .52, 0]) so the timber lands on open ground
      // instead of riding along with whoever it hit.
      let q = f.receive()
      let yaw = (beat.side > 0 ? Float(-0.927) : 2.215) + q.yaw * beat.side
      let ahead = V(sin(yaw), 0, cos(yaw))
      let pivot = (up * cos(q.tilt) + ahead * sin(q.tilt)) * (0.52 * q.scale)
      let foe = target - pivot - near * q.position.x - axis * q.position.y - up * q.lift
      snore(f, p, base, foe, axis, view, right, vertical, eye)
    } else {
      let m = Murmur(beat)
      let p = m.pose
      let base = root - near * p.position.x - axis * p.position.y - up * p.lift
      sleepTalk(m, p, base, axis, view, eye)
    }
    return true
  }
}

// MARK: - Snore

// A Z sawn out of one log: honey face, bark flanks, three boards.
private struct Board {
  let corners: [V2]
  let centre: V2
  let half: V2

  static let set: [Board] = [
    Board([V2(-0.92, 1), V2(0.92, 1), V2(0.92, 0.50), V2(-0.92, 0.50)]),
    Board([V2(0.22, 0.50), V2(-0.92, -0.50), V2(-0.22, -0.50), V2(0.92, 0.50)]),
    Board([V2(-0.92, -0.50), V2(0.92, -0.50), V2(0.92, -1), V2(-0.92, -1)]),
  ]
  init(_ c: [V2]) {
    corners = c
    centre = (c[0] + c[1] + c[2] + c[3]) * 0.25
    half = V2(0.9, 0.25)
  }
  // u runs with the grain, v across it, both 0...1.
  func at(_ u: Float, _ v: Float) -> V2 {
    let a = corners[0] + (corners[1] - corners[0]) * u
    let b = corners[3] + (corners[2] - corners[3]) * u
    return a + (b - a) * v - centre
  }
}

extension Workshop {
  // `fade` crumbles the board from its ends.
  mutating func board(_ b: Board, _ c: V, _ q: simd_quatf, _ size: Float, seed: Float, heat: Float = 0) {
    guard size > 0.004 else { return }
    let depth: Float = 0.27
    let lip: Float = 0.075
    func put(_ p: V2, _ z: Float) -> V { c + q.act(V(p.x, p.y, z)) * size }
    let honey = V(0.93, 0.62, 0.26), pale = V(0.98, 0.78, 0.43), ring = V(0.61, 0.29, 0.09)
    let bark = V(0.66, 0.36, 0.17), barkDark = V(0.25, 0.11, 0.08)
    let hot = V(1, 0.94, 0.66)
    func tone(_ hue: V, _ p: V, _ n: V, _ shade: Float, gloss: Float = 0.12) -> Vertex {
      var v = lit(p, n, hue * V(shade, shade * 0.86, shade * 0.98), hue, gloss: gloss)
      let rgb = V(v.color.x, v.color.y, v.color.z)
      v.color = C(rgb + (hot - rgb) * heat, 1)
      return v
    }
    // Flanks. The two long sides wear the bark, the ends show the rings.
    for side in 0..<4 {
      let a = b.corners[side] - b.centre
      let d = b.corners[(side + 1) % 4] - b.centre
      let edge = d - a
      var out = normalize(V2(edge.y, -edge.x))
      if dot(out, a + d) < 0 { out = -out }
      let n = q.act(V(out.x, out.y, 0))
      let long = side.isMultiple(of: 2)
      let steps = long ? 10 : 6
      func skin(_ p: V2, _ u: Float, _ z: Float) -> V {
        if long {
          // Furrowed lengthwise, with the odd plate broken across.
          let furrow = 0.5 + 0.5 * sin(z * 34 + 1.4 * sin(u * 9 + seed * 2))
          let plate = 0.5 + 0.5 * sin(u * 23 + 5 * z + seed * 3)
          return barkDark + (bark - barkDark) * (0.18 + 0.62 * furrow + 0.20 * plate)
        }
        // Growth rings read across the sawn end.
        let d = length(V2((u - 0.45) * 0.55, z * 1.05))
        return honey + (ring - honey) * smooth(sin(d * 46), -0.3, 0.8)
      }
      for i in 0..<steps {
        let u0 = Float(i) / Float(steps), u1 = Float(i + 1) / Float(steps)
        let p0 = a + edge * u0, p1 = a + edge * u1
        for k in 0..<6 {
          let z0 = (depth - lip) * (Float(k) / 3 - 1), z1 = (depth - lip) * (Float(k + 1) / 3 - 1)
          quad(
            tone(skin(p0, u0, z0), put(p0, z0), n, 0.50), tone(skin(p1, u1, z0), put(p1, z0), n, 0.50),
            tone(skin(p1, u1, z1), put(p1, z1), n, 0.50), tone(skin(p0, u0, z1), put(p0, z1), n, 0.50), n)
        }
      }
    }
    // Planed faces with a bright chamfer and figure that wanders round a knot.
    let columns = 10
    let lanes: [Float] = [0, 0.13, 0.22, 0.30, 0.43, 0.50, 0.58, 0.72, 0.80, 0.88, 1]
    for s: Float in [-1, 1] {
      let n = q.act(V(0, 0, s))
      func inner(_ u: Float, _ v: Float) -> V2 { b.at(0.045 + 0.91 * u, 0.13 + 0.74 * v) }
      func grain(_ u: Float, _ v: Float) -> V2 {
        let knot = exp(-powf((u - 0.36 - 0.2 * sin(seed)) * 5, 2))
        let drift: Float = 0.030 * sin(u * 7 + seed * 2)
        let wave: Float = (drift + 0.10 * knot * sin((v - 0.5) * 6)) * bow(v)
        return inner(u, v + wave)
      }
      for i in 0..<columns {
        let u0 = Float(i) / Float(columns), u1 = Float(i + 1) / Float(columns)
        for k in 0..<(lanes.count - 1) {
          let dark = k == 1 || k == 4 || k == 7
          let hue = dark ? ring : k.isMultiple(of: 3) ? pale : honey
          quad(
            tone(hue, put(grain(u0, lanes[k]), s * depth), n, 0.62),
            tone(hue, put(grain(u1, lanes[k]), s * depth), n, 0.62),
            tone(hue, put(grain(u1, lanes[k + 1]), s * depth), n, 0.62),
            tone(hue, put(grain(u0, lanes[k + 1]), s * depth), n, 0.62), n)
        }
      }
      let loop: [(V2, V2)] = [
        (V2(0, 0), V2(1, 0)), (V2(1, 0), V2(1, 1)), (V2(1, 1), V2(0, 1)), (V2(0, 1), V2(0, 0)),
      ]
      for (from, to) in loop {
        let o0 = b.at(from.x, from.y), o1 = b.at(to.x, to.y)
        let i0 = inner(from.x, from.y), i1 = inner(to.x, to.y)
        let mid = (o0 + o1 - i0 - i1) * 0.5
        let slope = normalize(V(normalize(mid).x, normalize(mid).y, s * 1.1))
        let m = q.act(slope)
        quad(
          tone(pale, put(o0, s * (depth - lip)), m, 0.66, gloss: 0.5),
          tone(pale, put(o1, s * (depth - lip)), m, 0.66, gloss: 0.5),
          tone(pale, put(i1, s * depth), m, 0.66, gloss: 0.5),
          tone(pale, put(i0, s * depth), m, 0.66, gloss: 0.5), m)
      }
    }
  }

  mutating func letter(_ c: V, _ q: simd_quatf, _ size: Float, heat: Float = 0) {
    guard size > 0.004 else { return }
    for (i, b) in Board.set.enumerated() {
      board(b, c + q.act(V(b.centre.x, b.centre.y, 0)) * size, q, size, seed: Float(i) + 1, heat: heat)
    }
  }

  // A curl of planed wood. It keeps spinning on its long axis as it drops.
  mutating func shaving(_ c: V, _ along: V, _ across: V, _ size: Float, turns: Float, tint: V) {
    guard size > 0.003 else { return }
    let out = normalize(cross(along, across))
    var a = Vertex(position: .zero, color: .zero), b = a
    for i in 0...9 {
      let u = Float(i) / 9
      let angle = turns * 2 * .pi * u
      let r = size * (0.32 + 0.30 * u)
      let radial = out * cos(angle) + along * sin(angle)
      let p = c + radial * r
      let w = across * (size * 0.26 * (0.35 + 0.65 * bow(0.12 + 0.76 * u)))
      let facing = abs(dot(radial, V(0.39, 0.84, -0.37)))
      let hue = C(tint * (0.55 + 0.45 * facing), 1)
      let x = Vertex(position: p - w, color: hue)
      let y = Vertex(position: p + w, color: C(simd_min(tint * (0.8 + 0.4 * facing), V(repeating: 1)), 1))
      if i > 0 {
        sheet(a, b, y)
        sheet(a, y, x)
      }
      a = x
      b = y
    }
  }

  // One snore, seen as a turning saw blade of squeezed air.
  mutating func blade(_ c: V, _ axis: V, _ radius: Float, _ alpha: Float, spin: Float, tint: V) {
    guard alpha > 0.01, radius > 0.01 else { return }
    let x = normalize(cross(V(0, 1, 0), axis))
    let y = cross(axis, x)
    let teeth = 18
    let band = 0.13 + 0.10 * radius
    func p(_ a: Float, _ r: Float, _ z: Float = 0) -> V {
      c + (x * cos(a) + y * sin(a)) * r + axis * z
    }
    let core = C(tint, 0)
    let mid = C(tint, alpha * 0.82)
    let lip = C(1, 0.98, 0.84, alpha)
    for i in 0..<(teeth * 2) {
      let step = Float.pi / Float(teeth)
      let a0 = Float(i) * step + spin, a1 = a0 + step
      func v(_ q: V, _ color: C) -> Vertex { Vertex(position: q, color: color) }
      let in0 = p(a0, radius - band, -0.10), in1 = p(a1, radius - band, -0.10)
      let o0 = p(a0, radius), o1 = p(a1, radius)
      sheet(v(in0, core), v(in1, core), v(o1, mid))
      sheet(v(in0, core), v(o1, mid), v(o0, mid))
      if i.isMultiple(of: 2) {
        let tip = p(a1 + step * 0.72, radius + band * 0.62, 0.05)
        sheet(v(o0, mid), v(p(a1 + step * 0.35, radius), mid), v(tip, lip))
      }
    }
  }
}

extension BattleInk {
  private mutating func finish(_ shop: Workshop) {
    for f in shop.faces.sorted(by: { $0.depth > $1.depth }) {
      vertices.append(f.a)
      vertices.append(f.b)
      vertices.append(f.c)
    }
  }

  private mutating func snore(
    _ f: Timber, _ p: Pose, _ base: V, _ foe: V, _ axis: V, _ view: V, _ right: V, _ vertical: V,
    _ eye: V
  ) {
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let flat = normalize(V(view.x, 0, view.z))
    let mouth = base + axis * (0.64 + p.position.y - 0.25 * sin(p.tilt)) + up * (0.92 + 0.5 * p.lift)
    let hit = f.hit
    let t = hit - Timber.slam
    let tint = C(1, 0.71, 0.33, 1)
    let face = foe - axis * 0.86 + flat * 0.16 + up * 0.74
    var shop = Workshop(eye: eye)
    let square = simd_quatf(simd_float3x3(right, vertical, view))
    func turn(_ yaw: Float, _ roll: Float) -> simd_quatf {
      square * simd_quatf(angle: yaw, axis: V(0, 1, 0)) * simd_quatf(angle: roll, axis: V(0, 0, 1))
    }

    if t >= 0 && t < 40 {
      illuminate(Impact(source: C(face, t + 1), impulse: C(normalize(axis + up * 0.12), 1.15), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    // Air, grass and stray sawdust run up the lane into the open mouth.
    let draw = f.draw
    if draw > 0.01 {
      bend(
        -axis, C(mouth + axis * 0.55 - up * 0.6, 0.55 * draw),
        C(mouth + axis * (1.35 + 0.2 * sin(f.age * 0.4)) - up * 0.6, 0.38 * draw))
      for i in 0..<11 {
        let k = Float(i)
        let u = (f.age * 0.036 + k * 0.618).truncatingRemainder(dividingBy: 1)
        let power = draw * sin(.pi * u)
        var line = [V](), widths = [V]()
        for j in 0...14 {
          let s = min(1, max(0, u * 1.25 - 0.32 * (1 - Float(j) / 14)))
          let span = 1 - s
          let a = k * 2.4 + 3.1 * s
          let n = side * cos(a) + up * (0.72 * sin(a))
          let ahead: V = axis * (1.75 * span * span + 0.05)
          line.append(mouth + ahead + n * (0.62 * span) - up * (0.2 * span * span))
          widths.append(n * (0.095 * power * sin(.pi * Float(j) / 14)))
        }
        strip(line, widths, C(1, 0.86, 0.62, 1.1 * power), 1)
      }
      for i in 0..<24 {
        let k = Float(i)
        let u = (f.age * (0.021 + 0.006 * sin(k * 3)) + k * 0.377).truncatingRemainder(dividingBy: 1)
        let span = (1 - u) * (1 - u)
        let a = k * 2.4 + 4 * u
        let n = side * cos(a) + up * abs(sin(a))
        let ground = V(mouth.x, base.y + 0.05, mouth.z)
        let from = ground + axis * (0.9 + 0.8 * abs(sin(k * 5))) + side * (0.7 * sin(k * 7))
        let c = mouth + (from - mouth) * span + n * (0.17 * bow(u))
        let spin = 9 * u + k
        let long = axis * cos(spin) + up * sin(spin)
        shop.blade(c, long, side, 0.115 * draw * smooth(u, 0, 0.12) * (1 - smooth(u, 0.86, 1)))
      }
    }

    // The two rehearsals. They bob over the lane like bubbles until the
    // third breath drags them, rattling, back to the lips.
    let gone = smooth(hit, 0, 3.5)
    for i in 0..<2 {
      let k = Float(i)
      let start: Float = i == 0 ? 56 : 118
      let grow = smooth(f.age, start, start + 13)
      guard grow > 0, gone < 1 else { continue }
      let pop = 1 + 0.35 * bow((f.age - start - 6) / 16)
      let rise = smooth(f.age, start + 2, start + 32)
      let float = sin(f.age * 0.085 + k * 2)
      let spot = base + axis * (1.02 + 0.30 * k) + up * (1.62 - 0.46 * k + 0.05 * float)
      let lips = mouth + axis * (0.36 + 0.12 * k) + up * (0.20 - 0.38 * k) + side * (0.1 - 0.2 * k)
      var c = mouth + axis * 0.16 + (spot - mouth - axis * 0.16) * rise
      c += up * (0.12 * bow(rise))
      // Let the lower Z finish rising and hang a beat before it follows the first.
      let pull = smooth(f.age, i == 0 ? 146 : 156, 180)
      c += (lips - c) * pull
      let rattle = pull * f.hold
      c += (right * sin(f.age * 1.9 + k) + vertical * cos(f.age * 2.3 + k)) * (0.022 * rattle)
      c += (mouth + axis * 0.4 - c) * gone
      let roll = 0.16 * float - 0.10 + 0.24 * k + 0.13 * sin(f.age * 1.6 + k * 2) * rattle
      let size = (0.19 + 0.055 * k) * grow * pop * f.hold * (1 - gone)
      shop.letter(c, turn(0.42 * sin(f.age * 0.05 + k) - 0.15, roll), size)
      // Sawdust shakes loose as each one is born.
      for j in 0..<7 {
        let s = Float(j) + k * 9
        let v = (f.age - start - 3 - 0.8 * Float(j)) / 34
        guard v > 0, v < 1 else { continue }
        let a = s * 2.4
        let out = axis * (0.5 + 0.4 * cos(a)) + side * (0.45 * sin(a))
        let drop = mouth + out * v + up * (0.5 * v - 1.45 * v * v)
        let lay = normalize(axis * cos(8 * v + s) + up * sin(8 * v + s))
        shop.shaving(drop, lay, normalize(cross(lay, side + up * 0.3)), 0.075 * smooth(v, 0, 0.1) * (1 - smooth(v, 0.7, 1)), turns: 0.9, tint: V(1, 0.83, 0.52))
      }
    }

    guard hit >= 0 else {
      finish(shop)
      return
    }
    // The held breath goes at once. A Z as tall as a doorway swells out of
    // the mouth and four saw blades of air shove it down the lane.
    let fly = min(1, max(0, (hit - 2) / (Timber.slam - 2)))
    let run = fly * fly * (1.6 - 0.6 * fly)
    let muzzle = mouth + axis * 0.42
    let quake = sin(t * 2.7) * hump(t, 0, 0.5, 2, 8)
    if t < Timber.crack - Timber.slam {
      let grow = smooth(hit, 1, 8)
      let size = 0.60 * grow * (1 + 0.10 * hump(t, 0, 1.5, 2, 6))
      let lane: V = (face - axis * 0.10 - muzzle) * run
      let c: V = muzzle + lane + up * (0.15 * bow(fly)) + axis * (0.035 * quake)
      let roll = -0.75 * (1 - fly) + 0.09 + 0.05 * quake
      shop.letter(c, turn(0.55 * (1 - fly) - 0.22, roll), size, heat: 0.32 * hump(t, -1, 0, 1, 5))
    }
    var fronts = [C.zero, C.zero, C.zero]
    for i in 0..<5 {
      let k = Float(i)
      let u = (hit - 2.5 - 2.6 * k) / 21
      guard u > 0, u < 1 else { continue }
      let travel = u * (1.7 - 0.7 * u)
      let c = muzzle + axis * (2.75 * travel) + up * (0.05 * sin(k * 2))
      let power = smooth(u, 0, 0.10) * (1 - smooth(u, 0.45, 1))
      let hue = i.isMultiple(of: 2) ? V(1, 0.72, 0.28) : V(1, 0.88, 0.52)
      shop.blade(c, normalize(axis + view * 1.15), 0.24 + 0.78 * travel, 0.86 * power, spin: (i.isMultiple(of: 2) ? 1 : -1) * hit * 0.13 + k, tint: hue)
      if i < 3 { fronts[i] = C(V(c.x, base.y + 0.08, c.z), 0.95 * power) }
    }
    bend(axis, fronts[0], fronts[1], fronts[2])

    if t >= 0 {
      burst(face + axis * 0.05, normalize(axis + up * 0.10), view, t, 1.05)
      splinter(t, face, foe, axis, flat, right, square, &shop)
    }
    // Still fast asleep. One last little z slips out and bursts.
    let tail = (hit - 45) / 22
    if tail > 0, tail < 1 {
      let c = mouth + axis * (0.10 + 0.24 * tail) + up * (0.05 + 0.50 * tail)
      shop.letter(c, turn(0.3, 0.2 * sin(tail * 9)), 0.10 * smooth(tail, 0, 0.35) * (1 - smooth(tail, 0.84, 1)))
    }
    finish(shop)
  }

  private func drop(_ y: Float, _ v: Float, _ rest: Float, _ t: Float) -> (height: Float, first: Float) {
    let g: Float = 0.0115
    var y = y, v = v, t = t, first: Float = 0
    for i in 0..<3 {
      let land = (v + sqrt(max(0, v * v + 2 * g * max(0, y - rest)))) / g
      if i == 0 { first = land }
      if t < land { return (y + v * t - 0.5 * g * t * t, first) }
      t -= land
      y = rest
      v = 0.36 * abs(g * land - v)
    }
    return (rest, first)
  }

  // The letter fails along its joints. Boards clatter down on the turf,
  // hop once and lie still, then go to sawdust from the edges in.
  private mutating func splinter(
    _ t: Float, _ face: V, _ foe: V, _ axis: V, _ flat: V, _ right: V, _ square: simd_quatf,
    _ shop: inout Workshop
  ) {
    let up = V(0, 1, 0)
    let age = t - (Timber.crack - Timber.slam)
    let size: Float = 0.60
    let on = dot(right, axis) > 0 ? right : -right
    let away = [
      flat * 0.30 + on * 1.16, flat * 1.02 + on * 0.84, flat * 0.60 + on * 0.04,
    ]
    if age >= 0 {
      for (i, b) in Board.set.enumerated() {
        let k = Float(i)
        let start = face - axis * 0.10 + square.act(V(b.centre.x, b.centre.y, 0)) * size
        let rest = foe.y + 0.27 * size
        let (y, first) = drop(start.y, 0.050 - 0.012 * k, rest, age)
        let spread = 1 - exp(-age / 12)
        var c = start + away[i] * spread
        c.y = y
        let fall = min(1, age / first)
        let grainway = normalize(right * cos(0.5 + k * 1.3) + flat * sin(0.5 + k * 1.3))
        let flatQ = simd_quatf(simd_float3x3(grainway, cross(up, grainway), up))
        let spin = simd_quatf(angle: (1 - fall) * 2 * .pi * (i == 1 ? -1 : 1), axis: V(1, 0, 0))
        let knock = 0.16 * bow((age - first) / 9)
        let q = simd_slerp(square, flatQ, smooth(fall, 0, 1)) * spin
          * simd_quatf(angle: knock, axis: V(0, 1, 0))
        let gone = smooth(t, 45 + 2 * k, 57 + 2 * k)
        shop.board(b, c - up * (0.12 * gone), q, size * (1 - gone), seed: k + 1)
        // Dust kicked up where each board lands, and what it leaves behind.
        for j in 0..<9 {
          let s = Float(j) + 11 * k
          let a = s * 2.4
          let dir = right * cos(a) + flat * sin(a)
          let puff = (age - first) / 20
          let end = (t - 46 - 2 * k - 0.5 * Float(j % 4)) / 14
          let v = end > 0 ? end : puff
          guard v > 0, v < 1 else { continue }
          let lift: Float = (end > 0 ? 0.34 : 0.22) * bow(0.12 + 0.88 * v)
          let reach: Float = 0.28 + 0.36 * v
          let floor = V(c.x, foe.y + 0.05 + lift, c.z)
          let p: V = floor + dir * reach
          let turn = 7 * v + s
          shop.blade(p, dir * cos(turn) + up * sin(turn), cross(dir, up), 0.045 * (1 - v * v), wood: true)
        }
      }
    }
    // Planed curls fly from the point of impact and spiral down.
    for i in 0..<20 {
      let k = Float(i)
      let wait: Float = 0.35 * Float(i % 5) + (i < 9 ? 0 : 7)
      let v: Float = (t - wait) / (34 + 9 * sin(k * 3))
      guard v > 0, v < 1 else { continue }
      let a = k * 2.4
      let high: Float = 0.65 + 0.45 * sin(a)
      let out: V = right * cos(a) + up * high + flat * (0.5 * sin(k * 5.1))
      let reach: Float = (0.68 + 0.46 * abs(sin(k * 1.9))) * (1 - exp(-3.2 * v))
      var p = face + out * reach - axis * (0.2 * v)
      p.y = max(foe.y + 0.05, p.y - 1.75 * v * v)
      let roll = 11 * v + k
      let lay = normalize(right * cos(roll) + up * sin(roll) + flat * 0.3)
      let wide = normalize(cross(lay, flat + up * (0.5 * sin(k))))
      let size = (0.10 + 0.05 * abs(sin(k * 4))) * smooth(v, 0, 0.06) * (1 - smooth(v, 0.78, 1))
      shop.shaving(p, lay, wide, size, turns: 1.0 + 0.3 * sin(k), tint: i % 3 == 0 ? V(0.93, 0.62, 0.30) : V(1, 0.88, 0.60))
    }
  }
}

extension Workshop {
  // A folded blade of turf, or with `wood` a chip off the log.
  mutating func blade(_ p: V, _ along: V, _ across: V, _ size: Float, wood: Bool = false) {
    guard size > 0.003 else { return }
    let w = across * (size * (wood ? 0.55 : 0.24))
    let crease = p + normalize(cross(along, across) + V(0, 0.001, 0)) * (size * 0.16)
    let dark = wood ? C(0.62, 0.34, 0.13, 1) : C(0.13, 0.32, 0.03, 1)
    let light = wood ? C(1, 0.87, 0.55, 1) : C(0.75, 0.93, 0.20, 1)
    let a = Vertex(position: p - along * size, color: dark)
    let b = Vertex(position: p + along * size, color: light)
    let c = Vertex(position: crease, color: light)
    sheet(a, Vertex(position: p + w, color: dark), b)
    sheet(a, c, b)
    sheet(a, Vertex(position: p - w, color: light), b)
  }
}

// MARK: - Sleep Talk

extension Workshop {
  // Thirteen clumps of three. The same clumps tear loose when it bursts.
  static func billows(_ t: Float) -> [(V, Float)] {
    var balls = [(V, Float)]()
    for i in 0..<13 {
      let k = Float(i)
      let a = k * (2 * .pi / 13) + 0.10 * sin(k * 3.1)
      let boil = 1 + 0.045 * sin(t * 0.07 + k * 2.1)
      let big = V(0.78 * cos(a), 0.57 * sin(a), 0.03 * sin(k * 5))
      balls.append((big, (0.215 + 0.035 * sin(k * 2.7 + 1)) * boil))
      // Smaller billows ride the outside and the near face.
      let b = a + 0.22 + 0.08 * sin(k * 4)
      let reach = 1.13 + 0.07 * sin(k * 1.7)
      let outer = V(0.78 * cos(b) * reach, 0.57 * sin(b) * (reach + 0.05), 0.06 + 0.05 * sin(k * 3))
      balls.append((outer, (0.150 + 0.030 * sin(k * 6)) * boil))
      let d = a - 0.18 + 0.1 * sin(k * 7)
      balls.append((V(0.77 * cos(d), 0.55 * sin(d), 0.115), (0.125 + 0.025 * cos(k * 5)) * boil))
    }
    return balls
  }

  // Cumulus rolled into a wreath: the outer skin of a ring of overlapping
  // balls. Cast from the spine so the billows meet in true creases.
  mutating func wreath(_ c: V, _ x: V, _ y: V, _ n: V, _ size: Float, t: Float) {
    let around = 112, over = 18
    let shadow = V(0.44, 0.39, 0.80), cream = V(1, 0.985, 0.99), blush = V(1, 0.80, 0.87)
    let balls = Self.billows(t)
    var skin = [[Vertex]](), normals = [[V]]()
    for i in 0..<around {
      let a = Float(i) * (2 * .pi / Float(around))
      let mid = V(0.78 * cos(a), 0.57 * sin(a), 0)
      let out = normalize(V(0.57 * cos(a), 0.78 * sin(a), 0))
      let close = balls.filter { length_squared($0.0 - mid) < 0.16 }
      var row = [Vertex](), ns = [V]()
      for j in 0..<over {
        let b = Float(j) * (2 * .pi / Float(over))
        let ray = out * cos(b) + V(0, 0, sin(b))
        var far: Float = 0.05
        var normal = ray
        for (centre, radius) in close {
          let m = mid - centre
          let along = dot(m, ray)
          let gap = along * along - length_squared(m) + radius * radius
          guard gap > 0 else { continue }
          let d = sqrt(gap) - along
          if d > far {
            far = d
            normal = (m + ray * d) / radius
          }
        }
        let local = mid + ray * far
        let w = x * normal.x + y * normal.y + n * normal.z
        let deep = 0.80 + 0.20 * smooth(far, 0.13, 0.25)
        let warm = smooth(w.y, -0.8, 0.35)
        ns.append(w)
        row.append(lit(
          c + (x * local.x + y * local.y + n * local.z) * size, w, shadow * deep,
          (blush + (cream - blush) * warm) * deep))
      }
      skin.append(row)
      normals.append(ns)
    }
    for i in 0..<around {
      let k = (i + 1) % around
      for j in 0..<over {
        let l = (j + 1) % over
        quad(skin[i][j], skin[k][j], skin[k][l], skin[i][l], normals[i][j] + normals[k][l] + normals[k][j] + normals[i][l])
      }
    }
  }

  mutating func puff(_ c: V, _ r: Float) {
    guard r > 0.004 else { return }
    let shadow = V(0.50, 0.45, 0.83), light = V(1, 0.975, 0.985)
    plane = length(c - eye) - r
    defer { plane = nil }
    var last = [Vertex](), before = [V]()
    for j in 0...8 {
      let a = Float(j) * (.pi / 8)
      var row = [Vertex](), ns = [V]()
      for i in 0...14 {
        let b = Float(i % 14) * (.pi / 7)
        let m = V(sin(a) * cos(b), -cos(a), sin(a) * sin(b))
        ns.append(m)
        row.append(lit(c + m * r, m, shadow, light))
      }
      if j > 0 {
        for i in 0..<14 { quad(last[i], last[i + 1], row[i + 1], row[i], ns[i] + before[i + 1]) }
      }
      last = row
      before = ns
    }
  }

  // The hollow of the dream: a shallow bowl of night behind the wreath.
  mutating func night(_ c: V, _ x: V, _ y: V, _ n: V, _ size: Float, t: Float) {
    let sides = 40
    func at(_ i: Int, _ r: Float) -> Vertex {
      let a = Float(i % sides) * (2 * .pi / Float(sides))
      let p = V2(0.78 * cos(a), 0.57 * sin(a)) * r
      let depth = -0.34 * (1 - r * r)
      let high = smooth(p.y, -0.5, 0.5)
      let glow = exp(-6 * powf(p.y + 0.42, 2))
      let low = V(0.13, 0.09, 0.38), top = V(0.028, 0.022, 0.16)
      let hue: V = low + (top - low) * high + V(0.42, 0.16, 0.44) * glow
      return Vertex(position: c + (x * p.x + y * p.y + n * depth) * size, color: C(hue, 1))
    }
    let rows: [Float] = [0, 0.3, 0.55, 0.78, 1]
    for j in 1..<rows.count {
      for i in 0..<sides {
        sheet(at(i, rows[j - 1]), at(i + 1, rows[j]), at(i, rows[j]), bias: -0.6)
        if j > 1 { sheet(at(i, rows[j - 1]), at(i + 1, rows[j - 1]), at(i + 1, rows[j]), bias: -0.6) }
      }
    }
    // Stars and a sickle moon hang just off the back of the bowl.
    for i in 0..<16 {
      let k = Float(i)
      let a = k * 2.4
      let r = 0.86 * sqrt((k + 0.6) / 16)
      let twinkle = 0.6 + 0.4 * sin(t * 0.16 + k * 2)
      let spot: V = x * (0.70 * r * cos(a)) + y * (0.50 * r * sin(a)) - n * 0.17
      let p: V = c + spot * size
      let s = (0.010 + 0.011 * abs(sin(k * 7))) * size * twinkle
      let hue = C(i % 3 == 0 ? V(1, 0.88, 0.62) : V(0.80, 0.88, 1), 1)
      for d in 0..<4 {
        let q = Float(d) * (.pi / 2)
        let ray = x * cos(q) + y * sin(q)
        let wide = (y * cos(q) - x * sin(q)) * (0.32 * s)
        sheet(
          Vertex(position: p + ray * (2.1 * s), color: hue), Vertex(position: p + wide, color: hue),
          Vertex(position: p - wide, color: hue), bias: -0.45)
      }
    }
    let moon = c + (x * -0.33 + y * 0.24 - n * 0.14) * size
    var a0 = V.zero, b0 = V.zero
    for i in 0...12 {
      let a = Float(i) / 12 * 3.7 + 0.95
      let r: Float = 0.105 * size
      let cut = 0.60 * bow(Float(i) / 12)
      let ray = x * cos(a) + y * sin(a)
      let p = moon + ray * r
      let q = moon + ray * (r * (1 - cut))
      if i > 0 {
        let hue = C(1, 0.93, 0.70, 1), low = C(0.95, 0.74, 0.50, 1)
        sheet(Vertex(position: a0, color: hue), Vertex(position: p, color: hue), Vertex(position: q, color: low), bias: -0.44)
        sheet(Vertex(position: a0, color: hue), Vertex(position: q, color: low), Vertex(position: b0, color: low), bias: -0.44)
      }
      a0 = p
      b0 = q
    }
  }

  // Six things it might be dreaming of. Solid little toys, never sprites.
  mutating func toy(_ kind: Int, _ c: V, _ x: V, _ y: V, _ n: V, _ size: Float, spin: Float, glow: Float, t: Float) {
    guard size > 0.004 else { return }
    let q = simd_quatf(simd_float3x3(x, y, n)) * simd_quatf(angle: spin, axis: V(0, 1, 0))
    let gold = V(1, 0.95, 0.70)
    func warm(_ hue: V) -> V { hue + (gold - hue) * glow }
    switch kind {
    case 0:
      for (scale, a, b, back) in [(Float(1), V(1, 0.22, 0.06), V(1, 0.60, 0.10), Float(0)), (0.58, V(1, 0.72, 0.16), V(1, 0.97, 0.62), 0.16)] {
        lathe(c - y * (0.18 * size * (1 - scale) * 2.2), y + x * (0.10 * sin(t * 0.3)), size * scale, sides: 12, rows: 11, bias: back * size * 3) { u in
          let belly: Float = sqrt(max(0, sin(.pi * min(1, u * 1.02))))
          let r: Float = 0.72 * belly * (1 - 0.80 * smooth(u, 0.35, 1))
          let fire: V = a + (b - a) * (1 - u)
          return (-0.75 + 2.0 * u, u >= 0.98 ? 0 : r, warm(fire))
        }
      }
    case 1:
      lathe(c - y * (0.1 * size), y, size, sides: 14, rows: 12, gloss: 1) { u in
        let r: Float = 0.74 * sin(.pi * powf(u, 0.62)) * (1 - 0.30 * u)
        let sea: V = V(0.10, 0.52, 1) + V(0.22, 0.30, 0) * u
        return (-0.78 + 1.85 * u, max(0, r), warm(sea))
      }
    case 2:
      medallion(
        [V2(0.18, 1.05), V2(-0.62, -0.08), V2(-0.10, -0.08), V2(-0.30, -1.05), V2(0.62, 0.20), V2(0.10, 0.20), V2(0.52, 1.05)],
        c, q, size, depth: 0.15, crown: 0.24, dark: warm(V(0.86, 0.42, 0.02)), light: warm(V(1, 0.88, 0.14)))
    case 3:
      medallion(
        [V2(0, 1.08), V2(-0.34, 0.66), V2(-0.52, 0.12), V2(-0.40, -0.40), V2(-0.07, -0.70), V2(-0.07, -1.08), V2(0.07, -1.08), V2(0.07, -0.70), V2(0.40, -0.40), V2(0.52, 0.12), V2(0.34, 0.66)],
        c, q * simd_quatf(angle: -0.45, axis: V(0, 0, 1)), size, depth: 0.07, crown: 0.22, dark: warm(V(0.04, 0.42, 0.16)), light: warm(V(0.45, 0.92, 0.26)))
    case 4:
      var rim = [V2]()
      for i in 0..<12 {
        let a = Float(i) * (.pi / 6)
        rim.append(V2(sin(a), cos(a)) * (i.isMultiple(of: 2) ? 1.04 : 0.40))
      }
      medallion(rim, c, q, size, depth: 0.10, crown: 0.34, dark: warm(V(0.20, 0.55, 0.92)), light: warm(V(0.80, 0.97, 1)), gloss: 0.8)
    default:
      // A boulder: a lumpy, flat-faceted ball.
      func point(_ i: Int, _ j: Int) -> V {
        if j == 0 { return V(0.05, -0.74, 0) }
        if j == 4 { return V(-0.06, 0.78, 0.05) }
        let a = Float(i % 7) * (2 * .pi / 7) + Float(j) * 0.45
        let r = [0, 0.74, 0.94, 0.66][j] * (0.88 + 0.16 * sin(Float(i % 7) * 4.3 + Float(j) * 2))
        return V(cos(a) * r, -0.80 + 0.40 * Float(j), sin(a) * r)
      }
      for j in 0..<4 {
        for i in 0..<7 {
          for (a, b, d) in [(point(i, j), point(i + 1, j), point(i + 1, j + 1)), (point(i, j), point(i + 1, j + 1), point(i, j + 1))] {
            var m = cross(b - a, d - a)
            guard length_squared(m) > 1e-6 else { continue }
            m = normalize(m)
            if dot(m, a + b + d) < 0 { m = -m }
            let out = q.act(m)
            let dark = warm(V(0.34, 0.24, 0.22)), light = warm(V(0.86, 0.66, 0.46))
            let pa = c + q.act(a) * size, pb = c + q.act(b) * size, pd = c + q.act(d) * size
            face(lit(pa, out, dark, light), lit(pb, out, dark, light), lit(pd, out, dark, light), out)
          }
        }
      }
    }
  }

  mutating func star(_ c: V, _ x: V, _ y: V, _ n: V, _ size: Float, spin: Float, tip: Float) {
    guard size > 0.004 else { return }
    var rim = [V2]()
    for i in 0..<10 {
      let a = Float(i) * (.pi / 5)
      rim.append(V2(sin(a), cos(a)) * (i.isMultiple(of: 2) ? 1.05 : 0.50))
    }
    let q = simd_quatf(simd_float3x3(x, y, n)) * simd_quatf(angle: tip, axis: V(0, 0, 1))
      * simd_quatf(angle: spin, axis: V(0, 1, 0))
    medallion(rim, c, q, size, depth: 0.15, crown: 0.42, dark: V(0.98, 0.55, 0.08), light: V(1, 0.90, 0.34), gloss: 0.9)
  }
}

extension BattleInk {
  private mutating func sleepTalk(_ m: Murmur, _ p: Pose, _ base: V, _ axis: V, _ view: V, _ eye: V) {
    let t = m.t
    guard t > 8, t < 214 else { return }
    let up = V(0, 1, 0)
    let night = C(0.52, 0.45, 1, 1)
    let n = normalize(V(view.x, view.y * 0.55, view.z))
    let x = normalize(cross(up, n))
    let y = cross(n, x)
    let mouth = base + axis * (0.62 + p.position.y) + up * (0.96 + p.lift)
    // The cloud hangs behind the sleeper, so a tall head stays in front of it.
    let away = normalize(V(view.x, 0, view.z)) * -0.85
    let home = base + axis * 0.52 + away + up * (2.30 + 0.03 * sin(t * 0.06))
    var shop = Workshop(eye: eye)

    // Mumbles: loops of cursive nothing that climb and feed the cloud.
    for (i, start) in Murmur.mumbles.enumerated() {
      let u = (t - start) / 40
      guard u > 0, u < 1 else { continue }
      let k = Float(i)
      let sway = x * (0.20 * sin(3.6 * u + k * 1.9)) + n * 0.28
      let c = mouth + (home - y * 0.45 - mouth) * smooth(u, 0.05, 1) + sway * bow(u)
      let size = 0.86 * smooth(u, 0, 0.22) * (1 - smooth(u, 0.78, 1))
      let lean = 0.22 * sin(5 * u + k)
      let run = x * cos(lean) + y * sin(lean), rise = y * cos(lean) - x * sin(lean)
      let loops: Float = i.isMultiple(of: 2) ? 3 : 2
      let write = smooth(u, 0, 0.25)
      let bright = i % 3 == 1 ? V(1, 0.76, 0.88) : V(0.86, 0.88, 1)
      shop.tube(
        30,
        { v in
          let s = v * write
          let a = 2 * Float.pi * loops * s + t * 0.05
          let ahead: Float = 0.46 * (s - 0.5) - 0.075 * sin(a)
          let high: Float = 0.105 * cos(a)
          let deep: Float = 0.05 * sin(a * 0.5)
          let bead: V = run * ahead + rise * high + n * deep
          return c + bead * size
        }, { v in 0.034 * size * (0.25 + 0.75 * powf(bow(0.04 + 0.92 * v), 0.4)) }, V(0.36, 0.30, 0.78), bright)
    }

    let swell = smooth(t, 34, 70)
    let spring = 1 + 0.10 * sin((t - 60) * 0.24) * hump(t, 50, 62, 66, 104)
    let tuck = 1 - 0.13 * hump(t, 144, 151, 152, 156)
    let size = swell * spring * tuck
    let open = t < Murmur.pop
    var pushes: Float = 0
    for start in Murmur.mumbles { pushes += hump(t, start + 32, start + 38, start + 39, start + 50) }
    let body = size * (1 + 0.035 * pushes) * 0.98
    // Footprints of the thought, from brow to cloud.
    let brow = base + axis * 0.34 + up * (0.92 + p.lift)
    for i in 0..<3 {
      let k = Float(i)
      let grow = hump(t, 26 + 6 * k, 36 + 6 * k, 148 + 2 * k, 157 + 2 * k)
      let bob: Float = 0.015 * sin(t * 0.11 + k)
      let climb: V = (home - y * 0.78 - brow) * (0.10 + 0.36 * k)
      let c: V = brow + climb + n * 0.25 - x * (0.10 - 0.05 * k) + up * bob
      shop.puff(c, (0.052 + 0.030 * k) * grow)
    }
    if open, body > 0.02 {
      shop.wreath(home, x, y, n, body, t: t)
      let window = body * smooth(t, 44, 66)
      shop.night(home, x, y, n, window, t: t)
      let chosen = 14 % 6
      let snuff = smooth(t, 133, 145)
      let step = smooth(t, 134, 146)
      let shine = smooth(t, 138, 148)
      let ready = smooth(t, 52, 68)
      for i in 0..<6 {
        let angle = (Float(i) - m.notch) * (.pi / 3)
        let front = 0.5 + 0.5 * cos(angle)
        let picked = i == chosen
        let orbit: V = x * (0.40 * sin(angle)) + y * (0.05 - 0.13 * front)
        var c: V = home + (orbit + n * (0.02 + 0.17 * front)) * body
        var s = body * ready * (0.050 + 0.150 * front * front)
        if picked {
          c += (n * 0.16 + y * 0.06) * step
          s *= (1 + 0.35 * step) * (1 - smooth(t, 144, 150))
        } else {
          s *= 1 - snuff
        }
        shop.toy(i, c, x, y, n, s, spin: 0.55 * sin(angle) + 0.35 * sin(t * 0.07 + Float(i)), glow: picked ? 0.85 * shine : 0, t: t)
      }
    }

    // Whatever it was, it's a star now. The cloud lets go of it and it falls
    // back into the sleeper's mouth.
    let first = home + (n * 0.35 + y * -0.02)
    let fall = min(1, max(0, (t - Murmur.pop) / (Murmur.gulp - Murmur.pop)))
    func path(_ u: Float) -> V {
      let e = u * u * (3 - 2 * u) * 0.5 + u * u * 0.5
      return first + (mouth + n * 0.18 - first) * e + up * (0.30 * bow(u)) + x * (0.16 * bow(u))
    }
    let born = smooth(t, 143, 150) * (1 - smooth(t, 168, 172))
    if born > 0 {
      let c = path(fall)
      shop.star(c, x, y, n, 0.205 * born * (1 + 0.25 * hump(t, 146, 150, 151, 157)) * (1 - 0.35 * fall), spin: 5.2 * smooth(t, 144, 170), tip: -0.9 * fall)
    }
    // Torn cloud rolls off in rounded scraps and thins to nothing.
    if t >= Murmur.pop {
      let puffs = Workshop.billows(Murmur.pop)
      for i in 0..<13 {
        let k = Float(i)
        let u = (t - Murmur.pop) / (34 + 13 * abs(sin(k * 2.3)))
        guard u < 1 else { continue }
        let push = 1 - (1 - u) * (1 - u) * (1 - u)
        let heart = puffs[i * 3].0
        let shove: Float = (0.34 + 0.30 * abs(sin(k * 4))) * push
        let roll = (1.7 + 0.9 * sin(k * 5)) * push * (i.isMultiple(of: 2) ? 1 : -1)
        let sink: Float = 0.10 * bow(u) - 0.20 * u * u
        for j in 0..<3 {
          let (spot, radius) = puffs[i * 3 + j]
          let arm = spot - heart
          let bent = V(arm.x * cos(roll) - arm.y * sin(roll), arm.x * sin(roll) + arm.y * cos(roll), arm.z)
          let local: V = heart * (1 + shove) + bent * (1 + 0.25 * push)
          let c: V = home + x * local.x + y * local.y + n * local.z + up * sink
          // Small billows go first, so each scrap frays before it's gone.
          let life = 1 - smooth(u, j == 0 ? 0.10 : 0.16, j == 0 ? 0.86 : 1)
          shop.puff(c, radius * 0.95 * life)
        }
      }
    }
    finish(shop)

    // Light goes on after the solids. It has no depth of its own.
    if born > 0 {
      let c = path(fall)
      let flare = born * (0.55 + 0.6 * hump(t, 146, 151, 153, 160))
      for i in 0..<4 {
        let a = Float(i) * (.pi / 4) + 0.2 + t * 0.02
        let ray = x * cos(a) + y * sin(a)
        let long: Float = i.isMultiple(of: 2) ? 0.50 : 0.27
        let wide = (y * cos(a) - x * sin(a)) * 0.030
        strip([c - ray * long, c, c + ray * long], [.zero, wide, .zero], C(1, 0.80, 0.36, 0.8 * flare), 1)
      }
      if fall > 0.02 {
        var line = [V](), widths = [V]()
        for j in 0...16 {
          let u = max(0, fall - 0.55 * (1 - Float(j) / 16))
          let a = path(u), b = path(min(1, u + 0.02))
          let across = cross(b - a, n)
          line.append(a)
          widths.append((length_squared(across) > 1e-10 ? normalize(across) : x) * (0.085 * Float(j) / 16))
        }
        strip(line, widths, C(1, 0.72, 0.32, 0.9 * born), 1)
      }
    }
    // Swallowed. A jolt of light runs down through the feet into the grass.
    let h = t - Murmur.gulp
    if h >= 0, h < 34 {
      let chest = base + up * 0.55
      illuminate(Impact(source: C(chest, h + 1), impulse: C(up, 0.70), tint: C(1, 0.78, 0.38, 1)))
      let u = smooth(h, 0, 30)
      spiral(base + up * 0.42, axis: up, progress: max(0.001, u), radius: 0.62 + 0.42 * u, pitch: 0.62, tint: C(1, 0.72, 0.30, 0.95), count: 3)
      for i in 0..<14 {
        let k = Float(i)
        let v = (h - 0.4 * Float(i % 5)) / (24 + 7 * sin(k * 3))
        guard v > 0, v < 1 else { continue }
        let a = k * 2.4
        let out = x * cos(a) + n * sin(a)
        let lift: Float = 0.95 * v - 0.85 * v * v + 0.3 * sin(k)
        let c: V = chest + out * (0.42 + 0.62 * v) + up * lift
        let r = 0.052 * bow(0.1 + 0.9 * v)
        strip([c - x * (r * 2), c, c + x * (r * 2)], [.zero, y * (r * 0.34), .zero], C(1, 0.86, 0.5, 1), 1)
        strip([c - y * (r * 2.4), c, c + y * (r * 2.4)], [.zero, x * (r * 0.34), .zero], C(1, 0.86, 0.5, 1), 1)
      }
      let front = base + axis * (1.15 * u) + up * 0.08
      let back = base - axis * (1.15 * u) + up * 0.08
      bend(axis, C(front, 0.8 * bow(u)), C(back, 0.8 * bow(u)))
    } else {
      illuminate(Impact(tint: night))
      let breath = 0.5 + 0.5 * sin(t * 0.075)
      bend(axis, C(mouth + axis * 0.4 - up * 0.7, 0.20 * breath * (1 - smooth(t, 196, 212))))
    }
  }
}
