import simd

extension BattleBeat {
  // A used-move line can also precede an immunity, an existing condition or
  // a full bed of spikes. Only the move controller releases the cast. A pose
  // sampled without a controller (e.g. the effects replay) uses its own age.
  mutating func observeThicket(_ id: Int32, _ caster: Float, _ swinging: Bool) {
    guard thicketReleased != true else { return }
    let expected: Int32
    switch move {
    case .leechSeed: expected = 73
    case .stunSpore: expected = 78
    case .spikes: expected = 191
    default: return
    }
    thicketReleased = swinging && caster == side && id == expected
  }

  fileprivate var thicketCast: Bool { !missed && thicketReleased != false }

  var thicketForce: Float {
    guard thicketCast else { return 0 }
    switch move {
    case .leechSeed: return timeline.envelope(.announce, 39, 52, 57, 87)
    case .stunSpore: return timeline.envelope(.announce, 32, 55, 73, 111)
    case .spikes: return timeline.envelope(.announce, 42, 58, 66, 96)
    default: return 0
    }
  }

  var thicketPressure: Float {
    guard thicketCast else { return 0 }
    switch move {
    case .leechSeed:
      return 0.42 * timeline.envelope(.announce, 128, 171, 242, 315)
        + 0.47 * timeline.envelope(.announce, 174, 186, 190, 222)
    case .stunSpore:
      return 0.69 * timeline.envelope(.announce, 94, 101, 124, 162)
        + 0.31 * timeline.envelope(.announce, 125, 131, 136, 149)
    default: return 0
    }
  }

  func poseThicket(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    let t = timeline
    let send = thicketForce
    let caught = thicketPressure
    switch move {
    case .leechSeed where casting:
      // Cup the seed low, pitch up and let the head follow its descent.
      let coil = t.envelope(.announce, 7, 36, 39, 53)
      let follow = t.envelope(.announce, 64, 94, 105, 147)
      p.position += forward * (0.11 * send - 0.085 * coil)
      p.tilt += 0.22 * coil - 0.29 * send + 0.115 * follow
      p.action.x += 0.24 * coil
      p.action.y += send
    case .leechSeed where thicketCast:
      // The feet stay pinned. Twist out against the closing shoot, then sag.
      let resist = t.envelope(.announce, 191, 215, 226, 278)
      p.yaw += side * (0.32 * caught - 0.29 * resist)
      p.action.z += 0.23 * resist - 0.14 * caught
      p.action.x += 0.26 * caught
    case .stunSpore where casting:
      let inhale = t.envelope(.announce, 6, 29, 33, 55)
      let shake = sin((age - 46) * 0.17) * send
      p.tilt += 0.17 * send - 0.165 * inhale
      p.yaw += side * (0.24 * shake - 0.14 * inhale)
      p.action.z += 0.19 * shake
      p.action.y += 0.52 * inhale + 0.36 * send
      p.position += forward * (0.13 * send)
    case .stunSpore where thicketCast:
      let lock = t.envelope(.announce, 94, 99, 102, 113)
      let catchUp = t.envelope(.announce, 126, 130, 134, 146)
      p.position -= forward * (0.12 * caught)
      p.tilt -= 0.16 * caught + 0.11 * lock
      p.yaw += side * (0.12 * lock - 0.16 * catchUp)
      p.action.x += 0.18 * caught - 0.13 * lock
    case .spikes where casting:
      // Wind across the planted leg. The heavy step stops the body before
      // the shoulders, which carry the throw out to the last tine.
      let wind = t.envelope(.announce, 5, 36, 42, 59)
      let stamp = thicketCast ? t.envelope(.announce, 47, 58, 61, 80) : 0
      let unwind = thicketCast ? t.envelope(.announce, 48, 70, 77, 126) : 0
      p.yaw += side * (0.54 * wind - 0.47 * unwind)
      p.position += forward * (0.19 * send - 0.115 * wind)
      p.tilt += 0.24 * stamp - 0.13 * wind
      p.action.x += 0.13 * wind + 0.24 * stamp
      p.action.z += 0.22 * unwind - 0.16 * wind
    default: break
    }
    return true
  }
}

extension BattleInk {
  private func thicketMuzzle(_ root: V, _ axis: V) -> V {
    root + V(0, 0.56, 0) + axis * (axis.x < 0 ? 0.67 : 0.39)
  }

