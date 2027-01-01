import simd

// The cartridge can stop the announcement anywhere, even halfway through
// the dive. Save the last length of the swim / the jump off the lip for the
// HP edge. Both bodies and the water use the same arrival tick.
private struct Descent {
  let dive, missed, knockout: Bool
  let age, h, side, arrival: Float

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "dive": dive = true
    case "waterfall": dive = false
    default: return nil
    }
    age = beat.performanceAge
    side = beat.side
    missed = beat.missed
    h = missed ? -1 : beat.impact
    knockout = beat.knockout && h >= 0
    let loaded = smooth(age, dive ? 40 : 58, dive ? 92 : 135) * (1 - smooth(age, 210, 246))
    arrival = 5 + (5 * (1 - loaded)).rounded()
  }

  var clock: MoveTimeline { MoveTimeline(age: age, hit: h) }
  var time: Float { age + max(0, h) }
  var strike: Float { h - arrival }
  var rush: Float { smooth(h, 0, arrival) }
  var muzzleDepth: Float { side > 0 ? 0.53 : 0.30 }
  var contactHeight: Float { dive ? 0.426 : 0.52 }
  var contactPitch: Float { dive ? -0.16 : 0.24 }
  var lip: Float { side > 0 ? 1.02 : 1.05 }
  // Unbank and release compression at the nominal aquatic lip socket.
  // Subtract its pitched offset to solve the two root coordinates.
  var contactRoot: V2 {
    let c = cos(contactPitch)
    let s = sin(contactPitch)
    let nose = V2(0.617 * c + 0.448 * s, 0.448 * c - 0.617 * s)
    return V2(2.6 - muzzleDepth, contactHeight) - nose
  }
  var fill: Float { clock.envelope(.announce, 7, 77, 212, 259) }
  var climb: Float { clock.envelope(.announce, 72, 132, 217, 247) }
  var swell: Float { 0.79 + 0.036 * sin((time - 131) * 0.17) }

  func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Field widens the footprint, banks, then pitches about the sole.
  // Support the low hand and tail on opposite halves of a weight shift.
  func support(_ p: Pose) -> Float {
    let pitch = sin(p.tilt)
    let roll = abs(sin(p.action.z)) * cos(p.tilt)
    let pad = max(0.31 * pitch + 0.14 * roll, -0.43 * pitch + 0.12 * roll)
    return max(pad, 0.28 * roll) * (1 + 0.31 * p.action.x)
  }

  // Local x is cross(up, forward), local y is travel down the lane.
  func caster() -> Pose {
    if missed {
      // BattleBeat adds the outside step on a miss. Skip across the
      // surface instead of disappearing underneath the shared miss wake.
      let load = clock.envelope(.announce, 4, 31, 36, 51)
      let bound = arc(age, 36, 89)
      let slip = clock.envelope(.announce, 81, 91, 93, 120)
      let drive = clock.envelope(.announce, 36, 87, 92, 133)
      var p = Pose(position: V2(0, 1.18 * drive - 0.12 * load), yaw: side * 0.34 * slip)
      p.tilt = 0.18 * load + (dive ? 0.41 : -0.25) * bound + 0.22 * slip
      p.action = SIMD4(0.24 * load + 0.28 * slip, 0.68 * bound, side * 0.16 * bound, 0)
      p.lift = support(p) + (dive ? 0.28 : 0.49) * bound
      return p
    }
    return dive ? plunge() : scaleFalls()
  }

  // A rocking takeoff, heel-over-head entry and an S turn under the
  // surface. The little looping bow wave is the only tell while waiting.
  private func plunge() -> Pose {
    let set = clock.envelope(.announce, 2, 20, 22, 32)
    let leap = arc(age, 22, 50)
    let tip = clock.envelope(.announce, 31, 50, 57, 69)
    let sink = clock.envelope(.announce, 43, 58, 236, 249)
    let swim = clock.envelope(.announce, 53, 114, 209, 235)
    let hidden = clock.envelope(.announce, 53, 60, 232, 238)
    let turn = (age - 62) * 0.092
    let retreat = clock.envelope(.announce, 236, 247, 248, 258)
    let catchFoot = clock.envelope(.announce, 248, 254, 255, 263)
    var p = Pose(position: .zero, yaw: 0)
    p.position.x = side * (0.09 * set - 0.14 * leap + 0.24 * swim * sin(turn))
    p.position.y = 0.63 * clock.envelope(.announce, 22, 52, 226, 253) - 0.14 * set
    p.position.y += swim * (0.71 - 0.146 * cos(turn))
    p.yaw = side * (-0.31 * set + 0.23 * leap - 0.38 * retreat)
    p.tilt = 0.18 * set - 0.26 * leap + 2.28 * tip - 0.25 * retreat + 0.13 * catchFoot
    p.action.x = 0.26 * set + 0.082 * tip + 0.19 * catchFoot
    p.action.y = 0.74 * leap
    p.action.z = side * (0.092 * set - 0.14 * leap + 0.12 * retreat)
    p.lift = max(0.59 * leap, support(p) * (1 - tip)) - 0.86 * sink
    p.lift += 0.79 * clock.envelope(.announce, 61, 73, 222, 231)
    p.lift += 0.24 * arc(age, 241, 254)
    p.scale = 1 - hidden
    guard h > 0 else { return p }

    // Turn below the film. Restore full size underwater, then pierce the
    // surface with the muzzle. Let the tail follow the head up and over.
    let tuck = smooth(h, 0, arrival - 2)
    let rise = smooth(strike, -3, 2)
    let spear = smooth(strike, -3, 0)
    let crest = arc(strike, 0, 12)
    let snap = smooth(strike, 0, 4) * (1 - smooth(strike, 4, 11))
    let back = smooth(h, arrival + 3, 31)
    let sail = arc(h, arrival + 5, 31)
    let land = clock.envelope(.hit, 28, 31, 32, 37)
    let hold = tuck * (1 - back)
    p.scale += (1 - p.scale) * smooth(strike, -3, -1.25)
    p.position.y = p.position.y * (1 - tuck) + (contactRoot.x - 0.24 * (1 - spear)) * hold
    p.position.y += 0.14 * crest
    p.position.x = p.position.x * (1 - tuck) - side * (0.26 * sail + 0.09 * snap)
    p.yaw = p.yaw * (1 - tuck) + side * (0.53 * snap - 0.36 * sail)
    p.tilt = p.tilt * (1 - tuck) + contactPitch * hold - 0.37 * snap + 0.29 * sail + 0.14 * land
    p.action *= 1 - tuck
    p.action.x += 0.18 * tuck * (1 - spear) + 0.24 * land
    p.action.y += 0.94 * rise * (1 - smooth(strike, 3, 12))
    p.action.z += side * (0.29 * snap - 0.22 * sail)
    p.lift = p.lift * (1 - tuck) + (contactRoot.y + 0.94 * (rise - smooth(0, -3, 2))) * hold
    p.lift += 0.32 * crest + 0.23 * sail + support(p) * land
    return p
  }

  // Two uneven bounds against the current. The first foot slips in the
  // boil, the second cuts across the curtain and plants on the high lip.
  private func scaleFalls() -> Pose {
    let draw = clock.envelope(.announce, 3, 27, 32, 48)
    let run = clock.envelope(.announce, 32, 68, 227, 259)
    let low = arc(age, 32, 68)
    let skid = clock.envelope(.announce, 62, 69, 73, 86)
    let cross = arc(age, 73, 101)
    let kick = arc(age, 101, 132)
    let plant = clock.envelope(.announce, 126, 134, 136, 151)
    let hold = smooth(age, 127, 148) * climb
    let rock = hold * sin((time - 138) * 0.17)
    let wait = 1 - rush
    let jump = arc(h, 0, arrival)
    let drive = rush * (1 - smooth(h, arrival + 5, 29))
    let stop = smooth(strike, 0, 3) * (1 - smooth(strike, 3, 8))
    let spring = arc(h, arrival + 4, 29)
    let skidHome = clock.envelope(.hit, 26, 30, 31, 37)
    var p = Pose(position: .zero, yaw: 0)
    let advance = 0.44 * run + (lip - 0.44) * climb - 0.16 * draw - 0.082 * skid
    p.position.y = (advance - 0.043 * rock) * wait + contactRoot.x * drive
    p.position.y += 0.12 * stop - 0.094 * skidHome
    let cut = 0.17 * low - 0.21 * cross + 0.15 * kick - 0.043 * rock
    p.position.x = side * (cut * wait + 0.16 * jump + 0.21 * spring)
    p.yaw = side * ((0.35 * draw - 1.8 * cut) * wait - 0.33 * stop + 0.29 * spring)
    let pitch = 0.17 * draw + 0.23 * skid - 0.32 * cross - 0.38 * kick + 0.12 * plant
    p.tilt = (pitch + 0.09 * hold + 0.042 * rock) * wait + contactPitch * drive + 0.12 * stop
    p.tilt += -0.27 * jump - 0.24 * spring + 0.15 * skidHome
    let press = 0.24 * draw + 0.22 * skid + 0.26 * plant + 0.14 * hold + 0.032 * rock
    p.action.x = press * wait + 0.27 * stop + 0.23 * skidHome
    p.action.y = (0.51 * low + 0.78 * cross + 0.91 * kick) * wait + 0.87 * drive
    p.action.z = side * ((cut + 0.09 * draw) * wait - 0.21 * jump + 0.16 * stop + 0.14 * spring)
    let bound = 0.17 * low + 0.22 * cross + 0.21 * kick + 0.12 * arc(age, 219, 248)
    let air = (swell * climb + bound) * wait + 0.37 * jump
    p.lift = max(support(p), air + contactRoot.y * drive - 0.11 * stop + 0.23 * spring)
    return p
  }

  func receiver(_ hit: Float) -> Pose {
    let t = hit - arrival
    let beat = MoveTimeline(age: age, hit: t)
    let brace = clock.envelope(.announce, 67, 132, 214, 252) * (1 - smooth(hit, 0, arrival))
    let home = knockout ? 0 : smooth(hit, max(22, arrival + 14), 34)
    let step = 4 * home * (1 - home)
    let land = knockout ? 0 : arc(hit, 32, 37)
    var p = Pose(position: .zero, yaw: 0)
    if dive {
      // Lift under the chin. The head leads the corkscrew and the feet
      // fall through a second, smaller splash well after the breach.
      let jolt = beat.envelope(.hit, 0, 2, 2, 6)
      let toss = arc(t, 0, 14)
      let catchFoot = beat.envelope(.hit, 11, 14, 15, 20)
      let u = min(1, max(0, t / 15))
      p.position = V2(0.17 * toss, -0.43 * u * (2 - u) * (1 - home))
      p.tilt = -0.19 * jolt - 0.34 * toss + 0.18 * catchFoot
      p.yaw = 0.43 * toss - 0.15 * catchFoot
      p.action.x = 0.14 * jolt + 0.29 * catchFoot
      p.action.z = -0.33 * toss + 0.09 * catchFoot
      p.lift = 0.62 * toss
      p.flash = 0.43 * jolt + 0.076 * catchFoot
    } else {
      // Waterfall folds the forelegs before the backwash sweeps them out.
      let crush = beat.envelope(.hit, 0, 2, 3, 8)
      let skip = arc(t, 3, 12)
      let brake = beat.envelope(.hit, 10, 12, 13, 19)
      let u = min(1, max(0, (t - 1) / 15))
      p.position = V2(-0.18 * skip - 0.08 * brake, -0.71 * u * (2 - u) * (1 - home))
      p.tilt = 0.18 * crush - 0.36 * skip + 0.13 * brake
      p.yaw = 0.14 * crush - 0.36 * skip + 0.19 * brake
      p.action.x = 0.34 * crush + 0.19 * brake
      p.action.z = 0.13 * crush + 0.18 * skip - 0.09 * brake
      p.lift = 0.22 * skip
      p.flash = 0.46 * crush
    }
    p.position.x *= side
    p.yaw = side * (p.yaw - 0.14 * step + 0.092 * sin(age * 0.092) * brace)
    p.tilt += -0.11 * step + 0.084 * land
    p.action.x += 0.078 * brace + 0.13 * land
    p.action.z *= side
    p.lift = max(support(p), p.lift + 0.14 * step)
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.57 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

extension BattleBeat {
  func poseDescent(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let move = Descent(self) else { return false }
    if missed && !casting { return true }
    let delta = casting ? move.caster() : move.receiver(move.h)
    p.position += V2(forward.y, -forward.x) * delta.position.x + forward * delta.position.y
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.scale *= delta.scale
    p.action += delta.action
    p.flash += delta.flash
    return true
  }
}

// Ink reads scene depth but doesn't write it. Interleave the flowing
// surfaces and the front facets of closed volumes from far to near.
private struct DescentWater {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex

  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }

  private let view, halfway: V
  private let deep, clear: V
  private var faces = [Face]()

  init(_ view: V, dive: Bool) {
    self.view = view
    let light = view + V(0.39, 0.82, -0.43)
    halfway = length_squared(light) > 0.00001 ? normalize(light) : V(0, 1, 0)
    deep = dive ? V(0.003, 0.014, 0.096) : V(0.009, 0.036, 0.25)
    clear = dive ? V(0.013, 0.64, 0.68) : V(0.039, 0.54, 1)
    faces.reserveCapacity(1600)
  }

  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
  }

  // Flow and entrained air travel with the water. Only the reflection of
  // the sky and the narrow sun flecks change with the camera.
  struct Sample {
    let p: V
    let flow, air, alpha: Float
    init(_ p: V, _ flow: Float, _ air: Float, _ alpha: Float) {
      self.p = p
      self.flow = flow
      self.air = air
      self.alpha = alpha
    }
  }

  private mutating func facet(_ a: Sample, _ b: Sample, _ c: Sample, _ closed: Bool) {
    let normal = cross(b.p - a.p, c.p - a.p)
    let facing = dot(normal, view)
    guard !closed || facing > 0, length_squared(normal) > 1e-17 else { return }
    let n = facing < 0 ? -normalize(normal) : normalize(normal)
    let sky = smooth(n.y, -0.13, 0.98)
    let rim = 1 - smooth(dot(n, view), 0, 0.46)
    let glint = smooth(dot(n, halfway), 0.98, 0.999)
    let sheen = V(0.012, 0.048, 0.082) * sky + V(0.071, 0.29, 0.35) * rim
    let reflection = sheen + V(0.97, 0.91, 0.62) * glint
    let white = V(0.63, 0.93, 1) + V(0.37, 0.07, 0) * sky
    func lit(_ s: Sample) -> Vertex {
      let blue = deep + (clear - deep) * max(0, s.flow)
      let rgb = blue + (white - blue) * s.air + reflection
      return Vertex(position: s.p, color: C(simd_min(rgb, V(repeating: 1)), s.alpha))
    }
    let depth = dot(view, a.p + b.p + c.p)
    faces.append(Face(a: lit(a), b: lit(b), c: lit(c), depth: depth))
  }

  mutating func surface(
    _ across: Int, _ along: Int, closed: Bool = false, _ at: (Float, Float) -> Sample
  ) {
    var row = (0...across).map { at(Float($0) / Float(across), 0) }
    for i in 1...along {
      let v = Float(i) / Float(along)
      var prev = row[0]
      row[0] = at(0, v)
      for j in 1...across {
        let point = closed && j == across ? row[0] : at(Float(j) / Float(across), v)
        facet(prev, row[j], point, closed)
        facet(prev, point, row[j - 1], closed)
        prev = row[j]
        row[j] = point
      }
    }
  }

  // A skewed spheroid, stretched along its instantaneous velocity. The
  // narrow end trails the rounded cap as the drop turns over at apogee.
  mutating func bead(_ p: V, _ flight: V, _ r: Float, _ length: Float, _ air: Float) {
    guard r > 0.002, length_squared(flight) > 0.000001 else { return }
    let z = normalize(flight)
    let x = normalize(cross(abs(z.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0), z))
    let y = cross(z, x)
    surface(6, 3, closed: true) { u, v in
      let a = 2 * Float.pi * u
      let crossSection = x * cos(a) + y * sin(a)
      let span = v == 0 || v == 1 ? 0 : 0.75 + 0.38 * v
      let offset = crossSection * span + z * ((2 * v - 1) * length)
      return Sample(p + offset * r, 0.23 + 0.68 * v, air + (1 - air) * v * v, 0.94)
    }
  }

  // Each ring is normal to the curved jet. 'across' is perpendicular
  // to its plane of travel so even a vertical jet can roll over cleanly.
  mutating func jet(
    _ across: V, _ steps: Int, _ opacity: Float,
    _ path: (Float) -> (p: V, radius: Float, foam: Float)
  ) {
    guard opacity > 0.005 else { return }
    let knots = (0...steps).map { path(Float($0) / Float(steps)) }
    surface(7, steps, closed: true) { u, v in
      let i = Int((v * Float(steps)).rounded())
      let k = knots[i]
      let tangent = knots[min(i + 1, steps)].p - knots[max(0, i - 1)].p
      let n = cross(tangent, across)
      let out = length_squared(n) > 0.00000001 ? normalize(n) : V(0, 1, 0)
      let a = u * 2 * .pi
      let rim = across * cos(a) + out * (0.82 * sin(a))
      let foam = k.foam + (1 - k.foam) * smooth(rim.y, 0.46, 0.82)
      return Sample(k.p + rim * k.radius, 0.49 + 0.35 * sin(a), foam, opacity)
    }
  }

  // The bowl hollows and its rim wells up in lobes. Two white seams
  // wind inward while the impulse travels out over the shallows.
  mutating func pool(
    _ center: V, _ axis: V, _ span: V2, _ lift: Float, _ pulse: Float,
    _ phase: Float, _ power: Float
  ) {
    guard power > 0.003 else { return }
    let left = cross(V(0, 1, 0), axis)
    let size = 0.54 + 0.46 * power
    surface(40, 9) { u, r in
      let a = u * 2 * Float.pi
      let wind = 2 * a + 7 * r - phase
      let fold = sin(5 * a - phase) * cos(3 * a + phase * 0.47)
      let lip = smooth(r, 0.22, 0.45) * (1 - smooth(r, 0.45, 0.73))
      let wave = 1 - smooth(abs(r - (0.41 + 0.53 * pulse)), 0, 0.15)
      let ray = axis * (span.y * cos(a)) + left * (span.x * sin(a))
      let radius = r * size * (1 + r * (0.052 * fold + 0.048 * sin(7 * a + phase)))
      let ridge = lip * lift * (0.74 + 0.41 * fold + 0.17 * cos(wind))
      let height = ridge + power * (0.021 + 0.046 * wave + 0.019 * r * sin(wind))
      let p = center + ray * radius + V(0, height, 0)
      let eddy = smooth(cos(wind), 0.63, 0.99) * smooth(r, 0.09, 0.43)
      let foam = max(0.83 * eddy, (0.29 + 0.26 * fold) * wave)
      let blue = 0.45 * r + 0.22 * lip * (1 + fold)
      return Sample(p, blue, foam, power * (0.94 - 0.81 * smooth(r, 0.74, 1)))
    }
  }

  // Launch each parcel from a fixed point. Solve the landing time from
  // gravity and starting height, then flatten into the turf on contact.
  mutating func spray(
    _ from: V, _ axis: V, _ age: Float, _ count: Int, _ force: Float,
    fan: Float, floor: Float
  ) {
    guard age > 0, age < 32 else { return }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let g: Float = 0.022
    for i in 0..<count {
      let k = Float(i)
      let t = age - Float(i % 4) * 0.71
      let a = sin(k * 4.47 + 0.51) * fan
      let vz = (0.043 + 0.029 * cos(k * 3.63)) * force
      let vy = (0.153 + 0.078 * sin(k * 2.43)) * force
      let end = (vy + sqrt(vy * vy + 2 * g * max(0, from.y - floor))) / g
      guard t > 0, t < end + 3 else { continue }
      let ray = axis * cos(a) + left * sin(a)
      let s = min(t, end)
      let y = s * (vy - 0.5 * g * s)
      let p = from + ray * (0.063 + vz * s) + up * y
      let fade = smooth(t, 0, 1.6) * (1 - smooth(t, end, end + 3))
      let r = force * fade * (0.031 + 0.017 * cos(5.66 * k))
      let v = ray * vz + up * (vy - g * s)
      if t < end {
        let stretch = 1.1 + 5.2 * abs(v.y)
        bead(p + up * (r * stretch), v, r, stretch, i % 3 == 0 ? 0.76 : 0.12)
      } else {
        bead(p + up * (0.46 * r), up, 1.6 * r, 0.28, 0.84)
      }
    }
  }
}

