import simd

// Local +Z is the line of attack. Keep the step and the chamber on the
// announcement clock. Only a damage write can turn the hips through the jab.
private struct FocusCross {
  let side, age, hit, set, step, drive, focus: Float
  let knockout: Bool
  var strike: Float { hit - 7 }

  init(_ beat: BattleBeat) {
    side = beat.side
    age = beat.performanceAge
    hit = beat.missed ? -1 : beat.impact
    knockout = beat.knockout
    let relax = 1 - smooth(beat.age, 209, 262)
    set = smooth(age, 9, 57) * relax
    step = smooth(age, 52, 85) * relax
    drive = smooth(hit, 0.5, 7)
    focus = smooth(age, 89, 141) * step * (1 - drive)
  }

  var boxer: Pose {
    let t = strike
    let load = set * (1 - drive)
    let forward = step * (1 - drive)
    let dip = load * (1 - smooth(age, 42, 67))
    let stride = resolveArc(age, 52, 85) * (1 - drive)
    let plant = smooth(age, 76, 85) * (1 - smooth(age, 87, 106)) * load
    let brace = smooth(t, 0, 2) * (1 - smooth(t, 3, 7))
    let release = smooth(t, 5, 21)
    let extend = drive * (1 - release)
    let hop = resolveArc(t, 5, 21)
    let catchFoot = smooth(t, 18, 21) * (1 - smooth(t, 22, 30))
    let twist = -0.32 * load - 0.19 * focus + 0.28 * extend + 0.12 * brace - 0.16 * hop
    var p = Pose(position: .zero, yaw: side * twist)
    p.position.y = -0.14 * load + 0.57 * forward + 1.39 * extend
    p.position.y += 0.085 * brace - 0.043 * catchFoot - 0.057 * focus
    p.position.x = side * (0.105 * stride + 0.072 * forward + 0.115 * extend - 0.086 * hop)
    p.tilt = 0.11 * dip - 0.058 * forward + 0.086 * focus
    p.tilt += 0.146 * extend - 0.17 * hop + 0.085 * catchFoot
    p.lift = 0.038 * dip + 0.139 * stride + 0.021 * forward + 0.092 * resolveArc(hit, 0, 7)
    p.lift += 0.062 * extend + 0.24 * hop + 0.034 * catchFoot
    p.action.x = 0.19 * dip + 0.097 * forward + 0.12 * plant + 0.061 * focus
    p.action.x += 0.15 * brace + 0.21 * catchFoot
    p.action.y = 0.34 * stride + 0.94 * extend
    p.action.z = side * (0.078 * stride - 0.036 * extend + 0.051 * hop)
    p.flash = 0.17 * plant + 0.18 * resolveArc(hit, 0, 8)
    return p
  }

  var defender: Pose {
    let t = strike
    let buckle = smooth(t, 0, 2) * (1 - smooth(t, 2, 5))
    let snap = smooth(t, 2, 6) * (1 - smooth(t, 8, 14))
    let air = resolveArc(t, 2, 14)
    let land = smooth(t, 11, 14) * (1 - smooth(t, 15, 21))
    let skid = smooth(t, 2, 12) + 0.16 * smooth(t, 12, 17)
    let back = smooth(t, 17, 29)
    let recover = resolveArc(t, 17, 29)
    let travel = skid * (1 - back)
    var p = Pose(position: .zero, yaw: side * (0.29 * snap - 0.17 * land + 0.07 * recover))
    p.position.y = -0.62 * travel - 0.066 * buckle
    p.position.x = side * (0.115 * travel - 0.074 * recover)
    p.lift = 0.047 * buckle + 0.33 * air + 0.053 * land + 0.119 * recover
    p.tilt = 0.12 * buckle - 0.39 * snap + 0.12 * land - 0.076 * recover
    p.action.x = 0.24 * buckle + 0.084 * snap + 0.22 * land + 0.12 * resolveArc(t, 26, 30)
    p.action.z = side * (-0.18 * snap + 0.034 * land)
    p.flash = 0.43 * smooth(t, 0, 1) * (1 - smooth(t, 3, 10))
    if knockout {
      p.flash += smooth(hit, 32, 61)
      p.lift += 0.55 * smooth(hit, 33, 78)
      p.scale *= 1 - smooth(hit, 50, 78)
    }
    return p
  }
}

