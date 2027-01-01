import simd

// The announcement stops on the HP write. Carry the last part of the
// plunge or breaker on display ticks, starting at exactly the held frame.
private struct Flood {
  let spout: Bool
  let side, age, hit: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "water spout": spout = true
    case "muddy water": spout = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && hit >= 0
  }

  var time: Float { age + max(0, hit) }
  var hold: Float { 1 - smooth(age, 222, 263) }
  var ready: Float { smooth(age, 43, spout ? 116 : 129) * hold }
  var strike: Float { (spout ? 5 : 4) + (4 * (1 - ready)).rounded() }
  var crash: Float { hit - strike }

  // Local +Z faces the other fighter. Position stores lateral and forward
  // travel so the same sample can drive both the stage and detached water.
  func caster() -> Pose {
    let cue = MoveTimeline(age: age, hit: hit)
    let live = hold * (1 - smooth(hit, 0, 15))
    let planted = hold * (1 - smooth(hit, 10, 29))
    let drive = cue.envelope(.hit, 0, strike, strike + 1, 16)
    let catchFoot = cue.envelope(.hit, 23, 28, 29, 36)
    var p = Pose(position: .zero, yaw: 0)
    if spout {
      // Draw a breath, arch the back at 44, then take the weight of the
      // column. The belly stays down until the last water is clear.
      let fill = cue.envelope(.announce, 3, 30, 33, 44) * live
      let arch = cue.envelope(.announce, 31, 44, 45, 57) * live
      let press = cue.envelope(.announce, 44, 56, 59, 77) * live
      let sustain = smooth(age, 54, 78) * live
      let pump = sustain * sin(0.18 * (time - 70))
      let skid = smooth(age, 42, 69) * planted
      let rise = cue.envelope(.hit, 8, 17, 18, 28)
      p.position.y = -0.11 * fill - 0.565 * skid - 0.063 * press + 0.087 * drive
      p.yaw = -0.12 * fill + 0.092 * arch + 0.033 * pump - 0.094 * rise
      p.tilt = 0.065 * fill - 0.173 * arch + 0.063 * press - 0.038 * sustain
      p.tilt += 0.016 * pump + 0.091 * drive - 0.112 * rise + 0.04 * catchFoot
      p.action.x = 0.225 * fill + 0.278 * press + 0.198 * sustain + 0.023 * pump
      p.action.x += 0.137 * drive + 0.106 * catchFoot
      p.action.y = 0.73 * arch + 0.37 * rise
      p.action.z = 0.044 * fill - 0.053 * arch + 0.023 * pump - 0.048 * drive
      p.flash = 0.17 * arch + 0.09 * drive
      // Support the long ventral contact patch on a forward rock. The
      // taper at the tail allows a much deeper backswing.
      let lean = sin(p.tilt)
      let keel = max(1.25 * lean, -0.54 * lean) + 0.19 * abs(p.action.z)
      p.lift = keel * (1 + 0.31 * p.action.x) + 0.083 * arch + 0.094 * rise
    } else {
      // Plough with one forefoot, wrench the other across the lane and
      // let the hips trail the shovel. The first and second banks of silt
      // leave these footprints at different times.
      let coil = cue.envelope(.announce, 4, 30, 34, 53) * live
      let dig = cue.envelope(.announce, 20, 39, 41, 56) * live
      let throwUp = cue.envelope(.announce, 40, 56, 60, 78) * live
      let plant = cue.envelope(.announce, 61, 73, 75, 91) * live
      let push = smooth(age, 72, 96) * live
      let rock = push * sin((time - 90) * 0.128)
      let step = cue.envelope(.hit, 12, 20, 20, 28)
      p.position.x = -0.114 * coil + 0.129 * throwUp + 0.048 * push - 0.063 * step
      p.position.y = -0.213 * coil + 0.129 * smooth(age, 37, 67) * planted + 0.116 * drive
      p.yaw = -0.51 * coil + 0.44 * throwUp + 0.12 * push + 0.042 * rock - 0.24 * drive
      p.tilt = 0.21 * dig - 0.18 * throwUp + 0.16 * plant + 0.073 * push
      p.tilt += 0.152 * drive - 0.103 * step + 0.08 * catchFoot
      p.action.x = 0.14 * coil + 0.149 * dig + 0.20 * plant + 0.092 * push
      p.action.x += 0.017 * rock + 0.146 * drive + 0.105 * catchFoot
      p.action.y = 0.64 * throwUp + 0.39 * drive
      p.action.z = 0.091 * coil - 0.102 * throwUp - 0.032 * push + 0.061 * drive
      let roll = abs(sin(p.action.z)) * cos(p.tilt)
      let foot = max(0.17 * sin(p.tilt) + 0.21 * roll, 0.98 * roll - 0.15 * sin(p.tilt))
      p.lift = foot * (1 + 0.31 * p.action.x) + 0.095 * throwUp + 0.098 * step
    }
    return p
  }

  func receiver(_ h: Float) -> Pose {
    let t = h - strike
    let cue = MoveTimeline(age: age, hit: t)
    let brace = ready * (1 - smooth(t, 0, 4))
    let home = knockout ? 0 : smooth(h, 24, 35)
    let step = 4 * home * (1 - home)
    let heel = knockout ? 0 : smooth(h, 32, 35) * (1 - smooth(h, 35, 37))
    var p = Pose(position: .zero, yaw: 0)
    if spout {
      // Look up into the downpour. Pin both shoulders before the legs
      // spring free. The lower sheet hits the turf during the rebound.
      let crush = cue.envelope(.hit, 0, 2, 4, 8)
      let u = min(1, max(0, (t - 4) / 11))
      let leap = 4 * u * (1 - u)
      let land = cue.envelope(.hit, 12, 15, 16, 21)
      p.position.y = -(0.066 * smooth(t, 0, 4) + 0.327 * u * (2 - u)) * (1 - home)
      p.position.x = 0.079 * leap
      p.tilt = -0.113 * brace + 0.171 * crush - 0.248 * leap + 0.144 * land
      p.yaw = -0.075 * brace + 0.24 * leap - 0.093 * land
      p.action.x = 0.048 * brace + 0.34 * crush + 0.229 * land
      p.action.z = -0.063 * crush + 0.18 * leap
      p.lift = 0.33 * leap
      p.flash = 0.49 * crush
    } else {
      // The lip clips a knee. Turn broadside into the second, deeper
      // push, dragging a heel until the trailing edge sweeps it free.
      let clip = cue.envelope(.hit, 0, 2, 3, 7)
      let roll = cue.envelope(.hit, 3, 8, 9, 16)
      let u = min(1, max(0, (t - 3) / 14))
      let drag = u * (2 - u)
      let plant = cue.envelope(.hit, 12, 16, 16, 21)
      p.position.y = -(0.102 * smooth(t, 0, 4) + 0.54 * drag) * (1 - home)
      p.position.x = 0.148 * drag * (1 - home) - 0.057 * clip
      p.yaw = -0.136 * clip + 0.47 * roll + 0.14 * plant
      p.tilt = 0.08 * brace + 0.14 * clip - 0.31 * roll + 0.12 * plant
      p.action.x = 0.105 * brace + 0.187 * clip + 0.076 * roll + 0.22 * plant
      p.action.z = 0.077 * clip - 0.226 * roll + 0.096 * plant
      p.lift = 0.109 * roll
      p.flash = 0.32 * clip + 0.13 * roll
    }
    p.tilt += 0.072 * heel - 0.076 * step
    p.lift += 0.111 * step
    p.action.x += 0.13 * heel
    if knockout {
      let fold = smooth(h, 24, 32) * (1 - smooth(h, 42, 56))
      p.action.x += 0.18 * fold
      p.tilt += 0.12 * fold
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    let support = max(0.47 * sin(p.tilt), -0.36 * sin(p.tilt)) + 0.21 * abs(p.action.z)
    p.lift += support * (1 + 0.31 * p.action.x)
    return p
  }
}

