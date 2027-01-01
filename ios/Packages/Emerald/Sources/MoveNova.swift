import simd

// Explosion and Self-Destruct. The cartridge empties the user's HP before the
// animation and reports damage later, so both fuses wait at their loudest until
// the HP edge. If the script moves on without one the user still goes off. The
// blast then stops short of the opponent, which doesn't react to it.
private struct Nova {
  static let blow: Float = 4  // everything falls inward first
  static let shell: Float = 9  // Explosion's front reaches the target
  static let bud: Float = 11  // Self-Destruct's third charge goes off under it
  let grand, confirmed, knockout: Bool
  let age, h, side, d, span, live: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "explosion": grand = true
    case "self destruct": grand = false
    default: return nil
    }
    age = beat.age
    side = beat.side
    h = beat.missed ? -1 : beat.impact
    confirmed = h >= 0
    knockout = beat.knockout && confirmed
    span = grand ? 96 : 88
    // The held announcement creeps up to 209 at most. Anything later means the
    // script was released without damage.
    if beat.missed {
      d = age - 84
    } else if age > 214 {
      d = age - 214 + max(0, h)
    } else {
      d = confirmed ? h - Self.blow : age - 214
    }
    live = beat.planned && !beat.missed ? beat.live : Self.unheld(beat.missed ? age * 2.2 : age) + max(0, h)
    fuse = beat.missed ? min(1, age / 80) * 200 : age
  }
  let fuse: Float  // authored wind-up clock, 0...200

  // Undo the hold in advanceAnnouncement, so flames and sparks keep running at
  // display speed while the pose waits for the cartridge.
  static func unheld(_ age: Float) -> Float {
    guard age > 182 else { return age }
    let end = min(age, 202), step = (end - 182) / 16
    var sum: Float = 182
    for i in 0..<16 {
      sum += step / (1 - 0.976 * smooth(182 + step * (Float(i) + 0.5), 182, 202))
    }
    return sum + max(0, age - 202) * 41.7
  }

  var intake: Float { smooth(d, -4, -0.4) }
  var ground: Float { 1 - smooth(d, span - 20, span - 2) }
  func wind(_ a: Float, _ b: Float) -> Float { max(smooth(fuse, a, b), smooth(h, 0, 2)) * (d < 0 ? 1 : 0) }
  func after(_ a: Float, _ b: Float, _ c: Float, _ e: Float) -> Float {
    smooth(d, a, b) * (1 - smooth(d, c, e))
  }
  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Seven contractions, closer together each time, then a steady flutter for
  // as long as the cartridge takes.
  static let beats: [Float] = [52, 86, 114, 137, 156, 171, 183]
  var pulse: Float {
    guard d < 0 else { return 0 }
    var sum: Float = 0
    for t in Self.beats { sum += smooth(fuse, t - 3, t) * (1 - smooth(fuse, t + 2, t + 13)) }
    let flutter = smooth(fuse, 186, 196) * (0.5 + 0.5 * sin(live * 0.62))
    return min(1, sum + flutter) * (1 - intake)
  }
  // Runs in quick at the end, but can't arrive before the damage does.
  var burnt: Float {
    let u = min(1, max(0, (fuse - 26) / 172))
    let s = 0.95 * powf(u, 1.55)
    return max(s, s + (1 - s) * smooth(d, -4, -1))
  }
  static func coil(_ s: Float) -> Float { 0.9 + 14.2 * s }

  func user() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    if grand {
      let brace = wind(8, 40), swell = wind(60, 196)
      let float = wind(112, 184) * (1 - intake)
      let shiver = sin(live * 1.31) * swell
      p.tilt = 0.13 * smooth(fuse, 6, 30) * (1 - smooth(fuse, 40, 74)) * (d < 0 ? 1 : 0)
      p.tilt += (-0.06 * swell + 0.05 * pulse) * (1 - intake) + 0.012 * shiver
      p.position.x = 0.012 * shiver
      p.action.x = 0.13 * brace * (1 - float) + 0.13 * pulse + 0.24 * intake * (d < 0 ? 1 : 0)
      p.lift = 0.20 * float + 0.02 * sin(live * 0.11) * float + 0.03 * p.action.x
      p.scale = 1 + 0.045 * pulse + 0.05 * swell * (1 - intake) - 0.17 * intake * (1 - smooth(d, 0, 6))
      // Curled up small for as long as the fire has it.
      p.scale -= 0.22 * after(1, 4, 24, 36)
      p.flash = 0.20 * pulse + 0.5 * intake * (1 - smooth(d, 2, 16))
      // The smoke parts on whatever is left of it, down on its knees.
      let spent = smooth(d, 6, 18)
      let pant = spent * sin(d * 0.27) * (1 - smooth(d, 60, 70))
      let drop = smooth(d, 52, 59)
      p.tilt += 0.22 * spent + 0.025 * pant + 0.36 * drop
      p.action.x += (0.24 + 0.03 * pant) * spent
      p.action.z = side * 0.10 * spent
    } else {
      let laid = smooth(fuse, 3, 25)
      let spark = Self.coil(burnt)
      let watch = smooth(fuse, 26, 44) * (1 - smooth(fuse, 128, 164)) * (d < 0 ? 1 : 0)
      let shut = wind(136, 178)
      let shiver = sin(live * 1.43) * wind(92, 186)
      if d < 0 { p.yaw = side * 2 * .pi * laid }
      p.yaw -= side * 0.42 * watch * sin(spark) + 0.02 * shiver
      p.tilt = 0.10 * watch * cos(spark) + 0.13 * shut * (1 - intake)
      p.position.x = 0.016 * shiver
      // It has only just worked out where the fuse goes.
      p.lift = 0.17 * Self.arc(fuse, 92, 108) * (d < 0 ? 1 : 0) + 0.07 * Self.arc(fuse, 4, 24)
      p.action.x = 0.20 * smooth(fuse, 106, 109) * (1 - smooth(fuse, 111, 122)) * (d < 0 ? 1 : 0)
      p.action.x += 0.19 * shut + 0.20 * intake * (d < 0 ? 1 : 0)
      p.scale = 1 + 0.05 * strobe - 0.16 * intake * (1 - smooth(d, 0, 5))
      p.scale -= 0.20 * after(0, 2, 13, 24)
      p.flash = 0.40 * strobe + 0.5 * intake * (1 - smooth(d, 2, 12))
      // Still upright, swaying, one cough, then flat on its back.
      let dazed = after(4, 14, 54, 62)
      let cough = after(40, 44, 46, 53)
      let fall = smooth(d, 57, 64)
      p.yaw += dazed * 0.10 * sin(d * 0.21)
      p.action.z = side * dazed * 0.15 * sin(d * 0.21)
      p.tilt += dazed * 0.05 * sin(d * 0.13) + 0.24 * cough - 0.80 * fall
      p.action.y = 0.9 * cough
      p.action.x += 0.10 * dazed + 0.13 * cough + 0.24 * after(63, 65, 66, 71)
      p.lift += 0.09 * Self.arc(d, 64, 71)
    }
    p.lift += 0.37 * abs(p.tilt) * (d < 0 ? 0.6 : 1) + 0.2 * abs(p.action.z)
    let gone = smooth(d, span - 26, span - 4)
    p.flash += smooth(d, span - 30, span - 12)
    p.lift += 0.34 * gone * gone
    p.scale *= 1 - gone
    return p
  }
  var strobe: Float {
    guard d < 0 else { return 0 }
    let t = min(live, 196)
    let phase = 0.00145 * t * t + 0.62 * max(0, live - 196)
    let x = 0.5 + 0.5 * sin(phase)
    return x * x * x * smooth(fuse, 60, 170) * (1 - intake)
  }

  func victim() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard confirmed else { return p }
    let hit = grand ? Self.shell : Self.bud
    let down: Float = grand ? 37 : 40
    let brace = smooth(h, 2, 6) * (1 - smooth(h, hit, hit + 3))
    let toss = smooth(h, hit, hit + 5) * (1 - smooth(h, down - 8, down + 1))
    let slam = smooth(h, down - 1, down + 2) * (1 - smooth(h, down + 4, down + 14))
    let home: Float = knockout ? 0 : smooth(h, 64, 88)
    let hop = 4 * home * (1 - home)
    let u = min(1, max(0, (h - hit) / (down - hit)))
    // Fast off the mark, a moment of hang, then all of the weight at once.
    let high = 4 * powf(u, 0.72) * (1 - powf(u, 0.72))
    p.position.y = -(grand ? 0.66 : 0.24) * (1 - (1 - u) * (1 - u)) * (1 - home)
    p.position.y -= 0.05 * brace
    p.position.x = side * (grand ? 0.10 : -0.08) * smooth(h, hit, down) * (1 - home)
    p.lift = (grand ? 0.92 : 1.16) * high + 0.15 * Self.arc(h, down + 1, down + 11) + 0.10 * hop
    p.yaw = side * 2 * .pi * smooth(h, hit, down + 4) * (grand ? 1 : -1)
    p.tilt = -0.10 * brace - (grand ? 0.58 : 0.34) * toss + 0.18 * slam - 0.05 * hop
    p.action.x = 0.16 * brace - 0.10 * toss + 0.34 * slam
    p.action.y = 0.5 * toss
    p.action.z = side * 0.20 * toss
    p.lift += 0.37 * abs(p.tilt) * (1 - smooth(p.lift, 0, 0.4))
    p.flash = 0.34 * smooth(h, hit - 1, hit + 1) * (1 - smooth(h, hit + 4, hit + 15))
    if knockout {
      let gone = smooth(h, span - 32, span - 8)
      p.flash += smooth(h, span - 40, span - 20)
      p.lift += 0.5 * gone * gone
      p.scale = 1 - gone
    }
    return p
  }
}