private func resolveArc(_ t: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (t - start) / (end - start)))
  return 4 * u * (1 - u)
}

// Transfer the weight from one heel to the other. The chest stays inflated
// through the second plant, then lets go in two short puffs.
private struct Flex {
  static let secondBreath: Float = 0.58
  let gather, inhale, stamp, expand, lock, strain, breath: Float

  init(_ clock: MoveTimeline) {
    gather = clock.envelope(.announce, 5, 34, 35, 55)
    inhale = clock.envelope(.announce, 31, 60, 61, 79)
    stamp = clock.envelope(.announce, 60, 73, 76, 92)
    expand = clock.envelope(.announce, 74, 94, 116, 161)
    lock = clock.envelope(.announce, 89, 105, 137, 201)
    strain = clock.envelope(.announce, 92, 102, 108, 123) * sin((clock.age - 93) * 0.64)
    breath = clock.envelope(.announce, 119, 128, 131, 144)
      + Self.secondBreath * clock.envelope(.announce, 139, 146, 147, 162)
  }

  func pose(_ side: Float) -> Pose {
    let crouch = 0.74 * gather + stamp
    let twist = 0.23 * gather - 0.18 * inhale - 0.26 * stamp + 0.16 * expand - 0.085 * lock
    var p = Pose(position: .zero, yaw: side * (twist + 0.022 * strain))
    p.position.y = -0.079 * gather - 0.048 * inhale + 0.079 * stamp + 0.07 * lock + 0.056 * breath
    p.position.x = side * (0.076 * gather - 0.097 * stamp - 0.047 * lock)
    p.tilt = 0.123 * crouch - 0.149 * inhale - 0.177 * expand + 0.067 * lock + 0.113 * breath
    p.tilt += 0.008 * strain
    p.scale = 1 - 0.046 * crouch + 0.091 * inhale + 0.154 * expand + 0.047 * lock - 0.038 * breath
    p.action.x = 0.24 * crouch + 0.081 * lock + 0.071 * breath
    p.action.y = 0.58 * inhale + 0.84 * expand + 0.15 * lock
    p.action.z = side * (0.03 * gather - 0.033 * stamp)
    // Roll onto the long toe on the way down, the shorter heel on the
    // way back. Account for the outside foot dropping during the bank.
    p.lift = 0.35 * max(0, p.tilt) + 0.242 * max(0, -p.tilt) + 0.20 * abs(p.action.z)
    p.flash = 0.09 * inhale + 0.24 * expand * (1 - lock) + 0.099 * lock
    return p
  }
}

extension BattleBeat {
  func poseResolve(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let motion: Pose
    switch move.rawValue {
    case "focus punch":
      let cross = FocusCross(self)
      motion = casting ? cross.boxer : cross.defender
    case "bulk up":
      guard casting && !missed else { return true }
      motion = Flex(timeline).pose(side)
    default: return false
    }
    p.position += forward * motion.position.y + V2(forward.y, -forward.x) * motion.position.x
    p.yaw += motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.scale *= motion.scale
    p.action += motion.action
    p.flash += motion.flash
    return true
  }
}

extension Pose {
  // Match BattleInk.world, including the scale about the soles. The caller
  // already has the moving root, so keep translation separate from rotation.
  fileprivate func resolveSocket(_ axis: BattleInk.V, _ v: BattleInk.V) -> BattleInk.V {
    let pitch = simd_quatf(angle: tilt, axis: BattleInk.V(1, 0, 0))
    let turn = simd_quatf(angle: yaw, axis: BattleInk.V(0, 1, 0))
    let p = turn.act(pitch.act(v * scale))
    return axis * p.z + BattleInk.V(axis.z, 0, -axis.x) * p.x + BattleInk.V(0, p.y, 0)
  }

