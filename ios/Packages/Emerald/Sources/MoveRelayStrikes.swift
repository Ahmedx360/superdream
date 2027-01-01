import simd

// One stroke per Encounter beat. Count only blows already delivered, including
// when the last recovery has expired during a critical or a party member's line.
private struct RelayStroke {
  let hand, level, time, weight: Float

  private let held, blend: Float

  init(_ beat: BattleBeat, casting: Bool = false) {
    hand = beat.precedingHits.isMultiple(of: 2) ? 1 : -1
    level = Float(beat.precedingHits % 3) - 1
    // The ordinary StrikePace approaches age 200. Keep the last few frames
    // of travel on the blink clock. A spent swing can only unwind.
    let age = beat.missed ? beat.age * 2 : beat.performanceAge
    held = min(0, (age - 200) * 0.2)
    time = beat.contact ?? held
    // A shortened animation can blink before the run-up finishes. Carry the
    // actual pose through the splice and take a smaller step on a short clock.
    blend = casting && held < 0 && beat.contact != nil ? smooth(time, 0, 7) : 1
    if casting && beat.contact != nil {
      weight = 0.26 + 0.74 * smooth(age, 100, 185)
    } else {
      weight = beat.contact == nil && !beat.missed ? 1 - smooth(age, 210, 261) : 1
    }
  }

  func pulse(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    let loaded = smooth(held, a, b) * (1 - smooth(held, c, d))
    return loaded * (1 - blend) + blend * weight * smooth(time, a, b) * (1 - smooth(time, c, d))
  }

  func hop(_ start: Float, _ end: Float) -> Float {
    let u = min(1, max(0, (time - start) / (end - start)))
    let v = min(1, max(0, (held - start) / (end - start)))
    return 4 * (v * (1 - v) * (1 - blend) + weight * u * (1 - u) * blend)
  }
}

extension BattleBeat {
  private func relayFall(_ p: inout Pose) {
    guard knockout else { return }
    p.flash += smooth(impact, 32, 61)
    p.lift += 0.55 * smooth(impact, 33, 78)
    p.scale *= 1 - smooth(impact, 50, 78)
  }

  func poseCrossSlap(_ p: inout Pose, casting: Bool) {
    let s = RelayStroke(self, casting: casting)
    let axis = V2(0.8, -0.6) * side
    let across = V2(0.6, 0.8) * (side * s.hand)
    if casting {
      // Skip into reach with the shoulder held back. The hips reverse first.
      let load = s.pulse(-36, -19, -16, -9)
      let step = s.pulse(-17, 1, 7, 30)
      let wind = s.pulse(-24, -9, -6, 3)
      let whip = s.pulse(-4, 5, 7, 21)
      let catchFoot = s.pulse(23, 29, 30, 36)
      p.position += axis * (1.53 * step - 0.10 * load)
      p.position += across * (0.29 * wind - 0.17 * whip)
      p.yaw += s.hand * (0.56 * wind - 0.74 * whip + 0.10 * catchFoot)
      p.lift += 0.19 * s.hop(-16, -1) + 0.14 * s.hop(10, 29)
      p.action.x += 0.16 * load + 0.09 * catchFoot
      p.action.z += s.hand * (0.14 * wind - 0.18 * whip)
      p.tilt += 0.19 * step - 0.10 * catchFoot
    } else {
      let turn = s.pulse(2, 5, 6, 17)
      let slip = s.pulse(3, 9, 10, 29)
      let check = s.pulse(12, 18, 19, 32)
      p.position += (axis * 0.10 - across * 0.26) * slip
      p.yaw += s.hand * (0.64 * turn - 0.16 * check)
      p.action.z += s.hand * (0.24 * slip - 0.09 * check)
      p.tilt -= 0.11 * turn
      p.flash += 0.31 * s.pulse(1, 2, 3, 7)
      relayFall(&p)
    }
  }

