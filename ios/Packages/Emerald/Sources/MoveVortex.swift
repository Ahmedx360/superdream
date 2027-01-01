import simd

// Whirlpool and Bubble Beam. Both load up on the announcement clock and wait
// there. Nothing touches the target until the HP write; a short wind-up
// spends up to five extra ticks finishing its build first.
private struct Vortex {
  let pool: Bool
  let age, hit, side, hold, ready, prime: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "whirlpool": pool = true
    case "bubble beam": pool = false
    default: return nil
    }
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && hit >= 0
    hold = 1 - smooth(age, 222, 260)
    ready = smooth(age, 72, pool ? 142 : 150) * hold
    prime = (5 * (1 - ready)).rounded()
  }

  static let span: Float = 66
  // Whirlpool: the water lets go. Bubble Beam: the big bubble closes, bursts.
  static let spout: Float = 35
  static let swallow: Float = 24
  static let burst: Float = 43
  static let count = 16

  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var time: Float { age + max(0, hit) }
  // Ticks since the attack was let loose.
  var t: Float { hit < 0 ? -1 : hit - prime }
  var after: MoveTimeline { MoveTimeline(age: age, hit: max(t, -1)) }
  var seat: Float { hit < 0 ? 0 : prime > 0 ? smooth(hit, 0, prime) : 1 }
  var end: Float { knockout ? 88 : Vortex.span - 1 }
  func seated(_ x: Float) -> Float { x * hold + (1 - x * hold) * seat }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Angle of the turning water. It speeds up once it has hold of something.
  var spin: Float {
    let run = max(0, min(t, Vortex.spout + 6))
    // Integrate a ramp so the crest gains speed without overshooting.
    let ramp = min(run, 10)
    return time * 0.085 + 0.16 * (0.05 * ramp * ramp + max(0, run - 10))
  }

  // Departure of each bubble, front of the swarm first, and its flight.
  static let flight: Float = 5
  func departs(_ i: Int) -> Float {
    let order = Float(Vortex.count - 1 - i)
    return 1.008 * order + 0.21 * sin(order * (2 * .pi / 3))
  }
  static let jolts: [Float] = [5, 8, 11, 14, 17, 20]

  // Pitch and compression pivot on the sole.
  func planted(_ p: Pose, _ air: Float) -> Pose {
    var p = p
    p.lift = air + max(0.47 * p.tilt, -0.29 * p.tilt) + 0.25 * abs(p.action.z)
    return p
  }

  // Position is (toward the near sideline, down the lane).
  func caster() -> Pose { pool ? stir() : blow() }

  private func stir() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // Stoop to the turf, then lean round in a circle with the whole body.
    // The circle tightens and quickens as the water picks up.
    let stoop = clock.envelope(.announce, 4, 26, 32, 58) * (1 - seat)
    let work = max(smooth(age, 40, 84) * hold, hit < 0 ? 0 : seat)
      * (1 - smooth(t, Vortex.spout - 9, Vortex.spout - 4))
    let turn = spin
    let swing = 0.75 + 0.25 * smooth(t, 0, 5)
    p.tilt = 0.26 * stoop + work * swing * (0.07 + 0.105 * cos(turn))
    p.yaw = -0.16 * stoop + work * swing * 0.27 * sin(turn)
    p.position = V2(0.075 * sin(turn), 0.05 * cos(turn) - 0.03) * (work * swing)
    p.position.y += 0.06 * stoop
    p.action.x = 0.24 * stoop + 0.10 * work
    p.action.y = 0.35 * work
    p.action.z = 0.05 * work * sin(turn + 0.6)
    guard t > 0 else { return planted(p, 0) }
    // Bear down as it bites, then heave the whole thing out of the ground.
    let bite = after.envelope(.hit, 0, 3, 5, 14)
    let coil = after.envelope(.hit, Vortex.spout - 10, Vortex.spout - 3, Vortex.spout - 2, Vortex.spout + 2)
    let heave = after.envelope(.hit, Vortex.spout - 2, Vortex.spout + 2, Vortex.spout + 8, Vortex.spout + 17)
    let sag = after.envelope(.hit, Vortex.spout + 14, Vortex.spout + 19, Vortex.spout + 20, 60)
    p.position.y += 0.13 * bite - 0.07 * coil + 0.07 * heave
    p.tilt += 0.15 * bite + 0.20 * coil - 0.25 * heave + 0.12 * sag
    p.yaw += 0.10 * coil - 0.14 * heave
    p.action.x += 0.20 * coil + 0.16 * sag
    p.action.y += 0.70 * heave
    return planted(p, 0.15 * arc(t, Vortex.spout - 2, Vortex.spout + 9))
  }

  private func blow() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let live = 1 - smooth(t, 13, 17)
    let fill = clock.envelope(.announce, 4, 27, 30, 42) * (1 - seat)
    let puffing = max(smooth(age, 34, 46) * hold, hit < 0 ? 0 : seat) * live
    // One nod for every other bubble, then a long careful breath.
    let nod = 0.5 - 0.5 * cos((age - 34) * (2 * .pi / 10.4))
    let quick = nod * (1 - smooth(age, 112, 126)) * (hit < 0 ? 1 : 1 - seat)
    let long = smooth(age, 114, 134) * hold * live * (1 - smooth(t, 0, 3))
    p.tilt = -0.20 * fill + puffing * (0.05 + 0.055 * quick) + 0.055 * long
    p.position.y = -0.08 * fill + 0.035 * puffing * quick + 0.05 * long
    p.yaw = 0.09 * fill - 0.05 * long
    p.action.x = 0.05 * fill + 0.07 * quick * puffing + 0.08 * long
    p.action.y = 0.30 * fill + 0.55 * puffing
    guard t > 0 else { return planted(p, 0) }
    // The stream kicks. Hold on through the chatter, then one last huff
    // sends the big one after it and leaves nothing in the lungs.
    let jet = after.envelope(.hit, 0, 2, 9, 14)
    let huff = after.envelope(.hit, 8, 11, 13, 21)
    let slide = smooth(t, 0, 9) * (1 - smooth(t, 44, 60))
    let sag = after.envelope(.hit, 21, 28, 34, 47)
    p.position.y -= 0.17 * slide - 0.10 * huff
    p.tilt += -0.09 * jet + 0.018 * sin(t * 0.65) * jet + 0.20 * huff + 0.13 * sag
    p.yaw += 0.018 * sin(t * 0.65) * jet
    p.action.x += 0.10 * jet + 0.10 * huff + (0.18 + 0.05 * sin(t * 0.55)) * sag
    p.action.y += 0.45 * jet + 0.5 * huff
    return planted(p, 0.05 * arc(t, 8, 17))
  }

  func receiver() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    // Shift weight uneasily as the ground gets wet. Nothing has landed yet.
    let wary = smooth(age, 84, 130) * hold * (1 - smooth(t, 0, 2))
    p.tilt = -0.05 * wary
    p.position.y = -0.03 * wary
    p.action.x = 0.09 * wary
    guard t > 0 else { return planted(p, 0) }
    p = pool ? dragged(p) : bubbled(p)
    if knockout {
      p.flash += smooth(hit, 58, 74)
      p.lift += 0.45 * smooth(hit, 60, 84)
      p.scale *= 1 - smooth(hit, 66, 84)
    }
    return p
  }

  // Pulled under to the knees and swept round twice, then spat out.
  private func dragged(_ start: Pose) -> Pose {
    var p = start
    let e = Vortex.spout
    let grip = after.envelope(.hit, 0, 5, e - 2, e + 3)
    let snatch = after.envelope(.hit, 0, 2, 3, 9)
    let toss = arc(t, e, e + 15)
    let land = after.envelope(.hit, e + 14, e + 16, e + 17, e + 23)
    let home = smooth(hit, prime + e + 15, 62)
    let lap = 4 * .pi * smooth(t, 1, e + 13)
    // The drawing turns one way in the world whichever side is hit.
    p.yaw = side * lap
    p.position = V2(sin(lap), cos(lap) - 1) * (0.15 * grip)
    p.position.y -= 0.24 * smooth(t, e, e + 12) * (1 - home)
    p.tilt += -0.17 * snatch - 0.13 * grip - 0.07 * grip * sin(spin) - 0.20 * toss + 0.20 * land
    p.action.x += 0.22 * snatch + 0.14 * grip + 0.28 * land
    p.action.y = 0.50 * grip + 0.35 * toss
    p.action.z = 0.12 * grip * cos(spin) + 0.22 * toss
    p.flash = 0.38 * snatch + 0.32 * after.envelope(.hit, e - 1, e + 1, e + 2, e + 9)
    p = planted(p, 0.80 * toss + 0.05 * arc(hit, prime + e + 17, 63))
    p.lift -= 0.20 * smooth(t, 2, 11) * (1 - smooth(t, e - 2, e + 1))
    return p
  }

  // Six knocks, a moment of weightlessness, and a drop.
  private func bubbled(_ start: Pose) -> Pose {
    var p = start
    var push: Float = 0
    for (i, j) in Vortex.jolts.enumerated() {
      let knock = after.envelope(.hit, j - 0.6, j + 1.2, j + 1.4, j + 4.5)
      let way: Float = i % 2 == 0 ? 1 : -1
      push += 0.032 * smooth(t, j - 0.6, j + 2)
      p.tilt -= 0.125 * knock
      p.yaw += 0.055 * way * knock
      p.position.x += 0.030 * way * knock
      p.action.x += 0.15 * knock
      p.flash += (i == 0 ? 0.32 : 0.10) * knock
    }
    let s = Vortex.swallow
    let b = Vortex.burst
    let caught = smooth(t, s, s + 4) * (1 - smooth(t, b, b + 4))
    let rise = smooth(t, s + 1, s + 13)
    let u = min(1, max(0, (t - b - 1) / 7))
    let land = after.envelope(.hit, b + 7, b + 9, b + 10, b + 15)
    let home = smooth(hit, prime + b + 8, 62)
    p.position.y = p.position.y - push * (1 - home)
    let drift = t - s
    p.tilt += (0.10 * sin(drift * 0.21) - 0.10) * caught + 0.21 * land
    p.yaw += 0.42 * sin(drift * 0.15) * caught
    p.action.y += 0.55 * caught
    p.action.z += 0.16 * sin(drift * 0.42) * caught + 0.16 * smooth(t, b, b + 2) * (1 - smooth(t, b + 5, b + 8))
    p.action.x += 0.30 * land
    p.flash += 0.34 * after.envelope(.hit, b - 1, b + 1, b + 2, b + 9)
    let float = (0.46 + 0.035 * sin(drift * 0.3)) * rise * (1 - u * u)
    return planted(p, float + 0.05 * arc(hit, prime + b + 10, 63))
  }
}

