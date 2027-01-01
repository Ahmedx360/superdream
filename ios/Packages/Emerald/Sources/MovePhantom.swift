import simd

// Local x runs toward the near sideline, y along the attack lane. Keep the
// announcement pose at contact == 0, even on an interrupted pickup.
private struct Phantom {
  let ball: Bool
  let side, age, hold, hit, delay: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "shadow ball": ball = true
    case "astonish": ball = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    hold = 1 - smooth(beat.age, 216, 263)
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout && !beat.missed
    // SableyeRig.ambush opens both palms over three display ticks. The
    // orb has farther to go if the cartridge interrupts the cast early.
    delay = ball ? 4 + (4 * (1 - smooth(age, 68, 138) * hold)).rounded() : 3
  }

  var time: Float { hit - delay }
  var release: Float { smooth(age, 44, 68) }
  var stalk: Float { smooth(age, 31, 81) }
  var open: Float { smooth(hit, 0, 3) }

  private func bow(_ u: Float) -> Float { 4 * u * (1 - u) }

  func cast() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let clock = MoveTimeline(age: age, hit: hit)
    if ball {
      // Rock onto the heels with the seed cupped low. Roll the weight
      // across the toes as the leading hand turns palm out.
      let prep = hold * (1 - smooth(hit, 0, 9))
      let cup = clock.envelope(.announce, 5, 41, 44, 67) * prep
      let press = clock.envelope(.announce, 54, 73, 84, 118) * prep
      let sight = release * prep
      let snap = clock.envelope(.hit, 0, 5, 6, 17)
      let catchBack = clock.envelope(.hit, 10, 18, 19, 33)
      let plant = clock.envelope(.hit, 24, 29, 30, 37)
      p.position.y = -0.074 * cup + 0.065 * press + 0.13 * snap - 0.072 * catchBack
      p.position.x = 0.043 * cup - 0.039 * sight + 0.049 * catchBack
      p.tilt = 0.14 * cup - 0.075 * sight + 0.15 * press + 0.21 * snap - 0.11 * catchBack
      p.yaw = 0.33 * cup - 0.18 * sight - 0.23 * snap + 0.12 * catchBack
      p.action.x = 0.21 * cup + 0.07 * sight + 0.14 * catchBack + 0.085 * plant
      p.action.y = 0.39 * sight + 0.48 * snap
      p.action.z = -0.072 * cup + 0.055 * press + 0.083 * snap
      p.flash = 0.088 * press + 0.14 * snap
    } else {
      // Match the actual skulk, skid and backwards bound in SableyeRig.
      // Even the last little hop out of an unanswered feint moves the turf.
      let poised = hold * (1 - open)
      let coil = clock.envelope(.announce, 4, 29, 31, 57) * poised
      let creep = stalk * poised
      let step = bow(stalk) * poised
      let back = smooth(hit, 5, 30)
      let drive = open * (1 - back)
      let spring = bow(open)
      let rebound = bow(back) + bow(hold) * (1 - open)
      let skid = clock.envelope(.hit, 0, 4, 5, 12)
      let land = clock.envelope(.hit, 23, 29, 30, 37)
      p.position = V2(-0.22 * creep + 0.13 * drive, 0.73 * creep + 1.72 * drive)
      p.lift = 0.19 * step + 0.15 * spring + 0.26 * rebound
      p.tilt = 0.13 * coil + 0.12 * creep - 0.18 * spring + 0.14 * drive - 0.19 * skid
      p.yaw = 0.31 * creep - 0.24 * spring - 0.29 * drive + 0.27 * rebound
      p.action.x = 0.21 * coil + 0.14 * creep + 0.12 * skid + 0.19 * land
      p.action.y = 0.66 * spring + 0.74 * drive
      p.action.z = -0.12 * creep + 0.12 * drive - 0.086 * rebound
      p.flash = 0.15 * skid
    }
    // Field banks the expanded bind before pitching it about the floor.
    let toe = 0.32 * max(0, sin(p.tilt)) + 0.22 * abs(sin(p.action.z))
    p.lift = max(p.lift, toe * (1 + 0.31 * p.action.x))
    return p
  }

  func receive() -> Pose {
    let t = time
    var p = Pose(position: .zero, yaw: 0)
    let clock = MoveTimeline(age: age, hit: t)
    let watch = smooth(age, 29, 81) * hold * (1 - smooth(t, 0, 4))
    let home = knockout ? 0 : smooth(hit, 24, 35)
    let heel = knockout ? 0 : smooth(hit, 31, 35) * (1 - smooth(hit, 35, 37))
    let step = bow(home)
    if ball {
      // The dark core takes the chest toward the caster before the
      // shell lets go. The trailing foot slides another handspan on landing.
      let pull = clock.envelope(.hit, 0, 3, 3, 7)
      let flight = min(1, max(0, (t - 3) / 11))
      let arc = bow(flight)
      let stop = clock.envelope(.hit, 11, 14, 15, 20)
      let thrust = 0.51 * flight * (2 - flight) + 0.075 * smooth(t, 13, 17)
      let jar = sin((t - 3) * 1.15) * clock.envelope(.hit, 3, 5, 6, 12)
      p.position.y = -0.155 * pull + thrust * (1 - home)
      p.position.x = 0.12 * arc - 0.041 * jar
      p.tilt = 0.24 * pull - 0.34 * arc + 0.15 * stop
      p.yaw = 0.15 * watch - 0.27 * arc + 0.12 * jar + 0.15 * stop
      p.lift = 0.091 * pull + 0.23 * arc + 0.072 * stop
      p.action.x = 0.084 * watch + 0.27 * pull + 0.22 * stop
      p.action.z = 0.061 * pull - 0.205 * arc
      p.flash = 0.42 * clock.envelope(.hit, 2, 4, 5, 11)
    } else {
      // Follow the wrong hand, go bolt upright, then land twice. The
      // second, smaller hop turns the shoulders back toward the attacker.
      let start = clock.envelope(.hit, 0, 2, 2, 5)
      let jump = min(1, max(0, (t - 1) / 13))
      let air = bow(jump)
      let catchFoot = clock.envelope(.hit, 11, 14, 15, 18)
      let bounce = bow(min(1, max(0, (t - 15) / 6)))
      let tremor = sin(1.39 * t) * clock.envelope(.hit, 1, 3, 5, 11)
      let push = 0.36 * jump * (2 - jump) + 0.083 * smooth(t, 14, 21)
      p.position.y = (push + 0.067 * start) * (1 - home)
      p.position.x = -0.19 * air - 0.09 * bounce + 0.043 * tremor
      p.yaw = -0.19 * watch + 0.39 * air + 0.12 * tremor - 0.17 * bounce
      p.tilt = -0.18 * start - 0.23 * air + 0.14 * catchFoot - 0.095 * bounce
      p.lift = 0.067 * start + 0.38 * air + 0.065 * catchFoot + 0.093 * bounce
      p.action.x = 0.05 * watch + 0.17 * start - 0.12 * air + 0.26 * catchFoot
      p.action.y = 0.76 * air
      p.action.z = 0.16 * air + 0.092 * tremor - 0.11 * bounce
      p.flash = 0.31 * start
    }
    p.lift += 0.104 * step + 0.036 * heel
    p.tilt += -0.083 * step + 0.08 * heel
    p.action.x += 0.13 * heel
    return p
  }
}

