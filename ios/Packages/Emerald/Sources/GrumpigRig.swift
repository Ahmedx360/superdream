import simd

// National 326 is Emerald 352. A stout show-off that thinks with its pearls and
// persuades with its hips: weight always sits over one foot, the other keeps
// time, hands draw what the mind is doing and the corkscrew tail answers late.
// Feet stay where they were put while the stage carries the body over them.
// Eyes and mouths are tiles of the face, one set out at a time.
// ios/Tools/skin326.mjs builds the 57 joints used here.
enum GrumpigRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private enum Eyes: Int { case open, sly, shut, happy, wince, trance }
  private enum Mouth: Int { case smile, gape, grit, frown, smirk }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // What is left in a spring after it has been let go.
  private static func ring(_ t: Float, _ period: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    let fade = 1 - t / life
    return sin(2 * .pi * t / period) * fade * fade
  }

  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  // Upper arm and forearm as directions in the chest, x away from the body.
  private struct Arm {
    var upper = V(0.74, -0.60, 0.30)
    var fore = V(-0.26, -0.40, 0.86)
    var wrist: Float = 0  // Positive drops the hand.

    mutating func go(_ w: Float, _ u: V, _ f: V, _ h: Float = 0) {
      let k = min(1, max(0, w))
      upper += (u - upper) * k
      fore += (f - fore) * k
      wrist += (h - wrist) * k
    }
  }

  private struct Foot {
    var shift = V.zero  // x away from the body, y off the floor.
    var toe: Float = 0  // Positive points the toes down.
    var heel: Float = 0  // Heel off, ball of the foot stays.
    var turn: Float = 0
  }

  private struct Motion {
    // Sign of the flank turned to the camera's side of the lane.
    let near: Float
    var place = V.zero
    var stance: Float = 0  // Turns feet and all.
    var sway = V.zero  // Hips over the feet.
    var drop: Float = 0
    var air: Float = 0
    var hips = V.zero  // Pitch, yaw, bank.
    var chest = V.zero
    var head = V.zero
    var squash: Float = 0
    var gut: Float = 0
    var arms = (Arm(), Arm())  // Near, far.
    var feet = (Foot(), Foot())
    var ears = V.zero  // Pricked, laid back, near ear alone.
    var snout: Float = 0
    var gape: Float = 0
    var coil: Float = 0  // Tail drawn out like a spring.
    var wag: Float = 0
    var lift: Float = 0  // Tail carried high.
    var glow: Float = 0  // Pearls swell with thought.
    var hover: Float = 0  // Feet leave the floor and tuck.
    var limp: Float = 0
    var eyes = Eyes.open
    var mouth = Mouth.smile
    var wink = false

    mutating func look(_ e: Eyes, _ m: Mouth? = nil, when on: Bool) {
      guard on else { return }
      eyes = e
      if let m { mouth = m }
    }

    mutating func both(_ w: Float, _ u: V, _ f: V, _ h: Float = 0) {
      arms.0.go(w, u, f, h)
      arms.1.go(w, u, f, h)
    }

    // Weight over one foot, +1 near. The free heel comes up and that hip drops.
    mutating func lean(_ x: Float) {
      sway.x += near * 0.062 * x
      hips.z -= near * 0.085 * x
      chest.z += near * 0.115 * x
      head.z -= near * 0.035 * x
      feet.0.heel += 0.30 * max(0, -x)
      feet.1.heel += 0.30 * max(0, x)
      wag -= near * 0.22 * x
    }

    // One bar of the dance: four steps of 26 ticks. The foot that lands takes
    // the weight, the opposite hand floats up, the gut arrives a beat late.
    mutating func dance(_ t: Float, _ w: Float, big: Float = 1) {
      guard w > 0.001 else { return }
      let beat: Float = 26
      let n = Int(max(0, t) / beat)
      let u = max(0, t) - Float(n) * beat
      let s: Float = n % 2 == 0 ? 1 : -1
      let across = s * (2 * smooth(u, 3, 15) - 1)
      let step = arc(u, 2, 13), land = pulse(u, 11, 14, 15, 22)
      lean(across * w * (0.9 + 0.35 * big))
      drop += w * (0.030 * land + 0.008)
      squash += w * 0.035 * land
      gut += w * (0.8 * pulse(u, 13, 17, 18, 25) - 0.4 * step)
      if s > 0 {
        feet.0.shift += V(0.050 * sin(.pi * smooth(u, 2, 13)), 0.075 * step, 0) * w * big
        feet.0.toe += 0.35 * step * w
      } else {
        feet.1.shift += V(0.050 * sin(.pi * smooth(u, 2, 13)), 0.075 * step, 0) * w * big
        feet.1.toe += 0.35 * step * w
      }
      let high = 0.5 + 0.5 * across
      arms.0.go(w * (1 - high), V(0.72, 0.42, 0.42), V(0.20, 0.90, 0.36), -0.35 * land)
      arms.0.go(w * high, V(0.86, -0.42, 0.10), V(0.66, -0.08, 0.72), 0.45)
      arms.1.go(w * high, V(0.72, 0.42, 0.42), V(0.20, 0.90, 0.36), -0.35 * land)
      arms.1.go(w * (1 - high), V(0.86, -0.42, 0.10), V(0.66, -0.08, 0.72), 0.45)
      head.z -= near * 0.10 * across * w
      head.x += 0.07 * land * w
      chest.y += near * 0.13 * across * w
      ears.x += 0.35 * step * w
      ears.y += 0.25 * land * w
      coil += (0.16 * land - 0.10 * step) * w
      lift += 0.15 * w
    }

    // Once round on the ball of the foot, off the ground for most of it.
    mutating func twirl(_ t: Float, _ w: Float, height: Float = 0.20, half: Bool = false) {
      let wind = pulse(t, 0, 9, 10, 17), fly = arc(t, 13, 35), land = pulse(t, 33, 37, 39, 52)
      stance += near * -0.34 * wind * w
      if half {
        // Hop round to the audience, hold it, hop back. Can stop anywhere.
        stance += near * 0.85 * pulse(t, 13, 33, 58, 70) * w
        air += 0.08 * arc(t, 57, 71) * w
        drop += (0.05 * pulse(t, 50, 55, 57, 62) + 0.05 * pulse(t, 69, 72, 73, 82)) * w
      } else if t < 37 {
        // A finished turn is no turn, so nothing unwinds when the weight goes.
        stance += near * 2 * .pi * smooth(t, 12, 37) * w
      }
      drop += (0.085 * wind + 0.095 * land) * w
      air += height * fly * w
      squash += (0.05 * wind + 0.07 * land - 0.06 * fly) * w
      both(w * wind, V(0.62, -0.52, 0.58), V(-0.45, -0.10, 0.88))
      both(w * fly, V(0.90, 0.30, 0.10), V(0.80, 0.55, 0.12), -0.2)
      both(w * land, V(0.88, -0.36, 0.05), V(0.80, 0.05, 0.55), 0.4)
      feet.0.toe += 0.65 * fly * w
      feet.1.toe += 0.65 * fly * w
      feet.1.shift += V(-0.03, 0.05, -0.05) * fly * w
      ears.y += (0.8 * fly - 0.4 * land) * w
      coil += (0.42 * fly - 0.30 * land + 0.18 * ring(t - 39, 13, 42)) * w
      gut += (0.9 * land + 0.8 * ring(t - 38, 12, 34) - 0.5 * fly) * w
      head.x += 0.12 * land * w
    }

    // Eleven seconds: a hand on the hip and a look down the snout, eight
    // steps of the dance with a turn to finish, a pat for a full belly.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float((tick + (near < 0 ? 251 : 0)) % 660)
      let breath = sin(Float(tick % 132) * (2 * .pi / 132))
      squash -= 0.010 * breath * w
      gut += 0.40 * breath * w
      chest.x -= 0.018 * breath * w
      ears.x += 0.08 * breath * w

      // Standing. Weight goes from one hip to the other and stays there.
      let stand = w * (1 - pulse(t, 206, 222, 498, 512))
      let shift = -1 + 2 * smooth(t, 88, 112) - 2 * smooth(t, 566, 592)
      lean(0.95 * shift * stand)
      let hipNear = stand * pulse(t, 96, 118, 188, 212)
      let hipFar = stand * (1 - pulse(t, 78, 100, 590, 616))
      arms.0.go(hipNear, V(0.93, -0.34, -0.14), V(-0.34, -0.62, 0.70), 0.5)
      arms.1.go(hipFar, V(0.93, -0.34, -0.14), V(-0.34, -0.62, 0.70), 0.5)
      // The free hand turns over: "well?"
      let well = pulse(t, 26, 40, 58, 74) * w
      arms.0.go(well, V(0.78, -0.32, 0.52), V(0.62, 0.30, 0.72), -0.55)
      head.z += near * 0.13 * well
      head.y += near * (0.20 * pulse(t, 18, 34, 70, 86) - 0.24 * pulse(t, 122, 138, 176, 192)) * w
      head.x -= 0.10 * well
      for at in [Float(104), 113, 146] {
        snout += pulse(t, at, at + 3, at + 4, at + 8) * w
      }
      let twitch = pulse(t, 60, 63, 64, 69) + pulse(t, 73, 76, 77, 81) + pulse(t, 540, 543, 544, 550)
      ears.z += twitch * w
      ears.x += 0.5 * pulse(t, 122, 134, 178, 192) * w
      coil += 0.07 * ring(t - 88, 21, 60) * w
      wag += near * 0.12 * sin(Float(tick % 180) * (2 * .pi / 180)) * w

      // Dance and turn.
      let steps = w * pulse(t, 206, 222, 408, 424)
      dance(t - 210, steps)
      twirl(t - 418, w * smooth(t, 412, 420) * (1 - smooth(t, 500, 506)), half: true)

      // Two pats and the gut answers.
      let hand = pulse(t, 504, 520, 562, 582) * w
      let tap = pulse(t, 520, 525, 526, 532) + pulse(t, 538, 543, 544, 550)
      arms.0.go(hand, V(0.84, -0.40, 0.50), V(-0.62 + 0.26 * (1 - tap), -0.44, 0.74 + 0.10 * (1 - tap)), 0.2)
      gut += (0.9 * ring(t - 526, 11, 26) + 1.0 * ring(t - 544, 11, 34)) * w
      head.x += 0.16 * hand
      head.z += near * 0.07 * hand

      guard w > 0.55 else { return }
      look(.sly, .smirk, when: t > 24 && t < 76 || t > 216 && t < 300)
      look(.happy, .smile, when: t > 316 && t < 408)
      look(.happy, .gape, when: t > 430 && t < 480)
      if t > 430, t < 480 { gape += 0.20 * pulse(t, 430, 438, 470, 480) * w }
      look(.shut, when: t > 514 && t < 564)
      for b in [Float(10), 90, 158, 164, 204, 498, 598] { look(.shut, when: t >= b && t < b + 6) }
    }

    // Long scripts hold the loaded pose. Keep it breathing without
    // moving what the effects are aimed from.
    mutating func wait(_ tick: Int, _ w: Float) {
      let t = Float((tick + (near < 0 ? 61 : 0)) % 148)
      let to = pulse(t, 4, 26, 44, 70) - pulse(t, 78, 100, 118, 144)
      sway.x += 0.016 * to * w
      hips.z -= 0.022 * to * w
      squash += 0.012 * pulse(t, 30, 44, 50, 68) * w
      gut += 0.35 * to * w
      ears.z += pulse(t, 90, 93, 94, 100) * w
      wag += 0.12 * to * w
      coil += 0.05 * to * w
    }

    // Out of the light spinning, down on both hooves, arms wide.
    mutating func arrive(_ t: Float, _ end: Float) {
      let fall = 1 - smooth(t, -16, 0)
      let flat = pulse(t, -2, 2, 4, max(8, end * 0.6))
      stance += near * 2.2 * fall
      air += 0.10 * fall
      hover += 0.8 * fall
      drop += 0.13 * flat
      squash += 0.13 * flat - 0.05 * fall
      gut += 1.3 * flat + ring(t - 4, 11, 30)
      coil += 0.45 * fall - 0.38 * flat + 0.2 * ring(t - 5, 12, 30)
      ears.y += fall - 0.6 * flat
      both(max(fall, 1 - smooth(t, end * 0.5, end)), V(0.92, 0.18, 0.18), V(0.80, 0.52, 0.22), -0.2)
      look(.shut, when: t < -3)
      look(.happy, .gape, when: t >= -3)
      gape += 0.24 * smooth(t, -3, 3)
    }

    // The trick it is known for. Fingers gather a thread out of the stones
    // on its brow, the hip swings through, one open hand lays the thought
    // on the target and the other holds the balance. On the hit it shuts.
    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 6))
      let dip = pulse(t, 2, 14, 18, 34) * hold
      let gather = pulse(t, 14, 38, 50, 64) * hold
      let send = smooth(t, 50, 63) * hold
      let kick = pulse(t, 54, 62, 65, 86) * hold
      let time = t + max(0, h)
      let spin = (time - 62) * 0.105
      let draw = send * smooth(t, 72, 96)
      let snap = pulse(h, 0, 3, 8, 18) * w, bow = pulse(h, 12, 20, 26, 37) * w

      drop += 0.055 * dip + 0.030 * gather + 0.060 * kick + 0.030 * send + 0.070 * snap
      lean(0.9 * gather - 1.0 * send)
      hips.y += near * (-0.26 * gather + 0.24 * send + 0.10 * snap)
      chest.y += near * (-0.28 * gather + 0.30 * send + 0.14 * snap)
      head.y -= near * (-0.42 * gather + 0.46 * send + 0.18 * snap)
      hips.x += 0.10 * dip - 0.08 * gather + 0.12 * kick + 0.13 * snap
      head.x += 0.14 * gather - 0.05 * send + 0.10 * snap - 0.12 * bow
      squash += 0.04 * dip - 0.03 * gather + 0.05 * kick + 0.06 * snap
      gut += 0.5 * gather - 0.9 * kick + 0.8 * snap + 0.7 * ring(h - 6, 12, 28)

      // Both hands climb to the stones, one always over the other.
      let roll = 0.16 * sin(time * 0.30) * gather
      arms.0.go(gather, V(0.62, 0.42, 0.66), V(-0.50, 0.80 + roll, 0.30), 0.2)
      arms.1.go(gather, V(0.62, 0.36, 0.68), V(-0.46, 0.70 - roll, 0.42), 0.2)
      arms.1.go(send, V(0.72, 0.22 + 0.10 * sin(spin) * draw, 0.64),
        V(0.52 + 0.28 * cos(spin) * draw, 0.30 + 0.24 * sin(spin) * draw, 0.94), -0.55)
      arms.0.go(send, V(0.92, -0.10, -0.18), V(0.80, 0.50 - 0.12 * sin(spin) * draw, 0.10), -0.45)
      arms.1.go(snap, V(0.66, 0.10, 0.70), V(-0.42, 0.62, 0.60), 0.75)
      arms.0.go(snap, V(0.86, -0.44, -0.12), V(0.20, -0.62, 0.70), 0.5)
      arms.1.go(bow, V(0.92, 0.12, 0.10), V(0.84, 0.36, 0.30), -0.3)
      feet.1.shift += V(0.01, 0.07 * arc(t, 48, 61), 0.085 * smooth(t, 48, 61)) * hold
      feet.1.shift.z += 0.085 * w * smooth(h, 0, 1) * (1 - smooth(h, 20, 32))
      feet.1.shift.y += 0.05 * arc(h, 20, 32) * w

      glow += 0.45 * gather + 0.85 * send * (0.75 + 0.25 * sin(time * 0.21)) + 1.1 * snap
      ears.x += 0.5 * gather + 0.8 * send
      ears.y += 0.6 * kick - 0.3 * snap
      coil += -0.22 * gather + 0.40 * kick + 0.10 * draw * sin(spin) - 0.30 * snap + 0.2 * ring(h - 5, 12, 30)
      wag += near * 0.25 * draw * cos(spin)
      lift += 0.35 * send
      look(.shut, .smile, when: gather > 0.35)
      look(.trance, .smirk, when: send > 0.4 || snap > 0.3)
      look(.happy, .smirk, when: h > 13)
    }

    // Thunder, ice and shadow are only borrowed. Two hands, a deep stance
    // and a shove from the belly.
    mutating func blast(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      let gather = pulse(t, 8, 38, 50, 62) * hold
      let push = smooth(t, 52, 62) * hold
      let kick = pulse(t, 54, 61, 63, 84) * hold
      let time = t + max(0, h)
      let shake = 0.5 * push * sin(time * 0.9)
      let spent = pulse(h, 6, 16, 22, 36) * w
      let churn = time * 0.24
      drop += 0.050 * gather + 0.085 * push + 0.03 * spent
      hips.x += -0.12 * gather + 0.17 * push + 0.08 * kick
      head.x += 0.10 * gather - 0.15 * push + 0.12 * spent
      sway.z += -0.055 * gather + 0.045 * push - 0.02 * kick
      hips.y -= near * 0.30 * gather
      chest.y -= near * 0.26 * gather
      head.y += near * 0.46 * gather
      feet.0.shift += V(0.045, 0.06 * arc(t, 44, 56), 0.07) * V(smooth(t, 44, 56), 1, smooth(t, 44, 56)) * hold
      feet.1.shift += V(0.045, 0, -0.03) * smooth(t, 10, 24) * hold
      feet.1.shift.y += 0.05 * arc(t, 10, 24) * hold
      arms.0.go(gather, V(0.72, -0.20, 0.62), V(-0.60, 0.24 + 0.26 * sin(churn), 0.66 + 0.2 * cos(churn)))
      arms.1.go(gather, V(0.72, -0.34, 0.58), V(-0.60, 0.10 - 0.26 * sin(churn), 0.70 - 0.2 * cos(churn)))
      both(push, V(0.40, 0.06 + 0.02 * shake, 0.91), V(-0.16, 0.16 + 0.03 * shake, 0.97), -0.9)
      both(spent, V(0.84, -0.50, 0.12), V(0.42, -0.62, 0.60), 0.6)
      squash += 0.05 * gather + 0.05 * kick + 0.004 * shake
      gut += 0.8 * gather - 0.8 * kick + 0.25 * shake + 0.6 * ring(h - 8, 12, 26)
      ears.y += 0.9 * push + 0.12 * shake
      coil += -0.28 * gather + 0.42 * kick + 0.05 * shake
      lift += 0.3 * push
      glow += 0.5 * gather + 0.6 * push
      gape += 0.05 * push
      look(.sly, .frown, when: gather > 0.3)
      look(.sly, .grit, when: push > 0.4)
      look(.shut, .smile, when: spent > 0.45)
    }

    // The tail is a spring. It sits back on it, lets go, arrives belly first
    // and is thrown clear by its own bounce.
    mutating func bounce(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 5))
      let paw = arc(t, 6, 19) + arc(t, 20, 33)
      let coilUp = pulse(t, 24, 74, 92, 106) * hold
      let run = pulse(t, 96, 108, 140, 172) * hold
      let leap = smooth(t, 132, 168) * hold
      let strain = coilUp * sin(t * 0.7) * smooth(t, 60, 80)
      let hit = pulse(h, 0, 2, 5, 11) * w, back = arc(h, 6, 27) * w, land = pulse(h, 25, 28, 30, 37) * w
      feet.0.shift += V(0, 0.09 * paw, -0.05 * paw) * hold
      feet.0.toe += 0.5 * paw * hold
      drop += 0.135 * coilUp + 0.04 * run + 0.10 * land
      hips.x += -0.24 * coilUp + 0.22 * run + 0.34 * leap * (1 - hit) - 0.30 * hit - 0.18 * back + 0.10 * land
      head.x += 0.24 * coilUp - 0.12 * run - 0.26 * leap + 0.10 * hit
      sway.z += -0.075 * coilUp + 0.06 * run
      hips.y += near * 0.10 * coilUp
      hover += 0.85 * leap + 0.75 * back
      air += 0.10 * leap + 0.06 * back
      squash += 0.07 * coilUp + 0.004 * strain + 0.17 * hit - 0.07 * back + 0.10 * land - 0.05 * leap
      gut += 0.7 * coilUp + 0.2 * strain - 1.0 * leap + 1.8 * hit + 1.0 * ring(h - 5, 11, 32) + 0.8 * land
      coil += -0.42 * coilUp + 0.65 * leap - 0.45 * hit + 0.45 * back - 0.35 * land + 0.25 * ring(h - 28, 11, 30)
      ears.y += -0.3 * coilUp + 1.1 * leap + 0.7 * run - 0.6 * hit + 0.6 * back
      both(coilUp, V(0.80, -0.52, -0.22), V(0.36, -0.66, 0.40), 0.4)
      both(run, V(0.80, -0.28, 0.30), V(0.20, 0.36, 0.85))
      both(max(leap, back), V(0.93, 0.30, 0.10), V(0.86, 0.46, 0.12), -0.3)
      both(land, V(0.86, -0.42, 0.10), V(0.72, 0.0, 0.62), 0.4)
      look(.sly, .smirk, when: t > 8 && hold > 0.3)
      look(.wince, .grit, when: coilUp > 0.6 && t > 58 || leap > 0.4 || h >= 0 && h < 10)
      look(.happy, .smile, when: h >= 10)
      gape += 0.05 * leap
    }

    // Hands. The far shoulder winds back and comes through, face to the
    // light. An open hand sweeps on past, the heel of the back foot goes with it.
    // Punches take longer to load and go straight.
    mutating func slap(_ b: BattleBeat, _ w: Float) {
      let punch = b.move == .focusPunch || b.move == .shadowPunch || b.move == .rockSmash || b.move == .brickBreak
      let upper = b.move == .skyUppercut
      let t = b.performanceAge, h = b.impact
      let hold = w * (1 - smooth(h, 0, 5))
      let wind = smooth(t, 28, 84) * hold
      let run = pulse(t, 100, 114, 160, 178) * hold
      let shiver = pulse(t, 70, 90, 220, 250) * hold * sin(t * 0.62)
      let hit = pulse(h, 0, 5, 9, 20) * w, over = pulse(h, 3, 9, 13, 26) * w
      let hop = arc(h, 14, 31) * w, land = pulse(h, 29, 31, 32, 37) * w
      drop += 0.060 * wind + 0.055 * hit + 0.06 * land - (upper ? 0.09 * hit : 0)
      lean(0.8 * wind - 0.9 * hit)
      hips.y += near * (-0.42 * wind + 0.40 * hit + 0.14 * over)
      chest.y += near * (-0.46 * wind + 0.52 * hit + 0.22 * over)
      head.y += near * (0.74 * wind - 0.72 * hit)
      hips.x += 0.08 * wind + 0.16 * hit + 0.08 * run
      squash += 0.03 * wind + 0.06 * hit + 0.06 * land + 0.003 * shiver
      if punch {
        arms.1.go(wind, V(0.70, -0.42, -0.55), V(0.10, 0.10, 0.96), 0.5)
        arms.1.go(hit, V(0.80, 0.12, 0.60), V(0.76, 0.16, 0.64), 0.35)
        arms.0.go(wind, V(0.82, -0.24, 0.50), V(0.14, 0.26, 0.95), 0.4)
      } else {
        arms.1.go(wind, V(0.88, 0.36, -0.28), V(0.52, 0.80, 0.10), -0.5)
        arms.1.go(hit, V(0.74, 0.02, 0.68), V(0.50, -0.10, 0.86), 0.1)
        arms.0.go(wind, V(0.70, -0.16, 0.68), V(0.10, 0.20, 0.95), -0.3)
      }
      if upper { arms.1.go(hit, V(0.66, 0.62, 0.44), V(0.20, 0.94, 0.24), 0.3) }
      arms.0.go(hit, V(0.84, -0.40, -0.36), V(0.40, -0.10, 0.88), 0.2)
      both(hop, V(0.88, 0.06, 0.18), V(0.72, 0.44, 0.40), -0.2)
      feet.0.heel += 0.35 * hit
      gut += 0.6 * wind - 1.0 * hit + 1.0 * ring(h - 5, 12, 32) + 0.15 * shiver
      coil += -0.25 * wind + 0.35 * hit - 0.25 * land + 0.04 * shiver
      wag += near * (0.45 * wind - 0.6 * hit)
      ears.y += 0.5 * run + 0.8 * hit
      glow += 0.35 * wind
      look(.sly, .smirk, when: wind > 0.25)
      look(.sly, .grit, when: hit > 0.25 || run > 0.5)
      look(.happy, .smile, when: h > 15)
    }

    // Steps that borrow the listener's feet.
    mutating func perform(_ t: Float, _ hold: Float, end: Float, turn: Bool) {
      let last = end - (turn ? 92 : 40)
      let on = pulse(t, 6, 24, last - 8, last + 8) * hold
      dance(t - 12, on, big: 1.5)
      if turn { twirl(t - last, hold * smooth(t, last - 6, last + 2), height: 0.26) }
      hips.y += near * 0.20 * sin(t * 0.121) * on
      glow += 0.7 * on * (0.6 + 0.4 * sin(t * 0.242))
      look(.trance, .smirk, when: on > 0.3)
      look(.happy, .gape, when: turn && t > last + 10)
      if turn { gape += 0.22 * smooth(t, last + 10, last + 18) * hold }
    }

    // Off the ground with its feet tucked under, palms up, stones awake.
    mutating func focus(_ t: Float, _ hold: Float, end: Float) {
      let dip = pulse(t, 4, 18, 22, 34) * hold
      let up = pulse(t, 24, 58, end - 62, end - 26) * hold
      let land = pulse(t, end - 34, end - 25, end - 22, end - 6) * hold
      let bob = sin((t - 58) * 0.062) * up
      drop += 0.07 * dip + 0.08 * land
      air += 0.17 * up + 0.018 * bob
      hover += up
      squash += 0.05 * dip + 0.06 * land - 0.02 * bob
      hips.x -= 0.05 * up
      head.x += 0.10 * up + 0.03 * bob
      both(dip, V(0.70, -0.60, 0.40), V(-0.20, -0.40, 0.88))
      both(up, V(0.84, -0.44, 0.30), V(0.46, 0.34 + 0.05 * bob, 0.76), -0.75)
      ears.x += 0.6 * up
      ears.y -= 0.12 * bob
      coil += 0.22 * up + 0.14 * bob - 0.3 * land
      wag += 0.35 * sin((t - 40) * 0.041) * up
      lift += 0.25 * up
      gut += 0.3 * bob + 0.9 * land
      glow += up * (0.8 + 0.3 * sin((t - 58) * 0.124))
      look(.shut, .smile, when: up > 0.25)
      look(.sly, .smirk, when: t > end - 28 && hold > 0.3)
    }

    // A pane of thought, wiped into place with both palms, then leaned on.
    mutating func screen(_ t: Float, _ hold: Float, end: Float) {
      let cross = pulse(t, 6, 24, 30, 46) * hold
      let open = smooth(t, 32, 62) * (1 - smooth(t, end - 52, end - 18)) * hold
      let set = pulse(t, 54, 62, 66, 82) * hold
      let wide = smooth(t, 36, 66)
      drop += 0.05 * cross + 0.07 * open
      lean(-0.4 * cross)
      hips.x += 0.07 * open + 0.05 * set
      both(cross, V(0.40, -0.05, 0.90), V(-0.80, 0.42, 0.42), -0.2)
      both(open, V(0.50 + 0.26 * wide, 0.10, 0.80 - 0.18 * wide), V(-0.20 + 0.36 * wide, 0.60, 0.72), -0.95)
      feet.0.shift += V(0.04, 0.06 * arc(t, 34, 48), 0.05) * V(smooth(t, 34, 48), 1, smooth(t, 34, 48))
        * (1 - smooth(t, end - 40, end - 20)) * hold
      squash += 0.04 * cross + 0.03 * set
      gut += 0.5 * cross + 0.7 * ring(t - 62, 12, 30) * hold
      ears.x += 0.7 * open
      coil += -0.2 * cross + 0.25 * set
      glow += open
      look(.shut, .smile, when: cross > 0.4)
      look(.trance, .smile, when: open > 0.5)
    }

    // Sits down where it is, nods once too often and is gone.
    mutating func sleep(_ t: Float, _ hold: Float, end: Float, yawnOnly: Bool) {
      let yawn = pulse(t, 8, 34, 56, 76) * hold
      let nap = yawnOnly ? 0 : pulse(t, 66, 94, end - 48, end - 12) * hold
      let snore = nap * sin((t - 94) * 0.095)
      drop += -0.015 * yawn + 0.150 * nap
      squash += -0.05 * yawn + 0.06 * nap - 0.022 * snore
      hips.x += -0.12 * yawn - 0.06 * nap
      head.x += -0.26 * yawn + 0.34 * nap - 0.06 * snore
      head.z += near * 0.12 * nap
      arms.0.go(yawn, V(0.72, 0.62, 0.30), V(-0.10, 0.92, 0.36), -0.4)
      arms.1.go(yawn, V(0.62, 0.12, 0.72), V(-0.62, 0.66, 0.42), -0.2)
      both(nap, V(0.80, -0.56, 0.36), V(-0.66, -0.34, 0.66), 0.4)
      feet.0.shift += V(0.03, 0.05 * arc(t, 66, 84), 0.08) * V(smooth(t, 66, 84), 1, smooth(t, 66, 84)) * (nap > 0 ? min(1, nap * 1.4) : 0)
      gape += 0.34 * yawn + 0.03 * max(0, snore)
      gut += 0.9 * snore
      ears.y += 0.5 * yawn + 0.55 * nap
      ears.x -= 0.5 * nap
      coil += 0.3 * yawn - 0.25 * nap + 0.08 * snore
      snout += 0.4 * max(0, snore)
      look(.shut, .gape, when: yawn > 0.25)
      look(.shut, .smile, when: nap > 0.3)
    }

    // Chin up, hip out, two fingers: come on then.
    mutating func tease(_ t: Float, _ hold: Float, end: Float) {
      let on = pulse(t, 14, 40, end - 60, end - 24) * hold
      let beck = (pulse(t, 58, 65, 67, 75) + pulse(t, 80, 87, 89, 97) + pulse(t, 102, 109, 111, 121)) * hold
      stance -= near * 0.30 * on
      lean(-1.35 * on)
      hips.y += near * 0.24 * on
      head.y += near * 0.10 * on
      head.x -= 0.16 * on
      head.z += near * (0.12 * on + 0.05 * beck)
      arms.1.go(on, V(0.93, -0.34, -0.14), V(-0.34, -0.62, 0.70), 0.5)
      arms.0.go(on, V(0.60, 0.05, 0.80), V(0.05, 0.30 + 0.62 * beck, 0.95 - 0.55 * beck), -0.4 + 1.1 * beck)
      wag += near * 0.5 * on * sin(t * 0.17)
      lift += 0.4 * on
      ears.x += 0.3 * on
      ears.z += beck
      gut += 0.4 * beck
      coil += 0.12 * beck
      look(.sly, .smirk, when: on > 0.3)
    }

    // A squeal from the soles up. Three of them.
    mutating func squeal(_ t: Float, _ hold: Float) {
      for i in 0..<3 {
        let at = t - 25 * Float(i)
        let fill = pulse(at, 38, 50, 52, 59) * hold, cry = pulse(at, 55, 60, 66, 79) * hold
        drop += 0.050 * fill
        air += 0.05 * arc(at, 55, 68) * hold
        hips.x += -0.10 * fill + 0.16 * cry
        head.x += 0.12 * fill - 0.22 * cry
        squash += 0.05 * fill - 0.05 * cry
        gut += 0.8 * fill - 1.1 * cry
        gape += 0.34 * cry
        snout += 0.8 * cry
        ears.x += 0.6 * fill
        ears.y += 1.0 * cry
        coil += -0.25 * fill + 0.40 * cry
        both(fill, V(0.80, -0.48, 0.30), V(-0.30, 0.10, 0.92), 0.5)
        both(cry, V(0.80, -0.56, -0.16), V(0.60, -0.60, 0.40), -0.4)
        look(.wince, .gape, when: cry > 0.3)
        look(.sly, .frown, when: fill > 0.5)
      }
    }

    // Stamps that the ground believes.
    mutating func stamp(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 8))
      // Two feet at 54, when the stage lands, then one more for good measure.
      let staged = b.move == .earthquake || b.move == .magnitude
      let dip = pulse(t, 6, 18, 22, 30) * hold, fly = pulse(t, 24, 37, 43, 54) * hold
      let raise = pulse(t, 78, 102, 107, 113) * hold
      let first = pulse(t, 53, 56, 60, 76) * hold, second = pulse(t, 111, 114, 118, 132) * hold
      let jump = staged ? 0 : arc(t, 25, 54) * hold, slam = first + 0.55 * second
      lean(-1.3 * raise)
      feet.0.shift += V(0.03, 0.17, 0.05) * raise
      feet.0.toe -= 0.25 * raise
      drop += 0.09 * dip + 0.12 * slam
      air += 0.24 * jump
      hover += 0.8 * fly
      squash += 0.05 * dip + 0.12 * slam - 0.05 * fly
      gut += 1.4 * slam + (ring(t - 58, 11, 40) + 0.6 * ring(t - 116, 11, 36)) * hold - 0.6 * fly
      both(max(raise, fly), V(0.84, 0.44, 0.20), V(0.50, 0.82, 0.20), -0.2)
      both(slam, V(0.82, -0.40, 0.36), V(0.60, -0.48, 0.60), 0.4)
      coil += 0.4 * fly - 0.45 * slam + 0.2 * ring(t - 59, 12, 40) * hold
      ears.y += fly - 0.7 * slam
      look(.sly, .grit, when: hold > 0.3 && t > 14)
      look(.wince, .grit, when: slam > 0.5)
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // It steps out with a turn of the hip, as if that had been the idea.
        let slip = pulse(t, 44, 72, 92, 126), smug = pulse(t, 98, 112, 128, 144)
        lean(1.2 * slip - 0.6 * smug)
        hips.x -= 0.16 * slip
        chest.x -= 0.10 * slip
        drop += 0.05 * pulse(t, 34, 46, 50, 62) + 0.05 * pulse(t, 88, 96, 99, 112)
        both(slip, V(0.80, 0.52, 0.16), V(0.30, 0.90, 0.20), -0.3)
        arms.0.go(smug, V(0.78, -0.32, 0.52), V(0.62, 0.30, 0.72), -0.6)
        coil += 0.25 * slip - 0.15 * smug
        ears.y += 0.5 * slip
        head.z += near * 0.12 * smug
        look(.open, .gape, when: slip > 0.4)
        look(.sly, .smirk, when: smug > 0.3)
        return
      }
      let brace = smooth(b.performanceAge, 27, 95) * w * (1 - smooth(h, 0, 5))
      let strain = b.pressure * w * (1 - smooth(h, 4, 20))
      let release = 1 - smooth(h, 26, 37)
      let shock = min(1, 3.6 * stage.flash) * smooth(h, 0, 2) * (1 - smooth(h, 18, 30))
      let dent = pulse(h, 0, 3, 5, 14)
      let stagger = pulse(h, 7, 14, 20, 34)
      let shudder = sin((t + max(h, 0)) * 0.62) * strain
      let catchUp = pulse(h, 24, 28, 30, 37)
      drop += 0.055 * brace + 0.05 * strain + 0.06 * dent + 0.07 * catchUp
      hips.x += 0.10 * brace - 0.10 * strain - 0.24 * dent - 0.10 * stagger
      head.x += -0.06 * brace + 0.14 * strain - 0.18 * dent + 0.22 * stagger
      chest.y += near * (0.24 * dent - 0.10 * stagger)
      head.y -= near * (0.34 * dent - 0.16 * stagger)
      hips.z += near * (0.10 * shock + 0.03 * shudder)
      hips.y += 0.4 * stage.action.z * release
      squash += 0.035 * brace + 0.04 * strain + 0.10 * dent + 0.07 * catchUp
      gut += 0.4 * brace + 0.5 * shudder - 1.3 * dent + 1.2 * ring(h - 5, 12, 40)
      both(brace, V(0.56, -0.16, 0.80), V(-0.62, 0.48, 0.60), 0.3)
      both(strain, V(0.60, 0.42, 0.66), V(-0.52, 0.76, 0.34), 0.3)
      both(max(dent, shock * 0.8), V(0.82, 0.10, 0.56), V(0.52, 0.34, 0.78), -0.4)
      both(stagger, V(0.92, 0.16, 0.10), V(0.80, 0.30, 0.50), -0.2)
      ears.y += 0.5 * brace + 0.8 * strain + 0.9 * dent
      ears.z += 0.6 * shudder
      coil += -0.18 * brace + 0.45 * dent - 0.30 * stagger + 0.22 * ring(h - 9, 12, 36)
      wag += near * (0.4 * dent - 0.4 * stagger)
      gape += 0.05 * shock
      look(.sly, .frown, when: brace > 0.4)
      look(.wince, .grit, when: strain > 0.28 || h >= 0 && h < 24)
      look(.sly, .frown, when: h >= 24 && !b.knockout)
      if b.knockout { faint(b.move == .vitalThrow ? h - 9 : h) }
    }

    // Eyes go round, the hips make one more circle by themselves, it sits,
    // and tips over on its side round the soft end of the tail.
    mutating func faint(_ k: Float) {
      let daze = pulse(k, 7, 12, 17, 23)
      let sit = smooth(k, 13, 22), fall = smooth(k, 19, 31)
      let thud = pulse(k, 29, 31, 32, 39), rock = ring(k - 31, 11, 22)
      func to(_ x: inout Float, _ v: Float, _ w: Float) { x += (v - x) * w }
      let give = smooth(k, 6, 13)
      sway.x += near * 0.05 * daze * sin(k * 0.55)
      hips.z -= near * 0.10 * daze * sin(k * 0.55)
      head.z += near * 0.24 * daze * cos(k * 0.55)
      to(&drop, 0.17, sit)
      to(&hips.x, -0.10, give)
      to(&hips.z, near * (-1.36 - 0.07 * rock), fall)
      to(&hips.y, near * 0.16, fall)
      to(&head.x, 0.10, fall)
      to(&head.y, near * 0.06, fall)
      to(&head.z, near * (0.10 + 0.20 * thud), fall)
      to(&chest.y, 0, give)
      to(&chest.z, near * 0.10, fall)
      to(&squash, 0.05 * thud, fall)
      to(&gut, 1.2 * thud + 0.8 * rock, fall)
      to(&coil, -0.20 + 0.25 * rock, fall)
      to(&ears.y, 0.7 - 0.5 * thud, fall)
      to(&ears.x, -0.6, fall)
      both(sit, V(0.86, -0.46, 0.20), V(0.50, -0.50, 0.70), 0.4)
      arms.0.go(fall, V(0.22, 0.10, 0.96), V(0.10, 0.34, 0.92), 0.2)
      arms.1.go(fall, V(0.30, -0.34, 0.88), V(-0.80, -0.30 - 0.2 * thud, 0.42), 0.5)
      air *= 1 - give
      sway.z *= 1 - fall
      limp = fall
      gape *= 1 - fall
      eyes = k < 6 ? .wince : k < 23 ? .trance : .shut
      mouth = k < 23 ? .grit : .frown
    }

    // A turn, a sweep of both arms and a bow to whoever is watching.
    mutating func celebrate(_ t: Float, staged: Bool) {
      if staged {
        // The result page brings its own jump. Fill it.
        let dip = pulse(t, 0, 7, 9, 15), fly = arc(t, 13, 39), land = pulse(t, 37, 41, 43, 54)
        drop += 0.08 * dip + 0.09 * land
        hover += 0.7 * fly
        squash += 0.05 * dip + 0.07 * land - 0.05 * fly
        both(max(dip, land), V(0.82, -0.44, 0.30), V(0.40, -0.30, 0.85), 0.4)
        both(fly, V(0.78, 0.60, 0.16), V(0.34, 0.92, 0.18), -0.2)
        gut += 1.1 * land + ring(t - 42, 11, 34)
        coil += 0.5 * fly - 0.35 * land + 0.25 * ring(t - 43, 12, 40)
        ears.y += fly - 0.5 * land
      } else {
        twirl(t - 4, 1, height: 0.24)
      }
      let bow = pulse(t, 62, 78, 92, 108), pose = pulse(t, 104, 122, 168, 190)
      drop += 0.05 * bow
      hips.x += 0.26 * bow
      head.x += 0.16 * bow - 0.10 * pose
      feet.1.shift += V(-0.02, 0.05 * arc(t, 60, 74) + 0.05 * arc(t, 100, 114), -0.09 * pulse(t, 60, 74, 100, 114))
      feet.1.heel += 0.4 * bow
      arms.0.go(bow, V(0.92, 0.14, 0.12), V(0.92, 0.22, 0.20), -0.3)
      arms.1.go(bow, V(0.62, -0.42, 0.66), V(-0.80, -0.10, 0.58), 0.3)
      lean(-1.2 * pose)
      arms.0.go(pose, V(0.70, 0.58, 0.40), V(-0.06, 0.96, 0.28), -0.4 + 0.25 * sin(t * 0.4))
      arms.1.go(pose, V(0.93, -0.34, -0.14), V(-0.34, -0.62, 0.70), 0.5)
      glow += 0.8 * pose
      ears.x += 0.6 * pose
      coil += 0.10 * ring(t - 104, 14, 60)
      gape += 0.24 * pulse(t, 14, 24, 60, 72)
      look(.happy, .gape, when: t > 14 && t < 68)
      look(.shut, .smile, when: t >= 68 && t < 102)
      if t >= 102, t < 186 {
        look(.sly, .smirk, when: true)
        wink = t > 126 && t < 152
      }
    }
  }

  // ------------------------------------------------------------- the skin

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: up) * Q(angle: v.x, axis: right) * Q(angle: v.z, axis: forward)
  }

  // A joint turned, sized and carried from its pivot to a new place.
  private static func put(_ q: Q, _ pivot: V, at p: V, size: V = V(repeating: 1)) -> M {
    let r = simd_float3x3(q) * simd_float3x3(diagonal: size)
    var m = matrix_identity_float4x4
    m.columns.0 = SIMD4(r.columns.0, 0)
    m.columns.1 = SIMD4(r.columns.1, 0)
    m.columns.2 = SIMD4(r.columns.2, 0)
    m.columns.3 = SIMD4(p - r * pivot, 1)
    return m
  }

  private static func at(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  private static func spin(_ m: M) -> Q {
    func axis(_ c: SIMD4<Float>) -> V { normalize(V(c.x, c.y, c.z)) }
    let x = axis(m.columns.0), y = normalize(axis(m.columns.1) - x * dot(x, axis(m.columns.1)))
    return Q(simd_float3x3(x, y, cross(x, y)))
  }

  private struct Frame {
    var travel = V.zero  // Everything the body has done over the floor.
    var body = V.zero  // Hips, for what trails behind them.
    var twist: Float = 0
  }

  // Where a planted foot is after the body has gone `r` along a line. Two
  // short steps to each length, one foot at a time, still in between.
  private static func tread(_ r: Float, _ first: Bool) -> SIMD2<Float> {
    let length: Float = 0.34
    let n = (r / length).rounded(.down), u = r / length - n
    let a: Float = first ? 0.24 : 0.50, b: Float = first ? 0.50 : 0.76
    let v = min(1, max(0, (u - a) / (b - a)))
    return SIMD2(length * (n + smooth(u, a, b)) - r, 0.075 * 4 * v * (1 - v))
  }

  private static func build(
    _ joints: [RescueJoint], _ m: Motion, _ frame: Frame, _ old: Frame, _ older: Frame,
    stage: Pose, tilt: Float, rush: Float
  ) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    func pivot(_ i: Int) -> V { joints[i].pivot }
    let scale = max(0.1, stage.scale)
    let lifted = stage.lift / scale
    let aloft = max(smooth(lifted + m.air, 0.02, 0.13), min(1, m.hover), rush)
    let ground = V(m.place.x, 0, m.place.z)
    let stand = Q(angle: m.stance, axis: up)

    // Trailing parts see how far the body has got ahead of them.
    let lag = older.body - frame.body
    let quick = old.body - frame.body
    let whirl = soft((old.twist - frame.twist).remainder(dividingBy: 2 * .pi), 0.9)

    let squash = max(-0.12, min(0.20, m.squash))
    let size = V(1 + 0.5 * squash, 1 - squash, 1 + 0.5 * squash)
    let settle = max(-0.05, min(0.20, m.drop))
    let hang = ground + stand.act(V(m.sway.x, 0, m.sway.z + pivot(0).z)) + V(0, pivot(0).y - settle + m.air, 0)
    let pelvis = stand * turn(m.hips)
    out[0] = put(pelvis, pivot(0), at: hang, size: size)
    func child(_ i: Int, _ q: Q, _ shift: V = .zero, size: V = V(repeating: 1)) {
      let p = pivot(i)
      out[i] = out[joints[i].parent] * put(q, p, at: p + shift, size: size)
    }
    let gut = soft(m.gut, 1.6), fall = soft(quick.y, 0.10)
    child(1, Q(angle: -0.05 * gut, axis: right), V(0, -0.010 * gut + 0.20 * fall, 0.014 * gut),
      size: V(1 + 0.030 * gut, 1 - 0.012 * gut, 1 + 0.045 * gut))
    child(2, turn(m.chest))
    child(3, turn(V(soft(m.head.x, 0.6), soft(m.head.y, 0.8), soft(m.head.z, 0.5))))
    let gape = min(0.40, max(0, m.gape))
    child(4, Q(angle: gape, axis: right), V(0, -0.02 * gape, 0))
    let sniff = soft(m.snout, 1)
    child(5, Q(angle: -0.16 * sniff, axis: right), V(0, 0.010 * sniff, 0.004 * sniff))
    let glow = min(1.3, max(0, m.glow))
    for (i, k) in [(6, Float(0.10)), (7, 0.08)] { child(i, turn(.zero), size: V(repeating: 1 + k * glow)) }
    // The setting on the belly is shared by three joints. So is its stone.
    out[8] = (0.62 * out[1] + 0.30 * out[2] + 0.08 * out[0])
      * put(turn(.zero), pivot(8), at: pivot(8), size: V(repeating: 1 + 0.06 * glow))

    for (k, s) in [Float(1), -1].enumerated() {
      let near = s == m.near
      let e = 9 + 3 * k
      let prick = soft(m.ears.x, 1.2), laid = soft(m.ears.y + 5 * fall, 1.3) + 1.3 * soft(-lag.z, 0.25)
      let flick = near ? m.ears.z : 0
      let drag = s * 0.5 * whirl
      // Little at the root, or the crown goes with it.
      child(e, turn(V(-0.07 * laid + 0.05 * prick, s * (0.06 * prick - 0.10 * flick) + 0.15 * drag,
        s * (0.06 * prick - 0.03 * laid - 0.06 * flick))))
      child(e + 1, turn(V(-0.32 * laid, -s * 0.28 * flick, s * (0.09 * prick - 0.24 * laid - 0.25 * flick) - 0.1 * drag)))
      child(e + 2, turn(V(-0.26 * laid - 0.8 * fall, 0, s * (-0.18 * laid - 0.26 * flick) - 0.3 * drag)))

      // Arms: directions in the chest, shortest turn from the bind pose.
      let a = 15 + 3 * k
      let arm = near ? m.arms.0 : m.arms.1
      let rest = normalize(pivot(a + 2) - pivot(a))
      func aim(_ v: V) -> Q { Q(from: rest, to: normalize(V(s * v.x, v.y, v.z))) }
      let upper = aim(arm.upper), fore = aim(arm.fore)
      let bone = pivot(a + 1) - pivot(a), wrist = pivot(a + 2) - pivot(a + 1)
      out[a] = out[2] * put(upper, pivot(a), at: pivot(a))
      let elbow = pivot(a) + upper.act(bone)
      out[a + 1] = out[2] * put(fore, pivot(a + 1), at: elbow)
      let side = normalize(cross(up, rest))
      out[a + 2] = out[2] * put(fore * Q(angle: arm.wrist, axis: side), pivot(a + 2), at: elbow + fore.act(wrist))
    }

    // Tail: one spring from the root, then each turn follows the last.
    let coil = 1 + max(-0.45, min(0.75, 1.25 * soft(m.coil, 0.8) + 0.9 * soft(lag.z, 0.4)))
    let sway = soft(m.wag * 0.5 + 0.7 * whirl + 0.8 * lag.x, 0.8), carry = soft(0.45 * m.lift - 1.6 * lag.y, 0.6)
    let root = turn(V(0.22 * carry, 0.40 * sway, 0.25 * sway))
    out[27] = out[0] * put(root, pivot(27), at: pivot(27), size: V(1 - 0.10 * (coil - 1), 1 - 0.10 * (coil - 1), coil))
    for i in 28...34 {
      let k = Float(i - 27)
      child(i, turn(V(0.028 * k * soft(-lag.y * 5, 0.5) + 0.03 * carry, 0.035 * sway, 0.045 * sway + 0.02 * k * whirl)))
    }

    // Feet. On the floor they answer to the floor and nothing else.
    let reach = length(V(frame.travel.x, 0, frame.travel.z))
    let heading = reach > 0.001 ? V(frame.travel.x, 0, frame.travel.z) / reach : forward
    let twist = stage.yaw.remainder(dividingBy: 2 * .pi)
    let back = Q(angle: -soft(twist, 0.5) * (1 - aloft), axis: up)
    for (k, s) in [Float(1), -1].enumerated() {
      let near = s == m.near
      let foot = near ? m.feet.0 : m.feet.1
      let i = 21 + 3 * k
      let hip = pivot(i), knee = pivot(i + 1), ankle = pivot(i + 2)
      let step = tread(reach, near) * (1 - aloft)
      // The ball of the foot is the last thing to leave.
      let ball = V(ankle.x, 0.01, 0.235)
      let level = stand * back * Q(angle: s * (foot.turn + 0.05), axis: up)
      let pitch = Q(angle: foot.toe + foot.heel, axis: right)
      let spot = V(s * foot.shift.x, max(0, foot.shift.y) + step.y, foot.shift.z)
      var sole = back.act(stand.act(ball + spot)) + ground + heading * step.x
      // Tipping goes over the toes or the heel, never through the turf.
      let tip = sin(foot.toe + foot.heel)
      sole.y = 0.01 + max(0.155 * tip, -0.24 * tip) + spot.y + m.air - lifted * (1 - aloft)
      var way = level * pitch
      var heel = sole + way.act(ankle - ball)
      // In the air the legs hang from the hips with a little bend.
      let tuck = min(1, m.hover)
      let free = max(aloft, m.limp)
      if free > 0 {
        let swing = Q(angle: 0.16 * tuck + 0.5 * foot.toe - 0.25 * m.limp, axis: right)
        let hung = pelvis * swing
        let loose = at(out[0], ankle + V(s * foot.shift.x, 0.095 * tuck + 0.6 * foot.shift.y, 0.045 * tuck + foot.shift.z))
        heel += (loose - heel) * free
        way = simd_slerp(way, hung * Q(angle: 0.30 * tuck, axis: right), free)
      }
      // Whatever the body does, a sole stops at the turf.
      var under = Float.infinity
      for p in [V(ankle.x - s * 0.05, 0, 0.388), V(ankle.x + s * 0.10, 0, 0.375), V(ankle.x + s * 0.07, 0, 0.0),
        V(ankle.x - s * 0.07, 0, 0.0)] { under = min(under, heel.y + way.act(p - ankle).y) }
      heel.y += max(0, -lifted - under) * (1 - m.limp)
      // Two bones, knee out and forward.
      let socket = at(out[0], hip)
      let l1 = length(knee - hip), l2 = length(ankle - knee)
      let line = heel - socket
      let span = max(0.08, min(l1 + l2 - 0.002, length(line)))
      let axis = normalize(line)
      let along = (l1 * l1 - l2 * l2 + span * span) / (2 * span)
      let bow = sqrt(max(0, l1 * l1 - along * along))
      let aim = pelvis.act(normalize(V(s * 0.62, 0, 0.78)))
      let pole = normalize(aim - axis * dot(aim, axis))
      let joint = socket + axis * along + pole * bow
      let was = normalize(knee - hip), rest = pelvis.act(was)
      let thigh = Q(from: rest, to: normalize(joint - socket)) * pelvis
      out[i] = put(thigh, hip, at: socket, size: size)
      let calf = pelvis.act(normalize(ankle - knee))
      out[i + 1] = put(Q(from: calf, to: normalize(heel - joint)) * pelvis, knee, at: joint)
      out[i + 2] = put(way, ankle, at: heel)
    }

    // One drawing of each eye and one of the mouth. The rest are folded away.
    var gone = M(diagonal: SIMD4(0, 0, 0, 1))
    gone.columns.3 = SIMD4(at(out[3], V(0, 1.12, 0.12)), 1)
    for i in 35..<57 { out[i] = gone }
    for (k, s) in [Float(1), -1].enumerated() {
      out[35 + 6 * k + (m.wink && s == m.near ? Eyes.happy : m.eyes).rawValue] = out[3]
    }
    out[47 + 2 * m.mouth.rawValue] = out[3]
    out[48 + 2 * m.mouth.rawValue] = out[4]

    // Nothing but the feet goes below the turf, and a fallen body lies on it.
    var low = min(joints.surface.low(out, 0...20), joints.surface.low(out, 27...34))
    if m.limp > 0 { low = min(low, joints.surface.low(out, 21...26)) }
    let floor = -lifted * (1 - aloft) * (1 - m.limp)
    let raise = max(0, floor + 0.004 - low) + min(0, 0.004 - low) * m.limp
    for i in out.indices { out[i].columns.3.y += raise }

    // Field.metal pitches the whole actor about the floor afterwards.
    let undo = M(Q(angle: -tilt, axis: right))
    for i in out.indices { out[i] = undo * out[i] }
    return out
  }

  // ---------------------------------------------------------- the schedule

  private static func compose(
    _ hero: Bool, _ tick: Int, _ shot: BattleBeat?, _ stage: Pose, arrival: Float?, arrivalEnd: Float,
    cheer: Float, proud: Bool
  ) -> Motion {
    let side: Float = hero ? 1 : -1
    var m = Motion(near: -side)
    var busy: Float = 0
    var victory = cheer
    if let b = shot {
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end)
      busy = max(smooth(b.age, 0, 18) * w, smooth(b.contact ?? 0, 0, 3)) * (1 - smooth(b.impact, 26, 38))
      if !b.missed && !b.status {
        m.wait(tick, smooth(b.age, 115, 174) * w * (1 - smooth(b.impact, 0, 7)))
      }
      if b.side == side {
        // The stage bends the actor where a skeleton has none. Read it as intent.
        m.hips.x += 0.35 * stage.tilt
        m.hips.z += 0.4 * stage.action.z
        m.drop += 0.12 * max(0, stage.action.x)
        act(&m, b, stage, w, end)
        if b.knockout && (!hero || cheer == 0) {
          victory = max(0, (b.impact - 35) * 1.4)
          busy = max(busy, pulse(b.impact, 16, 24, 80, 90))
        }
      } else if !b.targetsSelf {
        m.hips.x += 0.40 * stage.tilt
        m.react(b, stage, w)
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 8)) }
      } else {
        busy = 0
      }
    } else if let t = arrival, t >= -27, t < arrivalEnd {
      m.arrive(t, arrivalEnd)
      busy = 1 - smooth(t, 0, arrivalEnd)
    }
    if victory > 0 {
      m.celebrate(victory, staged: cheer > 0)
      busy = max(busy, pulse(victory, 0, 10, 176, 204))
    }
    // The winner stands with a hand on its hip through the result page.
    if proud {
      let p = shot.map { smooth($0.impact, 67, 87) } ?? 1
      m.lean(-1.1 * p)
      m.arms.1.go(p, V(0.93, -0.34, -0.14), V(-0.34, -0.62, 0.70), 0.5)
      m.head.x -= 0.10 * p
      busy = max(busy, 0.7 * p)
      if p > 0.6 { m.look(.sly, .smirk, when: true) }
    }
    m.idle(tick, 1 - busy)
    m.stance += (hero ? -0.30 : 0.16) * (1 - busy)
    return m
  }

  private static func act(_ m: inout Motion, _ b: BattleBeat, _ stage: Pose, _ w: Float, _ end: Float) {
    let t = b.age, hold = w * (1 - smooth(b.impact, 0, 13))
    // By name, since the stage does not know all of its moves yet.
    switch b.move.rawValue {
    case "teeter dance", "splash", "attract", "swagger", "encore", "sing", "dragon dance", "swords dance":
      m.perform(t, hold, end: end, turn: true)
    case "rain dance", "sunny day", "hail", "sandstorm":
      m.perform(t, hold, end: end, turn: false)
    case "calm mind", "meditate", "amnesia", "cosmic power", "psych up", "recover", "focus energy", "bulk up", "refresh",
         "heal bell", "wish", "imprison", "skill swap", "trick", "role play", "double team", "substitute":
      m.focus(t, hold, end: end)
    case "light screen", "reflect", "protect", "magic coat", "harden", "defense curl", "endure", "safeguard", "detect",
         "block", "counter", "mirror coat", "snatch":
      m.screen(t, hold, end: end)
    case "rest", "yawn", "snore":
      m.sleep(t, hold, end: end, yawnOnly: b.move == .yawn)
    case "taunt", "leer", "torment", "flash", "odor sleuth", "mud sport":
      m.tease(t, hold, end: end)
    case "growl", "howl", "roar", "screech", "supersonic", "sonic boom":
      m.squeal(t, hold)
    case "earthquake", "magnitude", "rock slide", "rock tomb", "rock throw":
      m.stamp(b, w)
    case "pound", "scratch", "cut", "focus punch", "rock smash", "brick break", "sky uppercut", "shadow punch",
         "karate chop", "arm thrust", "low kick", "double kick", "knock off", "fake out", "false swipe", "fury cutter",
         "thief", "ice punch", "fire punch", "thunder punch", "mega punch", "secret power", "vital throw", "faint attack":
      m.slap(b, w)
    case "confusion", "psychic", "psybeam", "psywave", "extrasensory", "hypnosis", "confuse ray", "future sight",
         "dream eater", "nightmare", "absorb", "mega drain", "giga drain", "hidden power", "swift", "toxic",
         "thunder wave", "curse", "magical leaf":
      m.cast(b, w)
    default:
      if b.status || b.targetsSelf { m.focus(t, hold, end: end) }
      else if b.ranged { m.blast(b, w) }
      else { m.bounce(b, stage, w) }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 352, joints.count == 57, joints[3].name == "Head", joints[27].name == "Tail0",
      joints[56].name == "SmirkLip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let cheer: Float = hero && event.inBattle ? event.finish?.cheer ?? 0 : 0
    let proud = !hero && event.inBattle && event.finish?.won == false
    let arrival: Float? = !event.inBattle ? nil
      : hero ? event.throwTime - 79 : Float(event.foeThrow ?? 100) - 57
    let along = SIMD2<Float>(0.8, -0.6) * side

    func pose(_ ago: Float) -> (Motion, Pose, Frame) {
      var stage = Pose(position: .zero, yaw: 0)
      var shot = event.inBattle ? event.shot : nil
      if ago > 0, let b = shot {
        shot?.age = max(0, b.age - ago)
        if let c = b.contact { shot?.contact = c > ago ? c - ago : nil }
      }
      shot?.apply(&stage, actor: side)
      let m = compose(hero, max(0, event.tick - Int(ago)), shot, stage, arrival: arrival.map { $0 - ago },
        arrivalEnd: hero ? 7 : 23, cheer: cheer > 0 ? max(0.01, cheer - ago) : 0, proud: proud)
      // The lane, seen from the actor: x to its left, z ahead.
      let lane = V(dot(stage.position, SIMD2(along.y, -along.x)), 0, dot(stage.position, along))
      let world = lane + m.place
      let body = world + V(m.sway.x, m.air - m.drop + stage.lift, m.sway.z)
      return (m, stage, Frame(travel: world, body: body, twist: stage.yaw + m.stance + m.hips.y))
    }
    let (m, stage, now) = pose(0)
    let old = pose(3).2, older = pose(7).2
    // Out of the lane and into the frame the stage has already turned.
    let turn = Q(angle: -stage.yaw, axis: up)
    func local(_ f: Frame) -> Frame {
      Frame(travel: turn.act(f.travel), body: turn.act(f.body), twist: f.twist)
    }
    let speed = length(V(now.travel.x - old.travel.x, 0, now.travel.z - old.travel.z)) / 3
    let rush = smooth(speed, 0.030, 0.060)
    let spring = sin(.pi * smooth(cheer, 13, 39))
    let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
    var seen = stage
    if cheer > 0 { seen.lift += 0.28 * spring }
    return build(joints, m, local(now), local(old), local(older), stage: seen,
      tilt: stage.tilt + 0.12 * (crouch - spring), rush: rush)
  }
}