extension BattleBeat {
  // Length of the confirmed part. Both moves end well after the usual 38.
  var vortexSpan: Float { knockout ? 90 : 66 }

  func poseVortex(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let v = Vortex(self) else { return false }
    if missed && !casting { return true }
    let d = casting ? v.caster() : v.receiver()
    let near = V2(forward.y, -forward.x) * side
    p.position += near * d.position.x + forward * d.position.y
    p.lift += d.lift
    p.tilt += d.tilt
    p.yaw += d.yaw * side
    p.action += SIMD4(d.action.x, d.action.y, d.action.z * side, 0)
    p.flash += d.flash
    p.scale *= d.scale
    return true
  }
}

// Every volume goes into one list and is painted far to near, since ink tests
// scene depth without writing it. Normals come from the displaced grid, so
// ribs and lobes catch the light instead of only being drawn on.
private struct VortexWater {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  struct Sample {
    var p: V
    var tint: Float
    var foam: Float
    var alpha: Float
  }
  private let view, sun, halfway: V
  private let floor: Float
  private var points = [BattleInk.Vertex]()
  private var faces = [(depth: Float, a: Int32, b: Int32, c: Int32)]()
  private var grid = [Sample]()
  private var normals = [V]()
  // Broad calm slopes would turn into white slabs at full gloss.
  var gloss: Float = 1

