import simd

// One swing per beat. Encounter and PairEffects alone decide whether another
// swing follows. Reserve the last few inches for the cartridge's blink.
private struct JavelinCue {
  let time, hit, close, strength: Float

  init(_ b: BattleBeat) {
    let edge = b.missed ? Float(-1) : b.impact
    hit = edge - 3
    close = smooth(edge, 0, 3)
    // A miss runs on the shorter dodge clock. An early HP write (including
    // animations off) carries the unfinished cast through the same splice.
    let age = b.missed ? b.age * 2.2 : b.age
    time = min(age, 200) + max(0, 200 - age) * close
    strength = 1 - smooth(age, 216, 258)
  }

  func pose(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(time, a, b) * (1 - smooth(time, c, d)) * strength
  }

  func hold(_ a: Float, _ b: Float) -> Float {
    smooth(time, a, b) * strength
  }

  var cannonSeat: Float { pose(17, 97, 125, 152) }
  var cannonKick: Float { pose(129, 150, 154, 193) }
  var cannonRock: Float { hold(162, 191) * (1 - smooth(hit, 2, 22)) }
  var cannonSlide: Float { 0.14 * cannonSeat - 0.26 * cannonKick - 0.09 * cannonRock }

  func recoil(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(hit, a, b) * (1 - smooth(hit, c, d))
  }
}

extension BattleBeat {
  func poseSkyJavelin(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let q = JavelinCue(self)
    let across = V2(-forward.y, forward.x)
    let h = q.hit
    if casting {
      let returnStep = smooth(h, 5, 29)
      let hold = 1 - returnStep
      switch move {
      case .furyAttack:
        // Tuck the point under the guard, then drive up off the back foot.
        let tuck = q.pose(16, 92, 103, 154)
        let stride = max(0, (q.time - 108) / 92)
        let drive = stride * stride * q.strength * hold
        let push = q.pose(121, 164, 166, 200)
        let land = q.recoil(19, 25, 26, 33)
        p.position += forward * (1.35 * drive - 0.19 * tuck + 0.22 * q.close * hold)
        p.position += across * (0.13 * tuck - 0.08 * drive)
        p.lift += 0.14 * push + 0.12 * sin(.pi * returnStep)
        p.yaw += 0.42 * tuck - 0.21 * drive
        p.tilt += 0.26 * tuck + 0.21 * push - 0.14 * drive + 0.12 * land
        p.action.x += 0.26 * tuck + 0.17 * land
        p.action.z += 0.23 * drive
      case .twineedle:
        // Open both shoulders, scissor them shut and recoil into a narrow guard.
        let spread = q.pose(12, 91, 106, 138)
        let snap = q.pose(101, 134, 136, 177)
        let guardPose = q.hold(136, 182) * (1 - smooth(h, 1, 17))
        p.position += forward * (0.29 * snap - 0.11 * spread + 0.07 * guardPose)
        p.yaw += 0.31 * spread - 0.32 * snap + 0.08 * guardPose
        p.tilt += 0.24 * snap - 0.16 * spread
        p.lift += 0.13 * spread + 0.045 * snap
        p.action.y += 0.71 * spread
        p.action.x += 0.18 * snap + 0.08 * guardPose
      case .pinMissile:
        // Bank out, flick high, track the diving point with the head.
        let bank = q.pose(9, 67, 73, 119)
        let flick = q.pose(68, 99, 104, 148)
        let track = q.hold(104, 184) * (1 - smooth(h, 0, 19))
        p.position += across * (0.19 * bank - 0.11 * track)
        p.position += forward * (0.12 * flick + 0.09 * track)
        p.yaw += 0.53 * bank - 0.25 * flick - 0.08 * track
        p.tilt += 0.17 * bank - 0.33 * flick + 0.15 * track
        p.lift += 0.24 * flick
        p.action.x += 0.22 * bank + 0.12 * q.pose(118, 147, 149, 175)
        p.action.z += 0.19 * flick
      case .spikeCannon:
        // Set the weight forward before the breech kicks back. The feet
        // stop first and the barrel rocks past level on the way down.
        let seat = q.cannonSeat
        let kick = q.cannonKick
        let rock = q.cannonRock
        p.position += forward * q.cannonSlide
        p.tilt += 0.15 * seat - 0.34 * kick + 0.12 * rock
        p.action.x += 0.28 * seat + 0.14 * rock
        p.action.y += 0.59 * kick
        p.lift += 0.062 * kick
      default: return false
      }
      return true
    }

    guard h >= 0 else { return true }
    let sting = q.recoil(0, 3, 4, 11)
    let check = q.recoil(0, 8, 11, 29)
    let plant = q.recoil(9, 14, 16, 26)
    switch move {
    case .furyAttack:
      p.position -= forward * (0.32 * check)
      p.lift += 0.19 * q.recoil(0, 6, 6, 15)
      p.tilt += 0.19 * plant - 0.32 * sting
      p.action.x += 0.24 * plant
    case .twineedle:
      p.position -= forward * (0.13 * check)
      let twist: Float = precedingHits.isMultiple(of: 2) ? 1 : -1
      p.yaw += twist * (0.26 * sting - 0.11 * plant)
      p.action.x += 0.19 * sting
      p.action.z -= 0.21 * check
    case .pinMissile:
      p.position -= forward * (0.15 * check) + across * (0.06 * side * check)
      p.tilt += 0.25 * sting - 0.11 * plant
      p.action.x += 0.28 * q.recoil(0, 5, 7, 16)
      p.lift += 0.073 * plant
    case .spikeCannon:
      p.position -= forward * (0.41 * q.recoil(0, 9, 16, 32))
      p.tilt += 0.16 * plant - 0.31 * check
      p.lift += 0.12 * q.recoil(0, 4, 5, 12)
      p.action.x += 0.23 * plant
    default: return false
    }
    p.flash += 0.19 * (1 - smooth(h, 1, 6))
    if knockout {
      p.flash += smooth(impact, 32, 61)
      p.lift += smooth(impact, 33, 78) * 0.57
      p.scale *= 1 - smooth(impact, 50, 78)
    }
    return true
  }
}