  fileprivate func resolveTravel(_ axis: BattleInk.V) -> BattleInk.V {
    axis * position.y + BattleInk.V(axis.z, 0, -axis.x) * position.x + BattleInk.V(0, lift, 0)
  }
}

extension BattleInk {
  mutating func drawResolve(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    switch beat.move.rawValue {
    case "focus punch":
      if !beat.missed { focusPunch(FocusCross(beat), root, target, axis, view) }
    case "bulk up":
      if !beat.missed { bulkUp(beat, root, axis, view) }
    default: return false
    }
    return true
  }

  // The translucent pass reads scene depth but never writes it. Close
  // each triangular section and cull the hidden sides so a turning ridge
  // cannot paint little saw teeth through its own opposite face.
  private mutating func resolveRidge(
    _ from: (V, V, V), _ to: (V, V, V), _ view: V, _ shade: C, _ light: C, _ rim: C
  ) {
    let (a, b, c) = from
    let (d, e, f) = to
    if dot(cross(b - d, e - a), view) > 0 { quad(a, d, e, b, shade, light) }
    if dot(cross(c - e, f - b), view) > 0 { quad(b, e, f, c, light, rim) }
    if dot(cross(a - f, d - c), view) > 0 { quad(c, f, d, a, rim, shade) }
  }