  func poseCometDrive(_ p: inout Pose, casting: Bool) {
    let s = RelayStroke(self, casting: casting)
    let axis = V2(0.8, -0.6) * side
    let across = V2(0.6, 0.8) * (side * s.hand)
    if casting {
      let coil = s.pulse(-33, -14, -11, 1)
      let slide = s.pulse(-12, 3, 6, 26)
      let drive = s.pulse(-4, 3, 4, 11)
      let reset = s.pulse(19, 25, 27, 35)
      p.position += axis * (1.36 * slide + 0.26 * drive - 0.20 * coil)
      p.position += across * (0.16 * coil + 0.08 * slide)
      p.action.x += 0.25 * coil + 0.12 * reset
      p.action.y += 0.23 * drive
      p.tilt += 0.13 * coil + 0.35 * drive - 0.13 * reset
      p.yaw += s.hand * (0.35 * coil - 0.42 * drive)
      p.lift += 0.065 * s.hop(-10, 2) + 0.10 * s.hop(9, 25)
    } else {
      let fold = s.pulse(2, 4, 5, 11)
      let shove = s.pulse(3, 10, 11, 31)
      let land = s.pulse(12, 16, 17, 26)
      p.position += (axis * 0.41 + across * 0.08) * shove
      p.lift += (0.125 + 0.04 * s.level) * s.hop(4, 16)
      p.tilt += 0.21 * fold - 0.35 * shove + 0.09 * land
      p.action.x += 0.23 * fold + 0.14 * land
      p.yaw -= 0.23 * s.hand * shove
      p.flash += 0.39 * s.pulse(1, 2, 3, 8)
      relayFall(&p)
    }
  }

  func posePackCall(_ p: inout Pose, casting: Bool) {
    let s = RelayStroke(self, casting: casting)
    let axis = V2(0.8, -0.6) * side
    let flank = V2(0.6, 0.8) * (side * s.hand)
    if casting {
      // Look out to the arriving side, stamp, then track the rush inward.
      let look = s.pulse(-38, -24, -20, -6)
      let stamp = s.pulse(-18, -13, -11, 1)
      let point = s.pulse(-15, -4, 3, 22)
      p.yaw += s.hand * (-0.66 * look + 0.22 * point)
      p.position += flank * (0.17 * look) + axis * (0.26 * point)
      p.lift += 0.15 * s.hop(-26, -13)
      p.action.x += 0.19 * stamp
      p.tilt += 0.30 * point - 0.21 * look
      p.action.y += 0.17 * point
    } else {
      let buckle = s.pulse(3, 6, 9, 21)
      let twist = s.pulse(4, 11, 12, 30)
      p.position += (axis * 0.17 - flank * 0.31) * twist
      p.action.x += 0.28 * buckle
      p.action.z += s.hand * 0.26 * buckle
      p.yaw += s.hand * 0.43 * twist
      p.tilt += 0.24 * buckle - 0.14 * s.pulse(13, 19, 20, 34)
      p.flash += 0.24 * s.pulse(2, 3, 4, 8)
      relayFall(&p)
    }
  }
}

