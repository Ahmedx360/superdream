import simd

extension BattleBeat {
  // Duel clears the script ID for a failed or ineffective move. The standalone
  // pose sampler sets age directly and has no live cartridge ticks.
  fileprivate var waltzReceived: Bool { !missed && (live == 0 || scriptMove != 0) }

  var mementoBreath: Float { timeline.envelope(.announce, 27, 52, 57, 73) }
  var mementoWeight: Float {
    guard waltzReceived else { return 0 }
    return 0.54 * timeline.envelope(.announce, 98, 111, 143, 184)
      + 0.46 * timeline.envelope(.announce, 119, 132, 153, 205)
  }

  func poseMemento(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let across = V2(-forward.y, forward.x)
    if casting {
      // Draw up to full height, then let the chest go hollow in one bow.
      // Leave visibility, scale and the actual fall to the cartridge.
      let gather = timeline.envelope(.announce, 4, 23, 28, 49)
      let open = mementoBreath
      let bow = timeline.envelope(.announce, 56, 76, 98, 178)
      let sink = timeline.envelope(.announce, 68, 81, 130, 202)
      p.position += forward * (0.12 * bow - 0.09 * open - 0.04 * gather)
      p.yaw += 0.25 * gather - 0.16 * open + 0.19 * sink
      p.tilt += 0.19 * gather - 0.24 * open + 0.47 * bow + 0.11 * sink
      p.action.x += 0.15 * gather + 0.23 * sink
      p.action.y += open
      p.action.z -= 0.14 * sink
    } else if waltzReceived {
      // Catch high on one shoulder. The other gives way a beat later.
      let catchBack = timeline.envelope(.announce, 94, 101, 103, 116)
      let twist =
        timeline.envelope(.announce, 97, 108, 112, 128)
        - 0.72 * timeline.envelope(.announce, 118, 130, 137, 176)
      let load = mementoWeight
      p.position -= forward * (0.11 * catchBack + 0.13 * load)
      p.position += across * (0.073 * twist)
      p.tilt += 0.38 * load - 0.23 * catchBack
      p.yaw += 0.31 * twist
      p.action.x += 0.26 * load
      p.action.z += 0.21 * twist
    }
  }

  var teeterAccent: Float {
    timeline.envelope(.announce, 19, 35, 38, 50)
      + 0.76 * timeline.envelope(.announce, 53, 64, 66, 75)
      + timeline.envelope(.announce, 76, 91, 96, 121)
  }
  var teeterStumble: Float {
    guard waltzReceived else { return 0 }
    return timeline.envelope(.announce, 84, 99, 101, 115)
      + timeline.envelope(.announce, 117, 133, 140, 173)
  }

  func poseTeeterDance(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    guard casting || waltzReceived else { return }
    let across = V2(-forward.y, forward.x)
    if casting {
      // Long step, quick switch, hang over the planted foot. The head
      // spots the next mark before the hips travel there.
      let prep = timeline.envelope(.announce, 3, 16, 19, 32)
      let spot =
        timeline.envelope(.announce, 12, 26, 37, 57)
        - timeline.envelope(.announce, 40, 56, 60, 78)
        + timeline.envelope(.announce, 61, 80, 89, 124)
      let step =
        timeline.envelope(.announce, 19, 39, 46, 65)
        - timeline.envelope(.announce, 46, 65, 71, 94)
        + 0.81 * timeline.envelope(.announce, 71, 94, 103, 143)
      let plant =
        timeline.envelope(.announce, 37, 43, 47, 57)
        + timeline.envelope(.announce, 62, 68, 70, 80)
        + timeline.envelope(.announce, 93, 99, 103, 121)
      p.position += across * (0.235 * step - 0.07 * prep)
      p.position += forward * (0.14 * timeline.envelope(.announce, 47, 67, 90, 147))
      p.yaw += 0.54 * spot - 0.21 * prep
      p.tilt += 0.21 * prep - 0.13 * teeterAccent + 0.17 * plant
      p.action.x += 0.16 * prep + 0.19 * plant
      p.action.y += teeterAccent
      p.action.z += 0.36 * step - 0.15 * spot
      p.lift += teeterHop(age, 20, 39) * 0.11 + teeterHop(age, 48, 65) * 0.066
      p.lift += teeterHop(age, 72, 96) * 0.16
    } else {
      // Follow the first step with the eyes, copy the second late, then
      // overrun the last stop and need a small crossing step to stay up.
      let look = timeline.envelope(.announce, 38, 55, 59, 84)
      let slip =
        timeline.envelope(.announce, 64, 89, 94, 123)
        - 1.28 * timeline.envelope(.announce, 94, 126, 134, 160)
        + 0.42 * timeline.envelope(.announce, 140, 162, 166, 199)
      let catchFoot = timeline.envelope(.announce, 152, 161, 163, 184)
      p.position += across * (0.187 * slip)
      p.position -= forward * (0.12 * teeterStumble)
      p.yaw += 0.28 * look - 0.37 * slip
      p.tilt += 0.24 * teeterStumble - 0.13 * slip + 0.15 * catchFoot
      p.action.x += 0.15 * (teeterStumble + catchFoot)
      p.action.z -= 0.33 * slip
      p.lift += 0.085 * teeterHop(age, 137, 156)
    }
  }
}