  private mutating func focusPunch(
    _ crossHit: FocusCross, _ root: V, _ target: V, _ axis: V, _ view: V
  ) {
    let h = crossHit.hit
    let t = crossHit.strike
    guard h < 37 && (crossHit.set > 0 || h >= 0) else { return }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * crossHit.side
    let boxer = crossHit.boxer
    let victim = crossHit.defender
    let base = root - boxer.resolveTravel(axis)
    // Reconstruct the untouched mark from the live chest, including pitch.
    // The fist stops there. The shoulder and the air keep travelling.
    let mark = target - victim.resolveTravel(-axis) - victim.resolveSocket(-axis, up * 0.52)
    let spot = mark - axis * 0.39 + up * 0.64 + near * 0.16
    let drive = crossHit.drive
    let time = crossHit.age + max(h, 0)
    let charge = crossHit.set + (1 - crossHit.set) * smooth(h, 0, 4)
    let hold = charge * (1 - smooth(t, 1, 9))
    let socket = boxer.resolveSocket(axis, V(-0.45 * crossHit.side, 0.76, 0.30))
    let angle = (0.26 - 0.35 * crossHit.step) * (1 - drive) + 0.17 * crossHit.focus
    let aim = normalize(axis + up * angle - near * (0.23 * drive))
    let knuckle = root + socket + aim * (0.49 * charge)
    // Straighten the last two frames at speed. Do not lerp an already
    // advancing socket through the contact plane before the flash.
    let line = spot + axis * (0.18 * min(0, t) - 0.41 * smooth(t, 2, 9))
    let tip = knuckle + (line - knuckle) * smooth(h, 1, 5) + near * (0.32 * resolveArc(h, 0, 7))
    let gold = C(1, 0.48, 0.058, 1)
    let ice = C(0.08, 0.61, 1, 1)
    let stride = resolveArc(time, 54, 90) * (1 - drive)
    let cast = resolveArc(h, 0, 11)
    let push = smooth(t, 0, 16)
    let wave = smooth(t, 0, 3) * (1 - smooth(t, 5, 17))
    let skid = resolveArc(t, 13, 24)
    let land = resolveArc(t, 20, 29)
    let pressure = spot + axis * (1.44 * push) - up * (0.49 * push)
    if t < 0 {
      illuminate(Impact(tint: ice))
      bend(axis, C(tip, 0.24 * charge + 0.47 * cast), C(root, 0.43 * stride + 0.56 * cast))
    } else {
      let impulse = normalize(aim + up * 0.25)
      illuminate(Impact(source: C(spot, t + 1), impulse: C(impulse, 1.19), tint: gold))
      bend(axis, C(pressure, 0.94 * wave), C(mark + axis * 0.73, 0.57 * skid), C(base, 0.42 * land))
    }
    let heel = 0.57 * crossHit.step - 0.14 * crossHit.set
    resolveSod(base + axis * heel, -axis, h, 1)
    resolveSod(mark + axis * 0.68, axis, (t - 14) * 1.28, 0.87)
    resolveSod(base, -axis, (t - 21) * 2.25, 0.57)

    if hold > 0.003 {
      let roll = -0.48 + 0.62 * crossHit.step * (1 - drive) - 0.27 * crossHit.focus
      let palm = normalize(cross(aim, up)) * crossHit.side
      let x = palm * cos(roll) - cross(palm, aim) * (crossHit.side * sin(roll))
      let y = cross(x, aim) * crossHit.side
      let size = hold * (0.84 + 0.22 * drive)
      let crush = smooth(t, 0, 2) * (1 - smooth(t, 2, 7))
      let depth = size * (1 - 0.32 * crush)
      let width = size * (1 + 0.21 * crush)
      let cuff = tip - aim * (0.59 * depth)
      // Draw in from four lanes. The loose ends whip straight as the hand
      // turns over. Each band has a dark keel and a much thinner lit edge.
      for i in 0..<4 {
        let k = Float(i)
        let pull = smooth(time, 16 + 7 * k, 68 + 7 * k)
        let wind = (1 - pull) * (1 - drive)
        let strength = hold * (0.48 + 0.52 * max(wind, cast))
        let curl = 0.83 + 3.72 * wind + 1.23 * crossHit.focus
        let trail = 0.28 + 0.41 * wind + (0.75 + 0.17 * cos(4 * k)) * cast
        let shade = C(0.027, 0.15, 0.59, strength)
        let glint = C(0.85, 1, 1, strength)
        let rim = C(0.18, 0.61, 1, strength)
        var last: (V, V, V)?
        for j in 0...16 {
          let f = Float(j) / 16
          let a = k * 1.571 + 0.049 * time + curl * f + 0.41 * sin(f * 4.1 + k) * cast
          let ray = x * cos(a) + y * sin(a)
          let radius = 0.18 * width + f * (0.11 + 0.24 * wind + 0.086 * cast)
          let p = cuff + ray * radius - aim * (trail * f - 0.059)
          let w = (0.039 + 0.027 * cast) * (1 - f * f) * hold
          let edge = (y * cos(a) - x * sin(a)) * w
          let next = (p - edge, p + ray * w, p + edge)
          if let last { resolveRidge(last, next, view * crossHit.side, shade, glint, rim) }
          last = next
        }
      }
      fist(tip, x * width, y * width, aim * depth, view, max(drive, crossHit.step), hold)
    }
    if t >= 0 && t < 21 { knuckleBreak(spot, axis, near, t) }
  }

  // A solid built from beveled octagons. Ink only reads depth, so reject
  // the back faces and layer the thumb last, over the curled fingers.
  struct Bevel {
    let center, u, v, color: V
    init(_ center: V, _ u: V, _ v: V, _ color: V) {
      self.center = center
      self.u = u
      self.v = v
      self.color = color
    }
  }