extension BattleBeat {
  func posePhantom(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Phantom(self) else { return false }
    if missed && !casting { return true }
    let m = casting ? f.cast() : f.receive()
    let axis = casting ? forward : -forward
    let near = V2(-axis.y, axis.x) * side
    p.position += near * m.position.x + axis * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    if !casting && f.knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += 0.57 * smooth(impact, 33, 78)
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  mutating func drawPhantom(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Phantom(beat) else { return false }
    guard !beat.missed, f.hit < 37 else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * f.side
    let p = f.cast()
    let base = root - near * p.position.x - axis * p.position.y - up * p.lift
    // Undo exactly world(victim, [0, .52, 0]) from BattleInk.update.
    // Detached ink, light and the turf impulse stay at the original contact.
    let q = f.receive()
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + q.yaw * f.side
    let forward = V(sin(yaw), 0, cos(yaw))
    let pivot = up * (0.52 * cos(q.tilt)) + forward * (0.52 * sin(q.tilt))
    let mark = target - pivot - near * q.position.x - axis * q.position.y - up * q.lift
    let face = mark - axis * (f.ball ? 0.39 : 0.43) + up * (f.ball ? 0.58 : 0.67)
    let tint = f.ball ? C(0.61, 0.17, 1, 1) : C(0.23, 1, 0.86, 1)
    let impulse = f.ball ? axis - up * 0.21 : axis + up * 0.81 - near * 0.33
    if f.time >= 0 {
      illuminate(
        Impact(
          source: C(face, f.time + 1),
          impulse: C(normalize(impulse), f.ball ? 1.06 : 0.72), tint: tint))
    } else {
      illuminate(Impact(tint: tint))
    }
    if f.ball {
      shadowBall(f, base, face, axis, near, view)
    } else {
      astonish(f, base, mark, axis, near, view)
    }
    return true
  }

  // Ink reads the actors' depth but has no depth writes. Use the outward
  // triangles only, dropping the redundant half of a cell at a pointed tip.
  private mutating func phantomJoin(_ a: [Vertex], _ b: [Vertex], _ view: V) {
    var j = a.count - 1
    for i in a.indices {
      let diagonal = b[i].position - a[j].position
      let facing = cross(diagonal, view)
      if dot(a[i].position - a[j].position, facing) > 0 {
        vertices.append(a[j])
        vertices.append(a[i])
        vertices.append(b[i])
      }
      if dot(b[j].position - a[j].position, facing) < 0 {
        vertices.append(a[j])
        vertices.append(b[i])
        vertices.append(b[j])
      }
      j = i
    }
  }

  // Transport a flattened six-sided section along a spine. A dark keel,
  // saturated flanks and a narrow lit bevel survive a turn through edge-on.
  private mutating func phantomSpine(
    _ view: V, _ across: V, _ count: Int, depth: Float = 0.56,
    _ sample: (Float) -> (V, Float, V)
  ) {
    var x = across
    var last = [Vertex](repeating: Vertex(position: .zero, color: .zero), count: 6)
    var row = last
    var next = sample(0)
    var prev = next.0
    for i in 0...count {
      let (p, radius, tint) = next
      if i < count { next = sample(Float(i + 1) / Float(count)) }
      let chord = next.0 - prev
      guard length_squared(chord) > 0.000000001 else { return }
      let z = normalize(chord)
      if abs(dot(x, z)) > 0.985 { x = abs(z.y) > 0.9 ? V(1, 0, 0) : V(0, 1, 0) }
      let y = normalize(cross(z, x))
      x = cross(y, z)
      for j in 0..<6 {
        let a = Float(j) * (.pi / 3)
        let n = normalize(x * (cos(a) * depth) + y * sin(a))
        let edge = 1 - smooth(dot(n, view), 0.06, 0.73)
        let light = smooth(n.y - 0.38 * n.z, -0.6, 1)
        let rgb = tint * (0.18 + 0.67 * light + 0.48 * edge)
        row[j] = Vertex(
          position: p + (x * cos(a) + y * (depth * sin(a))) * radius,
          color: C(simd_min(rgb, V(repeating: 1)), 1))
      }
      if i > 0 { phantomJoin(last, row, view) }
      swap(&row, &last)
      prev = p
    }
  }
}

// MARK: - Shadow Ball

extension BattleInk {
  private mutating func shadowBall(
    _ f: Phantom, _ base: V, _ face: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let t = f.time
    let clock = f.age + max(0, f.hit)
    let fly = min(1, max(0, f.hit / f.delay))
    let seed = 0.42 * smooth(f.age, 9, 30) + 0.58 * smooth(f.age, 30, 72)
    let fill = seed * f.hold
    let charge = fill + (1 - fill) * smooth(fly, 0, 0.56)
    let drift = smooth(f.age, 68, 138)
    let advance = fly * fly
    let speed = 4 * fly * (1 - fly)
    let squeeze = smooth(t, 0, 2.5)
    let live = charge * (1 - smooth(t, 2, 5))
    let spin = 0.113 * clock + 2.4 * drift + 1.46 * advance
    // The inner claws close at (.34 forward, .29 high), then the lead
    // palm reaches .65. Skim the grass, bank up and hang short of the face.
    let hand = base + axis * (0.43 + 0.45 * f.release) + up * (0.34 + 0.33 * f.release)
    let cast = hand + (face - axis * 0.77 - hand) * drift
    let turn = near * (0.21 * sin(drift * 5.6)) - up * (0.154 * sin(drift * 6.28))
    let hover = cast + turn + up * ((0.12 + 0.052 * sin(spin)) * drift)
    let strike = face - axis * (0.22 - 0.16 * squeeze)
    let center = hover + (strike - hover) * advance + up * (0.173 * speed)
    let size = live * (0.245 + 0.027 * drift + 0.083 * squeeze + 0.012 * sin(spin * 2))
    let pressure = smooth(t, 2, 5) * (1 - smooth(t, 7, 22))
    let foot = V(face.x, base.y + 0.07, face.z) + axis * (1.29 * smooth(t, 3, 20))
    let wing = near * (0.19 + 0.55 * smooth(t, 2, 15))
    let wake = live * (0.16 + 0.22 * sin(.pi * drift) + 0.49 * fly)
    bend(axis, C(center, wake), C(foot - wing, 0.63 * pressure), C(foot + wing, 0.63 * pressure))

    if t > 0 { rupture(t, face, axis, near, view) }
    guard size > 0.002 else { return }
    let axial = size * (1 + 0.36 * speed - 0.77 * squeeze)
    let pole = normalize(axis + up * (0.21 * cos(spin) - 0.38 * speed))
    let x = normalize(cross(up, pole))
    let y = cross(pole, x)
    let floor = V(center.x, base.y + 0.011, center.z)
    // Project the moving umbra onto the turf under the core.
    for i in 0..<24 {
      func rim(_ j: Int) -> V {
        let a = Float(j) * (.pi / 12)
        return floor + (axis * (1.28 * cos(a)) + near * sin(a)) * (size * 1.52)
      }
      let a = rim(i)
      let b = rim(i + 1)
      let dark = C(0.016, 0.005, 0.054, live * 0.64)
      let violet = C(0.22, 0.02, 0.47, live * 0.22)
      let l = floor + (a - floor) * 0.72
      let r = floor + (b - floor) * 0.72
      vertices.append(Vertex(position: floor, color: dark))
      vertices.append(Vertex(position: l, color: violet))
      vertices.append(Vertex(position: r, color: violet))
      quad(l, r, b, a, violet, C(0.18, 0, 0.28, 0))
    }

    // Long tongues pull up from the ground in turn. As the knot tightens
    // they wind behind the core and stretch out along the launch vector.
    let gather = (1 - smooth(f.age, 44, 94)) * (1 - fly)
    for i in 0..<4 {
      let k = Float(i)
      let sweep = spin + (.pi / 2) * k
      let loose = gather * (0.75 + 0.24 * sin(2 * spin + k))
      let reach = 0.25 + 0.23 * drift + 0.39 * speed
      phantomSpine(view, up, 22) { u in
        let a = sweep + (2.9 + 0.37 * k) * u
        let spoke = x * cos(a) + y * sin(a)
        let crest = sin(.pi * u)
        let out = size * (1.37 + 0.16 * sin(5 * u + k) - 0.56 * u * u)
        let tail = (1 - u) * (1 - u)
        let root = center - pole * (axial * 0.33 + tail * reach * live)
        var point = root + spoke * out
        let curl = axis * sin(a + k) + near * cos(a + k)
        let source = floor + up * (0.059 + u * 0.56) + curl * (0.58 - 0.17 * u)
        point += (source - point) * ((1 - u) * loose)
        point.y = max(floor.y + 0.064, point.y)
        let width = size * (0.145 + 0.23 * u) * crest
        let tip = smooth(u, 0.27, 0.78)
        let dye = V(0.043, 0.004, 0.14) + V(0.57, 0.12, 0.87) * tip
        return (point, width, dye)
      }
    }
    eclipse(center, pole, x, y, view, size, axial, spin, squeeze)
  }