extension BattleBeat {
  // True for the two moves that finish their user. Its HP is already zero while
  // the fuse burns, so the stage has to keep it standing until this one ends.
  var detonates: Bool { move.rawValue == "explosion" || move.rawValue == "self destruct" }
  // Ticks since it went off, negative before. This is the camera's clock, because
  // a blast that misses has no impact to count from.
  var novaAge: Float { Nova(self)?.d ?? -1 }
  var novaResolve: Float {
    guard let nova = Nova(self) else { return 0 }
    return smooth(nova.d, nova.span - 24, nova.span - 1)
  }
  var novaActive: Bool {
    guard let nova = Nova(self) else { return false }
    // A hit that turned up after the fuse ran out still has to play its fall.
    return nova.d < nova.span || (nova.confirmed && nova.h < nova.span + Nova.blow)
  }

  func poseNova(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let nova = Nova(self) else { return false }
    let q = casting ? nova.user() : nova.victim()
    p.position += V2(forward.y, -forward.x) * q.position.x + forward * q.position.y
    p.yaw += q.yaw
    p.tilt += q.tilt
    p.lift += q.lift
    p.scale *= max(0, q.scale)
    p.action += q.action
    p.flash += q.flash
    return true
  }
}

private func grain(_ i: Float, _ k: Float) -> Float {
  let x = sin(i * 12.9898 + k * 78.233) * 437.585
  return x - floor(x)
}
private func blend(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ t: Float) -> SIMD3<Float> {
  a + (b - a) * t
}