  mutating func knuckleFaces(_ rings: [Bevel], _ view: V, _ opacity: Float) {
    let sun = V(0.38, 0.85, -0.36)
    let corners: [V2] = [
      V2(1, 0.51), V2(0.51, 1), V2(-0.51, 1), V2(-1, 0.51),
      V2(-1, -0.51), V2(-0.51, -1), V2(0.51, -1), V2(1, -0.51),
    ]
    for i in 1..<rings.count {
      let a = rings[i - 1], b = rings[i]
      var lo = a.center + a.u - a.v * 0.51
      var hi = b.center + b.u - b.v * 0.51
      for f in corners {
        let l = a.center + a.u * f.x + a.v * f.y
        let r = b.center + b.u * f.x + b.v * f.y
        defer { lo = l; hi = r }
        let n = cross(r - lo, hi - l)
        guard length_squared(n) > 1e-15 else { continue }
        let outward = (lo - a.center) + (r - b.center)
        let face = normalize(n) * (dot(n, outward) < 0 ? -1 : 1)
        let facing = dot(face, view)
        guard facing > 0 else { continue }
        let key = 0.58 + 0.51 * max(0, dot(face, sun))
        let gloss = powf(max(0, dot(face, (view + sun) * 0.5)), 12)
        let rim = V(1, 0.87, 0.52) * (gloss + 0.52 * powf(1 - facing, 4))
        quad(lo, l, r, hi, C(a.color * key + rim, opacity), C(b.color * key + rim, opacity))
      }
    }
  }

  mutating func fist(
    _ tip: V, _ x: V, _ y: V, _ z: V, _ view: V, _ turn: Float, _ opacity: Float
  ) {
    let shade = V(0.38, 0.038, 0.023)
    let ember = V(0.93, 0.16, 0.024)
    let honey = V(1, 0.55, 0.048)
    let sun = V(1, 0.94, 0.59)
    let indigo = V(0.022, 0.046, 0.21)
    func ring(_ along: Float, _ width: Float, _ height: Float, _ color: V) -> Bevel {
      Bevel(tip - z * along, x * width, y * height, color)
    }
    knuckleFaces([
      ring(0.74, 0.012, 0.019, indigo), ring(0.60, 0.17, 0.19, indigo),
      ring(0.56, 0.19, 0.21, V(0.19, 0.68, 1)), ring(0.535, 0.19, 0.21, sun),
      ring(0.51, 0.182, 0.211, indigo), ring(0.43, 0.20, 0.22, indigo),
      ring(0.408, 0.20, 0.22, honey), ring(0.38, 0.17, 0.21, shade),
      ring(0.26, 0.19, 0.282, ember), ring(0.145, 0.16, 0.28, honey),
    ], view, opacity)
    // Curl little finger first. The two longest knuckles finish on the
    // striking plane. Recess the others so the heel of the fist tapers.
    for i in 0..<4 {
      let k = Float(i)
      let curl = smooth(turn, k * 0.15, 0.55 + k * 0.15)
      let inset: Float = i == 0 ? 0.082 : i == 1 ? 0.028 : i == 2 ? 0 : 0.01
      let joint = tip + y * (0.15 * k - 0.225) - z * inset
      let fold = x * (0.07 * curl) - z * (0.064 * curl)
      let radius: Float = i == 0 ? 0.067 : 0.073
      let band = y * radius
      knuckleFaces([
        Bevel(joint - z * 0.27, x * 0.14, band * 0.83, shade),
        Bevel(joint - z * 0.13, x * 0.199, band, ember),
        Bevel(joint - z * 0.044, x * 0.185, band, honey),
        Bevel(joint, x * 0.13, band * 0.72, sun),
        Bevel(joint + z * 0.003, x * 0.001, band * 0.01, honey),
      ], view, opacity)
      let pad = joint + x * 0.149 - z * 0.131 + fold
      knuckleFaces([
        Bevel(pad - z * 0.103, x * 0.023, band * 0.64, shade),
        Bevel(pad - z * 0.05, x * 0.071, band * 0.91, ember),
        Bevel(pad + z * 0.04, x * 0.073, band, honey),
        Bevel(pad + z * 0.091 - x * 0.042, x * 0.046, band * 0.83, ember),
        Bevel(pad + z * 0.104 - x * 0.054, x * 0.004, band * 0.36, shade),
      ], view, opacity)
    }
    let thumb = tip + x * 0.206 - z * 0.315
    let tuck = thumb + x * (0.089 - 0.009 * turn) + z * (0.045 * turn)
    knuckleFaces([
      Bevel(thumb + y * 0.231 - x * 0.11, x * 0.004, z * 0.012, ember),
      Bevel(thumb + y * 0.198 - x * 0.069, x * 0.086, z * 0.093, ember),
      Bevel(thumb + y * 0.139, x * 0.092, z * 0.106, honey),
      Bevel(tuck + y * 0.04, x * 0.078, z * 0.085, sun),
      Bevel(tuck - y * (0.039 + turn * 0.068), x * 0.071, z * 0.075, honey),
      Bevel(tuck - y * (0.085 + turn * 0.068), x * 0.014, z * 0.019, shade),
    ], view, opacity)
  }