  // An oblate, ink-black heart with two twisting seams under the skin.
  // Use the ellipsoid gradient so the rim closes as the poles flatten.
  private mutating func eclipse(
    _ center: V, _ pole: V, _ x: V, _ y: V, _ view: V,
    _ r: Float, _ axial: Float, _ spin: Float, _ crush: Float
  ) {
    let sides = 36
    var last = [Vertex](repeating: Vertex(position: center, color: .zero), count: sides)
    var row = last
    for j in 0...26 {
      let latitude = Float(j) * (.pi / 26)
      let h = -cos(latitude)
      let w = j == 26 ? 0 : sin(latitude)
      for i in 0..<sides {
        // Twist the meridians themselves so a hot seam never crawls
        // across the triangle grid as it winds from pole to pole.
        let phi = Float(i) * (.pi / 18)
        let a = phi - 2.26 * h + 0.84 * spin + 0.17 * sin(2 * phi + spin)
        let radial = x * cos(a) + y * sin(a)
        let vein = smooth(cos(2 * phi), 0.55, 1) * w
        let n = normalize(radial * (w * axial) + pole * (h * r))
        let rim = 1 - smooth(dot(n, view), 0.01, 0.51)
        let light = smooth(n.y, -0.81, 0.94)
        let shell = V(0.047, 0.003, 0.13) * (0.15 + light)
        let flare = smooth(cos(2 * phi), 0.95, 1) * w * (0.45 + 0.45 * cos(h * 5 + spin))
        let flicker = V(0.44, 0.041, 0.79) * (vein * (0.38 + 0.62 * light))
        let edge = V(0.49, 0.17, 0.97) + V(0.36, 0.44, 0.15) * vein
        let seam = flicker + V(0.79, 0.31, 0.44) * flare
        let rgb = shell + seam + edge * (rim * rim) + V(0.52, 0.15, 0.53) * crush
        let p = center + pole * (axial * h) + radial * (r * w * (1 + 0.039 * vein))
        row[i] = Vertex(position: p, color: C(simd_min(rgb, V(repeating: 1)), 1))
      }
      if j > 0 { phantomJoin(last, row, view) }
      swap(&last, &row)
    }
  }

