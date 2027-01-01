import simd

extension BattleBeat {
  var pollenRelease: Float {
    switch move {
    case .poisonPowder: return timeline.envelope(.announce, 48, 67, 76, 108)
    case .sleepPowder: return timeline.envelope(.announce, 34, 69, 86, 134)
    default: return timeline.envelope(.announce, 66, 77, 80, 104)
    }
  }

  var pollenResponse: Float {
    if missed { return 0 }
    switch move {
    case .poisonPowder: return timeline.envelope(.announce, 106, 119, 134, 194)
    case .sleepPowder: return timeline.envelope(.announce, 121, 157, 169, 208)
    default: return timeline.envelope(.announce, 119, 131, 145, 199)
    }
  }

  func posePoisonSweep(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    let across = V2(-forward.y, forward.x)
    if casting {
      // Wind onto the back foot. The shoulders keep turning after the foot plants.
      let load = timeline.envelope(.announce, 6, 43, 49, 68)
      let plant = timeline.envelope(.announce, 47, 66, 84, 145)
      let whip = timeline.envelope(.announce, 53, 76, 78, 119)
      let check = timeline.envelope(.announce, 90, 117, 120, 158)
      p.position += forward * (0.18 * plant - 0.09 * load) + across * (0.09 * (load - whip))
      p.yaw += 0.59 * load - 0.47 * whip + 0.10 * check
      p.tilt += 0.18 * load + 0.31 * plant - 0.09 * check
      p.action.x += 0.23 * load + 0.09 * plant
      p.action.z += 0.19 * (whip - load)
      p.action.y += 0.55 * pollenRelease
    } else {
      // Turn the face away, then tuck it into the near shoulder.
      let tuck = timeline.envelope(.announce, 124, 139, 143, 182)
      p.yaw += 0.38 * pollenResponse
      p.position -= forward * (0.11 * pollenResponse)
      p.tilt += 0.34 * tuck - 0.19 * pollenResponse
      p.action.x += 0.18 * tuck
    }
  }

  func poseSleepLoft(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let scoop = timeline.envelope(.announce, 4, 30, 35, 62)
      let lift = pollenRelease
      let drift = timeline.envelope(.announce, 61, 99, 104, 157)
      p.action.x += 0.18 * scoop
      p.action.y += 0.73 * lift
      p.position += forward * (0.10 * scoop - 0.07 * lift + 0.06 * drift)
      p.tilt += 0.31 * scoop - 0.34 * lift + 0.14 * drift
      p.yaw += 0.21 * (lift - drift)
      p.action.z -= 0.14 * drift
    } else {
      let follow = timeline.envelope(.announce, 81, 114, 119, 142)
      let nod = timeline.envelope(.announce, 130, 149, 150, 165)
      p.tilt += 0.22 * pollenResponse + 0.15 * nod - 0.19 * follow
      p.action.x += 0.18 * pollenResponse
      p.action.z += 0.11 * timeline.envelope(.announce, 143, 172, 176, 207)
    }
  }

  func poseSporeStamp(_ p: inout Pose, _ forward: V2, _ casting: Bool) {
    if casting {
      let squat = timeline.envelope(.announce, 7, 32, 36, 45)
      let flight = min(1, max(0, (age - 44) / 20))
      let land = timeline.envelope(.announce, 62, 68, 69, 81)
      p.lift += 0.29 * 4 * flight * (1 - flight)
      p.position += forward * (0.13 * flight * (1 - smooth(age, 82, 129)))
      p.tilt += 0.23 * squat - 0.17 * sin(.pi * flight) + 0.26 * land - 0.10 * pollenRelease
      p.action.x += 0.30 * squat + 0.32 * land
      p.action.y += 0.54 * pollenRelease
    } else {
      let catchBreath = timeline.envelope(.announce, 117, 127, 128, 143)
      p.tilt += 0.25 * pollenResponse - 0.36 * catchBreath
      p.action.x += 0.22 * pollenResponse
      p.position += forward * (0.065 * pollenResponse - 0.10 * catchBreath)
    }
  }
}