  mutating func plantLeechSeed(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ right: V, _ vertical: V
  ) {
    guard b.thicketCast, b.age >= 49, b.age < 333 else { return }
    let t = b.age
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    let foot = V(target.x, 0.034, target.z) - axis * 0.36 + across * 0.24
    let flight = min(1, (t - 49) / 48)
    let bounce = min(1, max(0, (t - 97) / 12))
    let hop = 3.3 * flight * (1 - flight) + 0.39 * bounce * (1 - bounce)
    let husk = 1 - smooth(t, 110, 131)
    if husk > 0 {
      let end = foot - axis * (0.09 * (1 - bounce))
      let start = thicketMuzzle(root, axis)
      let c = start + (end - start) * flight + up * (hop + 0.044 * flight)
      let turn = flight * 5.4 + bounce * 0.88
      let a = (right * cos(turn) + vertical * sin(turn)) * (0.09 * husk)
      let w = (vertical * cos(turn) - right * sin(turn)) * (0.067 * husk)
      quad(c - a, c - w, c + a, c + w, C(0.36, 0.13, 0.04, 1), C(1, 0.73, 0.22, 1))
      quad(
        c - a * 0.7, c + w * 0.28, c + a, c + w * 0.6,
        C(1, 0.77, 0.36, 1), C(1, 1, 0.65, 1))
    }
    let tap = b.timeline.envelope(.announce, 95, 98, 100, 117)
    if tap > 0 { bend(axis, C(foot, tap * 0.39)) }
    let fade = 1 - smooth(t, 278, 333)
    // Two runners trace opposite sides of the ankle. Their tips turn up
    // before the leaves unfold. The residual drain belongs to ConditionFX.
    for sign: Float in [-1, 1] {
      let grow = smooth(t, sign < 0 ? 107 : 121, sign < 0 ? 175 : 197)
      guard grow > 0 else { continue }
      var path = [V]()
      var widths = [V]()
      for i in 0...12 {
        let u = Float(i) / 12
        let s = grow * u
        let angle = 3.9 * s * sign
        let radial = across * sin(angle) + axis * (1 - cos(angle))
        let rise = smooth(s, 0.24, 1) * (sign < 0 ? 0.52 : 0.34)
        path.append(foot + radial * 0.36 - across * (0.24 * s) + up * rise)
        widths.append((up * (1 - s) + right * s) * (0.034 * (1 - 0.62 * u) * fade))
      }
      strip(path, widths, C(0.37, 0.83, 0.11, fade), 0)
      let open = smooth(grow, 0.76, 1) * fade
      let base = path[12]
      for dir: Float in [-1, 1] where open > 0 {
        let leaf = (right * (0.16 * dir) + up * (0.15 - 0.06 * b.thicketPressure)) * open
        let rib = (right - up * dir) * (0.044 * open)
        let mid = base + leaf * 0.46
        quad(
          base, mid - rib, base + leaf, mid + rib, C(0.09, 0.51, 0.14, fade),
          C(0.8, 0.97, 0.24, fade))
      }
    }
  }