  private mutating func rupture(_ t: Float, _ face: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    // Crush into a rosette against the chest, hesitate, then peel it
    // inside out. The lower lobes turn forward as they brush the turf.
    for i in 0..<7 {
      let k = Float(i)
      let age = t - 0.54 * (1 + sin(4 * k))
      let live = smooth(age, 0, 3) * (1 - smooth(age, 9, 19 + 2 * cos(k)))
      guard live > 0.01 else { continue }
      let u = min(1, max(0, (age - 2) / (16 + 2 * sin(k))))
      let travel = u * (2 - u)
      let phase = k * (2 * .pi / 7) - 0.52
      let reach = 0.62 + 0.2 * cos(4.1 * k)
      let angle = phase + 1.37 * travel
      let radial = up * cos(angle) + near * sin(angle)
      let center = face + axis * ((1.22 + 0.25 * cos(k * 5)) * travel - 0.1)
      let tip = i.isMultiple(of: 2) ? V(0.98, 0.36, 0.71) : V(0.49, 0.45, 1.0)
      phantomSpine(view, radial, 18, depth: 0.41) { s in
        let tail = (1 - s) * live
        let a = angle - tail * (1.54 - 0.66 * u)
        let dir = up * cos(a) + near * sin(a)
        let span = 0.25 + reach * travel + 0.16 * live * sin(.pi * s) - 0.14 * tail
        let raw = center + dir * span - axis * (tail * (0.19 + 1.12 * travel))
        let width = (0.072 + 0.061 * travel) * sin(.pi * s) * live
        let dip = max(0, face.y - 0.56 + width - raw.y)
        let point = raw + (up * 1.19 + axis * 0.62) * dip
        let shade = V(0.072, 0.004, 0.22) + tip * smooth(s, 0.32, 0.94)
        return (point, width, shade)
      }
    }

    // Chips tumble away from the bright leading lips on separate arcs.
    for i in 0..<17 {
      let k = Float(i)
      let u = (t - 3 - 1.8 * sin(k)) / (16 + 7 * abs(cos(6 * k)))
      guard u > 0, u < 1 else { continue }
      let angle = k * 2.4
      let dir = axis * cos(angle) + near * sin(angle)
      let size = (0.026 + 0.024 * abs(sin(4.19 * k))) * (1 - smooth(u, 0.62, 1))
      let rise = (0.27 + 0.54 * abs(sin(2 * k))) * 4 * u * (1 - u)
      let p = face + dir * (0.23 + u * 0.91) + axis * (0.71 * u) + up * (rise - 0.51 * u)
      let a = 10 * u + k
      let long = dir * cos(a) + up * sin(a)
      let edge = cross(dir, up) * size
      let depth = cross(long, edge) * 0.59
      let front = Vertex(position: p + long * (size * 1.69), color: C(1, 0.54, 1, 1))
      let back = Vertex(position: p - long * (size * 2.58), color: C(0.053, 0.003, 0.14, 1))
      let waist = [
        Vertex(position: p + edge, color: C(0.42, 0.051, 0.78, 1)),
        Vertex(position: p + depth, color: C(0.86, 0.23, 0.97, 1)),
        Vertex(position: p - edge, color: C(0.11, 0.008, 0.28, 1)),
        Vertex(position: p - depth, color: C(0.26, 0.034, 0.84, 1)),
      ]
      phantomJoin(Array(repeating: back, count: 4), waist, view)
      phantomJoin(waist, Array(repeating: front, count: 4), view)
    }
  }
}

// MARK: - Astonish

extension BattleInk {
  private mutating func astonish(
    _ f: Phantom, _ base: V, _ mark: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let t = f.time
    let creep = smooth(f.age, 26, 93) * f.hold
    let jump = f.open
    let lead = creep + (1 - creep) * jump
    let chase = smooth(t, 0, 10)
    // The sideways kick peaks in the air. Press the turf on the lane
    // at each landing, letting it spring clear between the two hops.
    let land = smooth(t, 11, 14) * (1 - smooth(t, 14, 18))
    let tap = smooth(t, 19, 21) * (1 - smooth(t, 21, 24))
    let wake = mark + axis * (0.36 + 0.083 * smooth(t, 18, 19)) + up * 0.072
    var far = C.zero
    var close = C.zero
    for s: Float in [-1, 1] {
      let lag: Float = s > 0 ? 0 : 5
      let age = f.age - lag
      let gather = smooth(age, 13, 52) * f.hold
      let retract = smooth(t, 6 + lag * 0.4, 19 + lag * 0.6)
      let size = (0.78 * gather + (1 - 0.78 * gather) * jump) * (1 - retract)
      guard size > 0.01 else { continue }

      // The near hand tips its knuckles first. Let both hands scuttle
      // past during the crouch, then rake up on opposite diagonals.
      let feint = smooth(age, 61, 79) * (1 - smooth(age, 83, 103))
      let curl = (0.5 + 0.5 * sin(0.16 * age)) * lead
      let rise = smooth(f.hit, 0.17 * lag, 3.65 + 0.14 * lag) * (1 - retract)
      let fling = smooth(t, 0, 4) * (1 - smooth(t, 5, 13))
      let creepPoint = base + axis * (0.34 + 0.76 * f.stalk + 0.5 * creep + 0.09 * feint)
      let hook = mark + axis * (0.62 * s + 0.29 * chase)
      let spread = 0.43 + 0.14 * lead + 0.12 * fling + 0.08 * curl
      let ground = creepPoint + (hook - creepPoint) * jump + near * (s * spread)
      let high = 0.17 + 0.055 * curl + feint * 0.12 + rise * (0.59 - s * 0.132)
      let palm = ground + up * (size * (high + 0.065 * fling)) + axis * (s * 0.091 * fling)
      let contact = ground - axis * (0.23 * rise) + up * 0.04
      let pulse = size * (0.11 + 0.16 * feint + 0.49 * rise + 0.11 * fling)
      if s > 0 { close = C(contact, pulse) } else { far = C(contact, pulse) }
      let wrist = contact - axis * (0.67 * size) + near * (s * 0.17 * size) - up * 0.026
      phantomHand(palm, wrist, axis, near, view, s, size, rise, fling, age, t)
    }
    bend(axis, far, close, C(wake, 0.59 * land + 0.16 * tap))
    if t > 0 { startledDrops(t, mark, axis, near, view) }
  }