extension BattleBeat {
  func poseFlood(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Flood(self) else { return false }
    guard casting || !missed else { return true }
    let pose = casting ? f.caster() : f.receiver(f.hit)
    p.position += forward * pose.position.y + V2(forward.y, -forward.x) * pose.position.x
    p.lift += pose.lift
    p.tilt += pose.tilt
    p.yaw += pose.yaw
    p.action += pose.action
    p.flash += pose.flash
    p.scale *= pose.scale
    return true
  }
}

// Ink tests the field depth but doesn't write it. Order the folds of the
// breaker, droplets and the far side of each glass column together. A small
// curvature term accounts for the width of the lane in the battle lens.
struct FloodSurface {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex

  let view, center: V
  private var points = [Vertex]()
  private var faces = [(depth: Float, a: Int, b: Int, c: Int)]()

  init(_ view: V, _ center: V) {
    self.view = view
    self.center = center
  }

  private mutating func triangle(_ a: Int, _ b: Int, _ c: Int, _ opaque: Bool) {
    let p = points[a].position
    let q = points[b].position
    let r = points[c].position
    let n = cross(q - p, r - p)
    guard length_squared(n) > 1e-16 else { return }
    let d = (p + q + r) / 3 - center
    if opaque && dot(n, view - 0.194 * d) >= 0 { return }
    faces.append((dot(d, view) - 0.097 * dot(d, d), a, b, c))
  }

  mutating func grid(
    _ rows: Int, _ cols: Int, thinLip: ClosedRange<Int>? = nil, _ sample: (Int, Int) -> Vertex
  ) {
    for i in 0...rows {
      for j in 0...cols {
        let n = points.count
        points.append(sample(i, j))
        if i > 0 && j > 0 {
          // For the opaque breaker only the thin overhang can be seen
          // from both sides. Glass and open sheets keep both surfaces.
          let opaque = thinLip.map { !$0.contains(j) } ?? false
          triangle(n - cols - 2, n - 1, n, opaque)
          triangle(n, n - cols - 1, n - cols - 2, opaque)
        }
      }
    }
  }