  // Four folds in the air open off the knuckles in quick succession.
  // The bright ridge overtakes the outer edge as each fold peels back.
  private mutating func knuckleBreak(_ spot: V, _ axis: V, _ near: V, _ t: Float) {
    let up = V(0, 1, 0)
    for i in 0..<4 {
      let k = Float(i)
      let u = (t + 1 - k * 1.18) / 16
      guard u > 0 && u < 1 else { continue }
      let travel = u * (2 - u)
      let fade = 1 - smooth(u, 0.17, 1)
      let shade = C(1, 0.17, 0.013, 0.81 * fade)
      let edge = C(1, 0.93, 0.39, fade)
      let light = C(1, 1, 0.88, fade)
      var prior: (V, V, V)?
      for j in 0...18 {
        let f = Float(j) / 18
        let a = k * 1.571 + f * 1.46 + 0.48 * travel
        let ray = near * cos(a) + up * sin(a) * (sin(a) < 0 ? 0.47 : 1)
        let pitch = 0.14 * sin(4 * a) + 1.22 * u - 0.27 * f
        let r = 0.17 + 0.91 * travel
        let p = spot + ray * r + axis * pitch
        let w = (0.019 + 0.088 * fade) * smooth(u, 0, 0.14) * sin(.pi * f)
        let ridge = p + axis * w
        let lip = p + ray * w
        let trailing = p - (ray + axis * (1.13 + 1.58 * f)) * w
        if let (a, b, c) = prior {
          quad(a, trailing, ridge, b, shade, edge)
          quad(b, ridge, lip, c, light, edge)
        }
        prior = (trailing, ridge, lip)
      }
    }
    for i in 0..<23 {
      let k = Float(i)
      let u = (t + 1 - Float(i % 4)) / (11 + 7 * abs(sin(k * 4.1)))
      guard u > 0 && u < 1 else { continue }
      let a = k * 2.4
      let ray = near * cos(a) + up * sin(a)
      let velocity = axis * (0.61 + 0.93 * sin(7.2 * k)) + ray * (0.66 + 0.53 * abs(cos(k)))
      let p = spot + velocity * (u * (2 - u)) - up * (0.51 * u * u)
      let tail = (velocity * (1 - u) - up * (0.51 * u)) * (0.49 * (1 - u))
      let width = 0.047 * (1 - u)
      guard min(p.y, p.y - tail.y) > width + 0.012 else { continue }
      let w = (near * sin(a) - up * cos(a)) * width
      let mid = p - tail * 0.24
      let ridge = mid + (ray * cos(11 * u) + axis * sin(11 * u)) * width
      let ember = C(1, 0.27, 0.025, 1)
      let sun = C(1, 1, 0.72, 1)
      quad(p - tail, mid - w, p, ridge, ember, sun)
      quad(p - tail, ridge, p, mid + w, sun, C(1, 0.71, 0.085, 1))
    }
  }