  private mutating func phantomHand(
    _ palm: V, _ wrist: V, _ axis: V, _ near: V, _ view: V,
    _ s: Float, _ size: Float, _ rise: Float, _ fling: Float, _ age: Float, _ t: Float
  ) {
    let up = V(0, 1, 0)
    let indigo = V(0.064, 0.021, 0.215)
    let blue = V(0.068, 0.21, 0.65)
    let mint = V(0.34, 1.0, 0.84)
    let tilt = 0.18 + 1.35 * rise + s * 0.39 * fling
    let reach = axis * cos(tilt) + up * sin(tilt)
    let fan = up * cos(tilt) - axis * sin(tilt)
    let across = normalize(near * (1 - rise) + fan * (rise * s))
    let bend = normalize(fan * (1 - rise) - near * (rise * s))
    let heel = palm - reach * (0.118 * size)
    // A twisted, narrowing wrist unspools from the crease in the grass.
    phantomSpine(view, near, 13) { u in
      let swell = sin(.pi * u)
      let turn = near * (s * 0.125) + axis * (0.13 * cos(4 * u))
      let p = wrist + (heel - wrist) * u + turn * (swell * size)
      let width = size * (0.096 * u + 0.022 * swell * swell)
      return (p, width, indigo * (0.39 + 0.67 * u))
    }

    // Split the smoky cuff into two free ends. They lag the turn of
    // the wrist, then run down its length as the palm closes.
    for sign: Float in [-1, 1] {
      let start = wrist + near * (sign * size * 0.21)
      let roll = age * 0.104 + max(0, t) * 0.32
      phantomSpine(view, near, 12, depth: 0.44) { u in
        let a = 5.2 * u + roll
        let width = 0.039 * size * sin(.pi * u)
        let out = near * (0.12 * sign * sin(a)) + up * (0.08 + sign * 0.097 * cos(a))
        let p = start + (heel - start) * u + out * (size * sin(.pi * u))
        return (p, width, indigo + blue * (0.74 * u))
      }
    }
    // Three hooked digits. The knuckles separate in a cascade. The last
    // phalanx briefly overshoots the palm, then curls back into shadow.
    for i in -1...1 {
      let k = Float(i)
      let crook = 0.5 + 0.5 * sin(0.21 * age + 1.84 * k)
      let pause = 0.51 * (1 + k)
      let unfurl = smooth(t, -2 + pause, 1 + pause) * (1 - smooth(t, 5, 11))
      let knuckle = palm + (reach * (0.125 - 0.034 * abs(k)) + across * (0.104 * k)) * size
      let span = 0.29 + 0.13 * unfurl - 0.073 * abs(k)
      let sweep = k * (0.072 + 0.155 * unfurl)
      let curl = 0.119 + 0.069 * crook - 0.132 * unfurl
      phantomSpine(view, across, 11, depth: 0.81) { u in
        let hook = smooth(u, 0.52, 1)
        let length = span * u - curl * hook * 0.53
        let grip = curl * (sin(.pi * u) * 0.58 - 0.58 * hook) + 0.074 * unfurl * hook
        let finger = reach * length + across * (sweep * (u - 0.39 * hook)) + bend * grip
        let radius = 0.055 * (1 + 0.16 * sin(3 * .pi * u)) * (1 - u * u)
        let nail = smooth(u, 0.28, 0.78)
        let hue = indigo + blue * (0.55 * u) + mint * (nail * (0.65 + 0.35 * unfurl))
        return (knuckle + finger * size, radius * size, hue)
      }
    }
    // The thumb opposes the fingers, with the pad turned in on the reveal.
    let thumb = palm - across * (0.105 * size)
    phantomSpine(view, reach, 9, depth: 0.8) { u in
      let pad = across * (-0.155 * u) + reach * (0.192 * u * u) + bend * (0.077 * u)
      return (thumb + pad * size, 0.071 * size * (1 - u * u), indigo + mint * smooth(u, 0.45, 1))
    }
    phantomSpine(view, across, 10, depth: 0.66) { u in
      let p = palm + reach * ((u - 0.5) * 0.34 * size)
      let swell = sqrt(4 * u * (1 - u))
      let width = size * (0.117 + 0.082 * u) * swell
      return (p, width, indigo + blue * (0.44 * u * u))
    }
  }