private func teeterHop(_ age: Float, _ start: Float, _ end: Float) -> Float {
  let u = min(1, max(0, (age - start) / (end - start)))
  return 4 * u * (1 - u)
}

extension BattleInk {
  // Two loose ends pull free of the bow, cross in flight and hang down
  // either side of the receiver. Each tip arrives on its own shoulder cue.
  mutating func inkMemento(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    guard b.waltzReceived else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    for i in 0...1 {
      let sign: Float = i == 0 ? 1 : -1
      let t = b.age - Float(i) * 21
      let opacity = smooth(t, 36, 57) * (1 - smooth(t, 118, 146))
      guard opacity > 0 else { continue }
      var spine = [V]()
      var widths = [V]()
      let start = root + up * 0.58 + axis * 0.29
      let end = target - axis * 0.24 + across * (0.34 * sign)
      for j in 0...14 {
        let u = Float(j) / 14
        let age = t - (1 - u) * 26
        let flight = smooth(age, 57, 99)
        let drop = smooth(age, 99, 122)
        let arc = sin(.pi * flight)
        let curl = (1 - flight) * (0.41 * cos(3.6 * u) - 0.13)
        let height = 0.28 * flight + 0.43 * arc - 0.66 * drop
        var point = start + (end - start) * flight
        point += across * (sign * (curl - 0.33 * arc))
        point += up * (height + (u - 0.5) * 0.54 * (1 - flight))
        spine.append(point)
        let width = 0.064 * sin(.pi * u) + 0.004
        widths.append((up * arc + across * (1 - arc)) * width)
      }
      strip(spine, widths, C(0.125, 0.052, 0.19, 0.92 * opacity), 0)
      strip(
        zip(spine, widths).map { $0 + $1 }, widths.map { $0 * 0.21 },
        C(1, 0.27, 0.46, 0.81 * opacity), 0)
    }
  }

  mutating func inkTeeterDance(_ b: BattleBeat, _ root: V, _ target: V, _ axis: V) {
    guard b.waltzReceived else { return }
    let up = V(0, 1, 0)
    let across = cross(axis, up)
    // Alternating heel sweeps. The last two echoes tip out of level
    // around the other dancer as the leader comes to a clean stop.
    for (i, at) in [Float(39), 65, 96, 92, 131].enumerated() {
      let echo = i >= 3
      let sign: Float = i == 1 || i == 3 ? -1 : 1
      let t = b.age - at
      let fade = smooth(t, -7, 2) * (1 - smooth(t, 5, echo ? 42 : 20))
      guard fade > 0 else { continue }
      let center = echo ? target + up * 0.57 : root + up * 0.075
      let travel = smooth(t, -7, echo ? 39 : 18)
      var points = [V]()
      var widths = [V]()
      for j in 0...12 {
        let u = Float(j) / 12
        let angle = (u + travel - 1) * (echo ? 3.7 : 2.3)
        let radial = across * (sign * sin(angle)) + axis * cos(angle)
        let dip = echo ? 0.19 * sign * sin(angle + 3 * travel) : 0.08 * u * u
        points.append(center + radial * (echo ? 0.48 : 0.39) + up * dip)
        widths.append((up + radial * 0.55) * (0.054 * sin(.pi * u)))
      }
      let hue = sign > 0 ? V(1, 0.43, 0.15) : V(0.13, 0.91, 0.76)
      strip(points, widths, C(hue, 0.87 * fade), 1)
      if !echo { bend(across * sign, C(center, fade * 0.34)) }
    }
  }
}