  // Creased blades of grass torn loose at a planted foot. Keep the launch
  // point on the ground even after the actor springs away.
  mutating func resolveSod(_ foot: V, _ direction: V, _ t: Float, _ force: Float) {
    guard t > 0 && t < 20 else { return }
    let up = V(0, 1, 0)
    let ground = V(foot.x, 0.039, foot.z)
    for i in 0..<13 {
      let k = Float(i)
      let u = t / (12 + 8 * abs(sin(3.61 * k)))
      guard u < 1 else { continue }
      let a = 1.35 * sin(k * 2.4)
      let ray = direction * cos(a) + cross(up, direction) * sin(a)
      let arc = force * 4 * u * (1 - u)
      let p = ground + ray * (0.115 + 0.77 * u * force) + up * ((0.27 + 0.16 * cos(k)) * arc)
      let spin = k + 8.6 * u
      let rib = (ray * cos(spin) + up * sin(spin)) * (0.091 * arc)
      let width = cross(up, ray) * (0.028 * arc)
      let lip = p + (up * cos(spin) - ray * sin(spin)) * (0.021 * arc)
      let shade = C(0.074, 0.23, 0.016, 1)
      let lime = C(0.69, 0.96, 0.127, 1)
      quad(p - rib, p - width, p + rib, lip, shade, lime)
      quad(p - rib, lip, p + rib, p + width, lime, shade)
    }
  }