extension BattleInk {
  // A low rake of dark grains. The leading edge curls up off the turf,
  // the heavier trailing grains fall out before clearing the receiver.
  mutating func poisonSweep(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ right: V, _ vertical: V
  ) {
    let across = V(-axis.z, 0, axis.x)
    let start = root + axis * 0.36 + V(0, 0.43, 0)
    let end = b.missed ? start + axis * 2.5 - across * 0.36 : target - axis * 0.20
    let front = smooth(b.age, 59, 119)
    let wake = b.timeline.envelope(.announce, 60, 78, 92, 116)
    if wake > 0 { bend(axis, C(start + (end - start) * front, 0.36 * wake)) }
    // A gust undercuts the grass, then doubles back in a rolling curl.
    // Keep the dark front low so the recoil clears the powder.
    for i in 0..<10 {
      let n = Float(i)
      let phase = n * 2.4
      let t = b.age - 56 - n * 2.4
      let lift = smooth(t, 24, 71)
      let fade = smooth(t, 0, 8) * (1 - smooth(t, 63, 98)) * (b.missed ? 1 - b.resolve : 1)
      guard fade > 0 else { continue }
      let u = min(1, t / (59 + 4 * sin(phase)))
      let twist = lift * 4 + phase * 0.19
      let toss = sin(twist) * lift
      let arc = start + (end - start) * (u * (1.4 - 0.4 * u))
      var p = arc + across * (0.17 * cos(phase) + 0.38 * toss)
      p.y += lift * (0.19 - 0.34 * cos(twist)) - 0.24 * sin(.pi * u)
      p.y -= 0.41 * smooth(t, 64, 100)
      let width = 0.19 + 0.18 * lift
      let height = 0.13 + 0.16 * lift
      vaporLobe(
        p, right, vertical, V2(width, height), V(0.13, 0.016, 0.24),
        V(0.87, 0.29, 0.95), fade * 0.57, phase)
    }
    for i in 0..<32 {
      let f = Float(i)
      let phase = f * 2.4
      let t = b.age - 56 - f * 0.75
      let u = min(1, max(0, t / (59 + 5 * sin(phase))))
      let fade = smooth(t, 0, 7) * (1 - smooth(t, 61, 96)) * (b.missed ? 1 - b.resolve : 1)
      guard fade > 0 else { continue }
      let curl = smooth(u, 0.48, 1)
      let spread = 0.41 * cos(phase) * u + (0.20 - 0.014 * f)
      var p = start + (end - start) * (u * (1.4 - 0.4 * u))
      p += across * (spread + 0.13 * sin(5 * u))
      p.y += (0.24 + 0.18 * sin(phase)) * curl - 0.27 * sin(.pi * u)
      p.y -= 0.43 * smooth(t, 58, 101)
      let r = 0.046 + 0.018 * cos(phase)
      let x = right * r
      let y = vertical * r
      quad(p - x, p + y, p + x, p - y, C(1, 0.67, 0.98, fade), C(0.29, 0.013, 0.39, fade))
      if i.isMultiple(of: 4) {
        let tail = p - axis * (0.38 * sin(.pi * u)) - vertical * (0.10 * curl)
        strip([tail, p], [.zero, y * 0.74], C(1, 0.36, 0.64, 0.54 * fade), 1)
      }
    }
  }

  // The powder rides one updraft. On losing forward speed the flakes
  // turn edge-on at each reversal and seesaw down around the head.
  mutating func sleepLoft(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ right: V, _ vertical: V
  ) {
    let across = V(-axis.z, 0, axis.x)
    let start = root + axis * 0.23 + V(0, 0.77, 0)
    let end = b.missed ? start + axis * 2.4 - across * 0.44 : target - axis * 0.12
    // The last seed heads tug the updraft down over the bowing head.
    // Let the turf react to the downdraft once the powder has arrived.
    let settle = b.timeline.envelope(.announce, 118, 143, 154, 177)
    if !b.missed, settle > 0 {
      bend(axis, C(end.x, 0.07, end.z, 0.24 * settle))
    }
    for i in 0..<23 {
      let phase = Float(i) * 2.4
      let t = b.age - 49 - Float(i) * 1.5
      let fade = smooth(t, 0, 12) * (1 - smooth(t, 86, 121)) * (b.missed ? 1 - b.resolve : 1)
      guard fade > 0 else { continue }
      let sail = smooth(t, 0, 79 + 9 * cos(phase))
      let fall = smooth(t, 42, 127)
      let sway = sin(phase + t * 0.108)
      var p = start + (end - start) * sail
      p += across * (0.57 * sin(phase) * sail)
      p += axis * (0.21 * sway * fall)
      p.y += (0.76 + 0.14 * cos(phase)) * smooth(t, -8, 44) - 1.04 * fall
      let tilt = right + vertical * (0.64 * sway)
      let x = tilt * (0.076 + 0.019 * cos(phase))
      let y = vertical * (0.053 - 0.03 * abs(sway))
      let glow = C(0.88, 1, 0.96, fade)
      quad(p - x, p + y, p + x, p - y, glow, C(0.23, 0.71, 1, fade))
      if i.isMultiple(of: 3) {
        let falloff = 0.28 + 0.52 * sail
        arcLight(p, cross(right, vertical), 0.19, C(0.21, 0.77, 1, fade * falloff))
        let curl = 0.21 * sin(.pi * sail)
        let tail = p - axis * (2 * curl) + vertical * (0.22 * fall - 0.06)
        let half = (tail + p) * 0.5 + y * sway
        strip([tail, half, p], [.zero, y * 0.38, y * 0.81], C(0.60, 1, 1, 0.73 * fade), 1)
        // Split a pair of feathery wings to rock in the eddy on descent.
        for sign: Float in [-1, 1] {
          let wing = p + x * sign
          let tip = p + x * (1.44 * sign) + y * (1.31 + sway)
          quad(p, wing, tip, tip, C(0.16, 0.49, 0.91, fade), glow)
        }
      }
    }
  }

