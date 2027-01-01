import simd

// Three different punches. The arm extension is a world-space contact
// path, so a short limb, a substituted costume or a mirror opponent can
// all play it. The hand leaves the body only as the weight comes forward.
private struct Knuckles {
  typealias V = SIMD3<Float>
  let move: BattleBeat.Move
  let t, h, live, step, wind, swing: Float

  init(_ b: BattleBeat) {
    move = b.move
    live = b.running
    let age = b.missed ? smooth(b.age, 12, 93) * 200 : b.performanceAge
    let planted = smooth(age, 107, 171)
    // A disabled cartridge animation can skip the whole approach. Give
    // the missing step a few extra frames before releasing the punch.
    let length = move.contactLead + (5 * (1 - planted)).rounded()
    let contact = b.missed ? -1 : b.contact ?? -1
    h = contact - length
    t = min(200, age) + max(0, 200 - age) * smooth(contact, 0, length)
    step = smooth(t, 81, 153)
    wind = smooth(t, 22, 98) * (1 - smooth(t, 146, 193))
    // Keep the long cross chambered until the front foot is planted.
    let drive = smooth(t, move == .icePunch ? 181 : 165, 200)
    let finish = b.missed ? smooth(b.age, 91, 96) : smooth(contact, 0, length)
    let preload: Float = move == .icePunch ? 0.29 : 0.43
    swing = preload * drive + (1 - preload) * finish
  }

  var actor: Pose {
    let retreat = smooth(h, 7, 26)
    let push = 1 - retreat
    let arc = 4 * retreat * push
    let stride = sin(.pi * step)
    let land = sin(.pi * smooth(h, 23, 33))
    let lock = swing * (1 - smooth(h, 3, 13))
    var p = Pose(position: .zero, yaw: 0)
    switch move {
    case .firePunch:
      // Step outside, drop under the guard, rise on the rear toe. Let
      // the hips keep turning as the arc of fire clears the shoulder.
      let low = sin(.pi * smooth(t, 131, 200))
      let follow = smooth(h, 0, 8) * (1 - smooth(h, 8, 19))
      p.position.x = 0.24 * step * push - 0.31 * lock - 0.15 * follow
      p.position.y = (0.92 * step - 0.11 * wind + 0.61 * swing) * push
      p.yaw = 0.62 * wind + 0.21 * low - 0.71 * lock - 0.29 * follow
      p.tilt = 0.18 * low + 0.10 * wind - 0.18 * lock + 0.08 * land
      p.lift = 0.13 * stride + 0.29 * lock + 0.10 * follow + 0.13 * arc
      p.action.x = 0.22 * low + 0.07 * wind + 0.11 * land
      p.action.z = 0.18 * low - 0.29 * lock
    case .icePunch:
      // Set the feet. A straight cross travels from the back shoulder to
      // the wall of ice, locks against it and pulls the body into the skid.
      let brace = smooth(t, 81, 144) * (1 - smooth(h, 0, 7))
      let skid = sin(.pi * smooth(h, 3, 18))
      p.position.x = -0.17 * wind + 0.09 * brace
      p.position.y = (0.78 * step - 0.16 * wind + 0.79 * swing) * push + 0.12 * skid
      p.yaw = -0.41 * wind + 0.62 * lock + 0.18 * skid
      p.tilt = -0.11 * wind + 0.26 * lock - 0.11 * arc
      p.lift = 0.16 * stride + 0.14 * arc + 0.05 * brace
      p.action.x = 0.19 * brace + 0.15 * land
      p.action.z = 0.13 * lock
    default:
      // Lift the fist overhead during the leap. Land on the near foot,
      // compress, and pop back up in the wake of the downward stroke.
      let leap = sin(.pi * smooth(t, 126, 200))
      let sink = smooth(t, 169, 200) * (1 - smooth(h, 4, 16))
      p.position.x = -0.25 * leap + 0.19 * arc
      p.position.y = (1.18 * step - 0.16 * wind + 0.37 * swing) * push
      p.yaw = 0.31 * wind + 0.19 * leap - 0.49 * lock
      p.tilt = 0.18 * wind - 0.38 * leap + 0.31 * lock
      p.lift = 0.59 * leap + 0.29 * arc + 0.08 * lock
      p.action.x = 0.18 * wind + 0.24 * sink + 0.16 * land
      p.action.z = -0.25 * leap + 0.28 * lock
    }
    p.action.y = 0.24 * lock
    return p
  }