  private mutating func bulkUp(_ beat: BattleBeat, _ root: V, _ axis: V, _ view: V) {
    let t = beat.age
    guard t > 5 && t < 201 else { return }
    let flex = Flex(beat.timeline)
    let body = flex.pose(beat.side)
    let base = root - body.resolveTravel(axis)
    let up = V(0, 1, 0)
    let near = cross(axis, up) * beat.side
    let back = base - near * 0.26 - axis * 0.083
    let front = base + near * 0.29 + axis * 0.08
    let plant = resolveArc(t, 33, 56)
    let pound = resolveArc(t, 72, 101)
    let flare = beat.timeline.envelope(.announce, 75, 93, 97, 123)
    let lift = 0.54 * flex.inhale + flare
    let chest = root + body.resolveSocket(axis, up * 0.66)
    illuminate(Impact(tint: C(1, 0.124, 0.045, 1)))
    bend(
      axis, C(back, 0.35 * flex.gather + 0.48 * plant), C(front, 0.36 * flex.stamp + 0.57 * pound),
      C(chest + axis * (0.36 * flex.breath), 0.42 * lift + 0.21 * flex.breath))
    resolveSod(back, -near, t - 34, 0.62)
    resolveSod(front, near, t - 73, 0.94)

    // Two pairs of ribs bow out with the chest. The back pair locks first.
    // Shorten the near shoulders to leave the expression clear at full size.
    for s: Float in [-1, 1] {
      for end: Float in [-1, 1] {
        let ray = axis * (0.79 * end) + near * (0.613 * s)
        let along = near * (0.79 * s) - axis * (0.613 * end)
        let lag: Float = 3 * end + 1.6 * s
        let clock = t - lag
        let rise = smooth(clock, 23, 55) * (1 - smooth(clock, 56, 75))
        let flexion = smooth(clock, 69, 94)
        let breakAway = smooth(clock, 109, 148)
        let swell = 0.58 * rise + flexion
        let power = (0.71 * rise + flexion) * (1 - breakAway)
        guard power > 0 else { continue }
        let height = (0.64 + 0.89 * swell) * (1 - 0.24 * smooth(dot(ray, view), 0.26, 0.94))
        let reach = 0.24 + 0.43 * swell + 0.024 * flex.strain
        let surge = smooth(clock, 76, 110)
        let liftOff = smooth(clock, 97, 131)
        let split = resolveArc(clock, 77, 133)
        let red = C(0.72, 0.018, 0.052, power)
        let orange = C(1, 0.27, 0.042, power)
        let bone = C(1, 0.93, 0.55, power)
        var prior: (V, V, V, V)?
        var crease: (V, V, V)?
        for j in 0...24 {
          let f = Float(j) / 24
          let u = breakAway + f * (1 - breakAway)
          let bulge = 4 * u * (1 - u)
          let curve = sin(.pi * u * u)
          let roll = 1 - smooth(abs(u - surge), 0.01, 0.24)
          let radius = 0.31 + reach * (0.36 * bulge + 0.64 * curve) + 0.073 * roll * bulge
          let bow = ray * radius + along * (0.24 * cos(.pi * u) - 0.12)
          let pos = base + bow + up * (0.064 + height * u + 0.21 * breakAway)
          // The muscle flares above the elbow and pinches at both ends.
          let width = (0.046 + 0.091 * u + 0.036 * roll) * sin(.pi * f) * power
          let fan = along * (1.23 * width)
          let face = ray * (width * 0.73) + up * (width * (u - 0.43))
          let lip = pos + face + fan * 0.51
          let ridge = pos + face * 1.28
          if let (a, b, c, d) = prior {
            let stripe = max(roll, 1 - smooth(abs(u - rise), 0.01, 0.119))
            let gleam = orange + (bone - orange) * stripe
            quad(a, pos - fan, ridge, b, red, gleam)
            quad(b, ridge, lip, c, bone, gleam)
            quad(c, lip, pos + fan, d, orange, red)
          }
          prior = (pos - fan, ridge, lip, pos + fan)

          // A second crease races up each loaded arch and folds out over
          // the shoulder just before the first puff of breath.
          guard split > 0, j >= 4 else { continue }
          let streak = split * resolveArc(f, 0.18, 0.96)
          let edge = pos + ray * (0.14 + 0.09 * curve + 0.19 * liftOff)
            + up * (0.32 * liftOff - 0.12 * f)
          let w = along * (0.051 * streak)
          let next = (edge - w, edge + ray * (0.048 * streak), edge + w)
          if let crease {
            resolveRidge(crease, next, view * (-beat.side * s * end), red, bone, orange)
          }
          crease = next
        }
      }
    }

    // Re-sample the tilted jaw at emission. The two whorls of breath
    // detach from the head and keep rolling as the fighter settles.
    for start: Float in [123, 142] {
      let u = (t - start) / 43
      guard u > 0 && u < 1 else { continue }
      let exhale = Flex(MoveTimeline(age: start, hit: -1)).pose(beat.side)
      let mouth = base + exhale.resolveTravel(axis) + exhale.resolveSocket(axis, V(0, 0.94, 0.33))
      let scale: Float = start == 123 ? 1 : 0.68
      // Let the smaller exhale thin out against the raised fists.
      let opacity: Float = start == 123 ? 1 : Flex.secondBreath
      let dir = normalize(exhale.resolveSocket(axis, V(0, 0.11, 1)))
      let radial = normalize(cross(dir, up))
      let top = cross(radial, dir)
      for j in 0..<5 {
        let k = Float(j)
        let angle = k * 1.257 + 0.64 * u
        let out = top * cos(angle) + radial * sin(angle)
        let turn = top * sin(angle) - radial * cos(angle)
        let strength = smooth(u, 0, 0.13) * (1 - smooth(u, 0.47, 1))
        let mist = C(0.64, 0.83, 0.91, 0.59 * strength * opacity)
        let pearl = C(1, 0.99, 0.91, 0.93 * strength * opacity)
        var prior: (V, V, V)?
        for i in 0...14 {
          let f = Float(i) / 14
          let r = u * (2 - u)
          let curl = f * (4.71 + 0.59 * cos(k * 4)) * r
          let radius = (0.045 + (0.22 + 0.047 * sin(k)) * u) * (1 - cos(curl))
          let reach = (0.97 + 0.11 * cos(3 * k)) * r + 0.23 * sin(curl) - 0.41 * (1 - f) * (1 - f)
          let flow = dir * max(0, reach) + out * radius + top * (0.38 * u * u)
          let pos = mouth + flow * scale
          let w = 0.064 * strength * scale * sin(.pi * f)
          let lip = pos + (dir * sin(curl) - out * cos(curl)) * w
          if let (a, b, c) = prior {
            quad(a, pos - turn * w, lip, b, mist, pearl)
            quad(b, lip, pos + turn * w, c, pearl, mist)
          }
          prior = (pos - turn * w, lip, pos + turn * w)
        }
      }
    }
  }
}