  // The two sweat beads in the battle script launch from opposite temples.
  // Stretch along velocity and let gravity turn the point over at the apex.
  private mutating func startledDrops(_ t: Float, _ mark: V, _ axis: V, _ near: V, _ view: V) {
    let up = V(0, 1, 0)
    let halfLight = normalize(view + up * 0.96)
    for s: Float in [-1, 1] {
      let start: Float = s > 0 ? 1 : 2.5
      let source = mark + up * 0.79 + near * (0.29 * s) - axis * 0.086
      let dir = normalize(near * s + axis * (0.51 + 1.28 * s))
      let span = 18 + s
      let u = (t - start) / span
      guard u > 0, u < 1.41 else { continue }
      let height = 0.72 + 0.085 * s
      let distance = 0.86 + 0.12 * s
      let speed = dir * distance + up * (4 * height * (1 - 2 * u) - 0.74)
      let end = source + dir * distance - up * 0.74
      if u < 1 {
        let center = source + (end - source) * u + up * (4 * height * u * (1 - u))
        let size = smooth(u, 0, 0.13) * (1 - 0.48 * smooth(u, 0.49, 1))
        let direction = normalize(speed)
        let side = normalize(cross(direction, up))
        // Shorten against the turf before the bead splits on landing.
        let long = min(center.y - mark.y, 0.115 * size * (0.66 + 0.18 * length(speed)))
        let radius = min(center.y - mark.y, 0.068 * size)
        let y = cross(direction, side)
        var row = [Vertex](repeating: Vertex(position: center, color: .zero), count: 12)
        var last = row
        for j in 0...9 {
          let a = Float(j) * (.pi / 9)
          let h = -cos(a)
          let spread = (j == 9 ? 0 : sin(a)) * (0.81 + 0.38 * h)
          for i in row.indices {
            let angle = Float(i) * (.pi / 6)
            let radial = side * cos(angle) + y * sin(angle)
            let n = normalize(radial * spread + direction * (h - 0.24))
            let rim = 1 - smooth(dot(view, n), 0, 0.51)
            let shine = smooth(dot(n, halfLight), 0.72, 0.96)
            let sky = V(0.037, 0.63, 0.94) * (0.37 + 0.43 * n.y + 0.23 * rim)
            let rgb = sky + V(0.74, 1, 1) * (0.5 * rim + shine)
            let p = center + radial * (radius * spread) + direction * (long * h)
            row[i] = Vertex(position: p, color: C(simd_clamp(rgb, .zero, V(repeating: 1)), 0.93))
          }
          if j > 0 { phantomJoin(last, row, view) }
          swap(&row, &last)
        }
      } else {
        let bounce = (u - 1) / 0.41
        for j in -1...1 {
          let ray = dir + cross(dir, up) * (1.47 * Float(j))
          let p = end + ray * (0.18 * bounce) + up * (0.46 * bounce * (1 - bounce))
          let r = 0.041 * (1 - bounce)
          phantomSpine(view, ray, 4, depth: 1) { z in
            (p + up * ((z - 0.5) * r * 2), r * sin(.pi * z), V(0.41 + 0.44 * z, 0.94, 1))
          }
        }
      }
    }
  }
}
