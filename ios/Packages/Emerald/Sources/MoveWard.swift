import simd

// Detect stops a clock on the grass, reads three strikes before they are
// thrown and steps around each one. Endure takes every ounce of three stone
// yokes, burns down to a last spark, and stands up through them.
// Neither move touches the opponent.
private struct Vigil {
  let age: Float
  let side: Float

  init(_ beat: BattleBeat) {
    age = beat.age * (215 / beat.statusDuration)
    side = beat.side
  }
  func arc(_ a: Float, _ b: Float) -> Float { MoveSculpt.arc(age, a, b) }
  func hold(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(age, a, b) * (1 - smooth(age, c, d))
  }

  // MARK: Detect timing

  static let stop: Float = 36
  static let resume: Float = 126
  static let passes: [Float] = [57, 87, 115]
  // Lane bearing off the axis, height at the body.
  static let lanes: [(Float, Float)] = [(0.34, 0.62), (-0.40, 0.74), (0.06, 0.21)]

  // The pose is x toward the camera, y toward the opponent.
  var evade: Pose {
    let t = age
    let coil = hold(5, 26, 38, 48)
    let still = hold(26, 38, 44, 50)
    let slip = hold(44, 54, 61, 74)
    let sway = hold(74, 84, 92, 103)
    let load = hold(97, 103, 104, 107)
    let hop = arc(105, 125)
    let land = hold(122, 126, 127, 138)
    let proud = hold(148, 164, 184, 208)
    let nod = arc(166, 180)
    var p = Pose(position: .zero, yaw: 0)
    p.position.x = -0.40 * slip + 0.37 * sway
    p.position.y = -0.05 * coil - 0.13 * sway + 0.05 * slip
    p.tilt = 0.15 * coil - 0.05 * still + 0.10 * slip - 0.27 * sway + 0.12 * load
      - 0.10 * hop + 0.13 * land - 0.085 * proud + 0.12 * nod
    // Shoulders open away from the strike so it slides past the chest.
    var turn = 0.62 * slip - 0.50 * sway - 0.14 * coil + 0.10 * proud
    let spin = 2 * Float.pi * smooth(t, 105, 125)
    turn += atan2f(sin(spin), cos(spin))
    p.yaw = side * turn
    p.action.x = 0.13 * coil + 0.05 * slip + 0.05 * sway + 0.20 * load - 0.09 * hop + 0.22 * land
    p.action.y = 0.40 * slip + 0.40 * sway + 0.80 * hop + 0.25 * proud
    p.action.z = side * (-0.25 * slip + 0.18 * sway)
    p.lift = max(MoveSculpt.footing(p), 0.62 * hop)
    p.flash = 0.20 * arc(28, 46) + 0.15 * arc(124, 140)
    return p
  }

  // Lane progress. Fast in, all but stopped beside the body, fast out.
  static func travel(_ tau: Float) -> Float {
    let x = min(16, max(-20, tau))
    return -(0.021 * x + 0.000165 * x * x * x)
  }

  // The needle hunts, then jumps to each bearing before the strike shows.
  var needle: Float {
    let t = age
    func settle(_ start: Float, _ from: Float, _ to: Float) -> Float {
      let u = t - start
      return u <= 0 ? from : to + (from - to) * expf(-u / 3.6) * cos(u * 0.78)
    }
    if t < 32 { return 2.5 * sin(t * 0.21) * (1 - 0.45 * smooth(t, 8, 32)) }
    let from: Float = 2.5 * sin(32 * 0.21) * 0.55
    if t < 67 { return settle(32, from, Self.lanes[0].0) }
    if t < 97 { return settle(67, Self.lanes[0].0, Self.lanes[1].0) }
    let last = settle(97, Self.lanes[1].0, Self.lanes[2].0)
    return last + 4 * Float.pi * smooth(t, Self.resume, 176)
  }
  // An escapement. Every step overshoots a little and rocks back.
  var dial: Float {
    func steps(_ x: Float) -> Float {
      let n = floorf(x), f = x - n
      return (n + smooth(f, 0, 0.42) + 0.16 * MoveSculpt.arc(f, 0.25, 0.75)) * (.pi / 12)
    }
    return steps(min(age, Self.stop) / 6) + steps(max(0, age - Self.resume) / 5)
  }

  // MARK: Endure timing

  static let blows: [Float] = [46, 68, 90]
  static let burst: Float = 146
  var strain: Float { hold(92, 104, 132, 145) }
  var shiver: Float { sin(age * 1.31) + 0.45 * sin(age * 2.17 + 1) }
  var heave: Float { smooth(age, 131, Self.burst) }

  // Fuel left in the fire. It falls with each blow until one spark remains.
  var will: Float {
    var x = smooth(age, 18, 34)
    x -= 0.28 * smooth(age, 46, 52)
    x -= 0.30 * smooth(age, 68, 75)
    x -= 0.42 * smooth(age, 90, 112)
    return max(0, x)
  }
  var stand: Pose {
    var jar: Float = 0
    var sink: Float = 0
    for b in Self.blows {
      jar += smooth(age, b - 1, b + 2) * (1 - smooth(age, b + 3, b + 15))
      sink += smooth(age, b, b + 7) / 3
    }
    sink *= 1 - smooth(age, 131, 145)
    let brace = hold(4, 17, 19, 25)
    let set = smooth(age, 20, 28) * (1 - smooth(age, 130, 144))
    let stomp = hold(23, 25, 26, 36)
    let faint = hold(106, 118, 124, 131)
    let rise = hold(136, 147, 166, 188)
    let leap = arc(143, 160)
    let land = hold(158, 161, 162, 172)
    let breath = hold(178, 188, 192, 210)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.06 * brace + 0.05 * set - 0.035 * jar + 0.06 * rise
    p.position.x = 0.014 * shiver * strain
    p.yaw = side * (-0.16 * set + 0.022 * shiver * strain + 0.12 * faint + 0.09 * rise)
    p.tilt = -0.13 * brace + 0.10 * stomp + 0.07 * set + 0.10 * jar + 0.12 * sink
      + 0.08 * faint - 0.25 * rise + 0.09 * land + 0.07 * breath
    p.action.x = 0.10 * brace + 0.17 * stomp + 0.06 * set + 0.16 * jar + 0.17 * sink
      + 0.012 * shiver * strain - 0.11 * leap + 0.17 * land + 0.07 * breath
    p.action.y = 0.25 * jar + 0.5 * strain * (1 - faint) + rise
    p.action.z = side * (0.022 * shiver * strain - 0.05 * faint)
    p.lift = max(MoveSculpt.footing(p), 0.12 * arc(8, 25) + 0.40 * leap)
    p.flash = 0.15 * jar + 0.42 * hold(138, 147, 150, 172)
    return p
  }
}