// Ink tests scene depth without writing it. Flat ground goes down in call order,
// closed surfaces are culled, gathered and painted from far to near.
private struct NovaForge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  let view: V
  private var faces = [Face]()
  static let sun = normalize(V(0.39, 0.82, -0.43))
  static let lobes: [V] = (0..<26).map { i in
    let y = 1 - 2 * (Float(i) + 0.5) / 26, a = Float(i) * 2.39996 + 0.4 * grain(Float(i), 3)
    let r = sqrt(1 - y * y)
    return V(r * cos(a), y, r * sin(a))
  }

  init(_ view: V) {
    self.view = view
    faces.reserveCapacity(9000)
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

  // Violet soot through blood orange and gold to a warm cream, never white.
  static func fire(_ heat: Float) -> V {
    let stops = [
      V(0.040, 0.022, 0.034), V(0.26, 0.018, 0.016), V(0.80, 0.085, 0.008),
      V(1, 0.29, 0.015), V(1, 0.63, 0.08), V(1, 0.92, 0.50),
    ]
    let x = min(0.9999, max(0, heat)) * 5
    let i = Int(x)
    return blend(stops[i], stops[i + 1], x - Float(i))
  }
  static func smoke(_ n: V, _ pale: Float) -> V {
    let day = 0.5 + 0.5 * dot(n, sun)
    let dark = blend(V(0.046, 0.036, 0.050), V(0.20, 0.17, 0.18), pale)
    let lit = blend(V(0.44, 0.35, 0.31), V(0.88, 0.80, 0.70), pale)
    return blend(dark, lit, day * day)
  }

  // One sight line serves the whole picture, so solids keep a few faces beyond
  // their outline. Otherwise the far edge of a big one shows slits.
  private mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex, slack: Float = 0) {
    let n = cross(b.position - a.position, c.position - a.position)
    guard dot(n, view) > -slack * length(n), max(a.color.w, max(b.color.w, c.color.w)) > 0.004 else { return }
    faces.append(Face(a: a, b: b, c: c, depth: dot(view, a.position + b.position + c.position)))
  }

  // A grid closed around u. `at` also returns one painted value per point, such
  // as how deep in a fold it lies. Normals are smoothed over the neighbours.
  mutating func skin(
    _ columns: Int, _ rows: Int, slack: Float = 0, _ at: (Float, Float) -> (V, Float),
    _ tint: (_ facing: Float, _ normal: V, _ v: Float, _ mark: Float) -> C
  ) {
    var points = [(V, Float)]()
    points.reserveCapacity(columns * (rows + 1))
    for i in 0...rows {
      for j in 0..<columns { points.append(at(Float(j) / Float(columns), Float(i) / Float(rows))) }
    }
    var skin = [Vertex]()
    skin.reserveCapacity(points.count)
    for i in 0...rows {
      for j in 0..<columns {
        let k = i * columns
        let across = points[k + (j + 1) % columns].0 - points[k + (j + columns - 1) % columns].0
        let along = points[min(rows, i + 1) * columns + j].0 - points[max(0, i - 1) * columns + j].0
        var n = cross(across, along)
        if length_squared(n) < 1e-13 { n = i == 0 ? -along : along }
        n = length_squared(n) < 1e-13 ? view : normalize(n)
        let p = points[k + j]
        skin.append(Vertex(position: p.0, color: tint(dot(n, view), n, Float(i) / Float(rows), p.1)))
      }
    }
    for i in 0..<rows {
      for j in 0..<columns {
        let k = (j + 1) % columns
        let a = skin[i * columns + j], b = skin[i * columns + k]
        let c = skin[(i + 1) * columns + k], d = skin[(i + 1) * columns + j]
        face(a, b, c, slack: slack)
        face(a, c, d, slack: slack)
      }
    }
  }

  // Rounded cells on a sheet that wraps in x. One on a crown, zero in a crease.
  static func cells(_ x: Float, _ y: Float, _ wrap: Int) -> Float {
    let i = floor(x), j = floor(y)
    var near: Float = 4
    for a in -1...1 {
      for b in -1...1 {
        let ci = i + Float(a), cj = j + Float(b)
        let id = Float((Int(ci) % wrap + wrap) % wrap)
        let px = ci + 0.18 + 0.64 * grain(id, cj) - x
        let py = cj + 0.18 + 0.64 * grain(id + 31, cj) - y
        near = min(near, px * px + py * py)
      }
    }
    return sqrt(max(0, 1 - near * 1.55))
  }

  // One cauliflower head. Heat sits in the creases and leaves the crowns first.
  mutating func puff(
    _ p: V, _ r: Float, _ seed: Float, heat: Float, pale: Float, alpha: Float,
    flat: Float = 0.9, fine: Int = 14, spike: Float = 0
  ) {
    guard r > 0.008, alpha > 0.01 else { return }
    let spin = simd_quatf(angle: seed * 2.1, axis: normalize(V(sin(seed), 1, cos(seed * 1.7))))
    let knobs = Self.lobes.map { spin.act($0) }
    let long = knobs.indices.map { spike > 0 ? 0.25 + 0.75 * grain(Float($0), seed) : 0 }
    skin(fine, fine * 5 / 8, slack: 0.12 * smooth(heat, 0.3, 0.6), { u, v in
      let a = 2 * Float.pi * u, e = Float.pi * (v - 0.5)
      let n = V(cos(e) * cos(a), sin(e), -cos(e) * sin(a))
      var best: Float = -1, which = 0
      for (i, k) in knobs.enumerated() where i % 2 == 0 || fine > 18 {
        let x = dot(n, k)
        if x > best { best = x; which = i }
      }
      let f = smooth(best, fine > 18 ? 0.895 : 0.80, 0.995)
      // Big heads carry smaller ones. Leave them off at the poles.
      let small = fine > 18 ? Self.cells(u * 17, v * 9 + seed, 17) * smooth(cos(e), 0.12, 0.45) : 0
      let q = n * V(1, flat, 1) * (r * (0.74 + 0.13 * small + 0.30 * sqrt(f) + spike * powf(f, 6) * long[which]))
      return (p + q, fine > 18 ? 0.52 * f + 0.58 * small : f)
    }, { facing, n, _, f in
      let t = heat * (1.06 - 0.64 * f - 0.16 * (1 - max(0, facing)))
      let ash = Self.smoke(n, pale) * (0.46 + 0.54 * f)
      let burn = smooth(t, 0.10, 0.42)
      // Flame has an edge. Smoke thins out where the eye only grazes it.
      let body = burn + (1 - burn) * smooth(facing, 0.02, 0.62)
      return C(blend(ash, Self.fire(t), burn), alpha * body)
    })
  }

  // Dust driven along the ground. One rolling ring instead of separate puffs.
  mutating func surge(
    _ p: V, _ r: Float, _ wide: Float, _ high: Float, _ seed: Float, pale: Float, alpha: Float,
    heat: Float = 0, cells n: Int = 20
  ) {
    guard high > 0.006, alpha > 0.01 else { return }
    skin(n * 5, 9, { u, v in
      let a = 2 * Float.pi * u
      let f = Self.cells(u * Float(n), v * 2.6 + seed, n)
      let bank = 0.62 + 0.30 * sin(3 * a + seed * 5) + 0.26 * sin(8 * a - seed * 3) * sin(5 * a + 1)
      let s = Float.pi * v
      let q = r * (1 + 0.05 * sin(5 * a + seed * 9)) + wide * cos(s) * (0.80 + 0.40 * f)
      let y = high * powf(sin(s), 0.75) * (0.45 + 0.85 * f) * bank
      return (p + V(q * cos(a), y, -q * sin(a)), f)
    }, { facing, n, v, f in
      let t = heat * (1.0 - 0.6 * f)
      let burn = smooth(t, 0.10, 0.42)
      let rgb = blend(Self.smoke(n, pale) * (0.52 + 0.48 * f), Self.fire(t), burn)
      return C(rgb, alpha * smooth(sin(.pi * v), 0, 0.75) * smooth(facing, -0.1, 0.8) * (0.55 + 0.45 * f))
    })
  }

  // A round section swept along a path, each ring with its own radius and paint.
  mutating func tube(
    _ path: [V], _ sides: Int, _ radius: (Int) -> Float,
    _ paint: (_ facing: Float, _ normal: V, _ i: Int, _ around: Float) -> C
  ) {
    let last = path.count - 1
    guard last > 0 else { return }
    var x = V(0.31, 0.22, 0.93)
    var frames = [(V, V)]()
    for i in 0...last {
      let run = path[min(last, i + 1)] - path[max(0, i - 1)]
      let z = length_squared(run) > 1e-12 ? normalize(run) : V(0, 1, 0)
      let flat = x - z * dot(x, z)
      x = length_squared(flat) > 1e-6 ? normalize(flat) : normalize(cross(z, V(0.7, 0.1, 0.7)))
      frames.append((x, cross(z, x)))
    }
    skin(sides, last, { u, v in
      let i = min(last, Int(v * Float(last) + 0.5))
      let a = 2 * Float.pi * u
      return (path[i] + (frames[i].0 * cos(a) + frames[i].1 * sin(a)) * radius(i), u)
    }, { facing, n, v, u in paint(facing, n, min(last, Int(v * Float(last) + 0.5)), u) })
  }

  // The skin of the pressure front. Clear face on, brighter where it is seen
  // through more of itself.
  mutating func shell(_ p: V, _ r: Float, _ rise: Float, _ tint: V, _ alpha: Float) {
    guard alpha > 0.01, r > 0.02 else { return }
    skin(44, 11, { u, v in
      let a = 2 * Float.pi * u, e = 0.5 * Float.pi * v
      return (p + V(cos(e) * cos(a) * r, sin(e) * r * rise, -cos(e) * sin(a) * r), v)
    }, { facing, _, _, v in
      let edge = 1 - max(0, facing)
      return C(tint, alpha * edge * edge * edge * edge * smooth(v, 0, 0.22))
    })
  }

  // Rubble with a burnt lid. The colors stay neutral, because this can go off on
  // grass, sand, rock or a gym floor.
  mutating func rubble(_ p: V, _ turn: simd_quatf, _ r: Float, _ seed: Float, hot: Float, alpha: Float, flat: Float = 0.62) {
    guard r > 0.004, alpha > 0.01 else { return }
    let n = 5
    func corner(_ i: Int, _ low: Bool) -> V {
      let k = Float(i % n)
      let a = (k + 0.55 * grain(k, seed)) * (2 * .pi / Float(n))
      let s = r * (0.80 + 0.36 * grain(k, seed + 2)) * (low ? 0.66 : 1)
      return p + turn.act(V(s * cos(a), (low ? -1 : 1) * r * flat * (0.7 + 0.5 * grain(k, seed + 5)), -s * sin(a)))
    }
    func put(_ a: V, _ b: V, _ c: V, _ lid: Bool, _ glow: Float) {
      let m = cross(b - a, c - a)
      guard length_squared(m) > 1e-14 else { return }
      let light = 0.40 + 0.60 * max(0, dot(normalize(m), Self.sun))
      let base = lid ? V(0.130, 0.108, 0.096) : V(0.205, 0.150, 0.112)
      let rgb = C(base * light + Self.fire(0.62) * (glow * hot), alpha)
      face(Vertex(position: a, color: rgb), Vertex(position: b, color: rgb), Vertex(position: c, color: rgb))
    }
    let crown = p + turn.act(V(0, r * flat * 1.15, 0)), keel = p - turn.act(V(0, r * flat * 1.25, 0))
    for i in 0..<n {
      let a = corner(i, false), b = corner(i + 1, false), c = corner(i, true), e = corner(i + 1, true)
      put(crown, a, b, true, 0.05)
      put(a, c, e, false, 0.30)
      put(a, e, b, false, 0.30)
      put(e, c, keel, false, 0.75)
    }
  }
}

extension BattleInk {
  mutating func drawNova(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let nova = Nova(beat) else { return false }
    guard nova.d < nova.span - 1 else { return true }
    let up = V(0, 1, 0)
    let side = cross(up, axis)
    let left = V(axis.z, 0, -axis.x)
    // Neither the crater nor the charges follow a body that is being thrown. A
    // missed target dodges on a shared path, so use its mark instead.
    let own = nova.user()
    let base = V(root.x, 0.052, root.z)
      - (beat.missed ? V.zero : left * own.position.x + axis * own.position.y)
    let mark = base + axis * 2.6
    var forge = NovaForge(view)
    if nova.grand {
      novaStar(&forge, nova, base, axis, side)
      if nova.d >= 0 {
        novaCrater(&forge, nova, base, axis, side)
        novaCloud(&forge, nova, base, axis, side)
        novaWave(&forge, nova, base, axis, side)
      }
    } else {
      novaFuse(&forge, nova, base, axis, side)
      if nova.d >= 0 {
        novaCharges(&forge, nova, base, axis, side)
        novaStreamers(&forge, nova, base, axis, side)
      }
    }
    novaLanding(&forge, nova, base, mark, axis, side)
    forge.paint(&self)
    if !nova.grand { novaShafts(nova, base, axis, side, view) }
    novaSparks(nova, base, mark, axis, side, view)
    novaLight(nova, base, mark, axis)
    return true
  }