extension BattleInk {
  // A triangular section with a long point and a short bevel at the heel.
  // Its bright face turns with the projectile, independent of the camera.
  private mutating func skyQuill(
    _ tip: V, _ direction: V, _ span: Float, _ radius: Float,
    _ roll: Float, _ pigment: V, _ opacity: Float
  ) {
    let up = V(0, 1, 0)
    let crossbar = normalize(cross(direction, up))
    let normal = cross(crossbar, direction)
    let heel = tip - direction * span
    let shoulder = tip - direction * (0.74 * span)
    func edge(_ i: Int) -> V {
      let angle = roll + Float(i) * (2 * .pi / 3)
      return shoulder + (normal * cos(angle) + crossbar * sin(angle)) * radius
    }
    for i in 0..<3 {
      let a = edge(i)
      let b = edge(i + 1)
      let shade = C(pigment * (i == 0 ? 1 : i == 1 ? 0.42 : 0.73), opacity)
      let l = Vertex(position: a, color: shade)
      let r = Vertex(position: b, color: shade)
      let point = Vertex(position: tip, color: C(1, 1, 0.89, opacity))
      let base = Vertex(position: heel, color: C(pigment * 0.28, opacity))
      vertices.append(contentsOf: [point, l, r, base, r, l])
    }
  }

  // A glancing chip stretches out of the contact, then its tail catches up.
  // Each streak lives entirely on this hit's clock.
  private mutating func javelinSpark(
    _ origin: V, _ travel: V, _ view: V, _ tint: V, _ age: Float, _ width: Float
  ) {
    guard age >= 0, age < 1 else { return }
    let head = age * (2 - age)
    let tail = age * age
    let edge = cross(view, travel)
    let span = edge * (width / max(0.1, length(edge)))
    let color = C(tint, 0.94 * (1 - smooth(age, 0.44, 1)))
    strip([origin + travel * tail, origin + travel * head], [span, span], color, 2)
  }