  var victim: Pose {
    let brace = smooth(t, 126, 197) * (1 - smooth(h, 0, 6))
    let shock = smooth(h, 0, 4) * (1 - smooth(h, 4, 15))
    let lift = sin(.pi * smooth(h, 1, 16))
    let step = smooth(h, 15, 32)
    let land = sin(.pi * step)
    var p = Pose(position: .zero, yaw: 0)
    p.action.x = 0.12 * brace + 0.18 * land
    switch move {
    case .firePunch:
      p.lift = 0.41 * lift + 0.07 * land
      p.position = V2(0.15 * lift, -0.42 * (smooth(h, 1, 12) - step))
      p.yaw = 0.41 * shock
      p.tilt = -0.40 * shock + 0.22 * land
      p.action.z = 0.23 * lift
    case .icePunch:
      // A compact shudder as the advancing ice breaks. Then the feet slide.
      let crack = sin(.pi * smooth(h, 2, 9))
      p.lift = 0.12 * lift + 0.13 * land
      p.position.y = -0.59 * (smooth(h, 2, 12) - step)
      p.tilt = -0.23 * shock + 0.12 * crack
      p.action.z = -0.13 * shock
      p.action.x += 0.18 * shock
    default:
      let recoil = sin(.pi * smooth(h, 4, 19))
      p.position.y = -0.29 * (smooth(h, 3, 12) - step)
      p.lift = 0.21 * recoil
      p.tilt = 0.28 * shock - 0.25 * recoil
      p.yaw = 0.17 * shock - 0.10 * recoil
      p.action.x += 0.26 * shock
    }
    p.flash = h < 0 ? 0 : 0.19 * (1 - smooth(h, 1, 6))
    return p
  }
}

extension BattleBeat {
  func poseKnuckles(_ p: inout Pose, forward: V2, casting: Bool) {
    let cue = Knuckles(self)
    let motion = casting ? cue.actor : cue.victim
    p.position += forward * motion.position.y + V2(-forward.y, forward.x) * motion.position.x
    p.yaw += motion.yaw
    p.tilt += motion.tilt
    p.lift += motion.lift
    p.action += motion.action
    p.flash += motion.flash
    if !casting && knockout && cue.h >= 0 {
      p.flash += smooth(cue.h, 24, 54)
      p.lift += 0.57 * smooth(cue.h, 31, 72)
      p.scale *= 1 - smooth(cue.h, 46, 72)
    }
  }
}

extension BattleInk {
  mutating func knuckles(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let cue = Knuckles(beat)
    guard cue.h < 29, cue.t > 19 else { return }
    let side = cross(axis, V(0, 1, 0))
    let up = V(0, 1, 0)
    let victim = cue.victim
    let base = target + axis * victim.position.y + side * victim.position.x - up * victim.lift
    let mark = base - axis * 0.39
    let swing = cue.swing
    let late = sin(.pi * swing)
    let socket: V
    let hand: V
    switch cue.move {
    case .firePunch:
      // Lead with the visible wrist on both sides. The far quadruped's
      // shoulder otherwise hides the whole coil until the last few ticks.
      let wrist = side * beat.side
      let coil = sin(.pi * smooth(cue.t, 97, 200))
      let rise = smooth(cue.h, 0, 7)
      socket =
        root + wrist * (0.36 + 0.17 * coil) + up * (0.49 - 0.18 * coil)
        + axis * (0.31 - 0.22 * coil)
      let hook = wrist * (0.29 * late) - up * (0.25 * late)
      let follow = (axis * 0.24 + up * 0.43 - wrist * 0.18) * rise
      hand = socket + (mark - socket) * swing + hook + follow
      fireHook(cue, hand, mark, axis, wrist, view)
    case .icePunch:
      let draw = smooth(cue.t, 96, 171) * (1 - swing)
      socket = root - side * 0.37 + up * 0.57 + axis * (0.40 - 0.32 * draw)
      hand = socket + (mark - socket) * swing + axis * (0.16 * smooth(cue.h, 0, 4))
      frostCross(cue, hand, mark, axis, side, view)
    default:
      let raise = smooth(cue.t, 53, 173)
      socket = root + side * 0.32 + up * (0.59 + 0.62 * raise) + axis * (0.36 - 0.29 * raise)
      let crown = up * (0.31 * late) + axis * (0.26 * late)
      let drop = (axis * 0.29 - up * 0.46) * smooth(cue.h, 0, 5)
      hand = socket + (mark - socket) * swing + crown + drop
      thunderHammer(cue, hand, mark, axis, side, view)
    }
  }