  init(_ view: V, floor: Float) {
    self.view = view
    self.floor = floor
    sun = normalize(V(0.39, 0.82, -0.43))
    let sum = view + sun
    halfway = length_squared(sum) > 0.0001 ? normalize(sum) : V(0, 1, 0)
    points.reserveCapacity(7000)
    faces.reserveCapacity(9000)
  }

  // A thick body of water: dark where the eye looks straight in, a green
  // glow on the side facing away from the sun, sky along the rim and one
  // hard highlight. Foam is lit as an opaque solid.
  private func shade(_ normal: V, _ s: Sample) -> C {
    let n = dot(normal, view) < 0 ? -normal : normal
    let facing = dot(n, view)
    let rim = (1 - facing) * (1 - facing)
    let sky = smooth(n.y, -0.25, 0.95)
    let through = smooth(-dot(n, sun), -0.35, 0.8)
    let glint = smooth(dot(n, halfway), 0.972, 0.996) * gloss
    var c = V(0.004, 0.045, 0.30) + V(0.012, 0.33, 0.62) * s.tint
    c += V(0.02, 0.36, 0.30) * through + V(0.22, 0.50, 0.55) * (rim * (0.35 + 0.65 * sky))
    let white = V(0.50, 0.78, 0.95) + V(0.48, 0.22, 0.05) * sky
    c += (white - c) * s.foam
    c += V(0.95, 0.93, 0.82) * glint
    let solid = max(max(rim, s.foam), glint)
    return C(simd_min(c, V(repeating: 1)), s.alpha * (0.80 + 0.20 * solid))
  }

  mutating func surface(
    _ across: Int, _ along: Int, wrap: Bool, solid: Bool, _ at: (Float, Float) -> Sample
  ) {
    let w = wrap ? across : across + 1
    grid.removeAll(keepingCapacity: true)
    for j in 0...along {
      for i in 0..<w { grid.append(at(Float(i) / Float(across), Float(j) / Float(along))) }
    }
    let base = Int32(points.count)
    normals.removeAll(keepingCapacity: true)
    for j in 0...along {
      for i in 0..<w {
        let l = wrap ? (i + w - 1) % w : max(0, i - 1)
        let r = wrap ? (i + 1) % w : min(w - 1, i + 1)
        let du = grid[j * w + r].p - grid[j * w + l].p
        let dv = grid[min(along, j + 1) * w + i].p - grid[max(0, j - 1) * w + i].p
        var n = cross(du, dv)
        // A pole has no width. Take the facing of the ring beside it.
        if length_squared(n) < 1e-13 && wrap {
          let k = (j == 0 ? 1 : along - 1) * w
          n = cross(
            grid[k + i].p - grid[k + (i + w / 2) % w].p,
            grid[k + (i + w / 4) % w].p - grid[k + (i + 3 * w / 4) % w].p)
        }
        if length_squared(n) < 1e-13 { n = view }
        let s = grid[j * w + i]
        n = normalize(n)
        normals.append(n)
        points.append(.init(position: s.p, color: shade(n, s)))
      }
    }
    for j in 0..<along {
      for i in 0..<across {
        let k = wrap ? (i + 1) % w : i + 1
        let a = j * w + i
        let b = j * w + k
        face(base, a, b, b + w, solid)
        face(base, a, b + w, a + w, solid)
      }
    }
  }