extension BattleInk {
  mutating func drawDescent(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Descent(beat) else { return false }
    guard !m.missed, m.h < 37, m.h > 0 || (m.age > 7 && m.age < 263) else { return true }
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let p = m.caster()
    let base = root - axis * p.position.y - left * p.position.x - up * p.lift

    // BattleInk supplies the unbanked, pitched .52 chest, not a foot.
    // Undo Encounter's rounded facing to keep shed water and the hit
    // light at their launch sites even as the victim rolls away.
    func chest(_ pose: Pose) -> V {
      let angle = (m.side > 0 ? -0.927 : 2.215) + pose.yaw
      let neck = V(sin(angle), 0, cos(angle)) * sin(pose.tilt) + up * cos(pose.tilt)
      return -axis * pose.position.y - left * pose.position.x + up * pose.lift
        + neck * (0.52 * pose.scale)
    }
    let foot = target - chest(m.receiver(m.h))
    let mark = foot - axis * m.muzzleDepth + up * m.contactHeight
    let tint = m.dive ? C(0.016, 0.74, 0.73, 1) : C(0.074, 0.49, 1, 1)
    let t = m.strike
    if t >= 0 {
      let dir = normalize(axis * (m.dive ? 0.49 : 0.78) + up * (m.dive ? 1 : -1))
      illuminate(Impact(source: C(mark, t + 1), impulse: C(dir, m.dive ? 1.06 : 1.23), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }

    var water = DescentWater(view, dive: m.dive)
    if m.dive {
      diveWake(m, base, root, mark, axis, &water)
    } else {
      waterfall(m, base, mark, axis, &water)
    }
    if t >= 0 {
      let floor = V(mark.x, base.y, mark.z)
      let wash = m.arc(t, 0, 19)
      let run = smooth(t, 0, 17)
      let wake = floor + axis * ((m.dive ? 0.55 : 1.39) * run)
      let spread = left * (0.21 + 0.64 * run)
      let splash = m.dive ? Float(14) : 12
      let stop = m.receiver(m.arrival + splash)
      let landing = foot - left * stop.position.x - axis * stop.position.y
      let thud = m.arc(t, splash - 2, splash + 6)
      let plant = m.dive ? Float(31) : 29
      let catchFoot = m.arc(m.h, plant - 2, 37)
      let kick = (m.dive ? 0.65 : 0.94) * (1 - run)
      bend(
        axis, C(wake + spread, kick), C(wake - spread, kick),
        catchFoot > 0 ? C(base, 0.45 * catchFoot) : C(landing, 0.61 * thud))
      water.spray(mark, axis, t, 26, m.dive ? 1.08 : 0.87, fan: m.dive ? 2.81 : 1.47, floor: base.y)
      water.pool(wake, axis, V2(0.98, 0.77), 0.12 * wash, run, t * 0.17, wash)
      water.pool(landing, axis, V2(0.56, 0.49), 0.11 * thud, 1 - thud, t * 0.21, thud)
      water.spray(landing, axis, t - splash, 10, 0.43, fan: 1.96, floor: base.y)
      water.pool(base, axis, V2(0.51, 0.39), 0.067 * catchFoot, 1 - catchFoot, t * 0.24, catchFoot)
    }
    water.paint(&self)
    return true
  }

  private mutating func diveWake(
    _ m: Descent, _ base: V, _ root: V, _ mark: V, _ axis: V, _ water: inout DescentWater
  ) {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let entry = base + axis * 0.82
    let floor = V(root.x, base.y, root.z)
    let vent = V(mark.x, base.y, mark.z) - axis * 0.64
    let t = m.time
    let dt = m.strike
    let wind = t * 0.173
    let down = m.clock.envelope(.announce, 7, 32, 51, 81) * (1 - smooth(m.h, 0, 8))
    let cut = m.arc(t, 39, 68) * down
    let swim = m.clock.envelope(.announce, 48, 71, 245, 262)
    let breach = smooth(dt, -5, 0) * (1 - smooth(dt, 4, 15))
    // An early HP edge can send the caster straight down off the mark.
    // Open water there too, before the feet pass through the floor.
    let track = max(swim, smooth(m.h, 0, 3)) * (1 - m.rush)
    let boil = track + breach * (1 - track)
    let hole = floor + (vent - floor) * m.rush
    let timeout = m.arc(m.age, 233, 257) * (1 - m.rush)
    if dt < 0 {
      bend(axis, C(entry, 0.44 * down), C(hole, 0.68 * boil), C(vent, 0.37 * breach))
    }
    water.pool(
      entry, axis, V2(0.79, 0.91), 0.087 * down + 0.29 * cut,
      smooth(t, 34, 68), -wind, down)
    if m.age > 39 {
      water.spray(entry, -axis, t - 39, 19, 0.84, fan: 2.62, floor: base.y)
    }
    // As the tail goes under, a fluted collar pulls in at the waist,
    // leans away from the entry and curls its teeth back over the hole.
    if cut > 0.002 {
      let open = smooth(t, 39, 65)
      water.surface(48, 7) { u, v in
        let a = u * 2 * Float.pi
        let tooth = 0.5 + 0.5 * cos(8 * a + 0.73 * sin(3 * a))
        let size = 0.45 + 0.23 * sin(3 * a) + 0.31 * tooth * tooth
        let radial = axis * cos(a) + left * sin(a)
        let neck = 0.28 - 0.21 * v + (0.36 + 0.18 * open) * v * v
        let radius = neck + 0.19 * open + 0.062 * tooth * v
        let y = 0.025 + size * cut * v
        let p = entry + radial * radius + up * y - axis * (0.22 * cut * v)
        return .init(p, 0.17 + 0.75 * v, smooth(v, 0.66 + tooth * 0.23, 1), 0.86 * cut)
      }
    }

    guard boil > 0.003 else { return }
    let swell = 0.21 + 0.057 * sin(wind)
    water.pool(
      hole, axis, V2(0.73, 0.85), swell * track + 0.38 * breach + 0.25 * timeout,
      0.53 + 0.39 * sin(wind), wind, boil)
    // The pressure hump forks around the submerged back. Release pairs
    // of bubbles from past positions so the bubble trail cuts the turn.
    if track > 0.003 {
      for sign: Float in [-1, 1] {
        let wing = left * sign
        let lean = 0.12 * cos((m.age - 62) * 0.092) * m.side
        water.surface(6, 14) { u, v in
          let width = sin(.pi * v)
          let rib = (u - 0.5) * width
          let x = 0.032 + v * (0.35 + 0.26 * v) + 0.26 * rib
          let run = 0.31 - 1.07 * v + 0.09 * sin(wind - v * 6) * width
          let rise = sin(.pi * u) * width
          let y = 0.044 + track * width * (0.096 + 0.16 * rise)
          let p = hole + wing * x + left * (lean * run) + axis * run + up * y
          return .init(p, 0.19 + 0.64 * rise, smooth(rise, 0.64, 0.95), 0.88 * track * width)
        }
      }
      for i in 0..<7 {
        let k = Float(i)
        let cycle = (m.age + 5 * k) / 35
        let u = cycle - floorf(cycle)
        let at = m.age - u * 35
        let angle = (at - 62) * 0.092
        let stroke = m.clock.envelope(.announce, 60, 114, 209, 235)
        let sway = 0.24 * sin(angle) * m.side + 0.16 * sin(4.31 * k + 3 * u)
        let drift = axis * (0.52 + stroke * (0.71 - 0.146 * cos(angle)) - 0.31 * u)
        let point = base + drift + left * sway + up * (0.083 + 0.76 * u * u)
        let r = (0.047 + 0.019 * cos(k * 3.63)) * sin(.pi * u) * track
        water.bead(point, up, r, 1.06, 0.08)
        water.bead(point - up * 0.064 + left * 0.054, up, r * 0.41, 0.88, 0.36)
      }
    }

    // Shear the rising column into twisting, unequal fingers. Their
    // roots stay in the vent while the tips roll out past the shoulders.
    if breach > 0.003 {
      let spread = smooth(dt, 0, 11)
      let thrust = smooth(dt, -4, 3) * (1 - smooth(dt, 4, 14))
      for i in 0..<7 {
        let k = Float(i)
        let angle = k * (2 * .pi / 7) + 0.12 * dt
        let ray = axis * cos(angle) + left * sin(angle)
        let tangent = cross(up, ray)
        let height = (1.02 + 0.32 * sin(k * 4.7)) * thrust
        let end = vent + ray * (0.39 + 0.57 * spread) + axis * (0.26 + 0.47 * spread)
        water.jet(tangent, 9, 0.91 * breach) { u in
          let roll = u * u
          let path = vent + (end - vent) * roll
          let curl = ray * ((1 - u) * 0.26) + tangent * (0.21 * sin(.pi * u))
          let y = 0.122 + height * u * (1.82 - 0.96 * u) - 0.37 * roll * spread * thrust
          let radius = (0.115 + 0.029 * sin(k)) * sqrt(1 - u) * breach
          return (path + curl + up * y, radius, smooth(u, 0.42, 0.89))
        }
        let tip = end + up * (0.122 + 0.86 * height - 0.37 * spread * thrust)
        water.bead(tip, ray - up * spread, 0.055 * breach, 1.28, 0.71)
      }
    }
  }
}

extension BattleInk {
  private mutating func waterfall(
    _ m: Descent, _ base: V, _ mark: V, _ axis: V, _ water: inout DescentWater
  ) {
    let up = V(0, 1, 0)
    let left = cross(up, axis)
    let t = m.time
    let dt = m.strike
    let supply = m.fill + (1 - m.fill) * m.rush
    let feed = supply * (1 - smooth(m.h, 3, 14))
    let volume = supply * (1 - smooth(dt, 4, 16))
    let toe = base + axis * 0.18
    let top = base + axis * m.lip
    let split = left * (0.43 * volume)
    let stamp = m.arc(m.age, 60, 81) * (1 - m.rush)
    if dt < 0 {
      bend(
        -axis, C(toe + split, 0.56 * feed), C(toe - split, 0.52 * feed),
        C(top + axis * (0.87 * m.rush), 0.23 * feed + 0.51 * m.rush))
    }
    water.pool(
      toe + axis * 0.34, axis, V2(1.13, 1.19), 0.15 * feed + 0.16 * stamp,
      0.56 + 0.25 * cos(t * 0.23), -0.21 * t, feed)
    if m.age > 67 { water.spray(toe, -axis, t - 67, 14, 0.72, fan: 1.63, floor: base.y) }

    // A convex lip spills towards the caster. Integrate the drop as u²
    // so the silver streaks lengthen as they accelerate into the boil.
    // The two high outside streams leave a saddle for the climbing feet.
    if feed > 0.003 {
      let width = 0.41 + 0.33 * feed
      let height = m.swell * feed
      func stream(_ x: Float, _ u: Float) -> V {
        let edge = min(1, x * x)
        let spill = smooth(abs(x), 0.83, 1.31)
        let flute = 0.64 * sin(13 * x + 0.3 * t - 7 * u) + 0.36 * sin(23 * x - 0.21 * t)
        let lip = height * (1 + 0.43 * edge + 0.064 * flute)
        let fall = min(1, max(0, u))
        let back = smooth(-u, 0, 0.64)
        let skirt = smooth(u, 0.88, 1.24)
        let y = lip * (1 - fall * fall) * (1 - back) * (1 - spill * spill)
        let step = 0.56 * u + 0.27 * skirt + 0.098 * edge - 0.061 * flute
        let spread = 0.81 + 0.13 * fall + 0.11 * skirt + 0.19 * back + 0.044 * flute * spill
        let run = top - axis * (step * feed) + left * (width * spread * x)
        let froth = max(skirt, spill, back) * (0.081 + 0.064 * flute) * feed
        return run + up * (0.025 + y + froth)
      }
      // The high plant parts the current. Carry the two foam edges
      // down the face and lose them in the boil before the leap.
      let slide = (m.age - 132) / 18
      let part = m.clock.envelope(.announce, 132, 136, 144, 150) * (1 - m.rush)
      water.surface(40, 22) { u, v in
        let x = 1.31 * (2 * u - 1)
        let s = 1.89 * v - 0.64
        let lane = x + 0.014 * sin(11 * s - t * 0.42) + 0.16 * smooth(abs(x), 0.89, 1.31)
        let churn = 0.55 * sin(33 * lane) + 0.45 * cos(19 * lane + 0.2 * t - 6 * s)
        let white = smooth(churn + 0.16 * sin(16 * s - 0.71 * t), 0.56, 1)
        let edge = max(smooth(abs(x), 1.13, 1.31), smooth(-s, 0.45, 0.64))
        var foam = max(smooth(s, 0.84, 1.03) * (0.69 + 0.28 * churn), white, edge * 0.84)
        if part > 0 {
          let fork = abs(x) - (0.12 + 0.46 * slide)
          let front = s - (0.04 + 0.94 * slide) + 0.62 * fork
          let wake = (1 - smooth(abs(fork), 0, 0.19)) * (1 - smooth(abs(front), 0, 0.23))
          foam = max(foam, 0.62 * part * wake)
        }
        let blue = 0.41 + 0.31 * churn + 0.21 * sin(3.5 * s)
        return .init(stream(x, s), blue, foam, feed * (0.91 - 0.25 * edge))
      }
      // Short ropes of whitewater over both side ledges. Accelerate
      // down the face, then break into beads outside the falling sheet.
      for sign: Float in [-1, 1] {
        let wing = left * sign
        for i in 0..<4 {
          let k = Float(i)
          let cycle = t * (0.061 + 0.004 * sin(k)) + 0.38 * k + 0.12 * sign
          let u = cycle - floorf(cycle)
          let streamlet = 0.24 * k - 0.33
          let run = 0.12 * u + 0.45 * u * u
          water.jet(axis, 6, feed * m.arc(u, 0, 1)) { f in
            let v = 0.84 + run - (0.12 + 0.17 * u) * (1 - f)
            let p = stream(v * sign, streamlet + 0.09 * f)
            let r = (0.024 + 0.023 * f) * feed * sin(.pi * f)
            return (p + (wing + up) * (0.041 * feed), r, 0.51 + 0.37 * f)
          }
          let hit = stream(1.3 * sign, streamlet)
          let bounce = u * (1 - u)
          let out = wing * 0.31 + axis * (0.17 * cos(3.8 * k))
          let drop = hit + out * u + up * (bounce * (0.52 + 0.34 * sin(4 * k)) * feed)
          water.bead(drop, out + up * (1 - 2 * u), 0.16 * bounce * feed, 1.27, 0.72)
        }
      }
      for i in 0..<9 {
        let k = Float(i)
        let x = (k - 4) * 0.237 + 0.034 * sin(k * 4.17)
        let flow = t * (0.046 + 0.009 * sin(k)) + k * 0.381
        let cycle = flow - floorf(flow)
        let head = -0.24 + 1.76 * cycle
        let stretch = 0.16 + 0.41 * cycle
        let power = feed * m.arc(cycle, 0, 1)
        water.jet(left, 6, power) { u in
          let v = head - (1 - u) * stretch
          let p = stream(x, v) + (up - axis) * (0.032 * feed)
          let r = (0.027 + 0.018 * u) * sin(.pi * u) * feed
          return (p, r, 0.48 + 0.46 * u)
        }
        // A rebound at the foot of each stream, staggered across the width.
        let jump = flow + 0.32 - floorf(flow + 0.32)
        let foot = stream(x, 1.03)
        let speed = axis * (-0.37 - 0.12 * sin(k)) + left * (0.19 * x)
        let hop = jump * (1 - jump)
        let p = foot + speed * jump + up * (hop * (0.79 + 0.32 * cos(k)) * feed)
        water.bead(p, speed + up * (1 - 2 * jump), 0.24 * hop * feed, 1.43, 0.73)
      }
    }
    guard m.h > 0, dt < 15, volume > 0.003 else { return }

    // The crest overturns as the caster clears it. Follow the water
    // over the shoulders, past the impact socket, then splay it into
    // two skipping fans. Cut off the supply from the back first.
    let drain = smooth(dt, 0, 15)
    let travel = m.rush + 0.94 * smooth(dt, 0, 11)
    let tail = 1.94 * drain
    let start = top + up * (m.swell * supply)
    for sign: Float in [-1, 1] {
      let wing = left * sign
      water.surface(9, 21) { u, v in
        let lane = 0.16 + 0.82 * u
        let s = tail + (travel - tail) * v
        let roll = min(1, s)
        let over = max(0, s - 1)
        let bow = 4 * roll * (1 - roll)
        let crest = start + (mark - start) * roll + up * (0.46 * bow)
        let flank = (0.44 + 0.12 * bow) * lane + 0.16 * bow
        let rill = sin(19 * u + 5 * s - t * 0.31) * sin(11 * u - s * 9 + t * 0.41)
        let trough = min(1, over * 3.1)
        let drop = (mark.y - base.y - 0.056) * trough
        let jump = m.arc(over, 0.29, 0.94) * (0.26 + 0.17 * lane + 0.068 * sign)
        let width = flank * (1 - 0.58 * roll) + over * (0.38 + 0.69 * lane)
        let height = jump - drop + 0.046 * rill * supply + 0.12 * lane * bow
        let p = crest + wing * width + up * height + axis * (over * (1.32 - 0.23 * u))
        let edge = max(smooth(u, 0.73, 1), smooth(v, 0.87, 1))
        let foam = max(0.83 * edge, smooth(rill, 0.43, 1), 0.73 * m.arc(over, 0.1, 0.5))
        let opacity = 0.91 * volume * smooth(m.h, 0, 2) * smooth(v, 0, 0.13)
        return .init(p, 0.51 + 0.32 * rill, foam, opacity)
      }
    }
  }
}