extension BattleInk {
  mutating func crossSlap(_ beat: BattleBeat, _ target: V, _ axis: V, _ view: V) {
    let s = RelayStroke(beat)
    let ink = s.pulse(-5, 1, 6, 14)
    guard ink > 0 else { return }
    let across = V(-axis.z, 0, axis.x) * s.hand
    let mark = target - axis * 0.33 + view * 0.22 + across * 0.12
    let first = vertices.count
    // Two fingertips follow one curved stroke. The shorter one trails the turn.
    for finger in 0...1 {
      let k = Float(finger)
      var points = [V]()
      var widths = [V]()
      for i in 0...8 {
        let f = Float(i) / 8
        let u = smooth(s.time - 5 * (1 - f) - k * 0.6, -5, 9)
        let x = 2 * u - 1
        let y = 0.16 - 0.105 * k - 0.15 * x + 0.045 * s.level
        points.append(mark - across * (0.71 * x) - axis * (0.46 * x * x) + V(0, y, 0))
        let width = (0.104 - 0.051 * k) * sin(.pi * f)
        widths.append(V(0, width, 0))
      }
      strip(points, widths, C(1, 0.60, 0.39, ink * (1.06 - 0.34 * k)), 1)
    }
    // The palm checks at the cheek. The pressure keeps travelling over
    // the opposite shoulder while the head turns away from the fingers.
    let snap = s.pulse(1, 2, 4, 11)
    let center = mark + V(0, 0.13 + 0.045 * s.level, 0)
    if snap > 0 {
      if s.time >= 2 {
        illuminate(
          Impact(
            source: C(center, s.time - 1), impulse: C(-across, 0.37), tint: C(1, 0.61, 0.34, 1)))
      }
      arcLight(center, view, 0.29, C(1, 0.47, 0.21, snap * 0.66))
    }
    let up = V(0, 1, 0)
    for i in -1...1 {
      let n = Float(i)
      let age = s.time - 2 - 0.76 * (n + 1)
      guard age > 0 else { continue }
      let u = smooth(age, 0, 9)
      let strength = ink * sin(.pi * u)
      let out = axis * 0.46 - across * 0.62 + up * (0.58 * n + 0.19)
      let tip = center + out * (u + 0.21) + view * 0.082
      let root = center + out * (0.92 * u * u)
      let edge = (up + across * n) * (0.09 * strength)
      let mid = (root + tip) * 0.5 - across * (0.092 * strength)
      strip([root, mid, tip], [.zero, edge, .zero], C(1, 0.81, 0.54, strength), 1)
    }
    anchorPlates(from: first, at: target)
    if ground.sod { bend(-across, C(target, 0.41 * snap)) }
  }

  mutating func cometDrive(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let s = RelayStroke(beat)
    let fire = s.pulse(-8, 1, 4, 15)
    guard fire > 0 else { return }
    let flank = V(-axis.z, 0, axis.x) * s.hand
    let up = V(0, 1, 0)
    let fist = root + flank * 0.22 + up * 0.38
    let mark = target - axis * 0.34 + flank * 0.14 + view * 0.24 + up * (0.09 * s.level)
    let drive = smooth(s.time, -7, 2)
    let head = fist + (mark - fist) * drive
    let tail = (axis + up * (0.18 + 0.09 * s.level)) * (1 - smooth(s.time, 2, 8))
    strip(
      [head - tail, head - tail * 0.43, head, head + axis * 0.10],
      [.zero, up * 0.047, up * 0.12, .zero], C(1, 0.49, 0.08, fire), 1)
    // A compact, bevelled leading edge flattens against the guard.
    let squash = s.pulse(1, 2, 4, 9)
    let depth = axis * (0.13 - 0.08 * squash)
    let rim = up * ((0.09 + 0.08 * squash) * fire)
    for sign: Float in [-1, 1] {
      let edge = rim * sign
      strip(
        [head - depth + edge, head + edge * 0.86, head + depth],
        [.zero, edge * 0.34, axis * 0.035], C(1, 0.84, 0.39, fire), 0)
    }
    // A helical wake is squeezed flat against the guard, then breaks
    // around its rim. Each successive hand winds in the opposite sense.
    let first = vertices.count
    let split = smooth(s.time, 2, 13)
    for arm: Float in [0, .pi] {
      var trail = [V]()
      var width = [V]()
      for i in 0...12 {
        let u = Float(i) / 12
        let a = arm + s.time * 0.16 + u * 2.64
        let radial = flank * cos(a) + up * sin(a)
        let radius = 0.095 + 0.11 * (1 - u) + 0.15 * squash + split * (0.61 + 0.12 * u)
        let lag = (1 - u) * (0.68 - 0.31 * squash)
        let z = 0.36 * split - lag
        trail.append(head + radial * radius + axis * z)
        width.append(radial * (sin(.pi * u) * (0.052 + 0.04 * squash)))
      }
      strip(trail, width, C(1, 0.51, 0.12, fire), 1)
    }
    if s.time >= 2 {
      arcLight(mark, view, 0.39, C(1, 0.38, 0.12, 0.74 * squash))
      illuminate(
        Impact(source: C(mark, s.time - 1), impulse: C(axis, 0.54), tint: C(1, 0.58, 0.12, 1)))
      if ground.sod {
        bend(axis, C(root + axis * 0.15, 0.44 * squash), C(mark, 0.62 * fire))
        resolveSod(mark, axis, s.time - 4, 0.54)
      }
    }
    anchorPlates(from: first, at: head)
  }