  // Pools of light on the grass and on both bodies. The near vertical axis keeps
  // them round, the trace of the lane gives the lens a direction.
  private mutating func novaLight(_ nova: Nova, _ base: V, _ mark: V, _ axis: V) {
    let up = V(0, 1, 0), d = nova.d
    let tint = nova.grand ? C(1, 0.42, 0.07, 1) : C(1, 0.23, 0.06, 1)
    var near: Float = 0, mid: Float = 0, far: Float = 0
    var head = base
    if d < 0 {
      if nova.grand {
        near = 0.20 * nova.wind(24, 90) + 0.26 * nova.wind(90, 190) + 0.22 * nova.pulse
      } else {
        near = 0.40 * nova.strobe
        head = novaCoil(nova.burnt, base, axis, side: cross(up, axis) * -nova.side)
        mid = 0.26 * smooth(nova.fuse, 26, 34)
      }
    } else {
      near = 0.62 * (1 - smooth(d, 16, 60))
      mid = nova.confirmed ? 0.42 * smooth(d, 2, 5) * (1 - smooth(d, 12, 32)) : 0
      head = base + (mark - base) * 0.55
      far = nova.confirmed ? 0.30 * nova.after(5, 8, 12, 30) : 0
    }
    bend(normalize(up + axis * 0.06), C(base + up * 0.04, near), C(head + up * 0.04, mid), C(mark + up * 0.3, far))
    var light = Impact(tint: tint)
    let second: Float = Nova.bud - Nova.blow
    if !nova.grand && nova.confirmed && d >= second && d < second + 14 {
      light = Impact(source: C(mark + up * 0.25, d - second + 1), impulse: C(up, 1.2), tint: tint)
    } else if d >= 0 && d < 14 {
      light = Impact(source: C(base + up * 0.42, d + 1), impulse: C(up, nova.grand ? 1.85 : 1.35), tint: tint)
    }
    illuminate(light)
  }

  // The field writes depth and its grass stands taller than a scorch mark. Slide
  // ground paint along the sight line, which moves nothing on screen.
  private func novaInlay(_ p: V, _ view: V, _ up: Float = 0.10) -> V {
    p + view * (up / max(0.25, view.y))
  }

  private mutating func novaQuad(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ d: Vertex) {
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }

  // MARK: Explosion

  // A patch of star opens under its feet. Gold granules crowd between red lanes
  // and plasma arches stand on it, kept low on the side facing the camera.
  private mutating func novaStar(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    guard nova.d < 0 else { return }
    let up = V(0, 1, 0)
    let live = nova.live, view = forge.view
    let open = nova.wind(22, 128)
    let pull = nova.intake
    guard open > 0.01 else { return }
    let reach = (0.26 + 0.78 * open + 0.05 * nova.pulse) * (1 - 0.62 * pull)
    let around = 48, rings = 11
    func sample(_ j: Int, _ i: Int) -> Vertex {
      let r = Float(i) / Float(rings), a = Float(j % around) * (2 * .pi / Float(around))
      let ragged = 1 + 0.04 * sin(5 * a + 1 + live * 0.02) + 0.04 * sin(11 * a - live * 0.03)
      let q = V2(cos(a), sin(a)) * (r * reach * ragged)
      let f = NovaForge.cells(q.x * 6.4 + 40, q.y * 6.4 + 40 - live * 0.012, 400)
      let heat = 0.30 + 0.62 * f * f + 0.14 * nova.pulse + 0.25 * pull - 0.30 * smooth(r, 0.6, 1)
      return Vertex(
        position: novaInlay(base + axis * q.x + side * q.y, view, 0.07),
        color: C(NovaForge.fire(heat), smooth(open, 0, 0.2) * (1 - smooth(r, 0.80, 1))))
    }
    for i in 0..<rings {
      for j in 0..<around { novaQuad(sample(j, i), sample(j + 1, i), sample(j + 1, i + 1), sample(j, i + 1)) }
    }

    let toward = normalize(V(forge.view.x, 0, forge.view.z))
    let core = base + up * 0.42
    for i in 0..<10 {
      let k = Float(i)
      let grow = nova.wind(58 + 9 * k, 100 + 9.5 * k)
      guard grow > 0.02 else { continue }
      let a = k * 0.6283 + 0.0035 * live + 0.25 * sin(k * 5)
      let out = axis * cos(a) + side * sin(a), turn = cross(up, out)
      let near = smooth(dot(out, toward), -0.25, 0.55)
      let breath = 0.86 + 0.14 * sin(live * 0.085 + k * 1.9) + 0.13 * nova.pulse
      let tall = grow * breath * (1.42 - 1.08 * near + 0.30 * grain(k, 4))
      let wide = (0.25 + 0.13 * grain(k, 5)) * (0.5 + 0.5 * grow)
      var path = [V]()
      for j in 0...16 {
        let t = Float(j) / 16, bow = sin(.pi * t)
        var p = base + out * (reach * 0.86 + 0.20 * bow * bow) + turn * (wide * cos(.pi * t) * (1 + 0.55 * bow))
        p += up * (tall * powf(bow, 0.8) - 0.03)
        p += out * (0.018 * sin(9 * t - live * 0.19 + k) * bow)
        path.append(p + (core - p) * (pull * (0.55 + 0.45 * bow)))
      }
      let thick = (0.062 - 0.018 * near) * smooth(grow, 0, 0.4) * (1 - 0.6 * pull)
      forge.tube(path, 7, { j in
        let t = Float(j) / 16
        return thick * (1.75 - 1.25 * powf(sin(.pi * t), 0.6)) * (1 + 0.30 * sin(14 * t - live * 0.30 + k * 2))
      }, { facing, _, j, _ in
        let t = Float(j) / 16
        let run = sin(14 * t - live * 0.30 + k * 2)
        return C(NovaForge.fire(0.24 + 0.52 * max(0, facing) + 0.19 * run + 0.10 * nova.pulse), 1)
      })
    }

    // Weight stops meaning much this close to it.
    let float = nova.wind(70, 176)
    for i in 0..<18 where float > 0.01 {
      let k = Float(i)
      let a = k * 2.39996 + live * (0.008 + 0.006 * grain(k, 6))
      let out = axis * cos(a) + side * sin(a)
      let near = smooth(dot(out, toward), 0, 0.7)
      let rise = smooth(float, 0.45 * grain(k, 7), 0.55 + 0.45 * grain(k, 7))
      let high = rise * (0.16 + (1.05 - 0.75 * near) * grain(k, 8)) + 0.03 * sin(live * 0.09 + k)
      let p = base + out * ((0.95 + 0.42 * grain(k, 9)) * (1 - 0.18 * rise)) + up * max(0, high)
      let turn = simd_quatf(angle: k + live * 0.021 * rise, axis: normalize(out + up * 0.6))
      forge.rubble(p + (core - p) * (pull * 0.82), turn, (0.034 + 0.044 * grain(k, 10)) * smooth(rise, 0, 0.2) * (1 - 0.4 * pull), k, hot: 0.5 * rise, alpha: 1)
    }

    // Each contraction starts wide and lands on the beat.
    for t in Nova.beats {
      let u = (nova.fuse - (t - 24)) / 24
      guard u > 0 && u < 1 && nova.h < 0 else { continue }
      forge.shell(base, 1.62 - 1.12 * u * u, 0.92, V(1, 0.56, 0.18), 0.46 * smooth(u, 0, 0.35))
    }
    if pull > 0 && pull < 1 {
      forge.shell(base, 1.9 * (1 - pull) + 0.36, 0.95, V(1, 0.78, 0.42), 0.8)
    }
  }