  // The flame curls round the near wrist. Carry its momentum past the
  // guard in an ascending hook that breaks apart into incandescent chips.
  private mutating func fireHook(
    _ c: Knuckles, _ hand: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let h = c.h
    let up = V(0, 1, 0)
    let lit = smooth(c.t, 19, 96) * (1 - smooth(h, 0, 9))
    let turn = c.live * 0.065 + 1.6 * c.swing
    let tint = C(1, 0.26, 0.023, 1)
    if lit > 0 {
      let orbit = 0.12 + 0.08 * c.wind
      for i in 0..<4 {
        let phase = turn + Float(i) * 1.57
        let back = axis * (0.11 + 0.72 * c.swing) + up * (0.37 * smooth(h, 0, 7))
        let heat: Float = i == 0 ? 1 : 0.61 + 0.17 * sin(phase * 0.73)
        tongue(view, across: side, radius: lit * (i == 0 ? 0.15 : 0.074), heat: heat, phase: phase)
        { f in
          let angle = phase + f * (3.63 - c.swing * 2.23)
          let ring = (side * sin(angle) + up * cos(angle)) * orbit
          let lick = up * (f * f * (0.36 + 0.13 * sin(phase)))
          return hand + ring * (0.32 + f) + lick - back * f
        }
      }
      arcLight(hand, view, 0.47, C(1, 0.22, 0.006, 0.78 * lit))
      bend(axis, C(hand, lit * (0.22 + 0.60 * c.swing)))
      illuminate(Impact(source: C(hand, 100.86), impulse: C(axis, 0.46 * lit), tint: tint))
    }
    guard h >= 0 else { return }
    let dir = normalize(axis * 0.72 + up * 0.61 - side * 0.38)
    illuminate(Impact(source: C(mark, h + 1), impulse: C(dir, 1.08), tint: tint))
    let through = 1 - powf(1 - smooth(h, 0, 16), 2)
    let cut = smooth(h, 4, 21)
    let head = mark + dir * (0.91 * through) + up * (0.48 * through * through)
    if cut < 1 {
      for i in 0..<5 {
        let k = Float(i) - 2
        let arc = sin(k * 3.9)
        let fan = side * (k * 0.23) + up * (arc * 0.13)
        let reach = 0.22 + 1.31 * through + 0.18 * arc
        let width = (0.16 - 0.047 * abs(k)) * (1 - cut)
        tongue(view, across: side, radius: width, heat: 1 - 0.18 * abs(k), phase: turn + k) { f in
          let u = 1 - (1 - cut) * f
          let drift = fan * (0.21 + u * through)
          let sweep = (axis - side * 0.36) * (sin(u * 2.11) * reach * 0.71)
          return mark + drift + sweep + up * (u * u * reach - 0.14)
        }
      }
    }
    arcLight(head, view, 0.57, C(1, 0.37, 0.04, 0.84 * (1 - through)))
    for i in 0..<12 {
      let k = Float(i)
      let age = h - Float(i % 4)
      guard age > 0 else { continue }
      let speed = 0.055 + 0.046 * sin(k * 3.94)
      let initial = dir * speed + side * (0.061 * sin(k * 2.4)) + up * (0.049 * cos(k * 2.4))
      let origin = mark + dir * (0.15 * Float(i % 4))
      let pos = origin + initial * age - up * (0.00265 * age * age)
      guard pos.y > 0.034 else { continue }
      let size = (0.037 + 0.013 * sin(k * 7.61)) * (1 - smooth(age, 3, 21))
      clinker(pos, initial - up * (0.0053 * age), size, view)
    }
    let gust = mark + axis * (1.19 * through)
    bend(axis, C(gust - side * 0.64, 1 - cut), C(gust + side * 0.41, 0.74 * (1 - cut)))
  }

  // Asymmetrical cut crystal. Draw the facing half of the shell so the
  // interior has blue depth without painting over its white broken edges.
  private mutating func frostSplinter(
    _ base: V, _ reach: V, _ radius: Float, _ view: V, _ twist: Float
  ) {
    guard radius > 0.001, length_squared(reach) > 0.00001 else { return }
    let axis = normalize(reach)
    let pole = abs(axis.y) < 0.93 ? V(0, 1, 0) : V(1, 0, 0)
    let x = normalize(cross(axis, pole))
    let y = cross(axis, x)
    let white = C(0.90, 1, 1, 1)
    let sun = normalize(V(-0.25, 0.77, 0.47))
    let top = base + reach
    let seam = base + reach * 0.29
    func rim(_ i: Int) -> V {
      let t = Float(i % 5) * 1.256637 + twist
      return seam + (x * cos(t) + y * (0.72 * sin(t))) * radius
    }
    for i in 0..<5 {
      let a = rim(i)
      let b = rim(i + 1)
      let normal = normalize(cross(b - a, top - a))
      let facing = dot(normal, view)
      if facing > 0 {
        let light = max(0, dot(normal, sun))
        let glint = powf(1 - min(1, facing), 3)
        let tint = V(0.026, 0.15, 0.48) + V(0.32, 0.66, 0.41) * light
        let facet = C(tint + V(repeating: 0.62 * glint), 0.88)
        let edge = a + (b - a) * 0.16
        vertices.append(contentsOf: [
          Vertex(position: a, color: white), Vertex(position: edge, color: facet),
          Vertex(position: top, color: white), Vertex(position: edge, color: facet),
          Vertex(position: b, color: facet), Vertex(position: top, color: white),
        ])
      }
      if dot(cross(a - b, base - b), view) > 0 {
        vertices.append(contentsOf: [
          Vertex(position: a, color: C(0.12, 0.44, 0.81, 0.87)),
          Vertex(position: b, color: C(0.39, 0.81, 1, 0.87)),
          Vertex(position: base, color: C(0.011, 0.093, 0.34, 0.94)),
        ])
      }
    }
  }