  private mutating func face(_ base: Int32, _ i: Int, _ j: Int, _ k: Int, _ solid: Bool) {
    let a = grid[i]
    let b = grid[j]
    let c = grid[k]
    guard a.alpha + b.alpha + c.alpha > 0.02 else { return }
    let n = cross(b.p - a.p, c.p - a.p)
    guard length_squared(n) > 1e-14, !solid || dot(n, view) > 0 else { return }
    faces.append(
      (dot(view, a.p + b.p + c.p), base + Int32(i), base + Int32(j), base + Int32(k)))
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(points[Int(f.a)])
      ink.vertices.append(points[Int(f.b)])
      ink.vertices.append(points[Int(f.c)])
    }
  }

  static func frame(_ z: V) -> (x: V, y: V) {
    let x = normalize(cross(abs(z.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0), z))
    return (x, cross(z, x))
  }

  // Droplets stretch along their flight and keep a rounded nose.
  mutating func bead(_ p: V, _ flight: V, _ r: Float, _ stretch: Float, _ foam: Float) {
    guard r > 0.003, p.y > floor + 0.5 * r, length_squared(flight) > 1e-7 else { return }
    let z = normalize(flight)
    let (x, y) = VortexWater.frame(z)
    surface(8, 5, wrap: true, solid: true) { u, v in
      let a = 2 * Float.pi * u
      let h = -cos(.pi * v)
      let ring = sqrt(max(0, 1 - h * h)) * (0.86 + 0.14 * h)
      let q = p + ((x * cos(a) + y * sin(a)) * ring + z * (h * stretch)) * r
      return Sample(p: q, tint: 0.75, foam: foam, alpha: 0.95)
    }
  }

  // A tube swept along a path whose turns stay in the plane of `across`.
  mutating func hose(
    _ across: V, sides: Int, steps: Int, alpha: Float,
    _ path: (Float) -> (p: V, r: Float, foam: Float)
  ) {
    guard alpha > 0.01 else { return }
    let knots = (0...steps).map { path(Float($0) / Float(steps)) }
    surface(sides, steps, wrap: true, solid: true) { u, v in
      let i = Int((v * Float(steps)).rounded())
      let k = knots[i]
      let run = knots[min(steps, i + 1)].p - knots[max(0, i - 1)].p
      let out = cross(run, across)
      let y = length_squared(out) > 1e-10 ? normalize(out) : V(0, 1, 0)
      let a = 2 * Float.pi * u
      return Sample(
        p: k.p + (across * cos(a) + y * sin(a)) * k.r, tint: 0.45 + 0.3 * sin(a), foam: k.foam,
        alpha: alpha)
    }
  }

  // Standing water on the turf. A raised crest runs outward over the disc
  // and carries its own foam; the margin thins away between the blades.
  mutating func pool(
    _ center: V, _ axis: V, _ size: V2, crest: Float, at front: Float, phase: Float, _ power: Float
  ) {
    guard power > 0.01 else { return }
    let left = cross(V(0, 1, 0), axis)
    surface(44, 9, wrap: true, solid: false) { u, r in
      let a = 2 * Float.pi * u
      let edge = 1 + r * (0.07 * sin(3 * a + 0.6) + 0.05 * sin(7 * a - phase * 0.4))
      let ray = axis * (cos(a) * size.y) + left * (sin(a) * size.x)
      let wind = sin(2 * a + 8 * r - phase)
      let d = (r - front) / 0.13
      let wave = exp(-d * d)
      let y = 0.035 + power * (0.012 * wind * r + crest * wave * (0.85 + 0.15 * sin(9 * a + phase)))
      let foam = max(
        0.85 * wave * min(1, crest * 9), 0.6 * smooth(wind, 0.82, 1) * smooth(r, 0.15, 0.4))
      return Sample(
        p: center + ray * (r * edge) + V(0, y, 0), tint: 0.25 + 0.5 * r, foam: foam,
        alpha: power * 0.86 * (1 - smooth(r, 0.62, 1)))
    }
  }

  // Launch height, landing tick and gravity fix each droplet's climb. It
  // ends as a widening ring where it came down.
  mutating func shower(
    _ from: V, _ axis: V, _ age: Float, count: Int, reach: Float, drift: Float, life: Float,
    size: Float, seed: Float, floor: Float
  ) {
    guard age > 0 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let g: Float = 0.0105
    for i in 0..<count {
      let k = Float(i) + seed
      let t = age - 0.45 * Float(i % 4)
      let end = life * (0.62 + 0.38 * abs(sin(k * 2.17)))
      guard t > 0, t < end + 5 else { continue }
      let a = k * 2.39996
      let speed = reach * (0.45 + 0.55 * abs(sin(k * 5.31))) / life
      let v = (axis * cos(a) + left * sin(a)) * speed + axis * (drift / life)
      let vy = g * end + (floor + 0.03 - from.y) / end
      let r = size * (0.6 + 0.4 * abs(cos(k * 3.7)))
      if t < end {
        let p = from + v * t + up * (t * (vy - g * t))
        let speed = v + up * (vy - 2 * g * t)
        guard p.y > floor else { continue }
        bead(p, speed, r * smooth(t, 0, 2), 1 + 7 * length(speed), i % 3 == 0 ? 0.75 : 0.1)
      } else {
        let u = (t - end) / 5
        let foot = V(from.x, floor + 0.03, from.z) + v * end
        surface(9, 2, wrap: true, solid: false) { f, q in
          let b = 2 * Float.pi * f
          let ring = r * (0.8 + 3.2 * u + 0.9 * q)
          let y = r * 1.3 * (1 - u) * sin(.pi * q)
          return Sample(
            p: foot + axis * (ring * cos(b)) + left * (ring * sin(b)) + up * y, tint: 0.7,
            foam: 0.7, alpha: (1 - u) * (0.4 + 0.6 * sin(.pi * q)))
        }
      }
    }
  }

  // A soap film. The ink shader's bubble brush takes the facing of the mesh,
  // so rim, window and glint stay sharp on a skin that really wobbles.
  // `tear` opens a hole from the crown downward.
  mutating func film(
    _ c: V, _ r: Float, along z: V, stretch: Float, wobble: Float, phase: Float, power: Float,
    detail: Int, tear: Float = 0
  ) {
    guard r > 0.006, power > 0.01, tear < 1 else { return }
    let (x, y) = VortexWater.frame(z)
    let right = normalize(cross(V(0, 1, 0), view))
    let vertical = cross(view, right)
    let wide = 1 / sqrt(max(0.2, 1 + stretch))
    let low = floor + 0.02
    surface(detail, detail * 5 / 8, wrap: true, solid: detail < 20) { u, v in
      let a = 2 * Float.pi * u
      let angle = Float.pi * (v * (1 - tear))
      let h = -cos(angle)
      let ring = sin(angle)
      let two = (1.5 * h * h - 0.5) * cos(phase)
      let three = ring * ring * cos(2 * a + 0.7 * phase) * sin(1.31 * phase + 1)
      let k = r * (1 + wobble * (two + 0.6 * three))
      let p = c + (x * cos(a) + y * sin(a)) * (ring * k * wide) + z * (h * k * (1 + stretch))
      return Sample(p: V(p.x, max(p.y, low), p.z), tint: 0, foam: 0, alpha: power)
    }
    // Recolour what surface() just laid down.
    let n = grid.count
    for i in 0..<n {
      let k = points.count - n + i
      var facing = normals[i]
      if i < detail { facing = -z } else if i >= n - detail && tear == 0 { facing = z }
      if dot(facing, grid[i].p - c) < 0 { facing = -facing }
      let q = 0.55 * facing.y + 0.24 * facing.x + 0.05 * phase + 0.12 * sin(4 * facing.z + phase * 0.3)
      let band = V(cos(6.283 * q), cos(6.283 * (q + 0.36)), cos(6.283 * (q + 0.62)))
      let hue = simd_clamp(V(0.62, 0.88, 1.0) + band * V(0.38, 0.20, 0.10), V.zero, V(repeating: 1))
      let back: Float = dot(facing, view) < 0 ? 0.45 : 1
      points[k].color = C(hue, power * back)
      // Move the small film’s specular glint toward the edge while
      // keeping the outer contour fixed.
      let front = max(0, dot(facing, view))
      let scale: Float = detail < 20 ? 1 - 0.33 * front * front : 1
      points[k].brush = C(dot(facing, right) * scale, dot(facing, vertical) * scale, 12, 0)
    }
  }

  // Surface tension snaps the film into two or three short, tapering drops.
  mutating func pop(_ p: V, _ r: Float, _ t: Float, _ seed: Float) {
    let life = 2.5 + 1.2 * abs(sin(seed * 1.7))
    guard t >= 0, t < life else { return }
    let u = t / life
    let out = u * (2 - u)
    let (x, y) = VortexWater.frame(view)
    for i in 0..<(r > 0.10 ? 3 : 2) {
      let a = seed * 2.4 + Float(i) * 2.22
      let ray = x * cos(a) + y * sin(a)
      let distance = r * (0.76 + out * (0.96 + 0.32 * sin(a * 3)))
      let size = (0.013 + 0.12 * r) * (1 - u * u)
      bead(p + ray * distance, ray, size, 2.3 - 1.2 * u, 0.90)
    }
  }
}