  mutating func siftStunSpore(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V,
    _ right: V, _ vertical: V
  ) {
    guard b.thicketCast, b.age >= 44, b.age < 199 else { return }
    let across = cross(axis, V(0, 1, 0))
    let source = thicketMuzzle(root, axis)
    // Two head sweeps shed a narrow stream. Air resistance spreads it into
    // a hanging veil, with the heavier grains falling through first.
    for i in 0..<19 {
      let n = Float(i)
      let phase = n * 2.4
      let time = b.age - 44 - n * 2
      let weight = Float(i % 5) * 0.25
      let duration = 65 - 24 * weight
      let fall = min(1, max(0, (time - 42) / duration))
      let settled = time - 42 - duration
      let opacity = smooth(time, 0, 6) * (1 - smooth(settled, 0, 10))
      guard opacity > 0 else { continue }
      let u = min(1, time / (59 - 9 * weight))
      let travel = u * (1.85 - 0.85 * u)
      let sweep = 0.15 * sin((n * 2 - 2) * 0.17)
      let drift = 0.61 * cos(phase) + 0.092 * sin(min(time, 42 + duration) * 0.093 + phase)
      let lane = target - axis * (0.14 + 0.24 * sin(phase) + 0.12 * b.thicketPressure)
      var c = source + (lane - source) * travel
      c += across * (sweep * (1 - travel) + drift * travel)
      let high = target.y + 0.38 + 0.28 * sin(phase) - 0.23 * weight
      c.y = 0.03 + (source.y - 0.03 + (high - source.y) * travel) * (1 - fall * fall)
      let size = 0.034 + 0.028 * weight
      let w = right * size
      let turn = 1.25 + 0.25 * cos(time * 0.16)
      let flatten = smooth(fall, 0.95, 1)
      let h = (vertical * (turn * (1 - flatten)) + axis * flatten) * size
      quad(c - w, c - h, c + w, c + h, C(1, 0.52, 0.025, opacity), C(1, 0.98, 0.36, opacity))
      if i.isMultiple(of: 2) {
        // As each fork of the veil stalls it builds charge. Quills
        // stick out at right angles and collapse as the grains fall.
        let charge = opacity * (1 - fall)
        let prong = h * (1.2 + 0.62 * cos(phase + 0.15 * time))
        let trail = c - axis * (0.36 * sin(.pi * u))
        strip([trail, c], [.zero, h * 0.64], C(1, 0.84, 0.15, charge), 1)
        arcLight(c, cross(right, vertical), 0.22, C(1, 0.53, 0.041, charge * 0.72))
        let fringe = C(1, 0.94, 0.41, charge * travel)
        strip([c - prong, c, c + prong], [.zero, w * 0.64, .zero], fringe, 1)
        strip([c - 1.5 * w, c, c + 1.5 * w], [.zero, h * 0.31, .zero], fringe, 1)
      }
    }
    // A short kink on alternating sides coincides with each muscle catch.
    for sign: Float in [-1, 1] {
      let age = b.age - (sign < 0 ? 94 : 126)
      let snap = smooth(age, -4, 3) * (1 - smooth(age, 9, 21))
      guard snap > 0 else { continue }
      let slip = smooth(age, -3, 20)
      let p = target + right * ((0.45 + 0.13 * slip) * sign) + vertical * (0.13 - 0.31 * slip)
      let w = right * (0.06 * snap)
      let k = right * ((0.077 + 0.053 * snap) * sign)
      let tip = p - k * 0.74 - vertical * 0.47
      let arc = [p + vertical * 0.49 + k, p - k + vertical * 0.049, p + k, tip]
      strip(arc, [.zero, w * 1.9, w * 1.9, .zero], C(1, 0.46, 0.02, 0.68 * snap), 0)
      strip(arc, [.zero, w, w, .zero], C(1, 1, 0.47, snap), 1)
      arcLight(p, cross(right, vertical), 0.43, C(1, 0.62, 0.05, snap * 0.69))
    }
    let settle = b.timeline.envelope(.announce, 125, 146, 153, 181)
    if settle > 0 { bend(axis, C(target.x, 0.03, target.z, 0.18 * settle)) }
  }

  mutating func scatterSpikes(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    guard b.thicketCast, b.age >= 54, b.age < 197 else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    // PairEffects supplies the user's own mark for an opposing-field move.
    let paired = dot(target - root, axis) < 0.5
    let center = paired ? root + axis * (2.92 - 0.19 * b.thicketForce) : target - axis * 0.62
    let floor = V(center.x, 0.022, center.z)
    let fade = 1 - smooth(b.age, 162, 197)
    for i in 0..<3 {
      let n = Float(i)
      let elapsed = b.age - 54 - n * 6
      guard elapsed >= 0 else { continue }
      let span: Float = i == 0 ? 39 : i == 1 ? 43 : 49
      let u = min(1, elapsed / span)
      let sink = elapsed - span
      let land = floor + across * ((n - 1) * 0.51) + axis * (i == 1 ? -0.21 : 0.06)
      let start = root + axis * 0.33 + up * 0.42 + across * ((n - 1) * 0.16)
      let height = (2.4 + n * 0.28) * u * (1 - u)
      let press = smooth(sink, 0, 3) * (1 - smooth(sink, 3, 9))
      let c = start + (land - start) * u + up * (height - press * 0.018)
      let turn = (u - 1) * (2 * Float.pi) + 0.16 * press
      let spine = up * cos(turn) + axis * sin(turn)
      let edge = axis * cos(turn) - up * sin(turn)
      let tip = c + spine * 0.255 + across * ((n - 1) * 0.052)
      let a = c - edge * 0.13
      let d = c + edge * 0.085
      let left = d - across * 0.123
      let right = d + across * 0.123
      let alpha = fade * smooth(elapsed, 0, 4)
      let steel = C(0.58, 0.55, 0.67, alpha)
      let shade = C(0.19, 0.15, 0.26, alpha)
      let glint = C(0.97, 0.93, 0.84, alpha)
      for (p, q, color) in [(a, left, steel), (left, right, shade), (right, a, shade)] {
        vertices.append(Vertex(position: p, color: color))
        vertices.append(Vertex(position: q, color: color))
        vertices.append(Vertex(position: tip, color: glint))
      }
      if sink < 0 {
        vertices.append(Vertex(position: left, color: shade))
        vertices.append(Vertex(position: a, color: shade))
        vertices.append(Vertex(position: right, color: shade))
      }
      let tap = smooth(sink, -1, 1) * (1 - smooth(sink, 2, 9))
      if tap > 0 { bend(axis, C(land, 0.52 * tap)) }
    }
  }
}