  // Build six crystal spurs on the gauntlet. Their slide scratches a
  // separate frost wake. On contact the spurs split along the grain.
  private mutating func frostCross(
    _ c: Knuckles, _ hand: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let h = c.h
    let up = V(0, 1, 0)
    let cold = C(0.27, 0.81, 1, 1)
    let load = smooth(c.t, 22, 118) * (1 - smooth(h, 0, 5))
    if load > 0 {
      let twist = 1.3 * smooth(c.t, 30, 162) + 0.51 * c.swing
      for i in 0..<6 {
        let angle = Float(i) * 1.0472 + twist
        let section = side * sin(angle) + up * cos(angle)
        let bud = smooth(c.t, 32 + 12 * Float(i), 72 + 14 * Float(i)) * load
        let start = hand - axis * (0.40 * bud) + section * (0.093 * bud)
        let extent = axis * (0.48 + 0.079 * sin(angle * 2)) + section * 0.12
        frostSplinter(start, extent * bud, 0.146 * bud, view, angle)
        let tip = hand + section * 0.21
        let end = tip - axis * (0.26 + c.swing * 1.12)
        strip(
          [end, end * 0.4 + tip * 0.6, tip], [.zero, section * 0.051, .zero],
          C(0.063, 0.63, 1, c.swing * c.swing * bud), 1)
      }
      arcLight(hand, view, 0.47, C(0.07, 0.58, 1, load * 0.64))
      illuminate(Impact(source: C(hand, 100.77), impulse: C(axis, 0.32 * load), tint: cold))
      bend(axis, C(hand, c.swing * 0.94))
    }
    guard h >= 0 else { return }
    // The hand lamp gives way to an expanding shock at contact. Keep
    // its radius steady as the reflected blue slides along the flank.
    let cheek = mark + (axis * 0.61 + view * 0.23) * smooth(h, 0, 13)
    illuminate(Impact(source: C(cheek, h + 1), impulse: C(axis, 0.85), tint: cold))
    let release = smooth(h, 0, 16)
    let fan = smooth(h, 0, 7)
    let thaw = 1 - smooth(h, 11, 26)
    for i in 0..<8 where thaw > 0 {
      let angle = Float(i) * 0.7854
      let sideward = side * sin(angle)
      let out = sideward + up * cos(angle)
      let split = smooth(h, 5 + Float(i % 3), 19)
      let drift = axis * (0.23 * split) - up * (0.39 * split * split)
      let head = mark + axis * 0.36 + out * (0.22 + 0.19 * fan + 0.29 * split) + drift
      let clearance = smooth(head.y, 0.025, 0.18)
      let length = 0.39 + 0.21 * sin(angle * 3 + 1)
      let slope = axis * (0.65 - 0.26 * split) + out * (length + 0.13 * split)
      let size = (0.11 + fan) * thaw * clearance
      frostSplinter(head - axis * 0.15, slope * size, 0.116 * size, view, angle * 0.37)
    }
    for i in 0..<11 {
      let k = Float(i)
      let age = h - 3 - Float(i % 5)
      guard age > 0 else { continue }
      let spin = k + age * 0.21
      let ray = up * cos(k * 2.4) + side * sin(k * 2.4)
      let seed = 0.5 + 0.5 * sin(k * 3.17)
      let velocity = ray * (0.053 + 0.033 * seed) + axis * (0.08 * cos(k * 1.41))
      let position = mark + axis * 0.24 + ray * 0.32 + velocity * age - up * (0.002 * age * age)
      guard position.y > 0.07 else { continue }
      let extent = (0.09 + 0.09 * seed) * (1 - smooth(age, 6, 20))
      let direction = ray * sin(spin) + axis * cos(spin)
      frostSplinter(position, direction * extent, extent * 0.24, view, spin)
    }
    let split = mark + axis * (1.27 * release)
    arcLight(split, view, 0.49, C(0.32, 0.84, 1, (1 - fan) * 0.66))
    bend(
      axis, C(split, 1 - release), C(split - side * 0.61, 0.68 * thaw),
      C(split + side * 0.61, 0.68 * thaw))
  }