  // The rim is thrown up out of the ground, and the floor inside it is glass.
  private mutating func novaCrater(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    let d = nova.d, up = V(0, 1, 0), view = forge.view
    let grow = 1 - powf(1 - min(1, d / 7), 3)
    let cool = smooth(d, 12, 74)
    let around = 72, rings = 12
    func sample(_ j: Int, _ i: Int) -> Vertex {
      let r = Float(i) / Float(rings), a = Float(j % around) * (2 * .pi / Float(around))
      let id = Float(j % around)
      let ray = 1 + 0.34 * grain(id, 2) * smooth(r, 0.5, 1) + 0.08 * sin(3 * a + 1)
      let q = V2(cos(a), sin(a)) * (r * 1.50 * ray * grow)
      let f = NovaForge.cells(q.x * 5.2 + 40, q.y * 5.2 + 40, 400)
      let bed = 1 - smooth(r, 0.26, 0.58)
      let seam = (1 - smooth(f, 0.36, 0.78)) * bed
      let heat = seam * (0.92 - 0.50 * cool) + bed * 0.62 * (1 - smooth(d, 14, 44))
      let glass = V(0.030, 0.025, 0.030) + V(0.055, 0.050, 0.060) * (f * f * bed)
      let edge = 1 - smooth(r, 0.52, 1)
      return Vertex(
        position: novaInlay(base + axis * q.x + side * q.y, view),
        color: C(blend(glass, NovaForge.fire(heat), smooth(heat, 0.14, 0.5)), nova.ground * edge * (0.96 - 0.12 * grain(id, 7))))
    }
    for i in 0..<rings {
      for j in 0..<around { novaQuad(sample(j, i), sample(j + 1, i), sample(j + 1, i + 1), sample(j, i + 1)) }
    }
    let stand = (1 + 0.5 * Nova.arc(d, 1, 12)) * grow * nova.ground
    forge.skin(114, 10, { u, v in
      let a = 2 * Float.pi * u
      let f = NovaForge.cells(u * 21, v * 3 + 5, 21)
      let high = 0.20 * stand * powf(sin(.pi * powf(v, 1.35)), 0.8) * (0.30 + 0.95 * f) * (0.80 + 0.30 * sin(3 * a + 2) + 0.12 * sin(8 * a))
      let r = (1.34 - 0.58 * v) * (0.93 + 0.05 * sin(5 * a) + 0.03 * sin(11 * a) + 0.06 * f) * grow
      return (base + axis * (r * cos(a)) + side * (r * sin(a)) + up * (high - 0.035), f)
    }, { _, n, v, f in
      let light = 0.32 + 0.68 * max(0, dot(n, NovaForge.sun))
      let earth = blend(V(0.175, 0.130, 0.100), V(0.072, 0.060, 0.058), smooth(v, 0.30, 0.8))
      let glow = smooth(v, 0.55, 1) * (1 - 0.75 * f) * (1 - cool)
      return C(earth * (light * (0.45 + 0.85 * f)) + NovaForge.fire(0.55) * (0.7 * glow), nova.ground * smooth(v, 0.02, 0.34))
    })
  }

  // A ball of fire that climbs, turns itself inside out and stands on a stalk.
  // The cells slide up the middle, over the crown and under the brim.
  private func novaCloud(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    let d = nova.d, up = V(0, 1, 0)
    // Set back a little, so the brim never covers the fighter opposite.
    let back = V(-forge.view.x, 0, -forge.view.z) * (0.16 * smooth(d, 16, 34))
    let foot = base + back
    let bloom = 1 - powf(1 - min(1, (d + 1) / 7), 3)
    let climb = smooth(d, 4, 25)
    let cool = smooth(d, 13, 60)
    let thin = smooth(d, 40, 66)
    if thin < 1 {
      let top = 0.72 + 1.12 * bloom + 0.86 * climb + 0.006 * d
      let brim = (0.22 + 1.02 * bloom) * (0.94 + 0.10 * climb) * (1 - 0.12 * thin)
      let stalk: [V2] = [
        V2(1.02, 0), V2(0.88, 0.07), V2(0.79, 0.20), V2(0.74, 0.36), V2(0.70, 0.48), V2(0.73, 0.55),
        V2(0.90, 0.535), V2(1.08, 0.60), V2(1.12, 0.72), V2(1.00, 0.85), V2(0.70, 0.95), V2(0.34, 0.995), V2(0, 1),
      ]
      func line(_ v: Float) -> V2 {
        let x = min(0.9999, max(0, v)) * Float(stalk.count - 1)
        let i = Int(x), t = x - Float(i)
        let p = stalk[max(0, i - 1)], q = stalk[i], r = stalk[i + 1], s = stalk[min(stalk.count - 1, i + 2)]
        let m = (r - p) * 0.5, n = (s - q) * 0.5, t2 = t * t, t3 = t2 * t
        return q * (2 * t3 - 3 * t2 + 1) + m * (t3 - 2 * t2 + t) + r * (3 * t2 - 2 * t3) + n * (t3 - t2)
      }
      let tear = smooth(d, 30, 58)
      forge.skin(92, 46, slack: 0.12, { u, v in
        let a = 2 * Float.pi * u
        let round = V2(cos(.pi * (v - 0.5)) * 0.98, 0.5 + 0.5 * sin(.pi * (v - 0.5)))
        let g = round + (line(v) - round) * climb
        let cap = smooth(v, 0.40, 0.52)
        let f = NovaForge.cells(u * 11, v * 8.5 - d * 0.075 + 60, 11)
        let small = NovaForge.cells(u * 23 + 0.3, v * 17 - d * 0.11 + 90, 23)
        // The columns meet at the crown, so calm the surface down before they do.
        let lobe = 0.72 + (0.74 * f + 0.26 * small - 0.72) * (1 - smooth(v, 0.80, 0.97))
        // The stalk wears through from the bottom while the cap drifts on.
        let worn = 1 - 0.94 * tear * (1 - cap)
        let r = g.x * brim * worn * (0.70 + 0.42 * lobe)
        let y = g.y * top + 0.20 * (lobe - 0.5) * smooth(v, 0.5, 0.75) + 0.35 * tear * tear * (1 - cap) * (1 - g.y)
        return (foot + axis * (r * cos(a)) + side * (r * sin(a)) + up * max(-0.03, y), lobe)
      }, { facing, n, v, f in
        let cap = smooth(v, 0.44, 0.56)
        let under = smooth(-n.y, -0.1, 0.8) * cap * climb
        var hot = 1.12 - 0.80 * f * sqrt(f) - 0.20 * (1 - max(0, facing)) - cool * (0.50 + 0.52 * f)
        hot += 0.30 * under * (1 - smooth(d, 26, 56)) + 0.16 * (1 - cap) * (1 - tear)
        let ash = NovaForge.smoke(n, 0.34 * cool) * (0.34 + 0.66 * f)
        // Holes open in the creases first, so it breaks up rather than dimming.
        let hole = 1 - smooth(thin * 1.35 - 0.35 * f, 0.30, 0.95)
        let root = 1 - tear * (1 - smooth(v, 0.10, 0.44))
        let burn = smooth(hot, 0.12, 0.44)
        let body = max(burn, 1 - (0.25 + 0.75 * smooth(d, 26, 44)) * (1 - smooth(facing, 0, 0.5)))
        return C(blend(ash, NovaForge.fire(hot), burn), hole * root * body)
      })
    }
    // Loose heads of smoke peel off the brim as it comes apart.
    for i in 0..<10 {
      let k = Float(i), u = (d - 38 - 1.4 * k) / 34
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.39996
      let out = axis * cos(a) + side * sin(a)
      let p = foot + out * (0.45 + 0.46 * grain(k, 21) + 0.22 * u) + up * (1.62 + 0.62 * grain(k, 22) + 0.36 * u)
      forge.puff(p, (0.15 + 0.13 * grain(k, 23)) * smooth(u, 0, 0.3) * (1 - 0.55 * smooth(u, 0.5, 1)), k * 1.7 + u,
                 heat: 0.38 * (1 - smooth(u, 0, 0.4)), pale: 0.45, alpha: 1 - smooth(u, 0.45, 1))
    }
    // Damp air condenses in two rings around the stalk.
    for i in 0..<2 {
      let k = Float(i), u = (d - 8 - 5 * k) / 22
      guard u > 0 && u < 1 else { continue }
      let r = 0.72 + (0.86 - 0.22 * k) * (1 - (1 - u) * (1 - u))
      let y = 0.74 + 0.44 * k + 0.26 * u
      let thick = (0.055 + 0.02 * k) * sin(.pi * powf(u, 0.6))
      var path = [V]()
      for j in 0...40 {
        let a = Float(j) / 40 * 2 * .pi
        path.append(foot + axis * (r * cos(a)) + side * (r * sin(a)) + up * (y + 0.018 * sin(5 * a + k)))
      }
      forge.tube(path, 6, { j in thick * (0.8 + 0.3 * sin(Float(j) * 1.257)) }, { _, n, _, _ in
        let day = 0.5 + 0.5 * dot(n, NovaForge.sun)
        return C(blend(V(0.62, 0.47, 0.42), V(1, 0.94, 0.86), day), 0.66 * (1 - smooth(u, 0.4, 1)))
      })
    }
  }