extension BattleInk {
  mutating func drawVortex(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Vortex(beat) else { return false }
    guard !beat.missed, m.hit < m.end, m.hit >= 0 || (m.age > 3 && m.hold > 0) else { return true }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    // poseVortex's sideline vector in world space.
    let near = V(axis.z, 0, -axis.x) * m.side
    let cast = m.caster()
    let base = root - axis * cast.position.y - near * cast.position.x - up * cast.lift

    // The target socket is the .52 chest after pitch and yaw. Undo both to
    // find the mark on the turf.
    let body = m.receiver()
    let yaw = (m.side > 0 ? -0.927 : 2.215) + body.yaw * m.side
    let chest = V(sin(yaw), 0, cos(yaw)) * sin(body.tilt) + up * cos(body.tilt)
    let foot = target + axis * body.position.y + near * body.position.x - up * body.lift
      - chest * (0.52 * body.scale)
    var water = VortexWater(view, floor: base.y)
    if m.pool {
      whirl(m, base, V(foot.x, base.y, foot.z), body, axis, left, view, &water)
    } else {
      stream(m, base, V(foot.x, base.y, foot.z), body, axis, left, view, &water)
    }
    water.paint(&self)
    return true
  }

  // MARK: Whirlpool

  // Water runs out from under the caster and starts to turn around the
  // target: one curling wave around a hollow eye. It closes on the HP edge, climbs, and lets go upward.
  private mutating func whirl(
    _ m: Vortex, _ base: V, _ foot: V, _ body: Pose, _ axis: V, _ left: V, _ view: V,
    _ water: inout VortexWater
  ) {
    let e = Vortex.spout
    let t = m.t
    let up = V(0, 1, 0)
    let tint = C(0.02, 0.46, 0.95, 1)
    let grip = m.after.envelope(.hit, 0, 6, e - 1, e + 5)
    let open = m.seated(smooth(m.age, 52, 132))
    let drain = smooth(t, e - 6, e + 5)

    if t >= e {
      illuminate(
        Impact(
          source: C(foot + up * 0.35, t - e + 1), impulse: C(normalize(up - axis * 0.1), 1.25),
          tint: tint))
    } else if t >= 0 {
      illuminate(
        Impact(source: C(foot + up * 0.45, t + 1), impulse: C(axis, 0.72), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    feed(m, base, foot, axis, left, &water)
    basin(m, foot, axis, left, view, open: open, grip: grip, drain: drain, &water)
    if t > e - 5 { eject(m, foot, body, axis, left, &water) }

    // Grass lies down along the stream and leans round with the water.
    let turn = axis * cos(m.spin) + left * sin(m.spin)
    let run = m.clock.envelope(.announce, 26, 60, 104, 142) * (1 - m.seat)
    let head = base + (foot - base) * smooth(m.age, 30, 82)
    let blast = m.after.envelope(.hit, e, e + 2, e + 10, e + 24)
    bend(
      t < 0 && open < 0.3 ? axis : turn, C(foot + turn * 0.9, 0.75 * open * (1 - drain)),
      C(foot - turn * 0.9, max(0.6 * open * (1 - drain), blast)), C(V(head.x, 0.08, head.z), 0.30 * run))
  }

  // Two ropes of water race through the grass, one round either side.
  private func feed(
    _ m: Vortex, _ base: V, _ foot: V, _ axis: V, _ left: V, _ water: inout VortexWater
  ) {
    let live = 1 - smooth(m.hit, 0, 5)
    let head = smooth(m.age, 26, 92)
    let tail = smooth(m.age, 74, 112)
    let puddle = m.clock.envelope(.announce, 5, 28, 70, 108) * live
    water.pool(
      base + axis * 0.42, axis, V2(0.52, 0.46), crest: 0.045, at: (m.age * 0.03).truncatingRemainder(dividingBy: 1),
      phase: m.age * 0.16, puddle)
    guard live > 0.01, head > 0.01, tail < 0.99 else { return }
    let start = base + axis * 0.45
    // Meet the ring at a tangent.
    let gate: Float = .pi + 0.9
    let entry = foot + (axis * cos(gate) + left * sin(gate)) * 1.24
    for i in 0..<2 {
      let w: Float = i == 0 ? 1 : -1
      func path(_ s: Float) -> V {
        // Weave down the lane, then join the ring the way it is turning.
        let lane = min(1, s / 0.6)
        let bow = sin(.pi * lane) * 0.24 + 0.05 * sin(9 * s - m.age * 0.16)
        guard s > 0.6 else { return start + (entry - start) * lane + left * (w * bow) }
        let q = (s - 0.6) / 0.4
        let a = gate + 2.6 * q
        let r: Float = 1.24 + 0.06 * w * q
        return foot + (axis * cos(a) + left * sin(a)) * r + left * (w * bow)
      }
      let up = V(0, 1, 0)
      water.hose(up, sides: 8, steps: 34, alpha: 0.95 * live) { f in
        let s = tail + (head - tail) * f
        let ends = sqrt(max(0, sin(.pi * min(1, 0.02 + 0.97 * powf(f, 1.5)))))
        let bulge = 0.5 + 0.5 * sin(26 * s - m.age * 0.55 + w)
        let r = (0.052 + 0.03 * bulge) * ends
        let white = max(0.75 * bulge * bulge * bulge, smooth(f, 0.86, 1))
        return (path(s) + up * (0.05 + 0.5 * r), r, white)
      }
      if head < 0.97 {
        for j in 0..<5 {
          let k = Float(j)
          let cycle = (m.age * 0.09 + k * 0.2).truncatingRemainder(dividingBy: 1)
          let dir = left * (w * cos(k * 2.4)) + axis * 0.5
          water.bead(
            path(max(0, head - 0.05 * cycle)) + dir * (0.24 * cycle) + up * (0.05 + 0.8 * cycle * (1 - cycle)),
            dir + up * (1 - 2 * cycle), 0.027 * (1 - cycle), 1.5, 0.6)
        }
      }
    }
  }

  // Cross-section from the eye of the pool, up the hollow inner face, over
  // the overhanging lip and down the outside.
  private static let section: [V2] = [
    V2(0.11, 0.03), V2(0.40, 0.05), V2(0.70, 0.18), V2(0.87, 0.52), V2(0.83, 0.90),
    V2(0.93, 1.02), V2(1.06, 0.70), V2(1.18, 0.27), V2(1.40, 0.0),
  ]
  private static func profile(_ v: Float) -> V2 {
    let n = section.count - 1
    let x = min(Float(n) - 0.0001, max(0, v * Float(n)))
    let i = Int(x)
    let f = x - Float(i)
    let a = section[max(0, i - 1)]
    let b = section[i]
    let c = section[i + 1]
    let d = section[min(n, i + 2)]
    let m0 = (c - a) * 0.5
    let m1 = (d - b) * 0.5
    let f2 = f * f
    let f3 = f2 * f
    return b * (2 * f3 - 3 * f2 + 1) + m0 * (f3 - 2 * f2 + f) + c * (3 * f2 - 2 * f3) + m1 * (f3 - f2)
  }

  private func basin(
    _ m: Vortex, _ foot: V, _ axis: V, _ left: V, _ view: V, open: Float, grip: Float,
    drain: Float, _ water: inout VortexWater
  ) {
    guard open > 0.01, drain < 0.995 else { return }
    let up = V(0, 1, 0)
    let shore = normalize(V(view.x, 0, view.z))
    // The inner slope runs ahead of the heavy skirt. The last turn
    // folds into the centre just as the jet takes the weight.
    let size = (0.45 + 0.55 * open) * (1 - 0.16 * grip) * (1 - 0.68 * drain)
    let tall = (0.10 + 0.34 * open * open + 0.32 * grip) * (1 - 0.82 * drain * drain)
    let spin = m.spin + 0.65 * drain
    let fade = smooth(open, 0, 0.25) * (1 - smooth(drain, 0.65, 1))
    water.gloss = 0.22
    water.surface(80, 24, wrap: true, solid: false) { u, v in
      let a = 2 * Float.pi * u
      let ray = axis * cos(a) + left * sin(a)
      let q = BattleInk.profile(v)
      let far = 0.5 - 0.5 * dot(ray, shore)
      let lip = smooth(v, 0.36, 0.52) * (1 - smooth(v, 0.58, 0.76))
      let inner = 1 - smooth(v, 0.12, 0.55)
      let phase = a - spin + 2.3 * (v - 0.55) - 1.9 * inner
      let curl = phase + 0.55 * (1 - cos(phase))
      let swell = 0.5 + 0.5 * cos(curl)
      let breaker = swell * swell * swell
      let shoulder = 0.5 + 0.5 * cos(2 * phase - 0.85)
      let weight = 0.43 + 0.32 * swell + 0.63 * breaker + 0.15 * shoulder
      let height = tall * weight * (0.39 + 0.91 * far)
      let lean = 0.08 * sin(phase) - (0.10 + 0.08 * grip) * lip * breaker
      let r = size * q.x * (1 + lean)
      let shelf = (0.035 * open + 0.065 * grip) * (1 - inner) * (1 - drain)
      let y = 0.038 + q.y * height + shelf
      // A thin lit edge peels away from the high shoulder and winds
      // down the inside. Leave the trough dark between passes.
      let trail = smooth(cos(phase + 0.35), 0.73, 1)
      let light = smooth(cos(phase - 0.18), 0.28, 1)
      let foam = lip * lip * (0.06 + 0.81 * light) + 0.52 * trail * inner * smooth(v, 0.04, 0.22)
      let tint = q.y * (0.21 + 0.48 * breaker) + 0.22 * trail
      let skirt = 1 - smooth(v, 0.80, 1)
      return .init(
        p: foot + ray * r + up * y, tint: tint, foam: min(1, foam),
        alpha: fade * skirt * (0.88 + 0.10 * lip))
    }
    water.gloss = 1
  }

  // The closing eye pushes up under the target, then spills outward.
  private func eject(
    _ m: Vortex, _ foot: V, _ body: Pose, _ axis: V, _ left: V, _ water: inout VortexWater
  ) {
    let up = V(0, 1, 0)
    let t = m.t - Vortex.spout + 1
    let slid = foot - axis * 0.06
    if t > 0, t < 17 {
      let rise = 1 - powf(1 - min(1, t / 7), 2)
      let fall = smooth(t, 7, 16)
      let high = (0.16 + max(0.35 * rise, body.lift + 0.06)) * (1 - 0.6 * fall)
      water.surface(26, 16, wrap: true, solid: true) { u, v in
        let a = 2 * Float.pi * u
        let s = v
        let twist = 2 * (a - m.spin) - 4 * s
        let rib = cos(twist)
        let flare = 0.27 + 0.30 * powf(1 - s, 3) + 0.17 * smooth(s, 0.7, 1)
        let cap = sqrt(max(0, 1 - powf(max(0, (v - 0.86) / 0.14), 2)))
        let r = flare * cap * (1 + 0.13 * rib) * smooth(t, 0, 3) * (1 - 0.5 * fall)
        return .init(
          p: slid + (axis * cos(a) + left * sin(a)) * r + up * (0.03 + high * s), tint: 0.45 + 0.25 * rib,
          foam: min(1, max(smooth(rib, 0.7, 1) * 0.8, smooth(s, 0.72, 0.95))),
          alpha: 0.95 * (1 - smooth(t, 10, 16)))
      }
    }
    // The returning sheet spreads from the base of the jet. Its
    // leading side lands first, leaving a single trailing splash.
    if t > 1, t < 19 {
      let spread = 1 - powf(1 - t / 19, 2)
      let turn = m.spin * 0.32
      let fade = smooth(t, 1, 5) * (1 - smooth(t, 13, 19))
      water.surface(64, 8, wrap: true, solid: false) { u, v in
        let a = 2 * Float.pi * u
        let phase = a - turn - 0.65 * v
        let surge = 0.5 + 0.5 * cos(phase)
        let tip = 0.5 + 0.5 * cos(5 * phase + sin(phase))
        let lift = m.arc(t, 1, 13 + 6 * surge)
        let r = 0.22 + spread * (0.42 + v * (0.53 + 0.16 * tip))
        let y = lift * v * v * (0.14 + surge * (0.27 + 0.29 * tip))
        let edge = smooth(v, 0.78, 1)
        return .init(
          p: slid + (axis * cos(a) + left * sin(a)) * r + up * (0.035 + y),
          tint: 0.22 + 0.50 * v, foam: edge * (0.26 + 0.65 * tip),
          alpha: fade * lift * (0.38 + 0.56 * v))
      }
    }
    let room = (m.knockout ? 46 : Vortex.span - Vortex.spout - m.prime) - 7
    water.shower(
      slid + up * 0.55, axis, t, count: 8, reach: 1.48, drift: 0.1, life: min(21, room),
      size: 0.046,
      seed: 3, floor: foot.y)
    // The body comes down in what is left.
    let plop = t - 15
    if plop > 0 {
      water.shower(
        slid + axis * 0.2 + up * 0.10, axis, plop, count: 5, reach: 0.85, drift: 0,
        life: min(12, room - 14),
        size: 0.038, seed: 61, floor: foot.y)
    }
    let sink = m.knockout ? 1 - smooth(m.hit, 62, 86) : 1 - smooth(m.hit, 50, 64)
    water.pool(
      slid + axis * 0.1, axis, V2(1.35, 1.35), crest: 0.08 * smooth(plop, 0, 2),
      at: min(1.2, max(0, plop * 0.10)),
      phase: -m.spin, 0.85 * smooth(t, -4, 4) * sink)
  }

  // MARK: Bubble Beam

  private func trail(_ i: Int) -> (r: Float, born: Float) {
    let k = Float(i)
    return (0.064 + 0.079 * powf(sin(k * 1.91 + 0.5), 2), 34 + 5.4 * Float(Vortex.count - 1 - i))
  }

  // Bubbles are blown one at a time and take their place in a loose, rising
  // stream in front of the caster. The last breath goes into one big one.
  private mutating func stream(
    _ m: Vortex, _ base: V, _ foot: V, _ body: Pose, _ axis: V, _ left: V, _ view: V,
    _ water: inout VortexWater
  ) {
    let up = V(0, 1, 0)
    let t = m.t
    let b = Vortex.burst
    let mouth = base + axis * 0.62 + up * 0.74
    let reach: Float = m.side > 0 ? 0.46 : 0.36
    let slide = foot - axis * body.position.y
    let mark = slide + up * 0.60 - axis * reach
    let aim = normalize(mark - mouth)
    let (x, y) = VortexWater.frame(aim)
    let tint = C(0.10, 0.62, 1, 1)
    let core = slide + up * (0.64 + max(0, body.lift - 0.03))
    if t >= b {
      illuminate(Impact(source: C(core, t - b + 1), impulse: C(up, 1.05), tint: tint))
    } else if t >= Vortex.flight {
      illuminate(
        Impact(source: C(mark, t - Vortex.flight + 1), impulse: C(aim, 0.66), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    for i in 0..<Vortex.count {
      let k = Float(i)
      let one = trail(i)
      let leave = m.departs(i)
      let u = t < 0 ? 0 : (t - leave) / Vortex.flight
      // Older bubbles float farther up the lane. Each rocks about
      // its own height while the last breath swells between them.
      let old = m.age - one.born
      let depth = k / Float(Vortex.count - 1)
      let a = k * 2.39996 + 0.032 * m.time
      let bob = sin(m.time * (0.086 + 0.018 * cos(k)) + k)
      let ring = 0.32 + 0.08 * sin(1.7 * k) + 0.045 * bob
      let rise = 0.22 * depth + 0.065 * bob
      let slot =
        mouth + aim * (0.14 + 0.85 * depth)
        + x * (ring * cos(a)) + y * (ring * sin(a) + rise)
      let grown = m.seated(smooth(old, 0, 10))
      let gone = m.seated(smooth(old, 8, 30))
      let r = one.r * grown
      guard r > 0.004 else { continue }
      let rest = mouth + aim * (r + 0.02) * (1 - gone) + (slot - mouth) * gone
      // Every one meets the body at its own spot, low and clear of the face.
      let spot = mark + left * (0.27 * sin(k * 2.1 + 0.4)) + up * (0.26 * cos(k * 1.37) - 0.05)
        + axis * 0.05
      if u < 1 {
        let w = max(0, u)
        let rush = w * w * (2 - w)
        let bow = sin(.pi * w)
        let drift = y * (0.065 + 0.08 * depth) + x * (0.10 * sin(a))
        let p = rest + (spot - rest) * rush + drift * bow
        // Short axial squeeze, elastic rebound, then flatten at contact.
        let give = 0.5 + 0.5 * sin(k * 4.13)
        let squeeze = smooth(t - leave, -1, 0.35) * (1 - smooth(t - leave, 0.35, 1.6))
        let rebound = m.arc(w, 0.12, 0.68 + 0.22 * give)
        let stretch =
          (0.10 + 0.16 * give) * rebound - (0.09 + 0.12 * give) * squeeze
          - 0.24 * smooth(w, 0.74, 1)
        let jelly = 0.036 + 0.08 * (1 - gone)
        water.film(
          p, r, along: aim, stretch: stretch, wobble: jelly, phase: m.time * 0.16 + k * 1.9,
          power: 1.15 * smooth(grown, 0, 0.3), detail: 16)
      } else {
        water.pop(spot, one.r, t - leave - Vortex.flight, k)
      }
    }
    if t < b + 7 { captor(m, mouth, aim, core, axis, &water) }
    if t >= 0 { rinse(m, foot, slide, core, axis, left, &water) }

    // Wind of the stream over the grass, then the burst.
    let jet = m.after.envelope(.hit, 0, 2, 14, 22)
    let puff = m.clock.envelope(.announce, 30, 60, 140, 200) * (1 - m.seat)
    let pop = m.after.envelope(.hit, b - 1, b + 1, b + 5, b + 18)
    let run = mouth + (mark - mouth) * (0.5 + 0.5 * sin(max(0, t) * 0.6))
    bend(
      axis, C(V(run.x, 0.1, run.z), max(0.8 * jet, 0.22 * puff)), C(foot, 0.5 * jet),
      C(V(core.x, 0.1, core.z), pop))
  }

  // The big one: swells at the lips, sags off down the lane, closes over the
  // target, carries it, and tears open from the crown.
  private func captor(
    _ m: Vortex, _ mouth: V, _ aim: V, _ core: V, _ axis: V, _ water: inout VortexWater
  ) {
    let up = V(0, 1, 0)
    let t = m.t
    let s = Vortex.swallow
    let b = Vortex.burst
    let swell = m.seated(smooth(m.age, 116, 160))
    guard swell > 0.01 else { return }
    let fly = min(1, max(0, (t - 10) / (s - 10)))
    let shut = smooth(t, s - 1, s + 5)
    let small = 0.27 * swell * (1 + 0.03 * sin(m.time * 0.13)) + 0.20 * fly
    let r = small + (1.04 - small) * shut
    let hang = mouth + aim * (0.27 * swell + 0.03) + up * (0.02 * sin(m.time * 0.1))
    let glide = fly * fly * (3 - 2 * fly) * 0.72
    let on = hang + (core - axis * 0.10 - hang) * glide + up * (0.16 * sin(.pi * fly))
    let c = on + (core - on) * shut
    let shiver = 0.045 + 0.075 * m.after.envelope(.hit, s, s + 3, s + 5, s + 16)
      + 0.05 * m.after.envelope(.hit, b - 6, b - 1, b, b + 1) + 0.05 * sin(.pi * fly)
    let tear = smooth(t, b - 1, b + 5)
    water.film(
      c, r, along: up, stretch: -0.10 * sin(.pi * fly), wobble: shiver * (1 - tear),
      phase: m.time * 0.33,
      power: 1.25 - 0.42 * shut, detail: 32, tear: tear)
    guard tear > 0.01, tear < 0.99 else { return }
    // The edge of the hole gathers the film into a beaded rope.
    let angle = Float.pi * (1 - tear)
    let ring = r * sin(angle)
    let y = -cos(angle) * r
    water.surface(80, 6, wrap: true, solid: true) { u, v in
      let a = 2 * Float.pi * u
      let q = -2 * Float.pi * v
      let bore = 0.030 * (1 + 0.22 * sin(13 * a)) * (1 - 0.5 * tear) * min(1, 3 * sin(angle))
      let ray = V(cos(a), 0, sin(a))
      let wide = ring * (1 + 0.035 * sin(5 * a + 1)) + bore * cos(q)
      return .init(
        p: c + ray * wide - up * (bore * sin(q) - y - 0.035 * sin(5 * a) * sin(angle)), tint: 0.9, foam: 0.75,
        alpha: 0.95)
    }
  }

  // Stray small bubbles wander up out of the splash and go one by one while
  // the shower comes down on the grass.
  private func rinse(
    _ m: Vortex, _ foot: V, _ slide: V, _ core: V, _ axis: V, _ left: V,
    _ water: inout VortexWater
  ) {
    let up = V(0, 1, 0)
    let t = m.t
    let b = Vortex.burst
    let last = m.end - m.prime
    let wet = smooth(t, 9, 22) * (m.knockout ? 1 - smooth(m.hit, 62, 87) : 1 - smooth(m.hit, 50, 64))
    let ripple = t < b + 7 ? (t * 0.045).truncatingRemainder(dividingBy: 1) : min(1.2, (t - b - 7) * 0.09)
    water.pool(
      slide, axis, V2(0.95, 0.95), crest: t < b + 7 ? 0.018 : 0.07 * (1 - smooth(t, b + 7, b + 18)),
      at: ripple, phase: t * 0.12, 0.72 * wet)
    water.shower(
      core + up * 0.45, axis, t - b, count: 9, reach: 1.35, drift: 0, life: min(16, last - b - 6),
      size: 0.043, seed: 11, floor: foot.y)
    for i in 0..<6 {
      let k = Float(i)
      let from = i < 3 ? 7 + 5.5 * k : b + 1.2 * (k - 3)
      let life = min(17 + 11 * abs(sin(k * 1.9)), last - from - 4)
      let old = t - from
      guard old > 0, life > 4 else { continue }
      let a = k * 2.39996
      let ray = axis * cos(a) + left * sin(a)
      let u = min(1, old / life)
      let out = 0.50 + 0.55 * (1 - (1 - u) * (1 - u)) * (0.6 + 0.4 * abs(sin(k * 4)))
      let start =
        i < 3 ? slide + up * (0.45 + 0.2 * sin(k * 3)) : slide + up * (0.75 + 0.3 * sin(k * 3))
      let p = start + ray * out + up * (0.62 * u * (0.6 + 0.4 * abs(cos(k)))) + left * (0.05 * sin(old * 0.2 + k))
      let r = (0.040 + 0.040 * abs(sin(k * 2.9))) * smooth(old, 0, 4)
      if old < life {
        water.film(
          p, r, along: up, stretch: 0, wobble: 0.07, phase: t * 0.3 + k, power: 1.2, detail: 12)
      } else {
        water.pop(p, r, old - life, k)
      }
    }
  }
}