  mutating func draw(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(points[f.a])
      ink.vertices.append(points[f.b])
      ink.vertices.append(points[f.c])
    }
  }

  // Sky reflection, a dark inner waist and the light refracted into the
  // lower rim. Keep the mud opaque with just a thin wet glint.
  struct Light {
    let eye, halfSun: V
    init(_ view: V) {
      eye = view
      halfSun = normalize(view + V(0.387, 0.816, -0.43))
    }

    func water(_ n: V, _ foam: Float, _ power: Float) -> C {
      let rim = 1 - smooth(abs(dot(n, eye)), 0.02, 0.51)
      let sky = smooth(n.y, 0.08, 0.82)
      let shine = smooth(dot(n, halfSun), 0.927, 0.995)
      let deep = V(0.003, 0.044, 0.43) + V(0.02, 0.36, 0.48) * sky
      let caustic = V(0.047, 0.50, 0.52) * max(rim, -n.y)
      let light = V(0.94, 0.96, 1) * max(shine, foam)
      let alpha = 0.60 + 0.38 * max(foam, rim, shine)
      return C(simd_min(deep + caustic + light, V(repeating: 1)), power * alpha)
    }

    func silt(_ n: V, _ clay: Float, _ foam: Float, _ power: Float) -> C {
      let sun = smooth(dot(n, V(0.39, 0.82, -0.43)), -0.57, 1)
      let shine = smooth(dot(n, halfSun), 0.94, 0.998)
      let earth = V(0.061, 0.017, 0.012) + V(0.49, 0.187, 0.039) * clay
      let wet = earth * (0.59 + 0.65 * sun) + V(0.053, 0.091, 0.126) * max(n.y, 0)
      let froth = V(1, 0.86, 0.56) * foam + V(0.59, 0.78, 0.81) * shine
      return C(simd_min(wet + froth, V(repeating: 1)), power)
    }
  }

  // Stretch along the velocity, then pancake along the turf normal at
  // touchdown. Use the same volume for the clod and its fluted footprint.
  mutating func bead(
    _ p: V, _ pole: V, _ r: Float, _ aspect: Float, _ power: Float,
    mud: Bool = false, foam: Float = 0
  ) {
    guard power > 0.002, r > 0.002 else { return }
    let up = V(0, 1, 0)
    let z = length_squared(pole) > 1e-8 ? normalize(pole) : up
    let x = normalize(cross(abs(z.y) > 0.91 ? V(1, 0, 0) : up, z))
    let y = cross(z, x)
    let light = Light(view)
    let sides = r > 0.064 ? 9 : 6
    let rows = r > 0.064 ? 5 : 3
    grid(rows, sides) { i, j in
      let a = Float(j % sides) * (2 * .pi / Float(sides))
      let b = Float(i) * (.pi / Float(rows))
      let v = -cos(b)
      let radial = (x * cos(a) + y * sin(a)) * (i == rows ? 0 : sin(b))
      let n = normalize(radial + z * (v / aspect))
      let fluting = mud ? 0.12 * cos(4 * a) + 0.063 * sin(3 * a) : -0.156 * v
      let point = radial * (1 + fluting) + z * (v * aspect)
      let color =
        mud
        ? light.silt(n, 0.32 + 0.21 * sin(3 * a) * sin(b), foam, power)
        : light.water(n, foam, power)
      return Vertex(position: p + point * r, color: color)
    }
  }
}