  // What the front does to the ground on its way out.
  private func novaWave(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    let d = nova.d, up = V(0, 1, 0)
    let reach: Float = nova.confirmed ? 1 : 0.62
    let u = d / 14
    if u < 1 {
      forge.shell(base, 0.5 + 3.1 * reach * (1 - (1 - u) * (1 - u)), 0.78, V(1, 0.74, 0.42), 0.70 * (1 - u))
    }
    for ring in 0..<3 {
      let count = 13 + 5 * ring
      for i in 0..<count {
        let k = Float(i + 40 * ring)
        let a = (Float(i) + 0.6 * grain(k, 31)) * (2 * .pi / Float(count))
        let out = axis * cos(a) + side * sin(a)
        let r = (1.22 + 0.42 * Float(ring) + 0.16 * grain(k, 32)) * (nova.confirmed ? 1 : 0.86)
        let t = d - (1.2 + 2.4 * Float(ring))
        guard t > 0 else { continue }
        let kick = Nova.arc(t, 0, 9 + 4 * grain(k, 33))
        let stay = 1 - smooth(t, 30 + 16 * grain(k, 34), 62)
        let turn = simd_quatf(angle: 0.95 * kick + 0.24 * smooth(t, 0, 8), axis: cross(up, out))
          * simd_quatf(angle: k, axis: up)
        let size = (0.135 - 0.018 * Float(ring)) * (0.75 + 0.5 * grain(k, 35)) * smooth(t, 0, 2) * stay
        forge.rubble(base + out * (r + 0.10 * smooth(t, 0, 9)) + up * (0.32 * kick - 0.012), turn, size, k, hot: 0.5 * (1 - smooth(t, 2, 20)), alpha: 1, flat: 0.34)
      }
    }
    for i in 0..<22 {
      let k = Float(i) + 200, t = d - 1.5 * grain(k, 41)
      let air = 24 + 20 * grain(k, 42)
      guard t > 0 else { continue }
      let v = min(1, t / air), hop = Nova.arc(t, air, air + 9)
      let a = k * 2.39996
      let out = axis * cos(a) + side * sin(a)
      let far = 0.35 + (0.75 + 1.15 * grain(k, 43)) * reach * v + 0.12 * smooth(t, air, air + 9)
      let high = 4 * (0.75 + 1.25 * grain(k, 44)) * v * (1 - v) + 0.10 * hop
      let turn = simd_quatf(angle: 11 * v * (0.6 + 0.6 * grain(k, 45)) + k, axis: normalize(cross(up, out) + up * 0.4))
      forge.rubble(base + out * far + up * high, turn, (0.045 + 0.05 * grain(k, 46)) * nova.ground, k, hot: 1 - smooth(t, 14, 48), alpha: 1)
    }
    // Dust is rolled along at the foot of the front, a second bank behind it.
    for i in 0..<2 {
      let k = Float(i), s = (d - 1 - 4 * k) / (27 + 7 * k)
      guard s > 0 && s < 1 else { continue }
      let slip = 1 - (1 - s) * (1 - s)
      forge.surge(base, 0.92 + (1.35 - 0.55 * k) * reach * slip, 0.14 + 0.20 * slip, 0.46 * sin(.pi * powf(s, 0.42)), k * 3.1 + 0.9 * s,
                  pale: 0.42 + 0.15 * k, alpha: 0.94 * (1 - smooth(s, 0.42, 1)), heat: 0.7 * (1 - smooth(s, 0, 0.28)), cells: 24 - 6 * i)
    }
  }

  // MARK: Self-Destruct

  private func novaCoil(_ s: Float, _ base: V, _ axis: V, side: V) -> V {
    let a = Nova.coil(s)
    let climb = smooth(s, 0.94, 1)
    let r = 1.18 - 0.62 * s - 0.30 * climb + 0.018 * sin(s * 61)
    return base + (axis * cos(a) + side * sin(a)) * r + V(0, 0.045 + 0.30 * climb, 0)
  }

  // Candy-striped cord, paid out by a quick turn on the spot. The spark runs in
  // along it and leaves the ground singed.
  private mutating func novaFuse(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ hand: V
  ) {
    let side = hand * -nova.side
    let up = V(0, 1, 0)
    let laid = 1 - smooth(nova.fuse, 3, 25)
    let burnt = nova.burnt
    let trace = nova.d < 0 ? 1 : 1 - smooth(nova.d, 0, 4)
    let steps = 104
    if burnt > 0.01 && trace > 0 {
      for i in 0..<steps {
        let a = Float(i) / Float(steps), b = Float(i + 1) / Float(steps)
        guard a < min(burnt, 0.9) else { break }
        let p = novaInlay(novaCoil(a, base, axis, side: side) - up * 0.035, forge.view, 0.04), q = novaInlay(novaCoil(b, base, axis, side: side) - up * 0.035, forge.view, 0.04)
        let n = normalize(cross(up, q - p)) * (0.035 + 0.022 * grain(Float(i), 3))
        let ember = 1 - smooth(burnt - a, 0, 0.07)
        let rgb = V(0.045, 0.034, 0.032) + V(0.9, 0.16, 0.02) * ember
        let clear = Vertex(position: p + n, color: C(rgb, 0)), wide = Vertex(position: q + n, color: C(rgb, 0))
        let x = Vertex(position: p, color: C(rgb, 0.66 * trace)), y = Vertex(position: q, color: C(rgb, 0.66 * trace))
        novaQuad(clear, wide, y, x)
        novaQuad(x, y, Vertex(position: q - n, color: C(rgb, 0)), Vertex(position: p - n, color: C(rgb, 0)))
      }
    }
    guard nova.d < 0 else { return }
    let from = max(burnt, laid)
    if from < 0.985 {
      var path = [V]()
      let first = Int(from * Float(steps))
      for i in first...steps { path.append(novaCoil(max(from, Float(i) / Float(steps)), base, axis, side: side)) }
      if path.count > 2 {
        forge.tube(path, 7, { _ in 0.034 }, { facing, n, i, u in
          let twist = sin(2 * .pi * u + Float(i + first) * 1.1)
          let dye = blend(V(0.70, 0.045, 0.040), V(0.94, 0.84, 0.66), smooth(twist, -0.22, 0.22))
          let light = 0.42 + 0.58 * max(0, dot(n, NovaForge.sun))
          return C(dye * (light * (0.7 + 0.3 * max(0, facing))), 1)
        })
      }
    }
    guard nova.fuse > 24 else { return }
    let head = novaCoil(burnt, base, axis, side: side) + up * 0.02
    let flare = smooth(nova.fuse, 24, 30) * (0.82 + 0.18 * sin(nova.live * 1.7))
    forge.puff(head, 0.072 * flare, nova.live * 0.9, heat: 1, pale: 0, alpha: 1, fine: 10, spike: 0.9)
    // Smoke hangs where the spark was.
    for i in 0..<9 {
      let k = Float(i), lag = (nova.live * 0.05 + k / 9).truncatingRemainder(dividingBy: 1)
      let p = novaCoil(max(0, burnt - 0.055 * lag), base, axis, side: side) + up * (0.04 + 0.42 * lag)
      forge.puff(p + axis * (0.05 * sin(k * 4 + lag * 3)), 0.052 * sin(.pi * powf(lag, 0.7)) * flare, k + lag, heat: 0.25 * (1 - lag), pale: 0.9, alpha: 0.72 * (1 - lag), fine: 8)
    }
  }

  // Light finds its way out through the seams. Only the far and upper sides open.
  private mutating func novaShafts(_ nova: Nova, _ base: V, _ axis: V, _ side: V, _ view: V) {
    guard nova.d < 5 else { return }
    let up = V(0, 1, 0)
    let core = base + up * 0.46
    let toward = normalize(V(view.x, 0, view.z)), wing = cross(up, toward)
    for i in 0..<9 {
      let k = Float(i)
      let open = nova.d < 0 ? nova.wind(98 + 10 * k, 114 + 10 * k) : 1 - smooth(nova.d, 0, 5)
      guard open > 0.01 else { continue }
      let a = 0.30 + 2.55 * grain(k * 1.7, 61) + 0.10 * sin(nova.live * 0.03 + k * 2)
      let ray = normalize(wing * cos(a) + up * (0.12 + sin(a)) - toward * (0.45 * grain(k, 62)))
      let flick = 0.72 + 0.28 * sin(nova.live * 0.7 + k * 2.6)
      let far = open * (1.0 + 0.8 * grain(k, 63)) * (1 - 0.65 * nova.intake * (nova.d < 0 ? 1 : 0)) * (nova.d < 0 ? 1 : 1.5)
      let n = normalize(cross(ray, view)) * (0.10 + 0.10 * grain(k, 64))
      strip([core + ray * 0.18, core + ray * (0.18 + 0.42 * far), core + ray * (0.35 + far)], [n * 0.25, n, .zero],
            C(1, 0.55, 0.16, 0.95 * open * flick), 1)
    }
  }

