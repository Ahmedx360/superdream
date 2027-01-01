import simd

// Each performance is sampled in the fighter's bind axes (+X left, +Z forward).
// The cartridge freezes age at the HP write. From there one display clock
// drives the feet, the swept geometry and both sides of each collision.
private let lowKick: Float = 7
private let highKick: Float = 19
private let bideRelease: Float = 8

private func flight(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleBeat {
  fileprivate var counterFaintLift: Float { knockout ? 0.52 * smooth(impact, 34, 77) : 0 }
  // Paired battles deliver one contact clock per HP edge.
  fileprivate var returningFoot: Bool { precedingHits > 0 }
  fileprivate var singleKick: Bool { knockout || returningFoot }
  fileprivate var lastKick: Float { singleKick ? lowKick : highKick }

  func poseCounter(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let h = missed ? -1 : impact
    let motion: Pose
    switch move.rawValue {
    case "double kick": motion = casting ? kicker(h) : kicked(h)
    case "bide": motion = casting ? bideBrace(h) : bideRecoil(h)
    default: return false
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.lift += motion.lift
    p.tilt += motion.tilt
    p.yaw += motion.yaw
    p.action += motion.action
    p.flash += motion.flash
    if !casting && knockout && h >= 0 {
      p.flash += smooth(h, 32, 60)
      p.lift += counterFaintLift
      p.scale *= 1 - smooth(h, 50, 78)
    }
    return true
  }

  // Land the approach step well short of the opponent. A late result
  // leaves a planted stance. A lethal first kick goes straight into retreat.
  fileprivate func kicker(_ h: Float) -> Pose {
    let t = performanceAge
    let approach = smooth(t, 31, 109) * (1 - smooth(t, missed ? 108 : 210, missed ? 144 : 261))
    let preload = timeline.envelope(.announce, 4, 27, 32, 59)
    let plant = timeline.envelope(.announce, 85, 110, 119, 150)
    let first = smooth(h, 0, lowKick)
    let switchFeet = smooth(h, lowKick + 1, lowKick + 6)
    let second = singleKick ? 0 : smooth(h, lowKick + 5, highKick)
    let low = returningFoot ? 0 : first * (1 - switchFeet)
    let high = (returningFoot ? first : second) * (1 - smooth(h, lastKick + 1, lastKick + 7))
    let retreat = h - lastKick
    let back = smooth(retreat, 1, 14)
    let spring = flight(retreat, 1, 14)
    let catchStep = smooth(retreat, 11, 14) * (1 - smooth(retreat, 14, 18))
    let setup = 1 - first
    let hop = flight(t, 31, 109) * setup
    let rock = smooth(t, 121, 196) * approach * setup
    let coil = (preload + 0.62 * plant + 0.31 * approach) * setup + 0.135 * rock
    let reload = singleKick ? 0 : switchFeet * (1 - second)
    let distance = (1.08 * approach - 0.10 * preload) * setup + 1.78 * first
    let turn = (0.32 * approach - 0.29 * preload) * setup + 0.076 * rock
    var p = Pose(position: .zero, yaw: -turn + 0.23 * low - 0.64 * high)
    p.position.y = (distance - 0.45 * reload + 0.22 * (returningFoot ? first : second)) * (1 - back)
    p.position.x = -0.13 * hop + 0.045 * rock + 0.08 * high + 0.09 * spring - 0.14 * reload
    // Sink onto the other foot before driving upward through the second hit.
    let rise = singleKick ? 0 : flight(h, lowKick + 5, highKick + 3)
    p.lift = 0.19 * hop + 0.105 * low + 0.34 * high + 0.24 * spring
    p.lift += (returningFoot ? 0.19 : 0.085) * flight(h, 0, lowKick) + 0.18 * rise
    // Pivot over the toe pad to keep the foot planted during preload.
    p.lift += 0.048 * coil
    p.tilt = 0.12 * coil + 0.11 * reload - 0.42 * low - 0.54 * high + 0.14 * spring
    p.action.x = 0.18 * coil + 0.22 * reload + 0.20 * catchStep
    p.action.y = 0.25 * low + 0.92 * high
    p.action.z = -0.16 * low + 0.31 * high
    return p
  }

  fileprivate func kicked(_ h: Float) -> Pose {
    let t = h - lowKick
    let u = h - lastKick
    // The low shot folds the body. The rising foot catches it on the way up.
    let fold = singleKick ? 0 : smooth(t, 0, 3) * (1 - smooth(t, 5, 12))
    let skid = singleKick ? 0 : smooth(t, 0, 6) * (1 - smooth(t, 8, 19))
    let snap = smooth(u, 0, 3) * (1 - smooth(u, 4, 11))
    let retreat = smooth(u, 0, 7) * (1 - smooth(u, 8, 18))
    let catchStep = smooth(u, 7, 10) * (1 - smooth(u, 10, 17))
    var p = Pose(position: .zero, yaw: 0.23 * fold - 0.31 * snap)
    p.position.y = -0.19 * skid - 0.49 * retreat
    p.position.x = 0.09 * skid - 0.14 * retreat
    p.lift = 0.26 * flight(u, 0, 10) + 0.093 * flight(u, 11, 18)
    p.lift += 0.062 * fold + 0.045 * catchStep
    p.tilt = 0.16 * fold - 0.34 * snap + 0.13 * catchStep
    p.action.x = 0.21 * fold + 0.13 * snap + 0.22 * catchStep
    p.action.z = -0.22 * snap
    p.flash = 0.22 * fold + 0.42 * snap
    return p
  }

  // Ratchet the guard closed in two breaths. A storage turn unwinds on
  // announcement time. Only an HP edge can drive the guard forward.
  fileprivate var bideTension: Float {
    let breath = timeline.envelope(.announce, 6, 42, 47, 76)
    let brace = smooth(age, 14, 61)
    let gather = smooth(age, 65, 129)
    let lock = smooth(age, 146, 198)
    let ease = missed ? smooth(age, 101, 144) : smooth(age, 211, 261)
    return (0.28 * breath + 0.44 * brace + 0.34 * gather + 0.22 * lock) * (1 - ease)
  }

  fileprivate func bideBrace(_ h: Float) -> Pose {
    let load = bideTension * (1 - smooth(h, 1, 7))
    let twist = timeline.envelope(.announce, 12, 54, 58, 122) * load
    let push = smooth(h, 1, 8) * (1 - smooth(h, 13, 30))
    let check = smooth(h, 8, 12) * (1 - smooth(h, 12, 19))
    let settle = smooth(h, 25, 30) * (1 - smooth(h, 30, 37))
    var p = Pose(position: .zero, yaw: -0.31 * load + 0.14 * twist + 0.22 * push)
    p.position.y = -0.21 * load + 0.77 * push - 0.17 * check
    p.position.x = -0.065 * twist + 0.06 * push
    p.lift = 0.095 * flight(h, 1, 9) + 0.105 * flight(h, 15, 30)
    p.lift += 0.042 * load + 0.062 * push
    p.tilt = 0.12 * load + 0.27 * push - 0.18 * check
    p.action.x = 0.34 * load + 0.16 * check + 0.15 * settle
    p.action.z = -0.08 * load + 0.12 * push
    p.flash = 0.11 * load + 0.24 * flight(h, 1, 8)
    return p
  }

  fileprivate func bideRecoil(_ h: Float) -> Pose {
    let t = h - bideRelease
    let fold = smooth(t, 0, 2) * (1 - smooth(t, 2, 5))
    let heave = smooth(t, 1, 6) * (1 - smooth(t, 8, 17))
    let shove = smooth(t, 0, 9) * (1 - smooth(t, 15, 29))
    let sink = smooth(t, 11, 15) * (1 - smooth(t, 15, 23))
    var p = Pose(position: .zero, yaw: 0.15 * fold - 0.27 * heave)
    p.position.x = -0.12 * shove
    p.position.y = -0.72 * shove - 0.12 * fold
    p.lift = 0.34 * flight(t, 2, 14) + 0.075 * flight(t, 16, 27)
    p.lift += 0.04 * fold + 0.054 * sink
    p.tilt = 0.12 * fold - 0.43 * heave + 0.16 * sink
    p.action.x = 0.28 * fold + 0.26 * sink
    p.action.z = -0.18 * heave
    p.flash = 0.41 * smooth(t, 0, 2) * (1 - smooth(t, 3, 11))
    return p
  }
}

extension Pose {
  // Offset from the untouched mark. BattleInk supplies a moving root and
  // a target at local y = 0.52. Undo their motion before sampling an earlier
  // instant so a trail stays behind and a flash doesn't slide with recoil.
  fileprivate func counterOffset(_ axis: BattleInk.V, _ local: BattleInk.V = .zero) -> BattleInk.V {
    let up = BattleInk.V(0, 1, 0)
    let y = local.y * cos(tilt) - local.z * sin(tilt)
    let z = local.z * cos(tilt) + local.y * sin(tilt)
    let x = local.x * cos(yaw) + z * sin(yaw)
    let reach = z * cos(yaw) - local.x * sin(yaw)
    return axis * (position.y + reach) + cross(up, axis) * (position.x + x) + up * (lift + y)
  }
}

extension BattleInk {
  mutating func drawCounter(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "double kick":
      if !beat.missed { doubleKick(beat, root, target, axis, view) }
    case "bide":
      if !beat.missed { bide(beat, root, target, axis, view) }
    default: return false
    }
    return true
  }

  private mutating func doubleKick(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let last = beat.lastKick
    guard h < last + 18 else { return }
    let base = root - beat.kicker(h).counterOffset(axis)
    let clock = beat.performanceAge + max(0, h)
    let scrape = flight(clock, 30, 95) * (1 - smooth(h, 0, 7))
    let push =
      0.62 * flight(h, 0, lowKick + 2)
      + (beat.singleKick ? 0 : flight(h, highKick - 6, highKick + 2))
    let land = flight(h, last + 11, last + 18)
    let gold = C(1, 0.48, 0.055, 1)
    if scrape > 0 || push > 0 || land > 0 {
      illuminate(Impact(tint: gold))
      bend(
        axis, C(root + axis * 0.27, 0.44 * scrape + 0.68 * push),
        C(base - axis * 0.14, 0.49 * land))
    }
    if beat.performanceAge >= 31 { counterCuttings(base - axis * 0.09, -axis, clock - 31, 0.85) }
    counterCuttings(base + flank * 0.16, -axis, (h - last - 12) * 3, 0.52)
    guard h >= 0 else { return }

    let chest = up * 0.52
    let mark = target - beat.kicked(h).counterOffset(-axis, chest)
    for kick in 0..<(beat.singleKick ? 1 : 2) {
      let high = kick == 1 || beat.returningFoot
      let stamp = kick == 1 ? highKick : lowKick
      let foot: Float = high ? 1 : -1
      let hit = mark + beat.kicked(stamp).counterOffset(-axis, chest)
      let spot = hit - axis * 0.34 + flank * (foot * 0.07) + up * (high ? 0.32 : -0.16)
      toeSweep(beat, base, spot, axis, high)
      let dt = h - stamp
      guard dt >= 0 && dt < 18 else { continue }
      let impulse = normalize(axis + up * (high ? 0.57 : 0.12) - flank * (foot * 0.29))
      let power: Float = high || beat.knockout ? 1.05 : 0.72
      illuminate(Impact(source: C(spot, dt + 1), impulse: C(impulse, power), tint: gold))
      let roll = smooth(dt, 0, 15)
      let gust = power * (1 - smooth(dt, 2, 16))
      bend(
        axis, C(spot + axis * (1.42 * roll), gust), C(root, 0.43 * push),
        C(base - axis * 0.14, 0.49 * land))
      // First flick the chaff sideways. The finishing blow lifts a high fan.
      for i in 0..<(high ? 10 : 6) {
        let k = Float(i)
        let a = k * 2.4
        let outward = flank * cos(a) + up * (sin(a) * (high ? 0.84 : 0.46))
        let dir = outward + impulse * (0.29 + 0.82 * cos(k * 4.41))
        let t = (dt + 1) / (10 + 6 * abs(cos(k * 2.23)))
        guard t < 1 else { continue }
        let r = power * (0.61 + 0.63 * abs(sin(k * 8.33)))
        let v = dir * r
        let p = spot + v * (t * (2 - t)) - up * (0.48 * t * t)
        let span = (v * (1 - t) - up * (0.48 * t)) * (0.31 * (1 - t))
        splinter(p, span, 0.059 * (1 - t), view, gold)
      }
    }
  }

  // Combusken's outer toes diverge from x = ±0.19 either side of the hips.
  // Launch from the planted toes. A low outside sweep and a rising inside
  // cut keep their own planes as the hips turn back through the changeover.
  private mutating func toeSweep(
    _ beat: BattleBeat, _ base: V, _ spot: V, _ axis: V, _ high: Bool
  ) {
    let end = high ? beat.lastKick : lowKick
    let start = end - 7
    let plant = beat.kicker(start)
    let h = beat.impact
    guard h > start && h < end + 10 else { return }
    let head = min(end + 4, h)
    let tail = max(start, h - 6)
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let side: Float = high ? 1 : -1
    let strength = smooth(h, start, start + 2) * (1 - smooth(h, end + 1, end + 10))
    let edge = C(1, 0.96, 0.63, strength)
    let ember = C(0.88, 0.14, 0.018, strength * 0.72)
    let amber = C(1, 0.59, 0.05, strength * 0.94)
    let hook = flank * (side * 0.32) + up * (high ? -0.17 : 0.085)
    var prior = [(V, V, V)](repeating: (.zero, .zero, .zero), count: 3)
    for j in 0...15 {
      let f = Float(j) / 15
      let time = tail + (head - tail) * f
      let u = min(1, (time - start) / (end - start))
      // Continue the tangent through contact, then peel away from the ribs.
      let pass = max(0, (time - end) * 0.25)
      let carry = pass * (2 - pass)
      let wrap = axis * (0.57 * carry) + up * ((high ? 0.61 : 0.11) * carry)
      for toe in -1...1 {
        let spread = Float(toe)
        let local = V(side * 0.19 + spread * 0.09, 0.038, toe == 0 ? 0.39 : 0.33)
        let tip = base + plant.counterOffset(axis, local)
        let fan = up * (0.096 * spread) + flank * (0.082 * spread)
        let curl = 0.32 * spread - side * 0.42
        let aim = spot + fan * 0.58
        let arc = (hook + fan * 0.42) * (4 * u * (1 - u))
        let p = tip + (aim - tip) * u + arc + wrap + flank * (curl * carry)
        let radius = (toe == 0 ? Float(0.088) : 0.036) * sin(f * 2.84) * strength
        let w = (up + flank * (side * (0.79 - u)) - axis * (high ? u : pass)) * radius
        let ridge = p + flank * (side * radius * 0.58) + axis * (0.2 * radius)
        if j > 0 {
          let (lo, mid, hi) = prior[toe + 1]
          quad(lo, p - w, ridge, mid, ember, amber)
          quad(mid, ridge, p + w, hi, edge, amber)
        }
        prior[toe + 1] = (p - w, ridge, p + w)
      }
    }
  }

  private mutating func bide(
    _ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = beat.impact
    let load = beat.bideTension
    guard (load > 0 || h > 0) && h < 37 else { return }
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let ruby = C(1, 0.071, 0.036, 1)
    let chest = up * 0.52
    let mark = target - beat.bideRecoil(h).counterOffset(-axis, chest) - up * beat.counterFaintLift
    let base = root - beat.bideBrace(h).counterOffset(axis)
    let hold = load * (1 - smooth(h, 0, 7))
    let time = beat.running
    illuminate(Impact(tint: ruby))

    // Loose facets lift from the grass in two intakes. Turn their long
    // axes from vertical to radial as they slot into the red springs.
    if hold > 0 {
      for i in 0..<22 {
        let k = Float(i)
        let a = k * 2.4
        let start: Float = i < 11 ? 9 : 91
        let u = (beat.age + max(0, h) - start - Float(i % 11) * 2.9) / (41 + 6 * sin(k))
        guard u > 0 && u < 1 else { continue }
        let ray = flank * sin(a + u) + axis * cos(a + u)
        let lift = u * (0.34 + 0.33 * abs(sin(a))) + 0.17 * sin(.pi * u)
        let p = root + ray * (1.12 - 0.81 * u * u) + axis * (0.49 * u * u) + up * (0.043 + lift)
        let size = sin(.pi * u) * hold
        splinter(p, (up * (1 - u) - ray * u) * (0.11 * size), 0.039 * size, view, ruby)
      }
    }
    var fronts = (C.zero, C.zero, C.zero)
    if h < 2 {
      let inhale = 0.34 * hold
      let pull = hold * (1 - smooth(h, 0, 2))
      bend(
        -axis, C(root + axis * (0.28 + inhale) + up * 0.31, 0.45 * pull),
        C(root - axis * 0.37 + up * 0.42, 0.26 * pull))
    }
    if h >= 0 {
      counterCuttings(base, -axis, h, 1)
      counterCuttings(mark + axis * 0.43, axis, h - 13, 1.12)
    }

    // The ribs turn into a forward guard. Launch the outer leaves first
    // and drive the spine between them so all three break on one beat.
    let charge = load + (1 - load) * smooth(h, 0, 4)
    let dt = h - bideRelease
    let spot = mark + chest - axis * 0.34 + up * 0.09
    let open = 1 - pow(1 - smooth(dt, 0, 12), 2)
    for i in 0..<3 {
      let lane: Float = i == 0 ? 1 : i == 1 ? -1 : 0
      let send = smooth(h, i == 2 ? 3 : 0, bideRelease)
      let level = 0.56 + lane * (0.34 - 0.14 * charge)
      let origin = root + up * level + axis * (0.89 - 0.16 * charge)
      let path = flank * (lane * 0.31) + up * (0.09 + 0.14 * lane)
      let tip = origin + (spot - origin) * send + path * (4 * send * (1 - send))
      let weight = charge * (1 - open)
      if weight > 0 {
        let radius = 0.91 - 0.28 * charge + 0.29 * open
        let glint = time * 0.062 + lane * (2.1 - 1.8 * charge)
        bideBow(tip, axis, lane, radius, send, open, weight, glint)
      }
      let power: Float = i == 2 ? 1.18 : 0.56
      let front = tip + axis * (1.48 * smooth(dt, 0, 14))
      let gust = (0.15 * charge + 0.53 * send) * smooth(h, 2, 4) * (1 - smooth(dt, 1, 14))
      let wave = C(front, power * gust)
      if i == 0 { fronts.0 = wave }
      if i == 1 { fronts.1 = wave }
      if i == 2 { fronts.2 = wave }
      guard i == 2, dt >= 0, dt < 21 else { continue }
      let direction = normalize(axis + up * 0.27)
      illuminate(Impact(source: C(spot, dt + 1), impulse: C(direction, power), tint: ruby))
      for j in 0..<12 {
        let k = Float(j)
        let u = (dt + 1) / (14 + 7 * abs(sin(k * 3.54)))
        guard u < 1 else { continue }
        let a = k * 2.4
        let out = up * cos(a) + flank * sin(a)
        let ray = direction * (0.84 + 0.52 * cos(k)) + out * (0.81 + 0.18 * sin(k))
        let p = spot + ray * (power * u * (2 - u)) - up * (0.79 * u * u)
        let turn = out * cos(9 * u) + axis * sin(9 * u)
        let size = power * (1 - u * u)
        splinter(p, turn * (0.127 * size), 0.047 * size, view, ruby)
      }
    }
    if h >= 2 { bend(axis, fronts.0, fronts.1, fronts.2) }
  }

  // Each spring has a dark return face, a pitched vermilion enamel face
  // and a narrow travelling reflection. Split it down the center on contact.
  private mutating func bideBow(
    _ tip: V, _ axis: V, _ lane: Float, _ radius: Float, _ send: Float,
    _ open: Float, _ weight: Float, _ glint: Float
  ) {
    let up = V(0, 1, 0)
    let flank = cross(up, axis)
    let halfWidth = (lane == 0 ? Float(0.092) : 0.066) * weight
    let inner = C(0.38, 0.019, 0.042, 0.88 * weight)
    let red = C(1, 0.095, 0.028, 0.93 * weight)
    for side: Float in [-1, 1] {
      var last: (V, V, V)?
      for j in 0...18 {
        let f = Float(j) / 18
        let a = side * (f * (2.48 - 0.89 * weight - 0.41 * send) + 1.01 * open)
        let radial = axis * cos(a) + flank * sin(a)
        let sweep = axis * (1.38 * open - 0.42 * send * f)
        let bow = (radial - axis) * radius + sweep
        let arch = lane * (0.23 * f + 0.52 * open)
        let p = tip + bow + up * (arch + 0.12 * sin(a) + 0.24 * open)
        let w = halfWidth * (1 - f * f)
        let fold = p + radial * (0.88 * w)
        let top = p + up * w
        let bottom = p - up * w
        if let (lo, mid, hi) = last {
          let spec = pow(max(0, cos(a * 1.7 - glint)), 12)
          let enamel = C(1, 0.36 + 0.59 * spec, 0.12 + 0.67 * spec, weight)
          quad(lo, bottom, fold, mid, inner, red)
          quad(mid, fold, top, hi, enamel, red)
        }
        last = (bottom, fold, top)
      }
    }
  }

  // Tumble torn grass along short parabolas. The origin stays at the
  // plant, even after the foot has lifted and the shadow has moved on.
  private mutating func counterCuttings(_ base: V, _ dir: V, _ time: Float, _ force: Float) {
    guard time > 0 && time < 18 else { return }
    let up = V(0, 1, 0)
    let ground = V(base.x, 0.035, base.z)
    for i in 0..<11 {
      let k = Float(i)
      let a = 1.27 * sin(4.13 * k)
      let ray = dir * cos(a) + cross(up, dir) * sin(a)
      let u = time / (12 + 6 * abs(cos(3.9 * k)))
      guard u < 1 else { continue }
      let arc = 4 * u * (1 - u)
      let p = ground + ray * (0.16 + u * force * 0.71) + up * (arc * force * (0.21 + 0.14 * sin(k)))
      let size = force * arc
      let spin = u * 8.4 + k
      let blade = (ray * sin(spin) + up * cos(spin)) * (0.074 * size)
      let w = cross(ray, up) * (0.024 * size)
      let fold = (up * sin(spin) - ray * cos(spin)) * (0.021 * size)
      let shade = C(0.095, 0.24, 0.017, 1)
      let sun = C(0.72, 0.91, 0.11, 1)
      quad(p - blade, p + w, p + blade, p + fold, shade, sun)
      quad(p - blade, p + fold, p + blade, p - w, sun, shade)
    }
  }

  // A pointed bipyramid, culled on the CPU because ink only reads depth.
  private mutating func splinter(_ p: V, _ span: V, _ width: Float, _ view: V, _ tint: C) {
    guard width > 0.001, p.y > 0.014 + max(abs(span.y), width), length_squared(span) > 1e-6
    else { return }
    let long = normalize(span)
    let across = normalize(cross(long, abs(long.y) < 0.95 ? V(0, 1, 0) : V(1, 0, 0)))
    let top = cross(long, across)
    var a = across
    for b in [top, -across, -top, across] {
      let n = (a + b) * 0.707107
      if dot(n, view) > 0 {
        let sun = max(0, dot(n, V(-0.57, 0.77, 0.29)))
        let lit = C(1, 0.67 + 0.33 * sun, 0.24 + 0.59 * sun, 1)
        quad(p + a * width, p + span, p + b * width, p - span, lit, tint)
      }
      a = b
    }
  }
}