  mutating func skyJavelin(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let q = JavelinCue(b)
    let h = q.hit
    guard h < 18, q.strength > 0 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    // The dodge moves the victim across the lane. Keep aiming through the
    // vacated mark and let the point run out beyond it.
    let past = b.missed ? smooth(b.age, 78, 104) : 0
    let pass = b.missed ? axis * (1.22 * past) - across * 0.78 : V.zero
    let mark = target - axis * 0.29 + view * 0.105 + pass
    let opacity = q.strength * (1 - smooth(h, 1, 8)) * (1 - smooth(past, 0.56, 1))
    let finish = b.missed ? smooth(b.age, 81, 91) : q.close
    let chip = mark + view * 0.22
    let alternate: Float = b.precedingHits.isMultiple(of: 2) ? 1 : -1
    let tint: V
    let impulse: V
    switch b.move {
    case .furyAttack:
      tint = V(1, 0.62, 0.19)
      impulse = axis * 0.81 + up * 0.51
      let draw = smooth(q.time, 112, 175)
      let reach = smooth(q.time, 156, 200)
      let sweep = q.recoil(1, 5, 6, 11)
      let base = root + up * (0.36 + 0.17 * reach)
      let ready = base + axis * (0.31 + 0.24 * reach) - up * (0.19 * (1 - reach))
      let thrust = 0.28 * reach + (1 - 0.28 * reach) * finish
      let tip = ready + (mark - ready) * thrust + up * (0.17 * sweep)
      let slope = up * (0.32 * finish + 0.23 * sweep - 0.24 * (1 - reach))
      if draw * opacity > 0 {
        skyQuill(
          tip, normalize(axis + slope), 0.51, 0.104 * draw,
          -0.44 + reach, tint, opacity * draw)
        let wake = base - axis * 0.23 + across * (0.16 * alternate)
        strip(
          [wake - up * 0.25, base + axis * 0.26 - up * 0.13, tip],
          [.zero, up * (0.091 * draw), .zero], C(tint, 0.72 * opacity), 1)
      }
      bend(axis, C(root, 0.46 * draw * opacity))
      javelinSpark(chip, up * 0.67 + axis * 0.41, view, tint, h / 10, 0.088)
      javelinSpark(chip, up * 0.48 - axis * 0.33, view, tint, (h - 1) / 7, 0.061)
    case .twineedle:
      // Two blades of one fork close on a single seam. The next ROM
      // animation owns the next puncture, even after a critical page.
      tint = V(0.83, 0.93, 0.23)
      impulse = axis * 0.51
      let open = smooth(q.time, 55, 106)
      let flight = max(0, (q.time - 115) / 85)
      let u = flight * (0.67 + 0.22 * flight) + finish * 0.11
      // Separate the blades vertically even when looking down the lane.
      let jaw = up * 0.88 - across * (0.32 * b.side)
      let base = root + up * 0.61 + axis * 0.27
      let lane = mark - base
      for sign: Float in [-1, 1] {
        if open * opacity > 0 {
          let lead = sign * alternate * 0.075
          let s = u + lead * (4 * u * (1 - u))
          let width = 0.34 * open * (1 - s * s) + 0.044
          let tip = base + lane * s + jaw * (sign * width)
          let dir = normalize(lane - jaw * (sign * 0.68 * s))
          skyQuill(tip, dir, 0.49, 0.074, sign * (0.6 + s), tint, opacity * open)
          if s > 0 {
            let end = tip - dir * 0.3
            let trail = min(0.69, s * 1.6)
            strip(
              [end - dir * trail, end - dir * (trail * 0.28), end],
              [.zero, jaw * 0.052, .zero], C(tint, opacity * 0.76), 1)
          }
        }
        let glance = axis * 0.28 - jaw * (sign * 0.53)
        let delay: Float = sign == alternate ? 0 : 1.5
        javelinSpark(chip, glance, view, tint, (h - delay) / 8, 0.072)
      }
    case .pinMissile:
      tint = V(0.26, 0.98, 0.68)
      // Leave on a high outside arc. Sample its tangent and curved wake
      // from the same path so the fin rolls into the dive before the tip.
      let start = root + up * 0.67 + axis * 0.21
      let bow = up * (0.79 + 0.08 * alternate) - across * (0.34 * b.side)
      let flight = max(0, min(1, (q.time - 84) / 116))
      let u = flight * (0.82 - 0.42 * flight + 0.51 * flight * flight) + 0.09 * finish
      func path(_ s: Float) -> V { start + (mark - start) * s + bow * (4 * s * (1 - s)) }
      let dir = normalize(mark - start + bow * (4 - 8 * u))
      impulse = dir * 0.74
      let alpha = opacity * smooth(q.time, 69, 94)
      if alpha > 0 {
        let dive = smooth(u, 0.48, 0.94)
        skyQuill(path(u), dir, 0.41 + 0.11 * dive, 0.092, 4.8 * u, tint, alpha)
        guard u > 0 else { return }
        var points = [V]()
        var widths = [V]()
        for i in 0...6 {
          let f = Float(i) / 6
          let s = u - min(0.32, u) * (1 - f)
          points.append(path(s))
          let tangent = normalize(mark - start + bow * (4 - 8 * s))
          let edge = cross(view, tangent)
          let width = (0.061 + 0.026 * dive) * sin(.pi * f)
          widths.append(edge * (width / max(0.2, length(edge))))
        }
        strip(points, widths, C(tint, alpha * 0.83), 1)
      }
      javelinSpark(chip, axis * 0.55 - up * 0.49, view, tint, h / 10, 0.09)
      javelinSpark(chip, -axis * 0.38 - up * 0.29, view, tint, (h - 1) / 8, 0.065)
    case .spikeCannon:
      tint = V(0.71, 0.83, 1)
      impulse = axis * 0.94
      let seat = smooth(q.time, 74, 123)
      let flight = max(0, (q.time - 131) / 69)
      let u = flight * (0.78 + 0.11 * flight) + 0.11 * finish
      let muzzle = root + up * 0.57 + axis * 0.46
      // Once loose the spike no longer travels with the recoiling body.
      let offset = axis * (0.14 - q.cannonSlide) - up * (0.062 * q.cannonKick)
      let launch = muzzle + offset * smooth(q.time, 122, 131)
      let tip = launch + (mark - launch) * u
      if seat * opacity > 0 {
        let bore = normalize(mark - launch)
        skyQuill(tip, bore, 0.68, 0.14 * seat, 0.31 + 6.8 * u, tint, seat * opacity)
        // Draw the pressure lines back from the shoulders of the spinning bolt.
        if u > 0 {
          let wake = min(0.83, 2.6 * u)
          for sign: Float in [-1, 1] {
            let shoulder = tip - bore * 0.46 + up * (sign * 0.074)
            let end = shoulder - bore * wake + up * (sign * 0.054)
            strip([end, shoulder], [up * 0.024, up * 0.061], C(tint, 0.68 * opacity), 1)
          }
        }
      }
      // The exhaust peels back in two short curls at the muzzle.
      let vent = q.pose(129, 147, 149, 182)
      if vent > 0 {
        let spread = smooth(q.time, 129, 182)
        for sign: Float in [-1, 1] {
          let out = across * sign
          let rim = muzzle + out * (0.13 + 0.23 * spread)
          strip(
            [muzzle, rim, rim - axis * (0.51 * spread) - up * 0.17],
            [.zero, up * (0.094 * vent), .zero], C(0.83, 0.88, 0.91, 0.69 * vent), 1)
        }
        bend(-axis, C(root, 0.69 * vent))
      }
      javelinSpark(chip, axis * 0.73 + up * 0.49, view, tint, h / 12, 0.105)
      javelinSpark(chip, axis * 0.69 - up * 0.34, view, tint, h / 9, 0.089)
      javelinSpark(chip, up * 0.56 - axis * 0.26, view, tint, (h - 2) / 9, 0.065)
      let skid = q.recoil(6, 11, 12, 18)
      if skid > 0 { bend(axis, C(target - up * 0.48, 0.55 * skid)) }
    default: return
    }
    guard h >= 0 else { return }
    illuminate(Impact(source: C(mark, h + 1), impulse: C(impulse, 0.72), tint: C(tint, 1)))
  }
}