  // One charge under the user, then two more walking down the lane. The last one
  // only exists if the cartridge says the target was hit.
  private mutating func novaCharges(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0), view = forge.view
    let last = Nova.bud - Nova.blow
    let charges: [(at: Float, t: Float, r: Float)] = nova.confirmed
      ? [(0, 0, 1.08), (1.16, 3, 0.36), (1.86, 5, 0.42), (2.6, last, 0.68)] : [(0, 0, 1.08), (1.16, 3, 0.36)]
    for (n, charge) in charges.enumerated() {
      let t = nova.d - charge.t, k = Float(n)
      guard t >= 0 else { continue }
      let at = base + axis * charge.at + side * (n == 1 ? 0.13 : n == 2 ? -0.12 : 0)
      let grow = 1 - powf(1 - min(1, (t + 1) / 6), 3)
      // A burnt star. Long points alternate with short ones.
      let points = n == 0 ? 13 : 9, tips = points * 2
      let size = charge.r * grow * (n == 0 ? 1.42 : 1.25)
      let ember = 1 - smooth(t, 8, 46)
      func rim(_ j: Int, _ inner: Float) -> V {
        let id = Float(j % tips)
        let a = (id + 0.35 * grain(id, k + 71)) * (2 * .pi / Float(tips))
        let r = size * inner * (j % 2 == 0 ? 0.78 + 0.42 * grain(id, k + 72) : 0.44)
        return novaInlay(at + axis * (r * cos(a)) + side * (r * sin(a)), view)
      }
      let soot = V(0.038, 0.030, 0.030)
      let ground = nova.ground
      let heart = Vertex(position: novaInlay(at, view), color: C(blend(soot, NovaForge.fire(0.70), 0.8 * ember), 0.94 * ground))
      for j in 0..<tips {
        let a = Vertex(position: rim(j, 0.55), color: C(blend(soot, NovaForge.fire(0.42), 0.6 * ember), 0.92 * ground))
        let b = Vertex(position: rim(j + 1, 0.55), color: C(blend(soot, NovaForge.fire(0.42), 0.6 * ember), 0.92 * ground))
        vertices.append(contentsOf: [heart, a, b])
        novaQuad(a, Vertex(position: rim(j, 1), color: C(soot, 0)), Vertex(position: rim(j + 1, 1), color: C(soot, 0)), b)
      }
      // Fire first, spiked, then rounded off as it chokes on its own soot.
      if t < 22 {
        let r = charge.r * grow * (1 - 0.30 * smooth(t, 9, 22))
        let high = r * 0.52 + (n == 0 ? 0.24 : 0.36) * smooth(t, 2, 20)
        forge.puff(at + up * high, r, k * 2.3 + 0.7 + t * 0.012, heat: 1.02 - 0.80 * smooth(t, 4, 20), pale: 0.25,
                   alpha: 1 - smooth(t, 12, 22), flat: 0.94, fine: n == 0 ? 56 : 36, spike: 0.44 * (1 - smooth(t, 2, 10)))
      }
      let heads = n == 0 ? 12 : 6
      for i in 0..<heads {
        let q = Float(i) + 20 * k
        let u = (t - 6 - 0.5 * Float(i)) / (24 + 12 * grain(q, 73))
        guard u > 0 && u < 1 else { continue }
        let a = q * 2.39996
        let out = axis * cos(a) + side * sin(a)
        let slip = 1 - (1 - u) * (1 - u)
        let p = at + out * (charge.r * (0.40 + 0.62 * slip)) - V(forge.view.x, 0, forge.view.z) * (0.22 * slip)
          + up * (charge.r * (0.34 + 0.8 * grain(q, 74)) + 0.52 * u)
        forge.puff(p, charge.r * (0.24 + 0.16 * grain(q, 75)) * smooth(u, 0, 0.2) * (1 - 0.6 * smooth(u, 0.5, 1)), q + u, heat: 0.52 * (1 - smooth(u, 0, 0.34)),
                   pale: 0.2 + 0.5 * u, alpha: 1 - smooth(u, 0.42, 1), fine: 12)
      }
      for i in 0..<(n == 0 ? 16 : 9) {
        let q = Float(i) + 50 * k + 300, air = 17 + 15 * grain(q, 76), v = min(1, t / air)
        let a = q * 2.39996
        let out = axis * cos(a) + side * sin(a)
        let p = at + out * ((0.20 + (0.45 + 0.6 * grain(q, 77)) * v) * (n == 0 ? 1.25 : 0.9))
          + up * (4 * (0.45 + 0.75 * grain(q, 78)) * v * (1 - v) + 0.07 * Nova.arc(t, air, air + 7) + 0.01)
        forge.rubble(p, simd_quatf(angle: 9 * v + q, axis: normalize(cross(up, out) + up * 0.5)), (0.034 + 0.038 * grain(q, 79)) * nova.ground, q, hot: 1 - smooth(t, 10, 40), alpha: 1)
      }
    }
    if nova.d < 9 {
      forge.shell(base, 0.4 + 1.5 * smooth(nova.d, 0, 9), 0.7, V(1, 0.72, 0.52), 0.8 * (1 - nova.d / 9))
    }

