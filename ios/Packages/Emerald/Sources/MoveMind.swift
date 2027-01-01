import simd

// Only the HP edge can release the grip or call back the eye. All three
// landings are on the display clock, even if announcement age is frozen.
private let lotusLanding: Float = 8
private let irisStrike: Float = 7
private let hourStrike: Float = irisStrike + 8

private func mindArc(_ time: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (time - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  func poseMind(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let delta: Pose
    switch move.rawValue {
    case "psychic":
      if !casting && missed { return true }
      delta = casting ? psychicCast(h) : psychicGrip(h)
    case "future sight":
      if !casting && h < 0 { return true }
      delta = casting ? sightCast(h) : sightRecoil(h)
    default: return false
    }
    p.position += V2(forward.y, -forward.x) * delta.position.x + forward * delta.position.y
    p.yaw += delta.yaw
    p.tilt += delta.tilt
    p.lift += delta.lift
    p.action += delta.action
    p.flash += delta.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 61)
      p.lift += 0.57 * smooth(h, 33, 78)
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  // Meditite cups both hands at 39, pushes at 62 and conducts with one
  // wrist from 74. Spinda's sighting turn crosses the same beats.
  private func psychicCast(_ h: Float) -> Pose {
    let free = 1 - smooth(h, 0, 10)
    let gather = timeline.envelope(.announce, 5, 39, 44, 64) * free
    let send = timeline.envelope(.announce, 43, 62, 68, 96) * free
    let lead = timeline.envelope(.announce, 45, 72, 220, 260) * (1 - smooth(h, 12, 32))
    let hold = timeline.envelope(.announce, 74, 111, 215, 260) * free
    let pull = sin((age + max(h, 0) - 86) * 0.115) * hold
    let cut = smooth(h, 0, 5) * (1 - smooth(h, 7, 17))
    let catchUp = smooth(h, 9, 17) * (1 - smooth(h, 18, 32))
    let turn = 0.32 * gather - 0.23 * send + 0.11 * pull - 0.17 * cut
    var p = Pose(position: .zero, yaw: side * turn)
    p.position.y = -0.11 * gather + 0.39 * lead + 0.054 * send + 0.12 * cut - 0.05 * catchUp
    p.position.x = side * (0.047 * gather - 0.065 * lead + 0.038 * pull)
    p.tilt = 0.13 * gather + 0.18 * send - 0.14 * hold + 0.25 * cut - 0.11 * catchUp
    p.action.x = 0.22 * gather + 0.083 * send + 0.18 * cut
    p.action.y = 0.76 * send + 0.37 * hold + 0.24 * cut
    p.action.z = side * (0.10 * gather - 0.086 * send - 0.051 * pull)
    p.lift = 0.11 * mindArc(age, 44, 70) * free + 0.079 * mindArc(h, 12, 32)
    p.lift += 0.41 * abs(p.tilt) + 0.22 * abs(p.action.z)
    p.flash = 0.19 * send + 0.12 * hold + 0.25 * cut
    return p
  }

  fileprivate var uproot: Float { timeline.envelope(.announce, 84, 122, 216, 260) }

  fileprivate func psychicGrip(_ h: Float) -> Pose {
    let brace = timeline.envelope(.announce, 57, 83, 86, 105) * (1 - smooth(h, 0, 5))
    let phase = (age + max(0, h) - 86) * 0.115
    let drop = min(1, max(0, (h - 2) / (lotusLanding - 2)))
    let held = uproot * (1 - drop * drop)
    let swing = held * sin(phase)
    let lift = smooth(h, 0, 3) * (1 - drop * drop)
    let t = h - lotusLanding
    let fold = smooth(t, -2, 1) * (1 - smooth(t, 2, 7))
    let bounce = mindArc(t, 2, 12) * (knockout ? 0.28 : 1)
    let settle = smooth(t, 9, 12) * (1 - smooth(t, 13, 19))
    let back = knockout ? 0 : mindArc(t, 14, 28)
    let pitch = -0.20 * held + 0.12 * swing + 0.12 * fold - 0.24 * bounce + 0.082 * settle
    var p = Pose(position: .zero, yaw: side * (0.42 * swing - 0.29 * lift + 0.36 * bounce))
    // The last drop accelerates all the way into the turf. Keep the
    // landing mark through the compression, then spring off it backwards.
    let catchUp = smooth(h, 0, 6)
    let grip = timeline.envelope(.announce, 68, 114, 216, 260)
    let drag = (grip + (1 - grip) * catchUp) * (1 - smooth(t, 2, 13))
    let draw = uproot * (1 - smooth(h, 3, lotusLanding))
    let reach = 0.48 + 0.13 * smooth(age, 106, 174)
    let skid = smooth(t, 2, 13) * (knockout ? 1 : 1 - smooth(t, 14, 28))
    p.position.y = reach * drag + 0.17 * draw + 0.043 * swing - 0.13 * skid
    p.position.x = side * (0.12 * swing - 0.11 * bounce + 0.042 * back)
    p.tilt = pitch - 0.068 * brace - 0.11 * back
    p.action.x = 0.14 * brace + 0.17 * lift + 0.32 * fold + 0.16 * settle
    p.action.z = side * (0.16 * swing - 0.14 * bounce + 0.057 * back)
    p.lift = (0.41 + 0.067 * cos(phase)) * held + 0.11 * lift
    let sole = 0.40 * abs(p.tilt) + 0.23 * abs(p.action.z)
    p.lift += 0.17 * bounce + 0.095 * back + sole * (1 - 0.63 * held)
    p.flash = 0.24 * lift + 0.39 * fold
    return p
  }

  // The forecast is a complete gesture. Close the eye and return to
  // guard even when this beat never receives a damage event.
  private func sightCast(_ h: Float) -> Pose {
    let free = 1 - smooth(h, 0, 13)
    let set = timeline.envelope(.announce, 5, 36, 40, 65) * free
    let turn = timeline.envelope(.announce, 39, 72, 81, 116) * free
    let fan = timeline.envelope(.announce, 61, 98, 114, 153) * free
    let seal = timeline.envelope(.announce, 116, 134, 136, 158) * free
    let advance = timeline.envelope(.announce, 43, 76, 122, 161) * free
    var p = Pose(position: .zero, yaw: side * (0.37 * set - 0.43 * turn + 0.14 * seal))
    p.position.y = -0.091 * set + 0.18 * advance + 0.061 * seal
    p.position.x = side * (0.065 * set - 0.082 * turn)
    p.tilt = 0.14 * set - 0.21 * turn + 0.072 * fan + 0.12 * seal
    p.action.x = 0.18 * set + 0.13 * seal
    p.action.y = 0.44 * turn + 0.41 * fan
    p.action.z = side * (0.088 * set - 0.12 * turn)
    p.lift = 0.39 * abs(p.tilt) + 0.23 * abs(p.action.z) + 0.13 * turn + 0.069 * fan
    p.flash = 0.14 * turn + 0.22 * seal
    return p
  }

  fileprivate func sightRecoil(_ h: Float) -> Pose {
    let t = h - irisStrike
    let u = h - hourStrike
    let first = smooth(t, 0, 2) * (1 - smooth(t, 3, 8))
    let twist = mindArc(t, 1, 8)
    let second = smooth(u, 0, 2) * (1 - smooth(u, 3, 9))
    let arc = mindArc(u, 1, 11)
    let plant = smooth(u, 8, 11) * (1 - smooth(u, 12, 16))
    let step = knockout ? 0 : mindArc(u, 12, 22)
    let skid = 0.14 * smooth(t, 0, 6) + 0.30 * smooth(u, 0, 9)
    var p = Pose(position: .zero, yaw: side * (0.34 * twist - 0.46 * arc + 0.13 * step))
    p.position.y = -skid * (knockout ? 1 : 1 - smooth(u, 12, 22))
    p.position.x = side * (0.095 * twist - 0.128 * arc)
    p.tilt = 0.16 * first - 0.12 * twist - 0.26 * arc + 0.109 * plant - 0.076 * step
    p.action.x = 0.24 * first + 0.18 * second + 0.22 * plant
    p.action.z = side * (0.17 * twist - 0.23 * arc + 0.068 * step)
    p.lift = 0.077 * twist + 0.19 * arc + 0.091 * step
    p.lift += 0.39 * abs(p.tilt) + 0.23 * abs(p.action.z)
    p.flash = 0.33 * first + 0.44 * second
    return p
  }
}

private extension Pose {
  // Undo the exact .52 pitched socket used by BattleInk.update. A sample at
  // a landing can then be reconstructed even when the display skips that tick.
  func mindOffset(_ forward: BattleInk.V, height: Float = 0.52) -> BattleInk.V {
    let across = BattleInk.V(forward.z, 0, -forward.x)
    let z = position.y + height * sin(tilt) * cos(yaw)
    let x = position.x + height * sin(tilt) * sin(yaw)
    return forward * z + across * x + BattleInk.V(0, lift + height * cos(tilt), 0)
  }
}

extension BattleInk {
  mutating func drawMind(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "psychic":
      if !beat.missed { psychic(beat, root, target, axis, view) }
    case "future sight":
      if !beat.missed { futureSight(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  // A cut spindle with four kite faces on each end. The ink pass tests
  // against the fighters but has no depth writes of its own.
  private mutating func mindFacet(
    _ p: V, _ point: V, _ across: V, _ depth: V, _ view: V, _ dark: C, _ light: C
  ) {
    let sun = V(-0.57, 0.77, 0.29)
    var a = across
    for b in [depth, -across, -depth, across] {
      for tip in [point, -point] {
        var n = cross(b - a, tip - a)
        if dot(n, a) < 0 { n = -n }
        guard dot(n, view) > 0 else { continue }
        let shine = max(0, dot(normalize(n), sun))
        let edge = dark + (light - dark) * (0.13 + 0.59 * shine)
        let cap = dot(tip, point) > 0 ? light : dark
        vertices.append(Vertex(position: p + a, color: edge))
        vertices.append(Vertex(position: p + b, color: edge))
        vertices.append(Vertex(position: p + tip, color: cap))
      }
      a = b
    }
  }

  private mutating func psychic(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let t = beat.age
    let hit = h - lotusLanding
    guard hit < 28 else { return }
    let up = V(0, 1, 0)
    let side = cross(axis, up)
    let release = smooth(h, 0, 5)
    let grow = beat.timeline.envelope(.announce, 10, 42, 219, 260)
    let weight = grow + (1 - grow) * release
    guard weight > 0 else { return }
    let time = t + max(0, h)
    let phase = (time - 86) * 0.115
    let fly = smooth(t, 44, 88)
    let arrive = fly + (1 - fly) * release
    let bow = 4 * arrive * (1 - arrive)
    let open = beat.timeline.envelope(.announce, 54, 94, 226, 260) * (1 - release) + release
    let pinch = smooth(h, 0, 4) * (1 - smooth(h, 4, lotusLanding))
    let split = smooth(hit, -4, 2)
    let palm = root + axis * (0.48 + 0.13 * grow) + up * 0.64 + side * (0.047 * beat.side)
    let home = target - beat.psychicGrip(h).mindOffset(-axis)
    let plant = beat.psychicGrip(lotusLanding).mindOffset(-axis, height: 0)
    let floor = V(home.x + plant.x, 0.063, home.z + plant.z)
    let carried = beat.psychicGrip(min(h, lotusLanding)).mindOffset(-axis, height: 0)
    let foot = V(home.x + carried.x, floor.y + carried.y * 0.94, home.z + carried.z)
    let center = palm + (foot - palm) * arrive + up * (0.14 * bow)
    let rose = C(1, 0.068, 0.49, 1)
    // The pressure wave and turf kick share the planted mark. Let the
    // underside of the rising cup cast moving bands back up the body.
    let recoil = smooth(hit, 0, 18)
    let kick = smooth(hit, -2, 1) * (1 - smooth(hit, 5, 22))
    let draw = beat.uproot * (1 - smooth(h, 3, 8))
    let glow = (0.24 * weight + 0.36 * bow) * (1 - smooth(hit, -2, 5))
    if hit >= 0 && hit < 24 {
      illuminate(Impact(source: C(floor + up * 0.13, hit + 1),
        impulse: C(normalize(axis * 0.38 - up), 1), tint: rose))
    } else {
      illuminate(Impact(tint: rose))
    }
    bend(axis, C(center + up * (0.19 + 0.19 * open), glow),
      C(foot + axis * (0.39 * cos(phase)) + up * 0.71, 0.29 * draw),
      C(floor + axis * (1.17 * recoil), 0.86 * kick))

    // Far petals first. The near lip stays low so that the feet clear it
    // in silhouette. Every petal keeps its own fold when the cup bursts.
    let turn = 0.026 * time + fly * 2.14 + 0.32 * pinch + 0.032 * max(hit, 0)
    let petals = (0..<8).map { i -> V in
      let a = Float(i) * (.pi / 4) + turn
      return axis * cos(a) + side * sin(a)
    }
    for i in petals.indices.sorted(by: { dot(petals[$0], view) < dot(petals[$1], view) }) {
      let ray = petals[i]
      let k = Float(i)
      let f = max(0, hit - 0.37 * k) / (20 + 4 * sin(k * 3.7))
      guard f < 1 else { continue }
      let near = smooth(dot(ray, view), 0.08, 0.86)
      let length = 0.90 + 0.13 * cos(k * .pi) + 0.071 * sin(phase + k)
      let height = (0.33 + open * (length - 0.33)) * (1 - 0.57 * near * open)
      let squeeze = pinch + 0.19 * beat.uproot * sin(phase) * (1 - release)
      let alpha = weight * (1 - smooth(f, 0.45, 1))
      let pulse = smooth(cos(2 * (turn + k * .pi / 4) - time * 0.21), 0.09, 1)
      // The far side hooks in behind the ankles. The petals on the
      // caster's side have room to sweep back along the lane.
      let reach = 1 - 0.23 * open * max(0, dot(ray, axis))
      lotusPetal(center, ray, reach, height, open, squeeze, split, f, alpha, pulse,
        i.isMultiple(of: 2))

      // The gold anthers draw in to a single point under the heels,
      // then pop out between the separating petals.
      let u = max(0, hit / (13 + 4 * sin(2.4 * k)))
      let seed = open * weight * (1 - smooth(u, 0.54, 1))
      if seed > 0 {
        let out = ray * 0.924 + cross(up, ray) * 0.383
        let ring = (0.29 - 0.21 * pinch) * (1 - smooth(hit, -3, 0))
        let span = ring + reach * u * (1.72 - 0.83 * u)
        let rise = (0.16 + 0.045 * pulse) * (1 - split) + u * (1 - u) * (1.6 + 0.57 * cos(k))
        let tip = center + out * span + up * rise
        let tangent = cross(out, up)
        let edge = tangent * (0.03 * seed)
        let gold = C(1, 0.46, 0.018, seed)
        let sun = C(1, 1, 0.69, seed)
        let root = center + out * (span * (0.25 + 0.59 * u))
        let stem = root + (tip - root) * 0.47 + tangent * (0.071 * seed)
        strip([root, stem, tip], [.zero, edge, edge * 0.46], gold, 1)
        mindFacet(tip, up * (0.058 * seed), edge, out * (0.031 * seed), view, gold, sun)
      }
    }
    psychicSod(floor, axis, side, view, time, hit, beat.uproot)
  }

  private mutating func lotusPetal(
    _ base: V, _ ray: V, _ reach: Float, _ height: Float, _ open: Float, _ squeeze: Float,
    _ split: Float, _ fly: Float, _ power: Float, _ pulse: Float, _ outer: Bool
  ) {
    let up = V(0, 1, 0)
    let tangent = cross(up, ray)
    let fall = 4 * fly * (1 - fly)
    let spread = fly * (2 - fly)
    let curl: Float = outer ? 0.45 : 0.30
    let pink = outer ? C(0.99, 0.044, 0.34, power) : C(0.57, 0.08, 0.98, power)
    let dusk = C(0.15, 0.009, 0.29, power * 0.82)
    let sun = C(1, 0.79 + 0.21 * pulse, 0.55 + 0.45 * pulse, power)
    var spine = [V]()
    var widths = [V]()
    var left = V.zero
    var right = V.zero
    var rim = V.zero
    for j in 0...14 {
      let u = Float(j) / 14
      let belly = 4 * u * (1 - u)
      let curve = 0.62 * u + 0.38 * u * u
      let bend = (0.16 + open * 0.23) * belly - 0.12 * squeeze * u
      let r = 0.023 + open * (0.037 + 0.38 * u) + bend
      let flat = 0.061 + 0.78 * u
      let radius = (r + (flat - r) * split) * (1 - spread) + (0.82 + 0.25 * u) * spread
      let y = height * curve * (1 + 0.12 * squeeze) * (1 - split)
      let toss = fall * (0.29 + 0.18 * height + (u - 0.5) * 0.38 * cos(fly * 6))
      let twist = curl * (open * u + 0.79 * spread)
      let out = ray * cos(twist) + tangent * sin(twist)
      let around = tangent * cos(twist) - ray * sin(twist)
      let p = base + out * (radius * reach) + up * (y + 0.115 * split * belly + toss)
      let width = (0.068 + 0.123 * open) * belly * power * (1 - 0.72 * spread)
      let roll = curl * (u - 0.5) + fly * 5.7
      let across = around * cos(roll) + up * sin(roll)
      let edge = across * width
      let fold = (out * (1 - split) + up * split) * (width * 0.46)
      let keel = p + fold
      let lip = p + edge * 0.89
      if let last = spine.last {
        quad(left, p - edge, keel, last, dusk, pink)
        quad(last, keel, lip, rim, sun, pink)
        quad(rim, lip, p + edge, right, pink, sun)
      }
      left = p - edge
      right = p + edge
      rim = lip
      spine.append(keel)
      widths.append(edge * 0.53)
    }
    strip(spine, widths, C(1, 0.23, 0.54, power * (0.28 + 0.61 * pulse)), 1)
  }

  // Little wedges of sod tear loose roots first. The outside pieces lag
  // the victim and bounce once, with the blades still turning in the air.
  private mutating func psychicSod(
    _ base: V, _ axis: V, _ side: V, _ view: V, _ time: Float, _ hit: Float, _ amount: Float
  ) {
    guard amount > 0 else { return }
    let up = V(0, 1, 0)
    for i in 0..<13 {
      let k = Float(i)
      let drop = max(0, (hit + 3 - 1.9 * sin(k)) / (8 + 2 * cos(k * 2.1)))
      guard drop < 2.1 else { continue }
      let lift = smooth(amount, 0.024 * k, 0.44 + 0.039 * k)
      let size = lift * (0.046 + 0.032 * abs(sin(k * 4))) * (1 - smooth(drop, 1.36, 2.1))
      guard size > 0.001 else { continue }
      let a = k * 2.4 - 0.026 * (time - 86) * lift
      let out = axis * cos(a) + side * sin(a)
      let edge = cross(out, up)
      let h = (0.34 + 0.22 * sin(k * 4.7 + time * 0.084)) * lift * max(0, 1 - drop * drop)
      let y = h + 0.12 * mindArc(drop, 1, 1.83)
      let p = base + out * (0.66 + 0.11 * sin(k) + 0.15 * drop) + up * (size + y)
      let spin = 0.76 * sin(k + time * 0.083) * lift + drop * 5.7
      let normal = up * cos(spin) + out * sin(spin)
      let along = out * cos(spin) - up * sin(spin)
      let shadow = C(0.12, 0.04, 0.026, 1)
      let clay = C(0.54, 0.26, 0.075, 1)
      mindFacet(p, normal * size, along * size, edge * size * 0.76, view, shadow, clay)
      for s: Float in [-1, 1] {
        let stem = p + normal * (0.64 * size)
        let blade = (normal * (1.03 + s * 0.37) + edge * (0.61 * s)) * size
        let rib = stem + blade * 0.42 + along * (0.18 * size)
        let lip = edge * (0.22 * size)
        let leaf = C(0.13, 0.39, 0.035, 1)
        let lime = C(0.77, 0.96, 0.18, 1)
        quad(stem - lip, stem, rib, stem + blade, leaf, lime)
        quad(stem, stem + lip, stem + blade, rib, lime, leaf)
      }
    }
  }
}

extension BattleInk {
  // The eye is built in the battle plane. Its dome, lids and tilted
  // escapement keep their depth and orientation through a camera move.
  private mutating func futureSight(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let t = beat.age
    let h = beat.impact
    let first = h - irisStrike
    let second = h - hourStrike
    guard second < 21 else { return }
    let call = smooth(h, 0, 4)
    let forecast = beat.timeline.envelope(.announce, 13, 54, 134, 159)
    let power = forecast + (1 - forecast) * call
    guard power > 0 else { return }
    let up = V(0, 1, 0)
    let broad = cross(axis, up) * beat.side
    let advance = smooth(t, 36, 98)
    let seal = smooth(t, 118, 147)
    let yaw = (0.63 * advance - 0.32 - 0.45 * seal) * (1 - call) + 0.31 * call
    let gaze = broad * cos(yaw) + axis * sin(yaw)
    let long = axis * cos(yaw) - broad * sin(yaw)
    let front = normalize(gaze + up * 0.29)
    let high = normalize(up - gaze * 0.29)
    let home = target - beat.sightRecoil(h).mindOffset(-axis)
    let socket = home + up * 0.52
    let strike = socket - axis * 0.21 + broad * 0.22 + up * 0.063
    let returnHit = home + beat.sightRecoil(hourStrike).mindOffset(-axis)
    let lift = returnHit - axis * 0.23 + broad * 0.21
    let under = lift - axis * 0.86 - up * 0.27
    let brow = root + axis * (0.51 + 0.27 * power) + up * 0.76
    let watch = socket - axis * 0.96 + up * 0.72
    let aim = brow + (watch - brow) * advance + up * (0.17 * mindArc(t, 44, 102))
    let rest = aim + axis * (0.17 * seal) - up * (0.22 * seal)
    let center = rest + (watch - rest) * call
    let tick = beat.timeline.envelope(.announce, 65, 74, 75, 87)
    let tock = beat.timeline.envelope(.announce, 94, 102, 103, 115)
    let blink = 0.28 * tick + 0.52 * tock
    let unfurl = beat.timeline.envelope(.announce, 27, 64, 118, 135) * (1 - blink)
    let aperture = (unfurl + (1 - unfurl) * call) * (1 - smooth(h, 4, 8))
    let size = power * (1 - smooth(h, 6, 11))
    let gold = C(1, 0.51, 0.054, 1)
    let ice = C(0.055, 0.78, 1, 1)
    let after = second >= 0
    let elapsed = after ? second : first
    let thrust = after ? lift - under : strike - watch
    let color = after ? ice : gold
    if elapsed >= 0 && h < 33 {
      illuminate(Impact(source: C(after ? lift : strike, elapsed + 1),
        impulse: C(normalize(thrust), after ? 0.94 : 0.72), tint: color))
    } else {
      illuminate(Impact(tint: color))
    }
    let sweep = smooth(first, 0, 5)
    let chase = smooth(second, -4, 0)
    let kick = smooth(second, -1, 2) * (1 - smooth(second, 5, 18))
    bend(axis, C(center, (0.14 + 0.29 * blink) * size),
      C(under + (lift - under) * chase, 0.69 * sweep * (1 - smooth(second, 0, 6))),
      C(lift + axis * (1.18 * smooth(second, 0, 16)), 0.82 * kick))

    // Each tick runs just past its stop and rocks back. At contact the
    // hours run backwards, gathering into a fan below the first cut.
    let click = smooth(t, 63, 73) + smooth(t, 92, 101) + 0.16 * (tick + tock)
    let turn = (click - 1.57 * (1 - advance) + 1.8 * seal) * (.pi / 6)
    let rewind = turn * (1 - call) - 2.3 * smooth(h, 4, 12)
    sightHours(center, long, high, front, view, under, lift, power, rewind, h)

    if size > 0 {
      for sign: Float in [-1, 1] {
        sightLid(center, long, high * sign, front, size, aperture, sign > 0)
      }
    }
    let fire = smooth(first, -3, 0)
    if aperture > 0 {
      let glance = smooth(t, 51, 75) * 0.18 - 0.09
      // Let the lower lid carry the iris back to the seam as the forecast closes.
      let look = long * glance - high * (0.034 * advance * unfurl)
      let lens = center + front * 0.075 + look * (1 - call)
      let pupil = lens + (strike - lens) * fire
      let wide = 0.186 * size * (1 + 0.14 * tick - 0.27 * tock)
      sightIris(pupil, long, high, front, wide, aperture, power)
    }
    // The iris falls first. Eight ticks later the hour marks drive back
    // up through the other diagonal and carry the feet clear of the turf.
    sightHand(watch, strike, broad, first, view, gold)
    sightHand(under, lift, broad, second, view, ice)
  }

  private mutating func sightLid(
    _ p: V, _ axis: V, _ high: V, _ front: V, _ scale: Float, _ open: Float, _ upper: Bool
  ) {
    let back = C(0.025, 0.018, 0.155, scale)
    let bronze = C(0.64, 0.16, 0.022, scale)
    let honey = C(1, 0.62, 0.054, scale)
    let rim = C(1, 0.96, 0.59, scale)
    let glass = C(0.021, 0.16, 0.36, 0.73 * scale * open)
    let shadow = C(0.016, 0.013, 0.12, 0.97 * scale * open)
    var outside = V.zero
    var crest = V.zero
    var edge = V.zero
    var inside = V.zero
    var seam = V.zero
    for i in 0...24 {
      let x = Float(i) / 12 - 1
      let arch = 1 - x * x
      let tip = x * (0.025 - 0.085 * arch)
      let y = open * (0.25 * arch + tip * (upper ? 1 : -1))
      let center = p + (axis * (x * 0.53) + high * y + front * (0.105 * arch)) * scale
      let width = (upper ? Float(0.076) : 0.057) * (0.95 - 0.66 * x * x) * scale
      let outer = center + high * width
      let ridge = center + high * (0.39 * width) + front * (0.84 * width)
      let lip = center + front * (0.37 * width)
      let inner = center - high * (width * 0.45 * open) - front * (1.65 * width)
      let middle = center - high * (open * 0.25 * arch * scale) - front * (0.11 * scale * arch)
      if i > 0 {
        quad(seam, middle, inner, inside, glass, shadow)
        quad(inside, inner, lip, edge, back, bronze)
        quad(outside, outer, ridge, crest, upper ? honey : bronze, rim)
        quad(crest, ridge, lip, edge, honey, bronze)
      }
      outside = outer
      crest = ridge
      edge = lip
      inside = inner
      seam = middle
    }
  }

  // Lathe the lapis setting, fluted turquoise iris and convex pupil.
  // Closing the lids retracts the whole lens into the seam.
  private mutating func sightIris(
    _ p: V, _ axis: V, _ high: V, _ front: V, _ radius: Float, _ open: Float, _ power: Float
  ) {
    let night = C(0.008, 0.013, 0.082, power)
    let mint = C(0.39, 1, 0.87, power)
    let amber = C(1, 0.51, 0.063, power)
    let pearl = C(1, 1, 0.89, power)
    let z = front * (radius * open)
    let x = axis * radius
    let y = high * (radius * open)
    var a = x
    for i in 1...24 {
      let angle = Float(i) * (.pi / 12)
      let b = x * cos(angle) + y * sin(angle)
      let ringA = p + a * 0.84 + z * 0.47
      let ringB = p + b * 0.84 + z * 0.47
      let rimA = p + a * 0.69 + z * 0.63
      let rimB = p + b * 0.69 + z * 0.63
      let pupilA = p + a * 0.38 + z * 0.83
      let pupilB = p + b * 0.38 + z * 0.83
      let blue = C(0.021, i.isMultiple(of: 2) ? 0.39 : 0.17, 0.72, power)
      quad(p + a, p + b, ringB, ringA, night, blue)
      quad(ringA, ringB, rimB, rimA, amber, pearl)
      quad(rimA, rimB, pupilB, pupilA, blue, mint)
      quad(pupilA, pupilB, p + z, p + z, night, night)
      a = b
    }
    let shine = p + z * 0.92 + y * 0.24 - x * 0.23
    quad(shine - x * 0.12, shine - y * 0.16, shine + x * 0.12, shine + y * 0.16, mint, pearl)
  }

  private mutating func sightHours(
    _ center: V, _ axis: V, _ high: V, _ front: V, _ view: V,
    _ under: V, _ lift: V, _ power: Float, _ turn: Float, _ h: Float
  ) {
    let up = V(0, 1, 0)
    let second = h - hourStrike
    for i in 0..<12 {
      let k = Float(i)
      let a = (k - 6) * (.pi / 6)
      let angle = a + turn
      let cardinal = i.isMultiple(of: 3)
      let dial = axis * (0.61 * cos(angle)) + high * (0.398 * sin(angle))
      let curl = front * (0.17 * cos(angle + 0.87))
      let gather = smooth(h, 3 + 0.22 * k, 10 + 0.12 * k)
      let send = smooth(second, -4 + 0.083 * k, 0)
      let fan = under - axis * (0.17 * cos(a)) + front * (0.33 * sin(a)) + up * (0.072 * cos(a))
      let origin = center + (dial + curl) * power
      let nest = origin + (fan - origin) * gather
      let flight = nest + (lift - nest) * send
      let u = max(0, second / (17 + 3 * sin(2.4 * k)))
      guard u < 1 else { continue }
      let crest = 4 * u * (1 - u)
      let drift = axis * (0.21 + 0.53 * cos(a)) + front * (0.73 * sin(a))
      let arc = up * (crest * (0.62 + 0.27 * cos(4 * a)) - 0.21 * u * u)
      let p = flight + drift * (u * (2 - u)) + arc
      // Swing each marker about its short axis into the rising cut.
      // Interpolating opposite tips directly would collapse the jewel.
      let needle = normalize(lift - fan)
      let incline = atan2(dot(needle, high), dot(needle, axis))
      let sweep = angle + (incline - angle) * gather + (5 + 2 * sin(a)) * u
      let pitch = asin(dot(needle, front)) * gather
      let radial = axis * cos(sweep) + high * sin(sweep)
      let side = high * cos(sweep) - axis * sin(sweep)
      let along = radial * cos(pitch) + front * sin(pitch)
      let normal = front * cos(pitch) - radial * sin(pitch)
      let scale = power * (1 - smooth(u, 0.51, 1))
      let span: Float = (cardinal ? 0.103 : 0.059) + gather * 0.027 + 0.115 * send
      let width: Float = (cardinal ? 0.052 : 0.031) * scale
      let back = C(0.061, 0.039, 0.20, scale)
      let sun = C(1, 0.64, 0.062, scale)
      let frost = C(cardinal ? 0.89 : 0.12, 0.95, 1, scale)
      let bright = sun + (frost - sun) * gather
      mindFacet(p, along * (span * scale), side * width, normal * width, view, back, bright)
    }
  }

  private mutating func sightHand(
    _ start: V, _ end: V, _ broad: V, _ t: Float, _ view: V, _ tint: C
  ) {
    guard t > -3 && t < 9 else { return }
    let reach = smooth(t, -3, 0)
    let pass = smooth(t, 0, 6)
    let close = smooth(t, 0, 9)
    let path = end - start
    let across = normalize(cross(path, broad))
    let head = start + path * (reach + 0.43 * pass)
    let tail = start + path * (close * 1.43)
    let power = reach * (1 - close)
    let width = across * (0.073 * power)
    let gold = C(tint.x, tint.y, tint.z, power)
    let core = C(1, 1, 0.92, power)
    mindFacet((head + tail) * 0.5, (head - tail) * 0.5, width, broad * (0.051 * power),
      view, gold, core)
    strip([tail, head], [width * 2.4, width * 1.7], gold, 1)
  }
}