  // One overhead conductor, then the current hits the ground hard enough
  // to race across the turf. Nothing forks into the target on a miss.
  private mutating func thunderHammer(
    _ c: Knuckles, _ hand: V, _ mark: V, _ axis: V, _ side: V, _ view: V
  ) {
    let h = c.h
    let up = V(0, 1, 0)
    let charge = smooth(c.t, 24, 120) * (1 - smooth(h, 0, 8))
    let amber = C(1, 0.74, 0.14, 1)
    if charge > 0 {
      let loop = c.live * 0.037 + 1.1 * c.swing
      let head = hand + up * (0.49 + 0.56 * c.swing)
      var chain = [V]()
      for i in 0...16 {
        let angle = Float(i) * 0.392699 + loop
        let radius: Float = i % 2 == 0 ? 0.23 : 0.34
        let lateral = (side * cos(angle) + axis * sin(angle)) * radius
        let arc = sin(angle * 3) * 0.077 + (Float(i) / 16 - 0.5) * 0.21
        chain.append(hand + lateral + up * arc)
      }
      filament(chain, view, 0.029 * charge, from: 0, to: charge)
      let peak = head + side * (0.24 * sin(loop))
      let pivot = (peak + hand) * 0.5
      let jump = side * 0.14 - axis * 0.06
      let path = [peak, pivot + jump + up * 0.14, pivot - jump, pivot - up * 0.08, hand]
      filament(path, view, 0.041 * charge, cold: true, from: 1 - c.swing, to: 1)
      arcLight(hand + view * 0.07, view, 0.48, C(1, 0.57, 0.014, charge))
      illuminate(Impact(source: C(hand, 100.95), impulse: C(axis, 0.44 * charge), tint: amber))
      bend(axis, C(hand, 0.39 * charge))
    }
    guard h >= 0 else { return }
    let foot = mark + axis * 0.29
    let point = V(foot.x, 0.055, foot.z)
    let press = smooth(h, 0, 5)
    let tear = smooth(h, 6, 17)
    let spread = smooth(h, 4, 16)
    let sink = mark + (point - mark) * press
    // Carry the pressure front down into the turf with the fist.
    illuminate(Impact(source: C(sink, h + 1), impulse: C(-up, 1.05), tint: amber))
    if tear < 1 {
      let elbow = mark + side * 0.17 + up * 0.43
      filament(
        [elbow + up * 0.49, elbow - side * 0.25, elbow, mark, sink], view,
        0.067 * (1 - tear), from: tear, to: 1)
      arcLight(sink, view, 0.46, C(1, 0.53, 0.03, 0.69 * (1 - tear)))
    }
    if spread > 0 && h < 24 {
      for i in 0..<4 {
        let k = Float(i)
        let angle = 0.39 + k * 1.5708
        let out = side * cos(angle) + axis * sin(angle)
        let crosswise = cross(out, up)
        let scale = 1.34 + 0.29 * cos(3 * k)
        var path = [point]
        for j in 1...8 {
          let f = Float(j) / 8
          let offset = crosswise * (0.12 * sin(34 * f + angle))
          let tooth = up * (0.052 + 0.18 * max(0, cos(f * 21 + angle)))
          path.append(point + out * (f * scale) + offset + tooth)
        }
        let start = smooth(h, 10 + Float(i % 3), 24)
        let reach = smooth(h, 4 + Float(i % 2), 12 + Float(i % 3))
        let weight = 1 - start
        filament(path, view, 0.039 * weight, cold: i % 2 == 0, from: start, to: reach)
        let branch = path[4]
        let fork = branch + crosswise * 0.18 + up * 0.29
        let path2 = [branch, fork, fork - crosswise * 0.15, fork + out * 0.22 + up * 0.17]
        filament(path2, view, 0.021 * weight, from: start, to: smooth(reach, 0.51, 1))
      }
    }
    let bow = side * (spread * 1.32)
    let push = axis * (spread * 0.75)
    bend(axis, C(sink + push, 1 - tear), C(sink + bow, 1 - tear), C(sink - bow, 1 - tear))
  }
}