    // It coughs up one perfect smoke ring before it goes over.
    let u = (nova.d - 43) / 34
    if u > 0 && u < 1 {
      let toward = normalize(V(forge.view.x, 0, forge.view.z))
      let r = 0.10 + 0.30 * (1 - (1 - u) * (1 - u))
      let lean = normalize(up + axis * 0.42 + toward * 0.22)
      let x = normalize(cross(lean, V(0.2, 0, 1))), y = cross(lean, x)
      let at = base + up * (0.86 + 0.86 * u) + axis * (0.22 + 0.20 * u)
      var path = [V]()
      for j in 0...30 {
        let a = Float(j) / 30 * 2 * .pi
        path.append(at + (x * cos(a) + y * sin(a)) * (r * (1 + 0.05 * sin(3 * a + 5 * u))))
      }
      let thick = 0.062 * smooth(u, 0, 0.15) * (1 - 0.6 * smooth(u, 0.5, 1))
      forge.tube(path, 9, { j in thick * (0.92 + 0.10 * sin(Float(j) * 1.257)) }, { _, n, _, _ in
        C(NovaForge.smoke(n, 0.85), 1 - smooth(u, 0.55, 1))
      })
    }
  }

  // Burning scrap on long arcs. The smoke behind each piece fattens and pales
  // with its own age, and lets go from the oldest end.
  private func novaStreamers(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    for i in 0..<13 {
      let k = Float(i)
      let a = (k + 0.35 * grain(k, 81)) * (2 * .pi / 13) + 0.24
      let out = axis * cos(a) + side * sin(a)
      // Anything heading for the opponent goes over the shoulder or falls short.
      let toFoe = smooth(cos(a), 0.55, 0.95)
      let near = smooth(dot(out, normalize(V(forge.view.x, 0, forge.view.z))), 0.1, 0.8)
      let far = (0.95 + 0.85 * grain(k, 82)) * (1 - 0.42 * toFoe) * (1 + 0.25 * near)
      let high = (0.95 + 1.0 * grain(k, 83) + 0.25 * toFoe) * (1 - 0.62 * near)
      let air = 25 + 11 * grain(k, 84)
      let t = nova.d - 0.8 * grain(k, 85)
      guard t > 0 else { continue }
      func at(_ s: Float) -> V {
        let u = s / air
        return base + out * (0.12 + far * u) + up * (0.42 * (1 - u) + 4 * high * u * (1 - u))
      }
      let lead = min(t, air), tail = max(0, t - 27)
      if lead - tail > 0.6 {
        let steps = 34
        var path = [V](), old = [Float](), born = [Float]()
        for j in 0...steps {
          let s = tail + (lead - tail) * Float(j) / Float(steps), o = t - s
          let curl = 0.0055 * o * smooth(o, 2, 12)
          let drift = up * (0.0035 * o + 0.5 * curl * cos(s * 1.9 + k)) + cross(up, out) * (curl * sin(s * 1.3 + k * 3))
          path.append(at(s) + drift)
          old.append(o)
          born.append(s)
        }
        // Knots along the trail stay where they were made. The thin parts
        // between them go first, so it breaks into beads of smoke.
        func knot(_ j: Int) -> Float { 0.5 + 0.5 * sin(born[j] * 1.35 + 2 * sin(born[j] * 0.61 + k)) }
        forge.tube(path, 9, { j in
          let o = old[j]
          return (0.018 + (0.062 - 0.020 * near) * smooth(o, 1, 16)) * (0.66 + 0.80 * knot(j) * smooth(o, 1, 9)) * smooth(Float(j), -0.5, 2)
        }, { facing, n, j, _ in
          let o = old[j]
          let hot = 1 - smooth(o, 1, 8)
          let burn = smooth(hot, 0.08, 0.6)
          let left = 1 - smooth(smooth(o, 9, 27) * 1.5 - 0.5 * knot(j), 0.1, 1)
          let body = burn + (1 - burn) * smooth(facing, 0.05, 0.75)
          return C(blend(NovaForge.smoke(n, 0.66), NovaForge.fire(0.40 + 0.5 * hot * max(0, facing)), burn), (0.86 - 0.40 * near) * left * body)
        })
      }
      if t < air {
        forge.rubble(at(t), simd_quatf(angle: t * 0.6 + k, axis: normalize(cross(up, out) + up * 0.3)), 0.050, k + 9, hot: 1, alpha: 1)
      } else {
        let u = (t - air) / 15
        let p = at(air)
        if u < 1 {
          forge.puff(p + up * (0.04 + 0.14 * u), 0.115 * sin(.pi * powf(u + 0.02, 0.5)), k * 1.9, heat: 0.9 * (1 - smooth(u, 0, 0.5)), pale: 0.6, alpha: 1 - smooth(u, 0.4, 1), fine: 11)
        }
        forge.rubble(p + up * (0.02 + 0.06 * Nova.arc(t, air, air + 7)), simd_quatf(angle: air * 0.6 + k + smooth(t, air, air + 7), axis: out), 0.048 * nova.ground, k + 9, hot: 1 - smooth(t, air, air + 34), alpha: 1)
      }
    }
  }

  // Both bodies come down somewhere, and the user leaves as ash.
  private func novaLanding(
    _ forge: inout NovaForge, _ nova: Nova, _ base: V, _ mark: V, _ axis: V, _ side: V
  ) {
    let up = V(0, 1, 0)
    func skirt(_ at: V, _ t: Float, _ size: Float, _ seed: Float) {
      guard t > 0 && t < 1 else { return }
      let slip = t * (2 - t)
      forge.surge(at, size * (0.30 + 0.46 * slip), size * (0.17 + 0.17 * slip), size * 0.36 * sin(.pi * powf(t, 0.5)), seed + t, pale: 0.62, alpha: 0.70 * (1 - smooth(t, 0.35, 1)), cells: 14)
    }
    if nova.confirmed {
      let down: Float = nova.grand ? 37 : 40
      skirt(mark + axis * (nova.grand ? 0.66 : 0.24), (nova.h - down + 1) / 20, 1, 0.3)
    }
    if nova.grand {
      skirt(base, (nova.d - 57) / 17, 0.7, 1.1)
    } else {
      skirt(base - axis * 0.22, (nova.d - 62) / 18, 0.85, 2.1)
    }
    let from = nova.span - 28
    for i in 0..<20 {
      let k = Float(i), u = (nova.d - from - 9 * grain(k, 91)) / 17
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.39996 + 1.2 * u
      let out = axis * cos(a) + side * sin(a)
      let p = base + out * (0.12 + 0.24 * grain(k, 92) + 0.16 * u) + up * (0.14 + 0.5 * grain(k, 93) + 0.72 * u)
      forge.rubble(p, simd_quatf(angle: 5 * u + k, axis: normalize(out + up)), 0.030 * sin(.pi * u), k, hot: 1 - u, alpha: 1, flat: 0.25)
    }
  }

  private mutating func novaSparks(
    _ nova: Nova, _ base: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let up = V(0, 1, 0), d = nova.d
    func streak(_ tail: V, _ head: V, _ w: Float, _ color: C) {
      let n = cross(head - tail, view)
      guard length_squared(n) > 1e-9, color.w > 0.01 else { return }
      let width = normalize(n) * w
      strip([tail, head + (head - tail) * 0.13], [width, width], color, 2)
    }
    if d < 0 {
      if nova.grand {
        // Dust falls down the well faster and faster.
        let draw = nova.wind(34, 120)
        for i in 0..<16 where draw > 0.01 {
          let k = Float(i)
          let u = (nova.live * (0.016 + 0.007 * grain(k, 101)) + k * 0.618).truncatingRemainder(dividingBy: 1)
          let a = k * 2.4 + 2.4 * u * u
          func at(_ u: Float) -> V {
            let r = 1.75 - 1.40 * u * u
            return base + (axis * cos(a + 0.5 * u) + side * sin(a + 0.5 * u)) * r + up * (0.10 + (0.30 + 0.5 * grain(k, 102)) * u)
          }
          streak(at(max(0, u - 0.07 - 0.05 * u)), at(u), 0.017, C(1, 0.50, 0.12, 0.9 * draw * sin(.pi * u)))
        }
      } else if nova.fuse > 25 {
        // Sizzling, thrown off the spark in every direction but down.
        let head = novaCoil(nova.burnt, base, axis, side: side * -nova.side) + up * 0.02
        for i in 0..<18 {
          let k = Float(i), life = 7 + 6 * grain(k, 103)
          let clock = nova.live + life * grain(k, 104)
          let n = floor(clock / life), t = clock - n * life
          let a = grain(n * 1.3 + k, 105) * 2 * .pi, e = 0.15 + 1.2 * grain(n + k * 3, 106)
          let v = (axis * cos(a) + side * sin(a)) * cos(e) + up * sin(e)
          let speed = 0.035 + 0.030 * grain(n, k + 107)
          func at(_ t: Float) -> V { head + v * (speed * t) - up * (0.0017 * t * t) }
          streak(at(max(0, t - 2)), at(t), 0.014 * (1 - 0.6 * t / life), C(1, 0.62, 0.20, 1 - smooth(t / life, 0.4, 1)))
        }
      }
      return
    }
    func spray(_ from: V, _ t: Float, _ count: Int, _ power: Float, _ seed: Float) {
      for i in 0..<count {
        let k = Float(i) + seed, life = 12 + 24 * grain(k, 111), s = t - 3 * grain(k, 112)
        guard s > 0 && s < life else { continue }
        let a = k * 2.39996
        let v = ((axis * cos(a) + side * sin(a)) * (0.09 + 0.13 * grain(k, 113)) + up * (0.08 + 0.15 * grain(k, 114))) * power
        func at(_ t: Float) -> V { from + v * (11 * (1 - exp(-t / 11))) - up * (0.0019 * t * t) }
        let head = at(s)
        guard head.y > 0.04 else { continue }
        let u = s / life
        streak(at(max(0, s - 2.4)), head, 0.024 * (1 - 0.6 * u), C(1, 0.60 - 0.32 * u, 0.12, 1 - smooth(u, 0.5, 1)))
      }
    }
    spray(base + up * 0.4, d, nova.grand ? 46 : 30, nova.grand ? 1.15 : 1, 0)
    if nova.confirmed && !nova.grand { spray(mark + up * 0.15, nova.h - Nova.bud, 20, 0.8, 70) }
    // Fallout. Burning flakes come down slowly out of the cloud.
    guard nova.grand else { return }
    for i in 0..<34 {
      let k = Float(i), t = (d - 24 - 26 * grain(k, 121)) / 40
      guard t > 0 && t < 1 else { continue }
      let a = k * 2.39996, r = 0.25 + 1.5 * grain(k, 122)
      func at(_ t: Float) -> V {
        base + (axis * cos(a) + side * sin(a)) * (r + 0.07 * sin(9 * t + k)) + up * (2.05 - 1.98 * t)
          + axis * (0.07 * cos(7 * t + 2 * k))
      }
      let glow = smooth(t, 0, 0.15) * (1 - smooth(t, 0.72, 1)) * (0.7 + 0.3 * sin(d * 0.6 + k * 2))
      streak(at(t - 0.022), at(t), 0.015, C(1, 0.36, 0.06, glow))
    }
  }
}
