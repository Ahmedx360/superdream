import simd

// Hydro Cannon. Water climbs out of the turf, gathers into a round shell and
// three spinning hoops clamp down in front of it as a barrel. The shot only
// leaves on the HP edge, so the loaded gun may be held for as long as the
// cartridge likes. A short wind-up spends a few extra ticks seating the shell.
private struct Cannon {
  let age, hit, side, hold, ready, prime: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    guard beat.move.rawValue == "hydro cannon" else { return nil }
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    side = beat.side
    knockout = beat.knockout && hit >= 0
    hold = 1 - smooth(age, 218, 257)
    ready = smooth(age, 70, 138) * hold
    prime = (4 * (1 - ready)).rounded()
  }

  static let flight: Float = 4
  static let locks: [Float] = [96, 114, 132]

  var clock: MoveTimeline { MoveTimeline(age: age, hit: hit) }
  var time: Float { age + max(0, hit) }
  var arrival: Float { prime + Cannon.flight }
  // Ticks since the shell left the breech, and since it met the target.
  var fire: Float { hit < 0 ? -1 : hit - prime }
  var strike: Float { hit < 0 ? -1 : hit - arrival }
  var seat: Float { prime > 0 ? smooth(hit, 0, prime) : 0 }
  var live: Float { 1 - smooth(fire, 0, 3) }

  func seated(_ x: Float) -> Float { x * hold + (1 - x * hold) * seat }
  var fill: Float { seated(smooth(age, 24, 84)) }
  var press: Float { seated(smooth(age, 90, 134)) }
  func hoop(_ i: Int) -> Float {
    let t = Cannon.locks[i]
    return seated(smooth(age, t - 27, t))
  }
  // Each hoop drives the breech back against the caster's stance.
  func clamp(_ i: Int) -> Float {
    let t = Cannon.locks[i]
    return clock.envelope(.announce, t - 3, t + 1, t + 2, t + 13) * live
  }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Compression, bank and pitch pivot on the sole. Raise the root by the
  // edge that would otherwise dig through the turf.
  func planted(_ p: Pose, _ air: Float) -> Pose {
    var p = p
    p.lift = air + max(0.47 * p.tilt, -0.29 * p.tilt) + 0.25 * abs(p.action.z)
    return p
  }

  // Position is (toward the near sideline, down the lane).
  func caster() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let stoop = clock.envelope(.announce, 2, 23, 28, 48) * live
    let draw = clock.envelope(.announce, 28, 60, 76, 97) * live
    let brace = seated(smooth(age, 82, 118)) * live
    let kick = clamp(0) + clamp(1) + 1.25 * clamp(2)
    let strain = smooth(age, 128, 158) * hold * live
    let shake = strain * sin(time * 1.26)

    // Bow over the pool, haul the water up with the whole back, then sink
    // behind the gun. Every hoop costs a little ground.
    p.position.y = 0.06 * stoop - 0.075 * draw - 0.13 * brace - 0.042 * kick
    p.position.x = 0.05 * stoop - 0.03 * draw + 0.006 * shake
    p.tilt = 0.17 * stoop - 0.19 * draw + 0.10 * brace - 0.072 * kick + 0.007 * shake
    p.yaw = -0.20 * stoop + 0.12 * draw - 0.03 * brace
    p.action.x = 0.25 * stoop + 0.13 * brace + 0.065 * kick + 0.045 * strain
    p.action.y = 0.80 * draw + 0.30 * brace + 0.25 * kick
    p.action.z = 0.07 * stoop - 0.05 * draw + 0.012 * shake
    p.flash = 0.10 * press * hold * live + 0.06 * kick
    guard fire > 0 else { return planted(p, 0.03 * draw) }

    // The muzzle climbs, the feet leave the turf, and the heels plough back
    // until the torrent runs dry. The next turn is already spent: the knees
    // give before the caster can stand up again.
    let shove = smooth(fire, 0, 7) * (1 - smooth(hit, 24, 37))
    let jolt = smooth(fire, 0, 2) * (1 - smooth(fire, 3, 11))
    let hop = arc(fire, 0, 9)
    let grind = smooth(fire, 5, 9) * (1 - smooth(fire, 13, 19))
    let sag = clock.envelope(.hit, prime + 17, prime + 23, 30, 37)
    p.position.y += -0.13 * smooth(fire, 0, 3) * (1 - smooth(hit, 24, 37)) - 0.33 * shove
    p.position.x += 0.05 * shove
    p.tilt += -0.27 * jolt - 0.10 * grind + 0.015 * sin(fire * 2.1) * grind + 0.21 * sag
    p.yaw += 0.13 * jolt - 0.05 * grind + 0.05 * sag
    p.action.x += 0.10 * jolt + 0.18 * grind + 0.24 * sag
    p.action.y += 0.90 * smooth(fire, 0, 2) * (1 - smooth(fire, 12, 18))
    p.action.z += 0.05 * jolt - 0.05 * sag
    p.flash += 0.20 * smooth(fire, 0, 1) * (1 - smooth(fire, 2, 8))
    return planted(p, 0.10 * hop)
  }

  // Two beats: the shell folds the target around itself, then the water it
  // drove into the ground comes back up underneath.
  static let eruption: Float = 6
  func receiver(_ h: Float) -> Pose {
    let t = h - arrival
    var p = Pose(position: .zero, yaw: 0)
    let wary = smooth(age, 92, 140) * hold * (1 - smooth(t, 0, 2))
    p.position.y = -0.035 * wary
    p.tilt = -0.05 * wary
    p.action.x = 0.09 * wary
    guard t > 0 else { return planted(p, 0) }
    let hits = MoveTimeline(age: age, hit: t)
    let e = Cannon.eruption
    let slam = hits.envelope(.hit, 0, 2, 3, 8)
    let toss = arc(t, e - 1, 20)
    let spin = smooth(t, e, 19)
    let land = hits.envelope(.hit, 18, 20, 21, 27)
    let home = knockout ? 0 : smooth(h, arrival + 20, 36.6)
    let step = 4 * home * (1 - home)
    let push = 0.46 * smooth(t, 0, 5) + 0.32 * smooth(t, e - 1, 18)
    p.position = V2(-0.16 * spin, -push) * (1 - home)
    p.tilt += -0.34 * slam - 0.30 * toss + 0.17 * land - 0.07 * step
    p.yaw = 0.10 * slam - 0.52 * toss + 0.12 * land + 0.10 * step
    p.action.x += 0.30 * slam + 0.28 * land
    p.action.y = 0.55 * toss
    p.action.z = 0.30 * toss - 0.08 * land
    p.flash = 0.50 * slam + 0.20 * hits.envelope(.hit, e - 1, e + 1, e + 2, e + 9)
    p = planted(p, 0.46 * toss + 0.09 * step)
    if knockout {
      p.flash += smooth(h, 34, 61)
      p.lift += 0.57 * smooth(h, 35, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseCannon(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let gun = Cannon(self) else { return false }
    if missed && !casting { return true }
    let d = casting ? gun.caster() : gun.receiver(gun.hit)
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
private struct CannonWater {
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

  init(_ view: V, floor: Float) {
    self.view = view
    self.floor = floor
    sun = normalize(V(0.39, 0.82, -0.43))
    let sum = view + sun
    halfway = length_squared(sum) > 0.0001 ? normalize(sum) : V(0, 1, 0)
    points.reserveCapacity(7000)
    faces.reserveCapacity(9000)
  }

  // A thick lens of water: dark where the eye looks straight in, a green
  // glow on the side facing away from the sun, sky along the rim and one
  // hard highlight. Foam is lit as an opaque solid.
  private func shade(_ normal: V, _ s: Sample) -> C {
    let n = dot(normal, view) < 0 ? -normal : normal
    let facing = dot(n, view)
    let rim = (1 - facing) * (1 - facing)
    let sky = smooth(n.y, -0.25, 0.95)
    let through = smooth(-dot(n, sun), -0.35, 0.8)
    let glint = smooth(dot(n, halfway), 0.955, 0.992)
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
        points.append(.init(position: s.p, color: shade(normalize(n), s)))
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
    let (x, y) = CannonWater.frame(z)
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
}

extension BattleInk {
  mutating func drawCannon(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Cannon(beat) else { return false }
    let last: Float = m.knockout ? 88 : 37
    guard !beat.missed, m.hit < last, m.hit >= 0 || (m.age > 3 && m.hold > 0) else { return true }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    // poseCannon's sideline vector in world space.
    let near = V(axis.z, 0, -axis.x) * m.side
    let cast = m.caster()
    let base = root - axis * cast.position.y - near * cast.position.x - up * cast.lift

    // The target socket is the .52 chest after pitch and yaw. Undo both to
    // find the mark on the turf, then follow the body from there.
    func sway(_ p: Pose) -> V {
      let yaw = (m.side > 0 ? -0.927 : 2.215) + p.yaw * m.side
      let chest = V(sin(yaw), 0, cos(yaw)) * sin(p.tilt) + up * cos(p.tilt)
      return axis * -p.position.y - near * p.position.x + up * p.lift + chest * (0.52 * p.scale)
    }
    let foot = target - sway(m.receiver(m.hit))
    let reach: Float = m.side > 0 ? 0.52 : 0.40
    let mark = foot + up * 0.62 - axis * reach
    let breech = base + axis * 1.02 + up * 1.16
    let aim = normalize(mark - breech)
    let tint = C(0.03, 0.50, 1, 1)
    let t = m.strike
    if t >= 0 {
      illuminate(
        Impact(source: C(mark, t + 1), impulse: C(normalize(axis - up * 0.12), 1.42), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    var water = CannonWater(view, floor: base.y)
    charge(m, base, breech, axis, left, &water)
    barrel(m, breech, aim, &water)
    if m.fire > 0 { torrent(m, breech, mark, axis, &water) }
    if t > 0 {
      let slid = m.receiver(m.arrival + Cannon.eruption + 5)
      let vent = foot - axis * slid.position.y
      crown(m, mark, axis, &water)
      flanks(m, mark, axis, left, &water)
      geyser(m, V(vent.x, base.y, vent.z), axis, left, &water)
      aftermath(m, mark, V(vent.x, base.y, vent.z), base, axis, &water)
    }

    // Grass: drawn in toward the gun, flattened along the shot, then blown
    // out from under the target.
    let suck = m.clock.envelope(.announce, 6, 34, 200, 240) * m.live
    let jet = smooth(m.fire, 0, 2) * (1 - smooth(m.fire, 13, 22))
    let blast = smooth(t, 0, 2) * (1 - smooth(t, 14, 30))
    let run = breech + (mark - breech) * smooth(m.fire, 0, Cannon.flight)
    if m.fire > 0 {
      bend(
        axis, C(V(run.x, 0.1, run.z), 0.95 * jet), C(base + axis * 1.2, 0.8 * jet),
        C(foot + axis * (0.2 + 0.05 * max(0, t)), blast))
    } else {
      bend(-axis, C(base + axis * 1.05, 0.62 * suck), C(base, 0.3 * suck))
    }
    water.paint(&self)
    glints(m, breech, mark, aim, view)
    return true
  }

  // The turf weeps into a turning pool. Four ropes climb from its margin,
  // cross behind the shell and feed it from alternating sides.
  private func charge(
    _ m: Cannon, _ base: V, _ breech: V, _ axis: V, _ left: V, _ water: inout CannonWater
  ) {
    let up = V(0, 1, 0)
    let wet = m.seated(smooth(m.age, 4, 34)) * (1 - smooth(m.fire, 2, 20))
    let floor = V(breech.x, base.y, breech.z)
    let pulse = (m.time * 0.02).truncatingRemainder(dividingBy: 1)
    water.pool(
      floor - axis * 0.1, axis, V2(0.92, 0.98), crest: 0.06 * (1 - pulse), at: 1 - pulse,
      phase: -m.time * 0.15, wet)

    let feed = m.clock.envelope(.announce, 14, 44, 100, 126) * m.live * (1 - m.seat)
    guard feed > 0.01 else { return }
    let rise = smooth(m.age, 14, 52)
    for i in 0..<4 {
      let k = Float(i)
      func rope(_ s: Float) -> V {
        let a = k * (.pi / 2) + 0.7 + 3.9 * s + m.time * 0.045
        let wide = (0.86 - 0.62 * s * s) * (1 - 0.35 * smooth(s, 0.8, 1))
        let y = 0.03 + (breech.y - base.y - 0.03) * (s * s * (1.9 - 0.9 * s))
        return floor + (axis * cos(a) + left * sin(a)) * wide + up * y
      }
      let tail = 0.94 * smooth(m.age, 96, 128)
      let head = max(tail + 0.02, rise)
      water.hose(up, sides: 7, steps: 20, alpha: 0.94 * smooth(feed, 0, 0.3)) { f in
        let s = tail + (head - tail) * f
        let bulge = 0.5 + 0.5 * sin(15 * s - m.time * 0.42 + k)
        let ends = sqrt(max(0, sin(.pi * min(1, 0.04 + 0.96 * f))))
        return (rope(s), (0.036 + 0.036 * bulge) * ends * feed, 0.72 * bulge * bulge)
      }
      for j in 0..<3 {
        let s = (m.time * 0.021 + Float(j) * 0.33 + k * 0.17).truncatingRemainder(dividingBy: 1)
        guard s < head, s > tail else { continue }
        let p = rope(s) + (rope(s) - breech) * 0.16
        water.bead(p, rope(s + 0.02) - rope(s), 0.036 * feed * sin(.pi * s), 1.6, 0.3)
      }
    }
  }

  // The shell swells loose and wobbling, then is squeezed into a hard, ribbed
  // ball. Three hoops of pressurised water snap shut ahead of it.
  private func barrel(_ m: Cannon, _ breech: V, _ axis: V, _ water: inout CannonWater) {
    let (x, y) = CannonWater.frame(axis)
    let t = m.time
    let kick = m.clamp(0) + m.clamp(1) + m.clamp(2)
    if m.strike < 0 && m.fill > 0.01 {
      let shot = smooth(m.fire, 0, 1)
      let r = 0.40 * powf(m.fill, 0.7) * (1 - 0.24 * m.press) * (1 + 0.05 * kick)
      let loose = (1 - m.press) * 0.075 + 0.012
      let center = breech - axis * (0.05 * m.press + 0.03 * kick) * (1 - shot)
      if m.fire <= 0 {
        water.surface(30, 18, wrap: true, solid: true) { u, v in
          let a = 2 * Float.pi * u
          let h = -cos(.pi * v)
          let ring = sin(.pi * v)
          let n = (x * cos(a) + y * sin(a)) * ring + axis * h
          let slosh = sin(4.2 * n.x + 0.13 * t) + sin(5.1 * n.y - 0.17 * t) + sin(4.6 * n.z + 0.11 * t)
          let twist = 4 * a + 5.5 * h - t * (0.10 + 0.16 * m.press)
          let rib = cos(twist)
          let p = center + n * (r * (1 + loose * slosh * 0.5 + 0.045 * m.press * rib * ring))
          let seam = smooth(rib, 0.90, 1) * ring * (0.25 + 0.6 * m.press)
          return .init(p: p, tint: 0.10 + 0.32 * m.press + 0.14 * rib, foam: seam, alpha: 0.95)
        }
      }
    }

    // As the shell passes each hoop it bursts outward and is flung forward.
    let blown = m.fire
    for i in 0..<3 {
      let k = Float(i)
      let lock = m.hoop(i)
      guard lock > 0.01 else { continue }
      let gone = smooth(blown, 0.6 + 0.7 * k, 5.5 + 0.8 * k)
      guard gone < 1 else { continue }
      let spin = t * (i == 1 ? -0.21 : 0.21) + k
      let shut = 1 - lock
      let snap = m.clamp(i)
      let radius = 0.345 - 0.035 * k + 0.48 * shut * shut - 0.035 * snap + 0.42 * gone
      let bore = (0.043 + 0.012 * snap) * smooth(lock, 0, 0.4) * (1 - gone)
      let lean = 0.9 * shut * (i == 1 ? -1 : 1)
      let z = normalize(axis + x * lean)
      let (p, q) = CannonWater.frame(z)
      let center = breech + axis * (0.27 + 0.165 * k - 0.03 * kick + 0.4 * gone)
      water.surface(60, 9, wrap: true, solid: true) { v, u in
        // v runs around the hoop, u around its section.
        let a = 2 * Float.pi * v
        let b = -2 * Float.pi * u
        let flute = cos(6 * a + b + spin * 3)
        let ray = p * cos(a) + q * sin(a)
        let frays = 1 + gone * (0.16 * sin(3 * a + k * 2) + 0.09 * sin(7 * a))
        let thick = bore * (1 + 0.13 * flute + 0.5 * gone * sin(7 * a))
        let at = center + ray * (radius * frays + thick * cos(b) * 1.15) + z * (thick * sin(b) * 1.15)
        return .init(
          p: at, tint: 0.80 + 0.2 * flute, foam: max(0.18 + 0.7 * smooth(flute, 0.80, 1), gone),
          alpha: 0.96 * (1 - gone * gone))
      }
    }
  }

  // The shell drags the whole reservoir behind it. The column stays joined to
  // the breech while it pours, then its tail breaks off and catches up.
  private func torrent(
    _ m: Cannon, _ breech: V, _ mark: V, _ axis: V, _ water: inout CannonWater
  ) {
    let up = V(0, 1, 0)
    let dry = smooth(m.fire, 13, 21)
    guard dry < 1 else { return }
    let lead = min(1, m.fire / Cannon.flight)
    let span = mark + axis * 0.10 - breech
    let long = length(span)
    let z = span / long
    let (x, y) = CannonWater.frame(z)
    let flying = 1 - smooth(m.strike, -1, 1)
    let surge = 0.5 + 0.5 * cos(m.fire * 1.1)
    let full = 0.285 + 0.02 * surge
    let phase = m.fire * 1.15
    func center(_ s: Float) -> V {
      breech + span * s + up * (0.05 * sin(.pi * s))
    }
    func width(_ s: Float) -> Float {
      let neck = 0.70 + 0.30 * smooth(s, 0.05, 0.6)
      let lump = 0.07 * cos(11 * s - phase * 1.7)
      let bell = 0.20 * smooth(s, 0.82, 1) * (1 - flying)
      return full * (neck + lump + bell) * (1 - 0.55 * dry)
    }
    water.surface(24, 30, wrap: true, solid: true) { u, row in
      // Crowd the rings into both rounded ends.
      let v = 0.5 - 0.5 * cos(.pi * row)
      let s = dry + (lead - dry) * v
      let a = 2 * Float.pi * u
      let rib = cos(3 * a - 6.5 * s * long + phase * 2.2)
      let fine = cos(8 * a + 9 * s * long - phase * 3)
      // Rounded breech end, and a broad blunt shell on the leading end.
      let end = sqrt(max(0, 1 - powf(1 - min(1, v / 0.13), 2)))
      let nose = sqrt(max(0, 1 - powf(max(0, (v - 0.80) / 0.20), 2)))
      let shell = 1 + 0.42 * flying * smooth(v, 0.45, 0.82)
      let r = width(s) * end * (flying * nose + 1 - flying) * shell
      let p = center(s) + (x * cos(a) + y * sin(a)) * (r * (1 + 0.115 * rib + 0.028 * fine))
      let lace = smooth(rib, 0.72, 1) * (0.55 + 0.45 * smooth(fine, -0.6, 0.5))
      let boil = smooth(v, 0.80, 1) * (0.55 + 0.45 * fine)
      return .init(p: p, tint: 0.42 + 0.26 * rib, foam: min(1, max(lace, boil)), alpha: 0.97)
    }
    // Muzzle blast: a ring of shot flung wide from the mouth of the barrel.
    let mouth = breech + z * 0.62
    for i in 0..<18 {
      let k = Float(i)
      let life = 9 + 4 * abs(sin(k * 1.7))
      let u = m.fire / life
      guard u < 1 else { continue }
      let a = k * 2.39996
      let ray = x * cos(a) + y * sin(a)
      let push = 0.75 + 0.45 * abs(sin(k * 4.1))
      let out = 1 - (1 - u) * (1 - u)
      let v = ray * (push * 2 * (1 - u)) + z * 0.55 - up * (1.3 * u)
      let p = mouth + ray * (0.24 + push * out) + z * (0.55 * u) - up * (0.65 * u * u)
      water.bead(p, v, 0.052 * (1 - u * u), 1 + 1.3 * (1 - u), i % 2 == 0 ? 0.7 : 0.15)
    }
  }

  // The shell opens against the body: a scalloped bowl that races outward,
  // folds its rim back toward the gun and tears from the middle.
  private func crown(_ m: Cannon, _ mark: V, _ axis: V, _ water: inout CannonWater) {
    let t = m.strike
    guard t < 13 else { return }
    let up = V(0, 1, 0)
    let (x, y) = CannonWater.frame(axis)
    let u0 = t / 17
    let grow = 1 - powf(1 - u0, 3)
    let tear = 0.6 * smooth(t, 6, 13)
    let fade = 1 - smooth(t, 7, 13)
    let size = 0.26 + 0.92 * grow
    func teeth(_ a: Float) -> Float {
      let c = 0.5 + 0.5 * cos(12 * a + 0.9 * sin(3 * a + 1))
      return c * (0.72 + 0.28 * sin(5 * a + 2))
    }
    func skin(_ a: Float, _ s: Float) -> V {
      let ray = x * cos(a) + y * sin(a)
      let lobe = teeth(a)
      let r = size * s * (0.80 + 0.34 * lobe * s * s)
      let cup = -0.62 * grow * s * s + 0.30 * grow * s * s * s * s * (0.6 + lobe)
      let low = 1 + 0.42 * min(0, ray.y)
      var p = mark + ray * (r * low) + axis * (cup * size + 0.03)
      p -= up * (0.42 * u0 * u0 * s)
      p.y = max(p.y, 0.05 + 0.02 * s)
      return p
    }
    water.surface(96, 7, wrap: true, solid: false) { u, v in
      let a = 2 * Float.pi * u
      let inner = 0.92 * tear * (0.86 + 0.14 * sin(5 * a))
      let s = inner + (1 - inner) * v
      let lobe = teeth(a)
      let vein = smooth(cos(24 * a + 1.8 * sin(3 * a + 1) + 5 * s), 0.55, 1) * smooth(s, 0.2, 0.6)
      let rim = smooth(s, 0.78 - 0.10 * lobe, 1)
      let ragged = smooth(tear, 0, 0.3) * (1 - smooth(v, 0, 0.12))
      return .init(
        p: skin(a, s), tint: 0.35 + 0.5 * s, foam: min(1, max(rim, 0.55 * vein, 0.8 * ragged)),
        alpha: fade * (0.80 + 0.18 * rim))
    }
    // Fingers pull off the scallops and bead up at their tips.
    for i in 0..<12 {
      let a = (Float(i) + 0.02) * (2 * .pi / 12) - 0.075 * sin(Float(i) * 1.571 + 1)
      let root = skin(a, 0.94)
      let away = root - skin(a, 0.80)
      guard length_squared(away) > 1e-7 else { continue }
      let dir = normalize(away)
      let across = cross(dir, axis)
      guard length_squared(across) > 1e-5 else { continue }
      let len = (0.13 + 0.17 * abs(sin(Float(i) * 3.1))) * smooth(t, 1, 8)
      water.hose(normalize(across), sides: 6, steps: 5, alpha: fade) { f in
        (root + dir * (len * f) - up * (0.10 * f * f * u0), 0.044 * (1 - 0.72 * f) * fade, 0.95)
      }
      let drop = root + dir * (len + 0.05 + 0.24 * tear)
      if drop.y > 0.06 { water.bead(drop, dir, 0.047 * fade, 1.25, 0.8) }
    }
  }

  // What the body cannot stop goes around it. Five streams part at the chest
  // and hammer on down the lane behind the target.
  private func flanks(
    _ m: Cannon, _ mark: V, _ axis: V, _ left: V, _ water: inout CannonWater
  ) {
    let t = m.strike
    guard t < 19 else { return }
    let up = V(0, 1, 0)
    let run = smooth(t, 0, 8)
    let tail = smooth(t, 5, 15)
    guard tail < 0.99 else { return }
    for i in 0..<5 {
      let a = Float(i) * (.pi / 4) + 0.02
      let ray = left * cos(a) + up * (0.85 * sin(a))
      let across = normalize(cross(axis, ray))
      let far = 1.45 + 0.25 * sin(Float(i) * 2.3)
      water.hose(across, sides: 7, steps: 12, alpha: 0.95) { f in
        let s = tail + (run - tail) * f
        let wide = 0.66 * smooth(s, 0, 0.42) + 0.30 * s
        var p = mark + ray * wide + axis * (far * s * (0.35 + 0.65 * s))
        p -= up * ((0.30 + 0.75 * sin(a)) * s * s * s)
        p.y = max(p.y, 0.09)
        let r = 0.125 * sqrt(max(0, sin(.pi * min(1, 0.03 + 0.95 * f)))) * (1 + 0.2 * sin(14 * s - t))
        return (p, r, min(1, 0.12 + 0.80 * smooth(f, 0.45, 1)))
      }
    }
  }

  // Second beat. A ring of columns breaks the turf around the target, carries
  // it up and folds outward at the top before gravity takes the water back.
  private func geyser(
    _ m: Cannon, _ vent: V, _ axis: V, _ left: V, _ water: inout CannonWater
  ) {
    let t = m.strike - Cannon.eruption + 1
    guard t > 0, t < 25 else { return }
    let up = V(0, 1, 0)
    let climb = 1 - powf(1 - min(1, t / 9), 2)
    let fall = smooth(t, 11, 24)
    let mound = m.arc(t, 0, 22)
    water.pool(
      vent, axis, V2(1.35, 1.35), crest: 0.20 * (1 - t / 25), at: min(0.95, 0.15 + 0.045 * t),
      phase: t * 0.2, smooth(t, 0, 3) * (1 - smooth(t, 18, 25)))
    for i in 0..<9 {
      let k = Float(i)
      let a = k * (2 * .pi / 9) + 0.25
      let ray = axis * cos(a) + left * sin(a)
      let across = cross(up, ray)
      let late = 0.12 * abs(sin(k * 2.1))
      let power = max(0, climb - late) / (1 - late)
      let tall = (1.30 + 0.60 * abs(sin(k * 1.9 + 0.4))) * power
      let out: Float = 0.62 + 0.05 * sin(k * 4)
      let top = 1 - 0.55 * fall
      let fade = 1 - smooth(t, 16, 23)
      func path(_ s: Float) -> V {
        let bend = s * s * (0.24 + 0.24 * climb + 0.16 * fall)
        let hook = smooth(s, 0.72, 1) * (0.13 + 0.30 * fall)
        let y = tall * (s * (1.55 - 0.55 * s) - hook) * top
        let curl = across * (0.12 * sin(4 * s + k + t * 0.16) * s)
        return vent + ray * (out + bend) + curl + up * (0.03 + max(0, y))
      }
      // The foot drains last, so the severed crest is what falls.
      let cut = 0.80 * fall * fall
      water.hose(across, sides: 7, steps: 12, alpha: 0.95 * fade) { f in
        let s = 0.02 + cut + (0.98 - cut) * f
        let throb = 1 + 0.13 * sin(17 * s - t * 1.1 + k)
        let r = (0.125 - 0.092 * s) * throb * sqrt(max(0, 1 - powf(f, 9))) * smooth(t, 0, 3)
        let white = max(smooth(s, 0.45, 0.95), 0.75 * smooth(throb, 1.06, 1.13))
        return (path(s), r * (1 - 0.5 * fall), white)
      }
      // Each crest breaks into three drops that overshoot the curl.
      for j in 0..<3 {
        let q = Float(j)
        let tip = path(1)
        let p = tip + ray * (0.06 + 0.10 * q) + up * (0.12 - 0.07 * q * q * (0.5 + fall))
          + across * (0.07 * (q - 1))
        water.bead(p, ray + up * (0.8 - 2 * fall), (0.052 - 0.009 * q) * power * fade, 1.2, 0.75)
      }
    }
    // Between the columns the water stands up as one fluted wall. It climbs
    // highest at each column and opens like a bell.
    let wall = smooth(climb, 0, 0.8) * (1 - smooth(t, 9, 19))
    if wall > 0.02 {
      water.surface(81, 7, wrap: true, solid: false) { u, s in
        let a = 2 * Float.pi * u
        let flute = 0.5 + 0.5 * cos(9 * (a - 0.25))
        let tall = (0.52 + 0.42 * flute + 0.08 * sin(4 * a + t * 0.2)) * wall
        let r = 0.58 + 0.05 * flute + s * s * (0.16 + 0.20 * climb) + 0.02 * sin(22 * a + 6 * s)
        let streak = smooth(sin(27 * a + 2 * sin(9 * s - t * 0.9)), 0.4, 1) * s
        let lip = smooth(s, 0.74, 1)
        return .init(
          p: vent + (axis * cos(a) + left * sin(a)) * r + up * (0.03 + tall * s * (1.4 - 0.4 * s)),
          tint: 0.35 + 0.45 * s, foam: min(1, max(lip, 0.55 * streak)),
          alpha: (0.62 + 0.30 * lip) * smooth(wall, 0, 0.5))
      }
    }
    if mound > 0.01 {
      water.surface(28, 8, wrap: true, solid: true) { u, v in
        let a = -2 * Float.pi * u
        let r = 0.62 * (1 - v)
        let lump = 1 + 0.10 * sin(5 * a + t * 0.4)
        let y = 0.50 * mound * smooth(v, 0, 0.9)
        return .init(
          p: vent + (axis * cos(a) + left * sin(a)) * (r * lump) + up * (0.03 + y), tint: 0.4,
          foam: 0.5 + 0.4 * sin(6 * a + 9 * v - t * 0.5), alpha: 0.9 * smooth(mound, 0, 0.3))
      }
    }
  }

  // Everything thrown up has to come down: two staggered showers, rings on
  // the turf and a sheet of standing water that takes its time to sink.
  private func aftermath(
    _ m: Cannon, _ mark: V, _ vent: V, _ base: V, _ axis: V, _ water: inout CannonWater
  ) {
    let t = m.strike
    let room = (m.knockout ? 40 : 37 - m.arrival) - 6
    water.shower(
      mark + V(0, 0.15, 0), axis, t, count: 26, reach: 1.7, drift: 0.35, life: min(21, room),
      size: 0.048, seed: 0, floor: vent.y)
    let high = t - Cannon.eruption - 3
    water.shower(
      vent + V(0, 1.45, 0), axis, high, count: 30, reach: 1.45, drift: 0.1,
      life: min(20, room - Cannon.eruption - 4), size: 0.046, seed: 40, floor: vent.y)
    if m.knockout {
      for i in 0..<3 {
        water.shower(
          vent + V(0, 1.9, 0), axis, t - 15 - 8 * Float(i), count: 15, reach: 1.7, drift: 0,
          life: 21, size: 0.04, seed: 80 + 19 * Float(i), floor: vent.y)
      }
    }
    let sink = m.knockout ? 1 - smooth(m.hit, 58, 86) : 1 - smooth(m.hit, 27, 36.8)
    let front = min(1.2, 0.2 + 0.05 * t)
    water.pool(
      vent, axis, V2(1.25, 1.4), crest: 0.07 * (1 - smooth(t, 8, 26)), at: front, phase: t * 0.12,
      smooth(t, 3, 12) * sink)
  }

  // Thin additive light: pressure lines coiling into the shell while it is
  // held, and streaks torn along the outside of the column.
  private mutating func glints(_ m: Cannon, _ breech: V, _ mark: V, _ axis: V, _ view: V) {
    let (x, y) = CannonWater.frame(axis)
    let hue = C(0.18, 0.72, 1, 1)
    let held = m.press * m.live
    if held > 0.02 {
      for i in 0..<5 {
        let k = Float(i)
        let cycle = (m.time * 0.031 + k * 0.2).truncatingRemainder(dividingBy: 1)
        var points = [V]()
        var widths = [V]()
        for j in 0...12 {
          let s = min(1, max(0, cycle * 1.35 - 0.35 * (1 - Float(j) / 12)))
          let a = k * 2.51 + 4.2 * s
          let ray = x * cos(a) + y * sin(a)
          points.append(breech + axis * (1.02 * (1 - s) + 0.05) + ray * (0.50 - 0.19 * s))
          widths.append(ray * 0.016)
        }
        strip(points, widths, hue * C(1, 1, 1, held * sin(.pi * cycle)), 1)
      }
    }
    guard m.fire > 0, m.fire < 13 else { return }
    let span = mark - breech
    for i in 0..<12 {
      let k = Float(i)
      let cycle = (m.fire * 0.21 + k * 0.382).truncatingRemainder(dividingBy: 1)
      let a = k * 2.39996
      let ray = x * cos(a) + y * sin(a)
      let lead = min(1, m.fire / Cannon.flight)
      let head = breech + span * (cycle * lead) + ray * (0.33 + 0.05 * sin(k * 5))
      let edge = cross(axis, view)
      guard length_squared(edge) > 1e-5 else { continue }
      let w = normalize(edge) * 0.014
      strip(
        [head - axis * 0.42, head], [w, w],
        hue * C(1, 1, 1, sin(.pi * cycle) * (1 - smooth(m.fire, 8, 13))), 2)
    }
  }
}