extension BattleInk {
  mutating func drawFlood(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Flood(beat) else { return false }
    guard !beat.missed, f.hit < 37, f.hold > 0 || f.hit > 0 else { return true }
    let up = V(0, 1, 0)
    let across = cross(up, axis)
    let cast = f.caster()
    let base = root - up * cast.lift - axis * cast.position.y - across * cast.position.x

    // BattleInk passes the tilted .52 pivot. Undo only the travel since
    // first contact so all ejected water lands independently of recovery.
    func pivot(_ h: Float) -> V {
      let p = f.receiver(h)
      let yaw = (f.side > 0 ? -0.927 : 2.215) + p.yaw
      let pitch = V(sin(yaw) * sin(p.tilt), cos(p.tilt), cos(yaw) * sin(p.tilt))
      return up * p.lift - axis * p.position.y - across * p.position.x + pitch * (0.52 * p.scale)
    }
    let chest = f.crash > 0 ? target + (pivot(f.strike) - pivot(f.hit)) : target
    let face = chest - axis * (f.side > 0 ? 0.53 : 0.30)
    let mark = f.spout ? face + up * 0.392 + axis * 0.13 : face
    let tint = f.spout ? C(0.038, 0.58, 1, 1) : C(0.69, 0.30, 0.075, 1)
    if f.crash >= 0 {
      let impulse = f.spout ? normalize(axis * 0.36 - up) : normalize(axis + up * 0.29)
      illuminate(
        Impact(
          source: C(mark, f.crash + 1), impulse: C(impulse, f.spout ? 1.14 : 0.94),
          tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    var water = FloodSurface(view, mark)
    if f.spout {
      // The dorsal jet starts inside the compressed bind, centered
      // between the flippers. Field.metal banks before pitch and yaw.
      let bank = simd_quatf(angle: cast.action.z, axis: V(0, 0, 1))
      let pitch = simd_quatf(angle: cast.tilt, axis: V(1, 0, 0))
      let yaw = simd_quatf(angle: (f.side > 0 ? 2.215 : -0.927) + cast.yaw, axis: up)
      let back = V(0, 0.76 * (1 - cast.action.x), 0.24 * (1 + 0.31 * cast.action.x))
      let vent = root + (yaw * pitch * bank).act(back)
      waterSpout(f, base, vent, mark, axis, across, &water)
    } else {
      muddyWater(f, base, face, axis, across, &water)
    }
    water.draw(&self)
    return true
  }
}

private struct Spout {
  typealias V = BattleInk.V
  let start, end, across: V
  let wing, time, peak: Float

  static func head(_ age: Float, lag: Float) -> Float {
    let t = age - lag
    return 0.48 * smooth(t, 43, 73) + 0.29 * smooth(t, 66, 116)
  }

  // A near-vertical throat, a wide fork at the apex, then a steep plunge.
  // The head can stop at the lip while the flutes travel through it.
  func point(_ u: Float) -> V {
    let run = smooth(u, 0.075, 0.986)
    let flare = smooth(u, 0.08, 0.54)
    let fall = max(0, (u - 0.75) * 4)
    let climb = max(0, 1 - u / 0.41)
    let roll = 0.051 * sin(11 * u - 0.181 * time + wing)
    let spread = wing * (0.77 - 0.406 * fall) + roll * (1 - fall)
    var p = start + (end - start) * run + across * (flare * spread)
    let crest = peak - abs(wing) * 0.148 + roll * 0.61
    let top = crest + (1.57 - crest + 0.085 * wing) * smooth(u, 0.37, 0.86)
    p.y = top + (start.y - top) * (climb * climb) + (end.y - top) * (fall * fall)
    return p
  }
}

extension BattleInk {
  private mutating func waterSpout(
    _ f: Flood, _ base: V, _ vent: V, _ mark: V, _ axis: V, _ across: V,
    _ water: inout FloodSurface
  ) {
    let a = f.age
    let h = f.hit
    let t = f.time
    let down = f.crash
    let up = V(0, 1, 0)
    let draw = smooth(a, 4, 31) * (1 - smooth(a, 40, 62)) * (1 - smooth(h, 0, 6))
    let rush = min(1, max(0, h / f.strike))
    let thrust = smooth(a, 43, 59) * f.hold
    let volume = thrust + (1 - thrust) * smooth(rush, 0, 0.47)
    let rain = smooth(a, 86, 115) * f.hold * (1 - smooth(h, 0, 15))
    let spray = smooth(down, 0, 6) * (1 - smooth(down, 9, 23))
    let foot = V(mark.x, 0.118, mark.z)
    let radius = smooth(down, 1, 19)
    let mist = rain * (1 - smooth(down, 0, 4))
    let wash = foot + axis * (0.17 + 0.59 * radius - 0.53 * mist)
    let fan = across * (0.18 + 0.93 * radius + 0.77 * mist)
    let pressure = (0.24 * draw + 0.53 * volume) * (1 - smooth(h, 0, 6))
    let force = 0.74 * spray + 0.137 * mist
    bend(axis, C(base + axis * 0.12, pressure), C(wash + fan, force), C(wash - fan, force))

    if draw > 0 {
      // Six converging wakes turn inside out around the flanks. Each
      // pulls a rounded bead up the side just before the back uncoils.
      for i in 0..<6 {
        let k = Float(i)
        let u = min(1, max(0, (a - 4 - 2.4 * k) / 40))
        guard u > 0 && u < 1 else { continue }
        let power = min(1, 1.8 * sin(.pi * u)) * (1 - smooth(h, 0, 6))
        func ripple(_ v: Float) -> (p: V, dir: V) {
          let b = 1.0472 * k + 2.1 * v + 1.9 * v * v
          let out = across * sin(b) + axis * cos(b)
          let turn = smooth(v, 0.49, 1)
          let p = base + out * (1.52 - 0.58 * v) + up * (0.062 + 0.17 * v)
          return (p + (vent - p) * turn + up * (0.53 * sin(.pi * turn)), out)
        }
        water.grid(13, 3) { j, m in
          let s = Float(j) / 13
          let q = ripple(u * (0.53 + 0.47 * s))
          let w = (0.028 + 0.084 * s) * power
          let ridge: Float = m == 2 ? 1 : 0
          let edge = q.dir * ((Float(m) - 1.5) * w) + up * (ridge * 0.68 * w)
          let c = m == 2 ? V(0.64, 1, 1) : V(0.004, 0.34, 0.84)
          return Vertex(position: q.p + edge, color: C(c, power * s * (m == 0 ? 0 : 0.91)))
        }
        let tip = ripple(u)
        water.bead(tip.p, cross(tip.dir, up), 0.082 * power, 1.48, power)
      }
    }

    let peak = 1.94 + 0.068 * f.side - 0.097 * smooth(a, 59, 99)
    if volume > 0 && down < 11 {
      for i in 0..<3 {
        let k = Float(i)
        let wing: Float = i == 0 ? 0 : i == 1 ? -1 : 1
        let head = Spout.head(a, lag: k * 6)
        let drop = min(1, max(0, h / (f.strike + k * 1.7)))
        let front = head + (1 - head) * (drop * (0.38 + 0.62 * drop))
        let tail = smooth(h, k * 1.3, f.strike + 7 + k * 1.6)
        let path = Spout(start: vent, end: mark, across: across, wing: wing, time: t, peak: peak)
        let width: Float = i == 0 ? 0.183 : 0.094
        let r = width * volume * smooth(front - tail, 0, 0.165)
        guard r > 0.001 else { continue }
        spoutFlutes(path, tail, front, r, volume, &water)
      }
    }

    // Trace a drop back to the outside fall at emission. By this point
    // the caster has settled .565 behind the mark with the vent .24 ahead.
    if rain > 0 {
      for i in 0..<24 {
        let k = Float(i)
        let s: Float = i.isMultiple(of: 2) ? 1 : -1
        let life = 18 + 7 * abs(sin(k * 2.1))
        let u = (t / life + 0.618 * k).truncatingRemainder(dividingBy: 1)
        let launch = t - life * u
        guard launch > 84 && launch <= a else { continue }
        let path = Spout(
          start: base - axis * 0.325, end: mark, across: across, wing: s,
          time: launch, peak: peak)
        let lip = Spout.head(launch, lag: s > 0 ? 12 : 6)
        let start = path.point(lip * (0.931 + 0.063 * cos(3.1 * k)))
        let drift = axis * (0.23 + 0.51 * sin(4.37 * k)) + across * (s * (0.29 + 0.23 * cos(k)))
        let fall = start.y + 0.28
        let p = start + drift * u + up * (u * (0.36 - fall * u))
        let speed = drift + up * (0.36 - 2 * fall * u)
        let r = (0.026 + 0.009 * sin(7 * k)) * smooth(u, 0, 0.17) * (1 - smooth(u, 0.89, 1))
        water.bead(p, speed, r * rain, 1.38 + 2.65 * u, rain)
      }
    }
    if down >= 0 {
      spoutCrown(mark, axis, across, down, &water)
      floodSpray(mark, axis, across, down, mud: false, &water)
    }
  }

  private func spoutFlutes(
    _ path: Spout, _ tail: Float, _ front: Float, _ width: Float,
    _ power: Float, _ water: inout FloodSurface
  ) {
    let light = FloodSurface.Light(water.view)
    let rows = path.wing == 0 ? 44 : 33
    let cols = path.wing == 0 ? 14 : 9
    var p = V.zero
    var x = V.zero
    var y = V.zero
    var r: Float = 0
    water.grid(rows, cols) { i, j in
      let f = Float(i) / Float(rows)
      let u = tail + (front - tail) * f
      let phase = 24 * u - 0.35 * path.time + 2.1 * path.wing
      if j == 0 {
        p = path.point(u)
        let tangent = normalize(path.point(u + 0.002) - path.point(u - 0.002))
        y = normalize(cross(tangent, path.across))
        x = cross(y, tangent)
        // The coherent throat fans out into a train of heavy lobes.
        // Break the two thin outer streams completely between lobes.
        let flare = smooth(u, 0.16, 0.43)
        let pinch = smooth(cos(phase), -0.96, 0.68)
        let broken = path.wing == 0 ? 0.31 + 0.91 * pinch : 1.24 * pinch
        let lip = 0.44 * smooth(f, 0.77, 0.945)
        let cap = sqrt(min(1, 19 * (1 - f), 14 * f))
        r = width * (0.82 * (1 - flare) + broken * flare + lip) * cap
      }
      let angle = Float(j % cols) * (2 * .pi / Float(cols)) + 0.18 * sin(phase)
      let groove = 3 * angle + 1.68 * u - path.time * 0.082
      let wave = cos(groove) + 0.44 * sin(5 * angle - phase)
      let n = x * cos(angle) + y * sin(angle)
      let swell = r * (1 + 0.194 * wave)
      let flake = smooth(wave, 0.46, 1.32) * (0.58 + 0.39 * cos(phase + 2 * angle))
      let froth = smooth(f, 0.83, 1) * (0.54 + 0.36 * sin(3 * angle + phase))
      var offset = n * swell
      offset.y *= 1 - 0.41 * smooth(u, 0.18, 0.36)
      return Vertex(position: p + offset, color: light.water(n, max(flake, froth), power))
    }

    // Throw pearls out of the grooves as the flow turns over the top.
    // They run ahead of the pinching necks and fall back into the jet.
    let up = V(0, 1, 0)
    for i in 0..<(path.wing == 0 ? 24 : 11) {
      let k = Float(i)
      let u = (path.time * 0.017 + k * 0.618 + 0.13 * path.wing).truncatingRemainder(dividingBy: 1)
      let fade = smooth(u, tail, tail + 0.09) * (1 - smooth(u, front, front + 0.054))
      guard fade > 0 else { continue }
      let a = 2.4 * k
      let out = path.across * cos(a) + up * (0.41 * sin(a) - 0.17)
      let center = path.point(u) + out * (width * (1.16 + 0.76 * abs(sin(k))))
      let v = path.point(u + 0.01) - path.point(u - 0.01)
      let r = width * (0.21 + 0.091 * cos(4.2 * k)) * fade
      water.bead(center, v, r, 1.19 + 0.85 * abs(sin(k)), power, foam: 0.38 + 0.37 * cos(k))
    }
  }

  // Strike down, turn along the grass, then lift a scalloped wall back
  // up around the hollow where the receiver has sprung out.
  private func spoutCrown(
    _ mark: V, _ axis: V, _ across: V, _ age: Float, _ water: inout FloodSurface
  ) {
    let up = V(0, 1, 0)
    let light = FloodSurface.Light(water.view)
    for lobe in 0..<8 {
      let k = Float(lobe)
      let u = (age - 0.39 * Float(lobe % 3)) / (18 + 2.7 * cos(4.3 * k))
      guard u > 0 && u < 1 else { continue }
      let slide = u * (2 - u)
      let drop = smooth(u, 0, 0.32)
      let rise = max(0, (u - 0.22) / 0.78)
      let peel = 4 * rise * (1 - rise)
      let power = smooth(u, 0, 0.13) * (1 - smooth(u, 0.64, 1))
      var lip = V.zero
      water.grid(8, 8) { i, j in
        let s = Float(i) * 0.125
        let x = Float(j - 4) * 0.25
        let a = k * 0.7854 + x * (0.394 - 0.24 * rise * s) + 0.32 * slide
        let out = across * sin(a) + axis * cos(a)
        let rib = sin(6 * x + 2 * s + k)
        let tip = (0.61 + 0.28 * cos(k * 2.4) + 0.115 * rib) * (1 - 0.7 * x * x)
        let reach = slide * (0.21 + 0.87 * s + 0.22 * sin(.pi * s) + 0.18 * tip)
        var p = mark + out * (reach + 0.085) + axis * (0.21 * slide)
        p.y += (0.068 - mark.y) * drop + (0.135 + 0.042 * rib) * drop * sin(.pi * s)
        p.y += tip * (peel * s * s + 0.12 * s) + 0.19 * (1 - drop) * (1 - s)
        if i == 8 && j == 4 { lip = p }
        let n = normalize(up + out * (1.68 - 3.7 * s) + cross(up, out) * (0.64 * rib))
        let foam = max(0.42 * smooth(rib, 0.6, 1), smooth(s, 0.74, 1) * (0.8 + 0.19 * rib))
        return Vertex(position: p, color: light.water(n, foam, power * smooth(s, 0, 0.24)))
      }
      let out = across * sin(k * 0.7854) + axis * cos(k * 0.7854)
      let tangent = out * 0.41 + up * (1 - 2 * rise)
      let bead = lip + (up * 0.117 + out * (0.21 * rise)) * peel
      water.bead(bead, tangent, 0.059 * peel, 1.68, power, foam: 0.66)
    }
  }
}

// A cross section from the shallow back up and over the lip, around the
// underside of the barrel and out onto the toe. Z is suspended sediment.
// The leading edge is x = 0, at the height of BattleInk's contact plane.
private struct MudBank {
  typealias V = BattleInk.V
  static let lip = 10
  static let profile: [V] = [
    V(-1.68, 0, 0.11), V(-1.40, 0.044, 0.28), V(-1.13, 0.097, 0.64),
    V(-0.94, 0.18, 0.22), V(-0.78, 0.37, 0.47), V(-0.65, 0.68, 0.66),
    V(-0.49, 0.91, 0.38), V(-0.32, 1, 0.79), V(-0.154, 0.96, 0.93),
    V(-0.044, 0.80, 0.82), V(0, 0.59, 0.66), V(-0.087, 0.63, 0.39),
    V(-0.19, 0.77, 0.18), V(-0.33, 0.76, 0.11), V(-0.443, 0.57, 0.08),
    V(-0.45, 0.35, 0.21), V(-0.32, 0.17, 0.39), V(-0.12, 0.09, 0.74),
    V(0, 0, 0.38),
  ]

  let front, axis, across: V
  let time, span, height, split, run, power: Float

  func point(_ x: Float, _ j: Int) -> V {
    let section = Self.profile[j]
    let edge = 1 - x * x
    let ridge = 1 - smooth(abs(x), 0.62, 1)
    let crest = smooth(section.y, 0.25, 0.89)
    // Keep the nose on the lane. Shoulders can slosh past one another
    // without carrying the leading contact vertex away from the hit.
    let shoulder = smooth(abs(x), 0, 0.19)
    let swirl = sin(10 * x - 0.14 * time + 4 * section.y) * shoulder
    let chop = 0.112 * swirl + 0.084 * sin(19 * x + 0.21 * time) * shoulder
    let flank = smooth(abs(x), 0, 0.52)
    let cleft = 1 - split * (1 - flank)
    let fold = 1 + (chop - 0.21 * x * x) * (1 - smooth(abs(section.x), 0.44, 1))
    let curl = section.y * ridge * fold * cleft
    let depth = section.x * (0.38 + 0.62 * run) * (0.69 + 0.31 * edge)
    let bow = x * x * (0.52 + 0.13 * split) + split * (1 - flank) * 0.52
    let turn = split * flank * (x >= 0 ? Float(1) : -1)
    let lateral = x * span + 0.39 * turn + 0.037 * crest * swirl * ridge
    let distance = depth - bow + crest * ridge * (chop * 0.65 + split * 0.21 * curl)
    var p = front + axis * distance + across * lateral
    p.y += height * curl
    return p
  }
}

extension BattleInk {
  private mutating func muddyWater(
    _ f: Flood, _ base: V, _ mark: V, _ axis: V, _ across: V, _ water: inout FloodSurface
  ) {
    let a = f.age
    let t = f.time
    let h = f.hit
    let age = f.crash
    let up = V(0, 1, 0)
    let foot = V(mark.x, 0.052, mark.z)
    let dig = smooth(a, 7, 36) * (1 - smooth(a, 51, 85)) * (1 - smooth(h, 0, 8))
    let chase = min(1, max(0, h / f.strike))
    let throwUp = smooth(a, 24, 64) * f.hold
    let full = throwUp + (1 - throwUp) * smooth(chase, 0, 0.48)
    let swing = 0.76 * smooth(a, 36, 85) + 0.24 * smooth(a, 80, 146)
    let run = swing + (1 - swing) * chase
    let split = smooth(age, 0, 8)
    let coast = min(1, max(0, age / 19))
    let surge = coast * (2 - coast)
    let power = full * (1 - smooth(age, 11, 22))
    let start = V(base.x, foot.y, base.z) + axis * 0.46 - across * (0.21 * dig)
    let path = start + (foot - start - axis * 0.445) * swing
    let lead = path + (foot - path) * (0.44 * chase + 0.56 * chase * chase)
    let front = lead + axis * (1.47 * surge)
    let width = 0.42 + 0.73 * run + 0.16 * surge
    let lift = (0.54 + 0.42 * run + 0.056 * sin(0.16 * t)) * full
    let meet = (mark.y - foot.y) / MudBank.profile[MudBank.lip].y
    let pressIn = smooth(chase, 0, 1) * (1 - smooth(age, 0, 5))
    let height = (lift + (meet - lift) * pressIn) * (1 - 0.96 * smooth(age, 2, 18))
    let bank = MudBank(
      front: front, axis: axis, across: across, time: t, span: width,
      height: height, split: split, run: run, power: power)
    let press = power * (0.32 + 0.58 * run)
    let sweep = across * (0.68 * width + 0.24 * split)
    let shoulder = front - axis * 0.30 + up * (0.25 * height)
    let core = front + up * (0.39 * height)
    let sides = 0.38 * dig + press * (0.34 + 0.53 * split)
    bend(
      axis, C(core, press * (1 - 0.92 * split)), C(shoulder + sweep, sides),
      C(shoulder - sweep, sides))

    // Two strokes in the turf. Pull the outside ends up into the wave,
    // leaving a dark groove with a raised amber edge on the leading side.
    if dig > 0 {
      for sign: Float in [-1, 1] {
        let load = smooth(a, 8 + 6 * sign, 40 + 6 * sign)
        let shovel = smooth(a, 35 + 5 * sign, 63 + 5 * sign)
        water.grid(21, 4) { i, j in
          let s = Float(i) / 21
          let edge = Float(j - 2) * 0.5
          let u = load * s
          let v = u * (1 - shovel) + shovel
          let arc = 2.51 * v - 1.33
          let out = across * (sign * cos(arc)) + axis * sin(arc)
          let taper = sin(.pi * s) * dig
          let r = 0.82 + 0.24 * cos(arc) + 0.16 * edge * taper
          var p = base + out * r + axis * (0.18 + 0.35 * shovel)
          let tooth = 0.068 + 0.069 * sin(21 * u - 0.31 * t)
          let ridge = j == 3 ? 0.107 + tooth : 0.019 * edge
          p.y += 0.045 + (ridge + 0.36 * shovel * u) * taper * u
          let clay = j == 3 ? V(0.72, 0.32, 0.079) : V(0.119, 0.039, 0.016)
          return Vertex(position: p, color: C(clay, max(0, min(1, 1.6 * taper))))
        }
      }
    }
    if power > 0.002 { churn(bank, &water) }
    if age >= 0 {
      floodSpray(mark, axis, across, age, mud: true, &water)
      mudSkid(f, mark, axis, across, &water)
    }
  }

  private func churn(_ b: MudBank, _ water: inout FloodSurface) {
    let light = FloodSurface.Light(water.view)
    let last = MudBank.profile.count - 1
    let up = V(0, 1, 0)
    water.grid(48, last, thinLip: MudBank.lip...(MudBank.lip + 1)) { i, j in
      let x = Float(i - 24) / 24
      let p = b.point(x, j)
      let along = b.point(x, min(last, j + 1)) - b.point(x, max(0, j - 1))
      let side = b.point(x + 0.014, j) - b.point(x - 0.014, j)
      let normal = cross(along, side)
      let n = length_squared(normal) > 1e-10 ? normalize(normal) : up
      let thread = cos(19 * x - 0.21 * b.time + 0.52 * Float(j))
      let eddy = sin(9 * x + 0.12 * b.time + 1.6 * thread)
      let cap: Float = (8...9).contains(j) ? 0.12 + 0.63 * smooth(thread, 0.2, 0.89) : 0
      let cream = j == 17 || j == 5 ? 0.29 * smooth(eddy, 0.2, 1) : cap
      let density = MudBank.profile[j].z + 0.12 * eddy
      let depth: Float = j == 0 || j == last ? 0 : j < 3 ? 0.83 : 0.99
      let lip = 1 - smooth(abs(x), 0.934, 1)
      let gap = 1 - b.split * (1 - smooth(abs(x), 0.04, 0.38))
      let c = light.silt(n, density, cream, depth * b.power * lip * gap)
      return Vertex(position: p, color: c)
    }

    // Oblique veins of pale sand climb the dark upstream face. Their
    // raised edges roll clear of the lip and pull back into the trough.
    for i in 0..<13 {
      let k = Float(i)
      let phase = (0.023 * b.time + 0.618 * k).truncatingRemainder(dividingBy: 1)
      let center = Float(i - 6) * 0.13
      let cleft = 1 - b.split * (1 - smooth(abs(center), 0.08, 0.43))
      let power = sin(.pi * phase) * cleft * b.power
      guard power > 0.002 else { continue }
      water.grid(12, 2) { row, col in
        let s = Float(row) / 12
        let edge = Float(col - 1)
        let v = 1 + 5.8 * phase + 4.38 * s
        let j = Int(v)
        let roll = 0.59 * v + 3 * k - 0.18 * b.time
        let weight = power * sin(.pi * s)
        let x = center + 0.072 * sin(roll) + 0.051 * edge * weight
        let from = b.point(x, j)
        let tangent = b.point(x, j + 1) - from
        let normal = cross(tangent, b.across)
        let n = length_squared(normal) > 1e-10 ? normalize(normal) : up
        let lift = weight * (col == 1 ? 0.089 : 0.029) * b.height
        let p = from + tangent * (v - Float(j)) + n * lift
        let foam = col == 1 ? 0.21 + 0.35 * smooth(v, 5, 9) : 0
        return Vertex(position: p, color: light.silt(n, 0.5 + 0.31 * edge, foam, weight))
      }
    }

    // Rope foam and heavier, tumbling clots entrained in the overturn.
    // Pass them down the actual cross section so they clear the barrel.
    for i in 0..<30 {
      let k = Float(i)
      let u = (b.time * (0.029 + 0.007 * sin(k)) + k * 0.618).truncatingRemainder(dividingBy: 1)
      let x = 0.87 * sin(2.4 * k) + 0.096 * (u - 0.5)
      let v = 4 + 6 * u
      let j = Int(v)
      let from = b.point(x, j)
      let tangent = b.point(x, j + 1) - from
      let arc = 4 * u * (1 - u)
      let size = (0.052 + 0.024 * sin(4 * k)) * arc * b.power
      let r = size * (1 - b.split * (1 - smooth(abs(x), 0.14, 0.49)))
      let hop = b.height * arc * (0.174 + 0.112 * cos(k))
      let p = from + tangent * (v - Float(j)) + up * hop + b.axis * (0.066 * u)
      let foam: Float = i.isMultiple(of: 3) ? 0.63 : 0.047
      water.bead(p, b.across + tangent * 4, r, 1.61, b.power, mud: true, foam: foam)
    }
  }

  // Sample the swept heel on its own clock. The return hop leaves the
  // two splayed furrows behind, even when the battle is drawn out of order.
  private func mudSkid(
    _ f: Flood, _ mark: V, _ axis: V, _ across: V, _ water: inout FloodSurface
  ) {
    let run = min(1, max(0, (f.crash - 3) / 14))
    let wet = smooth(f.crash, 3, 9) * (1 - smooth(f.hit, 23, 36))
    guard wet > 0 else { return }
    let center = V(mark.x, 0.055, mark.z) + axis * (f.side > 0 ? 0.53 : 0.30)
    for sign: Float in [-1, 1] {
      water.grid(15, 4) { i, j in
        let v = run * Float(i) / 15
        let p = f.receiver(f.strike + 3 + 14 * v)
        let yaw = p.yaw
        let out = across * cos(yaw) - axis * sin(yaw)
        let lip = j == 0 || j == 4
        let x = sign * 0.159 + Float(j - 2) * 0.048
        var heel = center - axis * p.position.y - across * p.position.x + out * x
        heel.y += lip ? 0.041 + 0.021 * sin(v * 31) : 0
        let c = lip ? V(0.63, 0.308, 0.104) : V(0.097, 0.028, 0.014)
        return Vertex(position: heel, color: C(c, wet * (1 - 0.35 * v)))
      }
    }
  }
}

extension BattleInk {
  // Solve the flight to a blade-tip crossing, including the height of
  // the launch. Silt sticks and spreads. Clean water kicks up a little
  // secondary corona at the same spot and drains between the blades.
  private func floodSpray(
    _ mark: V, _ axis: V, _ across: V, _ age: Float, mud: Bool, _ water: inout FloodSurface
  ) {
    let up = V(0, 1, 0)
    for i in 0..<(mud ? 29 : 38) {
      let k = Float(i)
      let a = 2.39996 * k
      let t = age - Float(i % 5) * 0.81
      let life = (mud ? 11 : 13) + 6.3 * abs(sin(4.28 * k))
      let span: Float = mud ? 7 : 5
      guard t > 0 && t < life + span else { continue }
      let out = axis * cos(a) + across * sin(a)
      let start = mark + across * (mud ? 0.54 * sin(a) : 0.17 * sin(a))
      let drift = out * (mud ? 0.68 : 1.23) + axis * (mud ? 0.89 : 0.27)
      let run = drift * (0.74 + 0.29 * sin(k * 1.18))
      let lift = (mud ? 0.0074 : 0.0061) * life * life
      let u = min(1, t / life)
      let r = (mud ? 0.063 : 0.042) * (0.79 + 0.34 * sin(k * 1.71))
      let floor: Float = 0.061
      let fall = floor - start.y
      let speed = run + up * (fall + lift * (1 - 2 * u))
      let p = start + run * u + up * (u * (fall + lift * (1 - u)))
      if t < life {
        let stretch = 1 + (mud ? 0.54 : 1.58) * abs(2 * u - 1)
        let size = r * smooth(t, 0, 1.5) * (1 - 0.39 * smooth(t, life - 2, life))
        water.bead(p, speed, size, stretch, 0.98, mud: mud)
      } else {
        let v = (t - life) / span
        let sink = smooth(v, 0, 0.41)
        let wet = 1 - smooth(v, 0.31, 1)
        if mud {
          let center = p + run * (0.094 * sink)
          water.bead(center, up, r * (0.64 + 1.74 * sink), 0.58 - 0.43 * sink, wet, mud: true)
        } else {
          water.grid(10, 1) { j, m in
            let angle = Float(j) * (.pi / 5)
            let dir = out * cos(angle) + cross(up, out) * sin(angle)
            let rim = Float(m)
            let flick = (1.45 + 0.68 * cos(5 * angle)) * (1 - v)
            let pos = p + dir * (r * (0.65 + 2.36 * v + 0.52 * rim)) + up * (flick * rim * r)
            let color = m == 0 ? V(0.012, 0.26, 0.78) : V(0.77, 1, 1)
            return Vertex(position: pos, color: C(color, wet))
          }
        }
      }
    }
  }
}