  // The stamp shakes loose a handful of ochre pods. One low skip,
  // then the split husks sink while the pale contents float up.
  mutating func sporeStamp(
    _ b: BattleBeat, _ root: V, _ target: V, _ axis: V, _ right: V, _ vertical: V
  ) {
    let across = V(-axis.z, 0, axis.x)
    let start = root + axis * 0.28
    let end = b.missed ? start + axis * 2.6 - across * 0.38 + V(0, 0.52, 0) : target - axis * 0.32
    let bounce = b.timeline.envelope(.announce, 90, 97, 101, 114)
    let stamp = b.timeline.envelope(.announce, 63, 69, 71, 86)
    bend(axis, C(start, 0.55 * stamp), C(start + (end - start) * 0.54, 0.29 * bounce))
    for i in 0..<8 {
      let phase = Float(i) * 2.4
      let t = b.age - 65 - Float(i) * 1.45
      let fade = smooth(t, 0, 5) * (1 - smooth(t, 85, 121)) * (b.missed ? 1 - b.resolve : 1)
      guard fade > 0 else { continue }
      let first = min(1, t / (29 + 3 * cos(phase)))
      let second = min(1, max(0, (t - 29 - 3 * cos(phase)) / 25))
      let open = smooth(t, 52, 80)
      let travel = 0.54 * first + 0.46 * second
      var p = start + (end - start) * travel + across * (0.5 * sin(phase) * travel)
      p.y = start.y + 0.07 + 0.28 * (1 - first) + 1.85 * first * (1 - first)
      p.y += (end.y - start.y) * second + 0.54 * second * (1 - second)
      let spin = phase + 0.13 * min(t, 51)
      let roll = right * cos(spin) + vertical * sin(spin)
      let rim = vertical * cos(spin) - right * sin(spin)
      let bounceDust = smooth(t, 27, 32) * (1 - smooth(t, 32, 44))
      if bounceDust > 0 {
        let mark = start + (end - start) * 0.54 + across * (0.27 * sin(phase))
        let base = V(mark.x, 0.08, mark.z)
        vaporLobe(
          base, right, vertical, V2(0.21, 0.14), V(0.51, 0.26, 0.02),
          V(1, 0.84, 0.41), 0.31 * bounceDust, phase)
      }
      if open > 0 {
        let w = fade * open
        let center = p + V(0, 0.41 * open, 0)
        let radius = 0.22 + 0.23 * smooth(t, 53, 116)
        vaporLobe(
          center, right, vertical, V2(radius, 1.16 * radius),
          V(0.58, 0.33, 0.15), V(1, 0.92, 0.49), w * 0.41, phase)
        arcLight(center, cross(right, vertical), radius, C(1, 0.79, 0.19, 0.51 * w))
      }
      for sign: Float in [-1, 1] {
        let edge = roll * (0.078 * sign)
        let center = p + edge * (3 * open) - vertical * (0.42 * open)
        let shell = fade * (1 - open)
        if shell > 0 {
          quad(
            center + rim * 0.11, center + edge + rim * 0.036,
            center + edge - rim * 0.059, center - rim * 0.08,
            C(1, 0.89, 0.35, shell), C(0.64, 0.20, 0.05, shell))
          let seam = edge * 0.19
          strip(
            [center - rim * 0.08, center, center + rim * 0.11],
            [.zero, seam, .zero], C(1, 0.86, 0.42, shell), 1)
        }
        if open > 0 {
          let rise = smooth(t, 52, 124)
          let drift = across * (0.12 * rise * sin(t * 0.12 + phase))
          let mote = p + edge * (4 * rise) + V(0, rise * (0.92 + 0.21 * cos(phase)), 0) + drift
          let x = right * 0.048
          let y = vertical * 0.061
          quad(
            mote - x, mote + y, mote + x, mote - y, C(1, 1, 0.78, fade * open),
            C(0.83, 0.94, 0.29, fade * open))
        }
      }
    }
  }
}