  mutating func packCall(_ beat: BattleBeat, _ root: V, _ target: V, _ axis: V, _ view: V) {
    let s = RelayStroke(beat)
    let shade = s.pulse(-16, -9, 6, 19)
    guard shade > 0 else { return }
    let flank = V(-axis.z, 0, axis.x) * s.hand
    let mark = target + flank * 0.32 - axis * 0.16 + view * 0.11
    let start = root + axis * 0.38 + flank * 0.14
    // A low silhouette banks off the turf and hooks up under the flank.
    // Vary the approach by actual arrival order, never by party size.
    var points = [V]()
    var widths = [V]()
    for i in 0...10 {
      let f = Float(i) / 10
      let u = smooth(s.time - 10 * (1 - f), -17, 3)
      let bank = (0.49 + 0.068 * s.level) * 4 * u * (1 - u)
      var point = start + (mark - start) * u + flank * bank
      point.y = 0.13 + (mark.y - 0.13 + 0.08 * s.level) * smooth(u, 0.56, 1)
      let height = smooth(u, 0.51, 0.96)
      let width = 0.23 * sin(.pi * f * f) * shade
      points.append(point)
      widths.append((flank * (1 - height) + V(0, height, 0)) * width)
    }
    strip(points, widths, C(0.12, 0.064, 0.21, 0.84 * shade), 0)
    let lip = zip(points, widths).map { $0 + $1 }
    strip(lip, widths.map { $0 * 0.32 }, C(0.68, 0.36, 0.94, 0.92 * shade), 1)
    // The incoming shadow digs its claws into the flank and rolls off
    // the other side. Let the trailing point snag and peel away last.
    let up = V(0, 1, 0)
    let first = vertices.count
    for i in 0..<3 {
      let n = Float(i)
      let age = s.time - 0.98 * n
      let curl = smooth(age, -4, 10)
      let pull = s.pulse(-6, 1, 8, 16)
      guard pull > 0 else { continue }
      var claw = [V]()
      var span = [V]()
      for j in 0...10 {
        let u = Float(j) / 10
        let v = u + (1 - u) * smooth(age, 5, 15)
        let angle = 2.95 * curl * v
        let arch = 0.41 * sin(angle)
        let back = flank * ((0.32 + 0.071 * n) * (cos(angle) - 1))
        let step = axis * (0.22 * (v - 0.37)) + view * (0.17 + 0.07 * n)
        claw.append(points[10] + step + back + up * (arch + 0.17 * n - 0.28))
        span.append((up - flank * 0.32) * (0.078 * pull * sin(.pi * u)))
      }
      strip(claw, span, C(0.079, 0.026, 0.13, 0.83 * pull), 0)
      let rim = zip(claw, span).map { $0 + $1 }
      strip(rim, span.map { 0.37 * $0 }, C(0.81, 0.39, 1, pull), 1)
    }
    anchorPlates(from: first, at: points[10])
    if s.time >= 3 {
      illuminate(
        Impact(
          source: C(points[10], s.time - 2), impulse: C(-flank, 0.28), tint: C(0.56, 0.26, 0.87, 1))
      )
    }
    let rush = s.pulse(-14, -10, -5, 3)
    if ground.sod {
      bend(axis, C(points[8], 0.75 * rush), C(mark, 0.51 * s.pulse(2, 5, 6, 12)))
    }
  }
}