extension BattleBeat {
  func poseWard(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let q: Pose
    switch move.rawValue {
    case "detect":
      guard casting, !missed else { return true }
      q = Vigil(self).evade
    case "endure":
      guard casting, !missed else { return true }
      q = Vigil(self).stand
    default: return false
    }
    p.position += forward * q.position.y + V2(0.6, 0.8) * q.position.x
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

extension BattleInk {
  mutating func drawWard(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    let detect: Bool
    switch beat.move.rawValue {
    case "detect": detect = true
    case "endure": detect = false
    default: return false
    }
    let c = Vigil(beat)
    guard !beat.missed, c.age > 3, c.age < 212 else { return true }
    let up = V(0, 1, 0), near = V(0.6, 0, 0.8)
    // Undo the performance. Props stay on the caster's own patch of turf.
    let p = detect ? c.evade : c.stand
    var mark = root - axis * p.position.y - near * p.position.x
    mark.y = root.y - p.lift - 0.012
    // The shared view is aimed at the opponent. Swing it to the caster.
    let look = normalize(target + view * 5.2 - (mark + up * 0.6))
    let x = normalize(cross(up, look))
    let stage = WardStage(mark: mark, axis: axis, near: near, look: look, right: x, tall: cross(look, x), sight: view)
    if detect { stoppedClock(c, stage) } else { lastSpark(c, stage) }
    return true
  }

  // Bright, slender four-point star.
  private mutating func wardGlint(_ p: V, _ s: WardStage, _ size: Float, _ turn: Float, _ tint: C) {
    guard size > 0.004 else { return }
    for i in 0..<4 {
      let a = turn + Float(i) * (.pi / 4)
      let d = s.right * cos(a) + s.tall * sin(a)
      let r = d * (size * (i.isMultiple(of: 2) ? 1 : 0.42))
      strip([p - r, p, p + r], [.zero, cross(s.look, d) * (0.085 * size), .zero], tint, 1)
    }
  }

  // A flat, feathered hoop on the turf.
  private mutating func wardRipple(_ p: V, _ s: WardStage, _ radius: Float, _ width: Float, _ tint: C) {
    guard tint.w > 0.01, radius > 0.01 else { return }
    for part in 0..<3 {
      var line = [V](), wide = [V]()
      for j in 0...16 {
        let f = Float(j) / 16
        let a = (Float(part) + 1.12 * f) * (2 * .pi / 3) + radius
        let d = s.axis * cos(a) + s.near * sin(a)
        line.append(p + d * radius)
        wide.append((d * 0.8 + V(0, 0.6, 0)) * (width * sin(.pi * f)))
      }
      strip(line, wide, tint, 1)
    }
  }
}

private struct WardStage {
  typealias V = SIMD3<Float>
  let mark, axis, near, look, right, tall: V
  // Toward the camera from the opponent.
  let sight: V
  func ground(_ angle: Float) -> V { axis * cos(angle) + near * sin(angle) }
}

private func wardHash(_ x: Float) -> Float {
  let v = sin(x * 127.1 + 11.7) * 43.7585
  return v - floorf(v)
}

extension MoveSculpt {
  // Convex solid from rings of matching corners. Each flat is turned away
  // from the middle, so the caller never worries about winding.
  fileprivate mutating func wardSolid(_ rows: [[V]], _ skin: (V, Int) -> Skin) {
    guard let first = rows.first, let last = rows.last, rows.count > 1 else { return }
    let count = first.count
    var mid = V.zero
    for row in rows { for p in row { mid += p } }
    mid /= Float(count * rows.count)
    func flat(_ a: V, _ b: V, _ c: V, _ j: Int) {
      let n = cross(b - a, c - a)
      guard length_squared(n) > 1e-13 else { return }
      let paint = skin(normalize(n) * (dot(n, a - mid) < 0 ? -1 : 1), j)
      if dot(n, a - mid) < 0 {
        face(a, c, b, paint, solid: true)
      } else {
        face(a, b, c, paint, solid: true)
      }
    }
    for i in 1..<rows.count {
      for j in 0..<count {
        let k = (j + 1) % count
        flat(rows[i - 1][j], rows[i - 1][k], rows[i][j], j)
        flat(rows[i - 1][k], rows[i][k], rows[i][j], j)
      }
    }
    for j in 1..<(count - 1) {
      flat(first[0], first[j], first[j + 1], count)
      flat(last[0], last[j], last[j + 1], count)
    }
  }

  // One licking tongue of solid flame, with a hotter one inside.
  fileprivate mutating func wardFlame(_ foot: V, _ lean: V, _ wide: V, _ height: Float, _ width: Float, _ sway: Float) {
    guard height > 0.02 else { return }
    let up = V(0, 1, 0)
    for layer in 0..<2 {
      let core = layer == 1
      let h = height * (core ? 0.60 : 1), w = width * (core ? 0.52 : 1)
      let path = (0...8).map { j -> V in
        let f = Float(j) / 8
        return foot + up * (h * f) + lean * (h * (0.34 * f * f)) + wide * (sway * h * 0.24 * sin(f * 4.4) * f)
      }
      overlay = core ? 0.10 : 0
      loft(path, wide, 7, skin: { f in
        core
          ? Skin(V(1, 0.50, 0.06), V(1, 0.88, 0.34), V(1, 0.7, 0.2))
          : Skin(V(0.78, 0.055, 0.008), V(1, 0.25 - 0.13 * f, 0.018), V(1, 0.45, 0.06))
      }) { f in
        let r = w * (0.34 + 1.5 * f) * powf(1 - f, 1.15) + 0.002
        return SIMD2(r, r * 0.72)
      }
    }
    overlay = 0
  }
}

// MARK: - Detect

extension BattleInk {
  private mutating func stoppedClock(_ c: Vigil, _ s: WardStage) {
    let t = c.age
    let up = V(0, 1, 0)
    let ice = C(0.42, 0.86, 1, 1)
    let since = t - Vigil.resume
    if since >= 0 {
      illuminate(Impact(source: C(s.mark + up * 0.2, since + 1), impulse: C(0, 1, 0, 0.62), tint: ice))
    } else {
      illuminate(Impact(tint: ice))
    }
    let hush = c.hold(5, 26, 34, 46)
    let slam = MoveSculpt.arc(since, -1, 22)
    bend(s.axis, C(s.mark + up * 0.1, 0.55 * hush), C(s.mark + up * 0.1, 0.9 * slam))

    var shape = MoveSculpt(s.look)
    clockFace(&shape, c, s)
    for k in 0..<3 { foreseen(&shape, c, s, k) }
    suspended(&shape, c, s)
    shape.paint(&self)

    // Time catches. A hoop of light leaves the dial, then nothing moves.
    for (start, span, power) in [(Vigil.stop - 2, Float(17), Float(0.9)), (Vigil.resume, 20, 1)] {
      let u = (t - start) / span
      if u > 0, u < 1 {
        let ease = u * (2 - u)
        wardRipple(s.mark + up * 0.13, s, 0.55 + 1.35 * ease, 0.15, C(0.38, 0.84, 1, power * (1 - u)))
        wardRipple(s.mark + up * (0.13 + 0.1 * ease), s, 0.40 + 1.0 * ease, 0.08, C(1, 0.87, 0.5, power * (1 - u)))
      }
    }
    // The eye opens, and winks once when it is over.
    let gaze = s.mark + s.axis * 0.25 + up * 0.92 + s.look * 0.42
    let open = c.arc(25, 47)
    wardGlint(gaze, s, 0.56 * open, 0.35 * smooth(t, 25, 47), C(0.62, 0.93, 1, 1.15 * open))
    let wink = c.arc(182, 203)
    wardGlint(gaze + up * 0.05, s, 0.36 * wink, 0.8 * smooth(t, 182, 203), C(1, 0.92, 0.62, 1.1 * wink))

    for k in 0..<3 {
      let tau = t - Vigil.passes[k]
      let live = smooth(tau, -14, -5) * (1 - smooth(tau, 9, 18))
      guard live > 0.01 else { continue }
      let (at, way) = strike(k, tau, s)
      let side = normalize(cross(way, up)), rise = cross(side, way)
      // Air folds around the point as it creeps past the body.
      for i in 0..<2 {
        let turn = Float(i) * .pi + 0.10 * tau
        var line = [V](), wide = [V]()
        for j in 0...18 {
          let f = Float(j) / 18
          let a = turn + 5.6 * f
          let r = 0.045 + 0.13 * (1 - f)
          let d = side * cos(a) + rise * sin(a)
          line.append(at + d * r - way * (0.80 - 1.05 * f))
          wide.append(d * (0.030 * sin(.pi * f)))
        }
        strip(line, wide, C(1, 0.34, 0.26, 0.9 * live), 1)
      }
      let u = (tau + 3) / 17
      if u > 0, u < 1 {
        let line = (0...24).map { j -> V in
          let a = Float(j) * (.pi / 12)
          return at + way * 0.16 + (side * cos(a) + rise * sin(a)) * (0.09 + 0.30 * u * (2 - u))
        }
        strip(line, line.map { normalize($0 - at) * (0.040 * (1 - u)) }, C(1, 0.62, 0.52, 0.85 * (1 - u)), 1)
      }
    }
  }

  // Center and heading of one foreseen strike.
  private func strike(_ k: Int, _ tau: Float, _ s: WardStage) -> (V, V) {
    let (bearing, height) = Vigil.lanes[k]
    let up = V(0, 1, 0)
    let run = -s.ground(bearing)
    let fall = smooth(tau, 1, 15)
    // Once the point is in the ground, the shaft rings.
    let ring = tau > 14 ? 0.15 * expf(-(tau - 14) / 6) * sin((tau - 14) * 1.5) : 0
    let pitch = (k == 2 ? 0.34 : 0.62) * fall + ring
    let sunk: Float = k == 2 ? 0.13 : 0.19
    let at = s.mark - run * Vigil.travel(tau) + up * (height + (sunk - height) * fall)
    return (at, normalize(run * cos(pitch) - up * sin(pitch)))
  }

  // Red glass. A long fluted point, a waisted grip and three swept vanes.
  private func foreseen(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage, _ k: Int) {
    let tau = c.age - Vigil.passes[k]
    let snap = Vigil.resume + 3 + 4 * Float(k)
    let up = V(0, 1, 0)
    guard tau > -23, c.age < snap + 30 else { return }
    let (at, way) = strike(k, tau, s)
    let side = normalize(cross(way, up)), rise = cross(side, way)
    let ruby = MoveSculpt.Skin(V(0.20, 0.002, 0.016), V(1, 0.085, 0.075), V(1, 0.42, 0.30), 1)
    let pale = MoveSculpt.Skin(V(0.62, 0.10, 0.09), V(1, 0.62, 0.50), V(1, 0.8, 0.7), 1)
    let broken = c.age - snap
    if broken < 0 {
      let grow = smooth(tau, -23, -13)
      let size = 1.12 * grow
      let stations: [(Float, Float)] = [
        (0.47, 0.001), (0.25, 0.052), (0.10, 0.075), (0.02, 0.036), (-0.20, 0.022), (-0.36, 0.030), (-0.41, 0.004),
      ]
      let path = stations.map { at + way * ($0.0 * size) }
      let across = normalize(side + rise)
      m.loft(path, across, 6, hard: true, skin: { f in f < 0.20 ? pale : ruby }) { f in
        let w = stations[Int((f * 6).rounded())].1 * size
        return SIMD2(w, w * 0.72)
      }
      for i in 0..<3 {
        let a = Float(i) * (2 * .pi / 3) + 0.6 + 0.09 * tau * (1 - smooth(tau, 10, 14))
        let d = side * cos(a) + rise * sin(a), e = cross(way, d) * (0.012 * size)
        func q(_ l: Float, _ r: Float) -> V { at + way * (l * size) + d * (r * size) }
        m.wardSolid(
          [[q(-0.17, 0.012), q(-0.36, 0.145), q(-0.52, 0.170), q(-0.39, 0.014)].map { $0 + e },
            [q(-0.17, 0.012), q(-0.36, 0.145), q(-0.52, 0.170), q(-0.39, 0.014)].map { $0 - e }]
        ) { _, j in j == 1 ? pale : ruby }
      }
      return
    }
    // Once time moves on, the strike never happened. The glass lets go.
    for i in 0..<13 {
      let f = Float(i)
      let u = broken / (19 + 9 * wardHash(f + 7))
      guard u < 1 else { continue }
      let a = f * 2.4
      let d = side * cos(a) + rise * sin(a)
      let out = d * (0.42 * u * (2 - u)) - way * (0.18 * u) + up * (0.95 * u * (1 - u) + 0.06 * u)
      var p = at + way * (0.46 - 0.075 * f) * 1.12 + out
      p.y = max(s.mark.y + 0.03, p.y)
      let spin = f + 9 * u
      let long = (way * cos(spin) + d * sin(spin)) * (0.10 * (1 - u * u) * (0.6 + 0.6 * wardHash(f)))
      let w = normalize(cross(long, up + way * 0.3)) * (0.35 * length(long))
      let h = normalize(cross(long, w)) * (0.24 * length(long))
      m.wardSolid([[p + long * 1.2, p + long * 1.2 + w * 0.02, p + long * 1.2 + h * 0.02], [p + w, p + h - w * 0.5, p - h - w * 0.5],
        [p - long, p - long + w * 0.05, p - long + h * 0.05]]) { _, j in j == 0 ? pale : ruby }
    }
  }

  // Bezel, hour studs and a needle, all floating just over the grass.
  private func clockFace(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage) {
    let t = c.age, up = V(0, 1, 0)
    let grow = smooth(t, 6, 24), close = smooth(t, 176, 202)
    let size = grow * (1 - close)
    guard size > 0.01 else { return }
    let base = s.mark + up * (0.135 + 0.05 * c.arc(120, 142) + 0.45 * close * close)
    let silver = MoveSculpt.Skin(V(0.075, 0.13, 0.20), V(0.72, 0.86, 0.95), V(0.55, 0.9, 1), 1)
    let brass = MoveSculpt.Skin(V(0.30, 0.13, 0.018), V(1, 0.72, 0.22), V(1, 0.9, 0.5), 1)
    let frozen = c.hold(35, 38, 124, 128)
    let glow = MoveSculpt.Skin(V(0.05, 0.45, 0.68), V(0.40, 0.94, 1), V(0.8, 1, 1), 1)
    let radius: Float = 1.02 * size
    for (r, w) in [(radius, Float(0.027)), (radius * 0.80, 0.011)] {
      let hoop = (0...56).map { j in base + s.ground(Float(j) * (.pi / 28)) * r }
      m.loft(hoop, up, 6, r == radius ? silver : brass) { _ in SIMD2(w * 0.75, w) }
    }
    for i in 0..<12 {
      let a = c.dial + Float(i) * (.pi / 6)
      let d = s.ground(a), e = cross(up, d)
      let major = i % 3 == 0
      let long: Float = major ? 0.095 : 0.050, wide: Float = major ? 0.030 : 0.018
      let mid = base + d * (radius * 0.90) + up * 0.004
      func row(_ l: Float, _ k: Float, _ y: Float) -> [V] {
        [mid + d * l + e * (wide * k), mid - d * l + e * (wide * k * 0.7), mid - d * l - e * (wide * k * 0.7), mid + d * l - e * (wide * k)]
          .map { $0 + up * y }
      }
      let paint = major && frozen > 0.5 ? glow : major ? brass : silver
      m.wardSolid([row(long, 1, -0.012), row(long, 1, 0.014), row(long * 0.72, 0.5, 0.034)]) { _, _ in paint }
    }
    // The hand is broken by the body: a leaf outside, a ring weight behind.
    let d = s.ground(c.needle), e = cross(up, d)
    let hand = base + up * 0.075
    func blade(_ stations: [(Float, Float)], _ paint: MoveSculpt.Skin) {
      let rows = stations.map { l, w -> [V] in
        let p = hand + d * (l * size)
        return [p + e * (w * size), p + up * (0.028 * w / 0.07), p - e * (w * size), p - up * (0.022 * w / 0.07)]
      }
      m.overlay = 0.04
      m.wardSolid(rows) { n, _ in
        dot(n, e) > 0 ? paint : MoveSculpt.Skin(paint.dark * 0.7, paint.lit * 0.72, paint.rim, paint.gloss)
      }
      m.overlay = 0
    }
    blade([(0.36, 0.010), (0.62, 0.040), (0.86, 0.072), (1.24, 0.002)], brass)
    blade([(-0.36, 0.010), (-0.56, 0.026), (-0.70, 0.050), (-0.80, 0.004)], silver)
  }

  // Clippings and dew thrown up by the crouch. They hang where they were
  // when the clock stopped, are brushed aside by each strike, then all fall.
  private func suspended(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage) {
    let t = c.age, up = V(0, 1, 0)
    for i in 0..<62 {
      let k = Float(i), h0 = wardHash(k), h1 = wardHash(k + 91), h2 = wardHash(k + 203)
      let dew = i % 4 == 3
      let start = 6 + 15 * h2
      let rise = min(1, max(0, (t - start) / (Vigil.stop + 2 - start)))
      guard rise > 0 else { continue }
      let climb = rise * (2 - rise)
      let angle = k * 2.39996 + 1.5 * climb
      let d = s.ground(angle)
      // Leave the face and chest clear on the camera's side.
      let clear = 0.42 * smooth(dot(d, s.look), 0.35, 0.9)
      // Nothing hangs in front of the opponent either.
      let r = 0.52 + 0.88 * sqrt(h0) * (1 - 0.42 * smooth(dot(d, s.axis), 0.55, 0.9)) + clear
      let high = 0.24 + 1.42 * h1
      var p = s.mark + d * (0.35 + (r - 0.35) * climb) + up * (0.05 + high * climb)
      // Thin out whatever would hang across either face.
      let rest = s.mark + d * r + up * high
      func shown(_ face: V, _ ray: V) -> Float {
        let away = rest - face, ahead = dot(away, ray)
        return ahead < 0 ? 1 : smooth(length(away - ray * ahead), 0.30, 0.46)
      }
      let open = min(shown(s.mark + s.axis * 2.28 + up * 0.46, s.sight), shown(s.mark + up * 0.86, s.look))
      guard open > 0.03 else { continue }
      var spin = k * 1.7 + 4.4 * climb + 0.0035 * (t - Vigil.stop) * (rise < 1 ? 0 : 1)
      for q in 0..<3 {
        let tau = t - Vigil.passes[q]
        guard tau > -16 else { continue }
        let way = -s.ground(Vigil.lanes[q].0)
        let line = s.mark + up * Vigil.lanes[q].1
        let along = dot(p - line, way)
        let off = p - line - way * along
        let gap = length(off)
        let push = expf(-gap * gap * 9) * smooth(-Vigil.travel(tau) + 0.40 - along, 0, 0.42)
        p += (off * (0.24 / max(0.08, gap)) + way * 0.20) * push
        spin += 2.4 * push
      }
      let fall = t - Vigil.resume - 5 * h2
      var alpha: Float = 1
      if fall > 0 {
        let drag: Float = dew ? 0.0062 : 0.0021 + 0.0010 * h0
        let drop = drag * fall * fall
        let floor = s.mark.y + 0.045
        let left = p.y - floor
        if drop < left {
          p.y -= drop
          if !dew {
            p += d * (0.07 * sin(0.19 * fall + k))
            spin += 0.15 * fall
          }
        } else {
          let rest = fall - sqrt(left / drag)
          p.y = floor
          alpha = dew ? 0 : 1 - smooth(rest, 6, 24)
          if dew {
            // Each bead lands as a small open crown.
            let u = rest / 9
            if u < 1 {
              let water = MoveSculpt.Skin(V(0.10, 0.42, 0.62), V(0.60, 0.92, 1), V(1, 1, 1), 1)
              for j in 0..<4 {
                let z = s.ground(Float(j) * 1.57 + k)
                let q = p + z * (0.12 * u) + up * (0.26 * u * (1 - u))
                let b = 0.013 * (1 - u)
                m.ball(q, s.right * b, s.tall * b, s.look * b, water, 5, 4)
              }
            }
          }
        }
      }
      guard alpha > 0.02 else { continue }
      if dew {
        let b = (0.020 + 0.018 * h0) * smooth(rise, 0, 0.3) * open
        let long = fall > 0 ? Float(1.5) : 1 + 0.9 * (1 - rise)
        let water = MoveSculpt.Skin(V(0.055, 0.30, 0.50), V(0.58, 0.91, 1), V(1, 1, 1), 1)
        m.ball(p, s.right * b, up * (b * long), cross(s.right, up) * b, water, 9, 6)
        continue
      }
      let lay = fall > 0 && p.y < s.mark.y + 0.05
      let a = s.ground(spin * 0.7), v = lay ? a : normalize(a * cos(spin) + up * sin(spin))
      let w = normalize(cross(v, s.ground(spin * 0.7 + 1.2) + up * 0.31))
      let size = (0.070 + 0.060 * h2) * open * smooth(rise, 0, 0.35) * (0.4 + 0.6 * alpha)
      let ridge = cross(v, w) * (0.16 * size)
      let gold = i % 5 == 0
      let dark = gold ? V(0.36, 0.17, 0.012) : V(0.030, 0.13, 0.010)
      let lit = gold ? V(0.98, 0.72, 0.13) : V(0.40, 0.72, 0.085)
      let skin = MoveSculpt.Skin(dark, lit, lit)
      let head = p + v * size, tail = p - v * size
      let l = p + w * (0.31 * size) - v * (0.10 * size), n = p - w * (0.31 * size) - v * (0.10 * size)
      let spine = p - ridge
      m.face(head, l, spine, skin)
      m.face(l, tail, spine, skin)
      m.face(head, spine, n, skin)
      m.face(n, spine, tail, skin)
    }
  }
}

// MARK: - Endure

extension BattleInk {
  private mutating func lastSpark(_ c: Vigil, _ s: WardStage) {
    let t = c.age, up = V(0, 1, 0)
    let fire = C(1, 0.43, 0.10, 1)
    let freed = t - Vigil.burst
    var landed: Float = -1
    for b in Vigil.blows where t >= b { landed = t - b }
    if t >= 24, landed < 0 { landed = t - 24 }
    if freed >= 0 {
      illuminate(Impact(source: C(s.mark + up * 0.45, freed + 1), impulse: C(0, 1, 0, 1.05), tint: fire))
    } else if landed >= 0, landed < 33 {
      illuminate(Impact(source: C(s.mark + up * 0.08, landed + 1), impulse: C(0, -1, 0, 0.80), tint: C(1, 0.76, 0.48, 1)))
    } else {
      illuminate(Impact(tint: fire))
    }
    let thud = landed >= 0 && freed < 0 ? MoveSculpt.arc(landed, -2, 17) : 0
    bend(s.axis, C(s.mark + up * 0.1, 0.92 * thud), C(s.mark + up * 0.1, 0.4 * c.strain),
      C(s.mark + up * 0.2, MoveSculpt.arc(freed, -2, 26)))

    fissures(c, s)
    var shape = MoveSculpt(s.look)
    brokenTurf(&shape, c, s)
    for i in 0..<3 { yoke(&shape, c, s, i) }
    flames(&shape, c, s)
    shape.paint(&self)

    // Dust jumps from the turf with every load.
    for (n, b) in ([24] + Vigil.blows + [Vigil.burst + 1]).enumerated() {
      let age = t - b
      guard age > 0, age < 34 else { continue }
      let big = n == 4
      for i in 0..<(big ? 16 : 11) {
        let k = Float(i) + Float(n) * 3.7
        let u = age / (21 + 11 * wardHash(k))
        guard u < 1 else { continue }
        let d = s.ground(k * 2.4)
        let q = s.mark + d * (1.02 + (big ? 0.72 : 0.42) * u * (2 - u)) + up * (0.09 + 0.20 * u)
        sculptPuff(q, s.right, s.tall, 0.09 + 0.20 * u, V(0.57, 0.46, 0.31),
          0.62 * smooth(u, 0, 0.12) * (1 - u), k + 1.3 * u)
      }
      if age < 16 {
        let u = age / 16
        wardRipple(s.mark + up * 0.10, s, 0.95 + (big ? 1.15 : 0.72) * u * (2 - u), 0.13,
          C(1, big ? 0.50 : 0.72, big ? 0.13 : 0.40, (big ? 1.1 : 0.6) * (1 - u)))
      }
    }

    // One spark is left. It gutters, holds, then drops back into the chest.
    let spark = c.hold(98, 112, 136, 143)
    if spark > 0 {
      let home = smooth(t, 132, 142)
      let gutter = 1 - 0.42 * c.hold(114, 119, 121, 126)
      let flat = normalize(V(s.look.x, 0, s.look.z))
      let p = s.mark + (flat * 0.52 + s.axis * 0.38) * (1 - 0.72 * home) + up * (0.68 + 0.016 * sin(t * 0.14) - 0.06 * home)
      let r = 0.105 * spark * gutter * (1 + 0.10 * sin(t * 0.9))
      var ember = MoveSculpt(s.look)
      ember.wardFlame(p - up * r, s.right * (0.2 * sin(t * 0.11)), s.right, 4.4 * r, 1.05 * r, sin(t * 0.21))
      ember.paint(&self)
      wardGlint(p + up * r * 0.6, s, (0.27 + 0.42 * home) * spark * gutter, 0.02 * t, C(1, 0.58, 0.15, 0.95 * spark * gutter))
    }
    // Hot flecks. They sink with the fire, and stream up on the release.
    for i in 0..<44 {
      let k = Float(i), h = wardHash(k + 17)
      let late = i >= 12
      let start = late ? Vigil.burst - 3 + 26 * wardHash(k + 5) : 28 + 5 * k
      let u = (t - start) / (late ? 25 + 13 * h : 24)
      guard u > 0, u < 1 else { continue }
      let a = k * 2.4 + 1.5 * u
      let r = late ? 0.42 + 0.72 * h + 0.30 * u : 0.68
      let q = s.mark + s.ground(a) * r + up * (0.12 + (late ? 1.75 + 0.5 * h : 0.55) * u * (1.35 - 0.35 * u))
      let w = s.right * ((late ? 0.026 : 0.016) * sin(.pi * u))
      strip([q - up * (0.17 * (1 - u) + 0.02), q + up * 0.02], [w, w], C(1, 0.36 + 0.3 * h, 0.06, 1 - u), 2)
    }
  }

  // Molten cracks run out from the footprint along a crooked line.
  private mutating func fissures(_ c: Vigil, _ s: WardStage) {
    let t = c.age, up = V(0, 1, 0)
    let gone = smooth(t, 176, 208)
    let heat = min(1, 0.32 + 0.5 * c.will + c.heave)
    for i in 0..<9 {
      let k = Float(i), h = wardHash(k + 40)
      var reach = 0.42 * smooth(t, 24, 29)
      for b in Vigil.blows { reach += 0.17 * smooth(t, b, b + 4) }
      reach += 0.30 * smooth(t, Vigil.burst, Vigil.burst + 8)
      reach *= 0.78 + 0.42 * h
      guard reach > 0.02, gone < 1 else { continue }
      let a = k * (2 * .pi / 9) + 0.4 * h
      let d = s.ground(a), e = cross(up, d)
      let steps = 7
      func at(_ j: Int) -> V {
        let f = Float(j) / Float(steps)
        let zig = j == 0 ? 0 : (wardHash(k * 9 + Float(j)) - 0.5) * 0.19 * f
        return s.mark + d * (0.52 + 1.05 * reach * f) + e * zig + up * 0.052
      }
      for j in 0..<steps {
        let f = Float(j) / Float(steps), g = Float(j + 1) / Float(steps)
        let w0 = e * ((0.060 * (1 - f) + 0.008) * (1 - gone)), w1 = e * ((0.060 * (1 - g)) * (1 - gone))
        let p = at(j), q = at(j + 1)
        quad(p - w0, p + w0, q + w1, q - w1, C(0.035, 0.014, 0.007, 0.96), C(0.035, 0.014, 0.007, 0.96))
        let hot = C(1, 0.20 + 0.42 * heat, 0.03 + 0.10 * heat, heat * (1 - gone))
        quad(p - w0 * 0.52, p + w0 * 0.52, q + w1 * 0.52, q - w1 * 0.52, hot, hot * C(1, 0.55, 0.5, 1))
      }
    }
  }

  // The lawn around the feet lifts in slabs, further with every blow.
  private func brokenTurf(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage) {
    let t = c.age, up = V(0, 1, 0)
    let sod = MoveSculpt.Skin(V(0.030, 0.050, 0.005), V(0.130, 0.175, 0.018), V(0.1, 0.15, 0.03))
    let soil = MoveSculpt.Skin(V(0.050, 0.020, 0.008), V(0.26, 0.125, 0.050), V(0.3, 0.17, 0.08))
    for i in 0..<9 {
      let k = Float(i), h = wardHash(k + 63)
      var tip = 0.16 * smooth(t, 24, 28)
      var kick: Float = 0
      for b in Vigil.blows {
        tip += 0.115 * smooth(t, b, b + 4)
        kick += 0.05 * MoveSculpt.arc(t, b, b + 11)
      }
      kick += 0.10 * MoveSculpt.arc(t, Vigil.burst, Vigil.burst + 15)
      let settle = smooth(t, 172, 205)
      tip *= (0.75 + 0.5 * h) * (1 - 0.9 * settle)
      guard tip > 0.01, settle < 1 else { continue }
      let a = (k + 0.5) * (2 * .pi / 9) + 0.15 * (h - 0.5)
      // Hinged on the outer edge. The torn inner edge lifts like a flap.
      let hinge = s.mark + s.ground(a) * (1.60 + 0.12 * h) + up * (0.012 + kick - 0.12 * settle)
      let into = -s.ground(a) * cos(tip) + up * sin(tip), top = s.ground(a) * sin(tip) + up * cos(tip)
      let e = cross(up, s.ground(a))
      let depth: Float = 0.31 + 0.10 * h, half: Float = 0.19 + 0.07 * h
      func corner(_ f: Float, _ w: Float, _ y: Float) -> V {
        hinge + into * (depth * f) + e * (half * w * (1.42 - 0.40 * f)) - top * y
      }
      m.overlay = -0.24
      let rag = 0.24 * (h - 0.5)
      let plan: [(Float, Float)] = [(0, -1), (0.05, 0.9), (0.55, 1.12), (0.84 + rag, 0.72), (1.08, 0.12), (0.86 - rag, -0.66), (0.42, -1.1)]
      m.wardSolid([
        plan.map { corner($0.0, $0.1, 0) }, plan.map { corner($0.0 * 0.97, $0.1 * 0.96, 0.045) },
        plan.map { corner(0.1 + $0.0 * 0.70, $0.1 * 0.66, 0.135) },
      ]) { n, j in
        if dot(n, top) > 0.75 { return sod }
        let g = 0.72 + 0.5 * wardHash(k * 11 + Float(j))
        return MoveSculpt.Skin(soil.dark * g, soil.lit * g, soil.rim)
      }
      // Still growing: thick uneven blades cover the slab and hang over
      // the tear, so no flat green face is left showing.
      m.overlay = 0.03
      for q in 0..<72 {
        let z = Float(q) + 80 * k, g0 = wardHash(z + 0.3), g1 = wardHash(z + 9.1), g2 = wardHash(z + 21.7)
        let f = 0.02 + 1.0 * g0, w = (2 * g1 - 1) * (1.05 - 0.30 * f)
        let foot = corner(f, w, 0.004)
        let bow = e * (0.9 * (g2 - 0.5)) + into * (0.75 + 0.25 * f)
        let long = 0.105 + 0.075 * g2
        let half = normalize(e + into * (g0 - 0.5)) * (0.017 + 0.007 * g1)
        let mid = foot + (top * 0.55 + bow * 0.60) * (long * 0.6), point = foot + (top * 0.38 + bow) * long
        let tone = 0.60 + 0.75 * g1
        let low = MoveSculpt.Skin(V(0.030, 0.052, 0.004) * tone, V(0.160, 0.225, 0.020) * tone, V(0.1, 0.2, 0.02))
        let high = MoveSculpt.Skin(V(0.095, 0.155, 0.010) * tone, V(0.47, 0.545, 0.075) * tone, V(0.4, 0.5, 0.1))
        m.face(foot - half, foot + half, mid + half * 0.7, low)
        m.face(foot - half, mid + half * 0.7, mid - half * 0.7, low)
        m.face(mid - half * 0.7, mid + half * 0.7, point, high)
      }
      m.overlay = 0
    }
  }

  // Three hewn collars. Rough wedges are held on one molten core, which
  // shows at the joints and grows brighter as the wearer pushes back.
  private func yoke(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage, _ n: Int) {
    let t = c.age, up = V(0, 1, 0)
    let blow = Vigil.blows[n], lead: Float = 15
    guard t > blow - lead, t < 208 else { return }
    let level = Float(n)
    let count = 2 * (9 - n)
    let out: Float = [1.12, 0.92, 0.73][n], wide: Float = 0.118, tall: Float = 0.098
    let rest = 0.09 + 0.17 * level
    let since = t - blow
    let fall = min(1, max(0, (since + lead) / lead))
    var y = rest + 2.55 * (1 - fall * fall)
    // A coin landing on its rim: wobble, then a flat, dead stop.
    let wobble = since > 0 ? expf(-since / 5) * 0.13 : 0.05 * (1 - fall)
    let turn = level * 0.9 + 0.035 * min(since, 0) + 0.10 * c.strain * smooth(t, 92, 130)
    if since > 0 { y += 0.055 * MoveSculpt.arc(since, 1, 9) }
    for b in Vigil.blows[(n + 1)...] { y -= 0.018 * MoveSculpt.arc(t, b, b + 8) }
    y += 0.007 * c.shiver * c.strain + c.heave * (0.14 + 0.10 * level)
    let radius = out * (1 - 0.055 * smooth(t, 94, 126) + 0.05 * c.heave)
    let lean = s.ground(2.1 * level + 0.9 * since)
    let freed = t - Vigil.burst
    let heat = min(1, 0.22 + 0.30 * c.strain + c.heave)

    if freed < 0 {
      let hoop = (0...40).map { j -> V in
        let d = s.ground(Float(j) * (.pi / 20))
        return s.mark + d * radius + up * (y + wobble * radius * dot(d, lean))
      }
      let molten = MoveSculpt.Skin(V(0.75, 0.05 + 0.25 * heat, 0.01), V(1, 0.16 + 0.62 * heat, 0.03 + 0.25 * heat * heat), V(1, 0.6, 0.2))
      m.overlay = -0.03
      m.loft(hoop, up, 6, molten) { _ in SIMD2(0.052, 0.062) }
      m.overlay = 0
    }
    let span = 2 * Float.pi / Float(count)
    for i in 0..<count {
      let k = Float(i) + 13 * level
      let h0 = wardHash(k + 3), h1 = wardHash(k + 31), h2 = wardHash(k + 57)
      let a = (Float(i) + 0.5) * span + turn
      let d = s.ground(a), e = cross(up, d)
      var center = s.mark + d * radius + up * (y + wobble * radius * dot(d, lean))
      var x = d, v = up, z = e
      var size: Float = 1
      if freed > 0 {
        // Thrown off as separate stones. Each comes down, skips and breaks up.
        // Fall short of the opponent. This is a release, never an attack.
        let speed = (0.020 + 0.019 * h0) * (1 - 0.45 * smooth(dot(d, s.axis), 0.2, 0.9))
        // Stones on the camera's side drop at once and leave the body in view.
        let front = smooth(dot(d, s.look), -0.05, 0.55)
        let lift = (0.048 + 0.040 * h1 + 0.010 * level) * (1 - 0.86 * front), g: Float = 0.0050
        let low = s.mark.y + 0.075
        let air = (lift + sqrt(lift * lift + 2 * g * max(0, center.y - low))) / g
        let hop = 0.42 * air
        let slow = min(freed, air) + 0.45 * min(max(0, freed - air), hop)
        center += d * (speed * slow) + e * (0.012 * (h2 - 0.5) * slow)
        if freed < air {
          center.y += lift * freed - 0.5 * g * freed * freed
        } else {
          let u = min(1, (freed - air) / hop)
          center.y = low + 0.36 * lift * hop * u * (1 - u)
        }
        let spin = (0.11 + 0.10 * h2) * slow * (h1 > 0.5 ? 1 : -1)
        let q = simd_quatf(angle: spin, axis: normalize(e + d * (h0 - 0.5)))
        x = q.act(d)
        v = q.act(up)
        z = q.act(e)
        size = 1 - smooth(t, 184 + 8 * h0, 200 + 7 * h0)
        guard size > 0.02 else { continue }
      }
      // Each voussoir is split by a hairline. The wide joints glow.
      let hair = (i.isMultiple(of: 2) ? 1 : -1) as Float
      let half = radius * tanf(span * 0.5) * 0.885
      center += z * (0.055 * half * hair * (freed > 0 ? 0 : 1))
      let rows = [Float(-1), -0.80, 0.80, 1].map { u -> [V] in
        let trim: Float = abs(u) == 1 ? 0.80 : 1
        let w = wide * trim, b = tall * trim
        // Follow the hoop so neighbouring stones meet along a clean joint.
        let bow = -half * half * u * u / (2 * radius)
        let plan: [(Float, Float)] = [(1, 0.55), (0.62, 1), (-0.62, 1), (-1, 0.55), (-1, -0.6), (-0.6, -1), (0.6, -1), (1, -0.6)]
        return plan.enumerated().map { j, p in
          let chip = 1 - 0.24 * wardHash(k * 8 + Float(j) + 5 * u)
          let along = z * (half * u * (1 + 0.10 * p.0))
          return center + (along + x * (p.0 * w * chip + bow) + v * (p.1 * b * chip)) * size
        }
      }
      let tone = 0.78 + 0.36 * h1
      m.wardSolid(rows) { nrm, j in
        let grain = tone * (0.90 + 0.20 * wardHash(k * 5 + Float(j)))
        let end = j == 8 && freed < 30
        if end {
          let cool = 1 - smooth(freed, 0, 12)
          return MoveSculpt.Skin(V(0.02, 0.016, 0.02) + V(0.75, 0.10, 0) * (heat * cool), V(0.14, 0.11, 0.105) + V(0.86, 0.33 * heat, 0.01) * (heat * cool), V(1, 0.5, 0.2))
        }
        return MoveSculpt.Skin(V(0.011, 0.010, 0.016) * grain, V(0.185, 0.160, 0.170) * grain, V(0.95, 0.42, 0.18) * (0.35 + 0.65 * heat), 0.12)
      }
    }
  }

  // The fire at its feet, and the crown that opens when it stands up.
  private func flames(_ m: inout MoveSculpt, _ c: Vigil, _ s: WardStage) {
    let t = c.age
    let low = c.will * (1 - smooth(t, 104, 114))
    let crown = c.hold(139, 151, 166, 192)
    let last = c.hold(160, 176, 186, 209)
    for i in 0..<14 {
      let k = Float(i), h = wardHash(k + 77)
      let a = k * (.pi / 7) + 0.16 * (h - 0.5)
      let d = s.ground(a)
      let back = smooth(-dot(d, s.look), -0.75, 0.55)
      let lick = 0.86 + 0.16 * sin(t * (0.34 + 0.10 * h) + 5 * h)
      if low > 0.03 {
        m.wardFlame(s.mark + d * 0.52 + V(0, 0.03, 0), d * (-0.4 * back), cross(V(0, 1, 0), d),
          (0.20 + 0.34 * back) * low * lick, 0.080 * (0.5 + 0.5 * low), sin(t * 0.27 + k))
      }
      let tall = max(crown * (0.34 + 1.16 * back) * (0.78 + 0.44 * h), last * (0.13 + 0.13 * back))
      if tall > 0.03 {
        let swell = 0.62 + 0.30 * smooth(t, 144, 160)
        m.wardFlame(s.mark + d * swell + V(0, 0.03, 0), d * (0.9 * crown * back), cross(V(0, 1, 0), d),
          tall * lick, 0.05 + 0.155 * crown * (0.65 + 0.35 * back), sin(t * 0.23 + k * 1.3))
      }
    }
  }
}
