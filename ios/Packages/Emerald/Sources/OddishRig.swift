import simd

// +Z faces the opponent. Stance and gestures are authored toward the
// camera-side foot, then handed to the two different sides of the field.
enum OddishRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> M {
    M(Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: bank, axis: z))
  }

  private static func place(_ axes: M, _ pivot: V, _ target: V) -> M {
    var m = axes
    m.columns.3 = SIMD4(target, 1) - axes * SIMD4(pivot, 0)
    return m
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    var travel = V.zero            // whole plant, in the unpitched battle plane
    var lean = V.zero              // bulb over the planted feet
    var face = V.zero              // nod, look, cock
    var squash: Float = 0
    var heel = V2.zero             // near, far
    var skip: Float = 0            // which foot leads in flight
    var shut: Float = 0, joy: Float = 0, smile: Float = 0
    var bow: Float = 0, spread: Float = 0, sweep: Float = 0
    var flick: Float = 0, twist: Float = 0, wilt: Float = 0
    let clock: Float

    init(_ tick: Int, _ rest: Float) {
      clock = Float(tick)
      // A tentative look, a heel peel and a quick second peek. The tip
      // keeps travelling after the bulb settles over the other foot.
      let t = Float(tick % 407)
      let peek = pulse(t, 46, 83, 99, 138) - 0.72 * pulse(t, 232, 253, 281, 318)
      let tip = pulse(t, 66, 92, 102, 122)
      let nod = pulse(t, 263, 270, 272, 286) - 0.6 * pulse(t, 276, 290, 294, 313)
      let catchUp = pulse(t, 84, 116, 123, 155) - pulse(t, 264, 282, 294, 331)
      let inhale = sin(0.047 * clock) + 0.23 * sin(0.094 * clock - 0.9)
      let rock = sin(0.025 * clock - 0.5)
      let breath = inhale * (0.28 + 0.72 * rest)
      lean = V((0.015 * rock + 0.03 * peek) * rest, 0.007 * breath, 0.008 * peek * rest)
      face = V(-0.053 - 0.055 * breath, 0, 0)
      face += V(0.18 * nod - 0.10 * tip, 0.24 * peek + 0.051 * rock, -0.13 * peek - 0.061 * rock) * rest
      squash = -0.042 * breath + 0.058 * nod * rest
      heel = V2(max(0, -peek) * 0.26, 0.32 * tip) * rest
      bow = (0.13 * sin(0.047 * clock - 1.2) - 0.25 * nod) * rest
      spread = (0.094 * inhale - 0.19 * tip + 0.17 * nod) * rest
      twist = (0.16 * catchUp + 0.08 * rock) * rest
      flick = (0.18 * sin(0.047 * clock - 2.4) - 0.38 * catchUp) * rest
      smile = (0.22 * tip - 0.15 * nod) * rest
    }

    mutating func land(_ weight: Float, _ rebound: Float) {
      squash += 0.20 * weight - 0.067 * rebound
      lean.y += 0.012 * rebound - 0.023 * weight
      face.x += 0.15 * weight - 0.09 * rebound
      spread += 0.33 * weight - 0.21 * rebound
      bow += 0.23 * weight - 0.24 * rebound
      flick += 0.46 * rebound - 0.16 * weight
      shut = max(shut, 0.62 * weight)
    }

    mutating func appear(_ t: Float, _ end: Float) {
      let fall = pulse(t, -1, 5, end - 9, end)
      let unfold = pulse(t, 2, end - 7, end - 5, end + 5)
      skip = -0.84 * fall
      face += V(-0.29, -0.38, 0.15) * fall
      spread += 0.34 * unfold - 0.66 * fall
      bow -= 0.36 * fall
      flick += 0.57 * unfold
      shut = max(shut, 1 - smooth(t, 3, 13))
      land(pulse(t, end - 3, end + 3, end + 5, end + 12),
           pulse(t, end + 7, end + 14, end + 15, end + 23))
    }

    // The first draw compresses the bulb, the fans reach out and the
    // hooked leaf recoils last. Absorb has a much longer return flight.
    mutating func drink(_ b: BattleBeat, _ weight: Float) {
      let long = b.move == .absorb, heavy = b.move == .gigaDrain
      let t = b.age, h = b.impact
      let take: Float = long ? 54 : heavy ? 19 : 16
      let wait = weight * (1 - smooth(h, 0, long ? 24 : 10))
      let crouch = pulse(t, 4, long ? 44 : 24, long ? 51 : 27, long ? 88 : 45) * wait
      let cast = pulse(t, long ? 44 : 23, long ? 90 : 48, long ? 99 : 53, long ? 139 : 81) * wait
      let draw = smooth(t, long ? 48 : 26, long ? 102 : 67) * wait
      let ripple = sin((t + max(0, h)) * (heavy ? 0.084 : 0.14)) * draw
      let pull = pulse(h, 0, long ? 13 : 6, long ? 23 : 8, take)
      let catchLight = pulse(h, take - (long ? 17 : 4), take + 1, take + 3, long ? 72 : 27)
      let bloom = pulse(h, take + 2, long ? 77 : 27, long ? 86 : 28, long ? 113 : 36)
      let reach = (heavy ? 1.16 : long ? 0.74 : 1) * draw
      if heavy {
        // Stamp down with both feet before pulling. Recover the horizontal
        // ground only on the little answering jump after the catch.
        let step = smooth(t, 26, 51)
        let returnHop = arc(h, 18, 33) + 4 * (1 - weight) * wait * step
        let drive = weight * (1 - smooth(h, 18, 33))
        travel.z += 0.21 * step * drive
        travel.y += 0.21 * arc(t, 26, 51) * wait + 0.107 * returnHop
        skip += 0.76 * arc(t, 26, 51) * wait - 0.68 * returnHop
        land(pulse(t, 47, 53, 55, 67) * wait, 0)
      }
      squash += 0.19 * crouch - 0.064 * cast + 0.048 * draw
      squash += 0.19 * catchLight - 0.105 * bloom
      lean.y += 0.026 * bloom - 0.019 * (crouch + catchLight)
      lean.z += 0.048 * reach - 0.04 * pull - 0.031 * crouch
      face.x += 0.24 * crouch - 0.14 * cast + 0.09 * draw - 0.32 * pull
      face.x += 0.21 * catchLight - 0.30 * bloom
      face.y += (heavy ? 0.22 : -0.41) * crouch + 0.18 * cast - 0.19 * pull
      face.z += 0.10 * ripple + 0.14 * catchLight
      heel += V2(0.16 * cast, 0.24 * draw) + V2(repeating: 0.22 * bloom)
      bow += 0.75 * reach - 0.41 * crouch - 0.58 * pull + 0.08 * ripple
      sweep += 0.82 * reach - 0.29 * pull + 0.24 * catchLight
      spread += 0.32 * crouch - 0.25 * reach + 0.43 * pull - 0.37 * bloom
      twist += 0.18 * cast + 0.12 * ripple - 0.29 * pull
      flick += 0.56 * cast - 0.25 * ripple + 0.62 * pull - 0.68 * catchLight + 0.39 * bloom
      shut = max(shut, 0.39 * crouch, 0.29 * draw, catchLight, 0.92 * bloom)
      joy += bloom
      smile += 0.71 * bloom - 0.71 * pull - 0.42 * draw
    }

    mutating func sun(_ b: BattleBeat, _ weight: Float) {
      let day = b.move == .sunnyDay
      let t = b.age, h = b.impact
      let wait = weight * (1 - smooth(h, 0, 6))
      let scoop = pulse(t, 3, day ? 30 : 22, day ? 37 : 25, day ? 54 : 46) * wait
      let toss = pulse(t, day ? 38 : 22, day ? 56 : 49, day ? 59 : 52, day ? 77 : 87) * wait
      let gather = pulse(t, 38, 79, day ? 133 : 213, day ? 167 : 263) * wait
      let gulp = (pulse(t, 91, 115, 119, 139) + pulse(t, 151, 166, 171, 188)) * gather
      let fire = h - (4 * (1 - smooth(t, 45, 91) * (1 - smooth(t, 218, 263)))).rounded()
      let pour = pulse(fire, 0, 3, 12, 22)
      let recoil = pulse(h, 15, 23, 24, 32)
      let spark = cos(fire * .pi / 2) * pour
      if day {
        let jump = arc(t, 43, 77) * weight
        travel.y += 0.29 * jump
        skip = jump
        land(pulse(t, 75, 80, 83, 97) * weight, pulse(t, 85, 99, 101, 117) * weight)
        joy += gather
      } else {
        land(pulse(h, 27, 32, 33, 37), 0)
      }
      lean.z += 0.051 * pour - 0.033 * scoop
      lean.y += 0.025 * gather - 0.018 * scoop
      squash += 0.18 * scoop - 0.081 * gather + 0.084 * pour + 0.026 * spark
      face += V(0.23, -0.28, 0.13) * scoop + V(-0.45, 0.19, -0.18) * toss
      face.x += 0.23 * pour - 0.18 * recoil - 0.25 * gather - 0.13 * gulp
      heel += V2(repeating: 0.23 * gather)
      bow += 0.33 * scoop - 0.19 * toss + 0.29 * gather + 0.89 * pour - 0.42 * recoil
      spread += 0.28 * gather - 0.38 * gulp - 0.27 * scoop + 0.35 * recoil
      sweep += 0.28 * toss + 0.71 * pour
      flick += 0.54 * toss + 0.43 * gulp - 0.29 * pour + 0.078 * spark + 0.48 * recoil
      shut = max(shut, 0.49 * pour, 0.84 * toss, (day ? 1 : 0.46) * gather)
      smile += 0.72 * gather - 0.68 * pour
    }

    mutating func spit(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let inhale = pulse(t, 5, 26, 28, 38) * weight * (1 - smooth(h, 0, 7))
      let fire = smooth(t, 27, 36) * weight * (1 - smooth(h, 1, 23))
      // Six ticks per kernel. The last kick can finish across the HP edge.
      let phase = t.truncatingRemainder(dividingBy: 6) + max(0, h)
      let kick = pulse(phase, 0, 2, 2, 6) * fire
      let back = pulse(h, 7, 14, 16, 30)
      squash += 0.13 * inhale + 0.094 * kick - 0.07 * back
      lean.z += 0.052 * fire - 0.023 * kick
      face += V(-0.24, 0.17, 0.14) * inhale
      face.x += 0.076 * fire - 0.12 * kick - 0.21 * back
      heel.y += 0.22 * fire
      bow += 0.34 * fire - 0.28 * inhale - 0.23 * back
      spread += 0.12 * kick - 0.28 * inhale + 0.24 * back
      twist += 0.16 * sin(t * .pi / 12) * fire
      flick += 0.27 * pulse(phase, 1, 4, 4, 6) * fire
      shut = max(shut, 0.32 * fire + 0.21 * kick, 0.67 * inhale)
      smile += 0.56 * inhale - 0.81 * fire + 0.36 * kick
    }

    // Two bounds on very short legs. Plant after the second even when
    // damage is late. Cut winds the far fan around the bulb like a sickle.
    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let cut = b.move == .cut || b.move == .leafBlade
      let t = b.performanceAge, h = b.impact
      let a: Float = cut ? 71 : 90
      let end: Float = cut ? 155 : 175
      let start = b.contact ?? -1
      let delay = (cut ? 6 : Float(5)) * (1 - smooth(t, a, end - 9))
      let snap = smooth(start, 0, 4 + delay)
      let hold = (1 - snap) * weight
      let wind = pulse(t, 21, a - 9, a - 5, a + 10) * hold
      let one = arc(t, a, a + 24) * hold
      let two = arc(t, a + 31, end) * hold
      let mark = smooth(t, a + 31, end)
      let ready = mark * hold
      let hit = snap * (1 - smooth(h, 7, 22))
      let through = pulse(h, 3, 8, 9, 20)
      let home = smooth(h, 8, 28)
      let back = arc(h, 8, 28)
      let push = 0.28 * smooth(t, a, a + 24) + 0.72 * mark
      let approach: Float = cut ? 1.37 : 1.44
      let reach: Float = cut ? 1.88 : 1.93
      travel.z += (approach * push * hold + reach * snap) * (1 - home)
      if cut { travel.x -= b.side * 0.19 * snap * (1 - home) }
      travel.y += 0.13 * one + 0.28 * two + 0.23 * back
      let lunge = arc(start, 0, 7 + delay)
      travel.y += (cut ? 0.082 : 0.125) * lunge
      skip += one - two + 0.91 * back - 0.63 * lunge
      // Miss and timeout have no strike clock. Hop back off the mark.
      // A last-moment hit can still take over from this exact height.
      let retreat = 4 * (1 - weight) * hold * push
      travel.y += 0.24 * retreat
      skip -= 0.78 * retreat
      let coil = wind + 0.68 * one + two + 0.85 * ready
      let plant = pulse(t, a + 21, a + 26, a + 27, a + 34) * hold
      land(0.74 * plant + pulse(h, 25, 30, 31, 37), pulse(h, 31, 34, 34, 37))
      squash += 0.21 * wind + 0.12 * ready - 0.067 * two + 0.09 * through
      lean.z += 0.057 * hit - 0.039 * wind
      face.x += 0.23 * wind - 0.19 * two + (cut ? 0.21 : 0.41) * hit - 0.23 * back
      face.y += (cut ? -0.49 : -0.25) * coil + (cut ? 0.46 : 0.19) * hit
      face.z += 0.22 * coil - 0.28 * through + 0.11 * back
      heel.x += 0.23 * ready
      bow += 0.38 * wind - 0.51 * two - 0.17 * ready + (cut ? 0.45 : 0.89) * hit
      spread += 0.33 * wind - 0.43 * two + 0.19 * ready + 0.28 * through
      sweep += (cut ? 0.24 : -0.15) * ready + (cut ? 1.46 : 0.46) * hit
      twist += (cut ? -0.52 : -0.24) * coil + 0.65 * through - 0.23 * back
      flick += 0.57 * two - 0.49 * hit + 0.76 * through - 0.34 * back
      shut = max(shut, 0.34 * coil, 0.58 * hit)
      smile -= 0.48 * ready + 0.61 * hit
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let t = b.age, h = b.impact
      let wait = weight * (1 - smooth(h, 0, 13))
      let tuck = pulse(t, 13, 47, 53, 82) * wait
      let call = max(b.force, pulse(t, 49, 83, 127, 177)) * wait
      let shake = sin((t - 78) * 0.26) * call
      let letGo = pulse(h, 0, 4, 6, 21)
      let guardUp = b.move == .protect ? call : 0
      face += V(0.22, -0.25, 0.12) * tuck
      face.x += (b.move == .growl ? -0.33 : 0.17) * call + 0.19 * letGo
      face.y += 0.14 * shake
      squash += 0.17 * tuck + 0.079 * call - 0.071 * letGo
      bow += 0.45 * call - 0.31 * tuck + 0.53 * letGo
      sweep += 0.82 * guardUp + 0.22 * call
      spread += 0.27 * shake + 0.39 * guardUp - 0.24 * tuck
      twist += 0.23 * shake
      flick += 0.46 * call - 0.52 * letGo
      shut = max(shut, 0.47 * call, 0.82 * guardUp)
      smile += (b.move == .growl ? 0.89 : -0.58) * call
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float, _ stage: V) {
      let t = b.age, h = b.impact
      var blow = h
      if b.move == .cut || b.move == .scratch {
        let cut = b.move == .cut
        let loaded = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(t, 217, 262))
        let delay = (cut ? 6 : Float(10)) * (1 - loaded)
        blow -= delay * (1 - smooth(h, 5 + delay, 33)) + (cut ? 3 : 2)
      } else if b.move == .solarBeam {
        let aim = smooth(t, 45, 91) * (1 - smooth(t, 218, 263))
        blow -= 4 + (4 * (1 - aim)).rounded()
      } else if b.move == .bulletSeed && h >= 0 {
        // The first two kernels rock opposite cheeks before the third
        // lifts the plant. Preserve the six-frame spacing across damage.
        let arrival = max(54, ceilf(t / 6) * 6)
        let first = t + h + max(0, arrival - t - 5) * smooth(h, 0, 5) - arrival
        let a = pulse(first, 0, 2, 2, 6)
        let b = pulse(first, 6, 8, 8, 12)
        face += V(-0.16 * (a + b), 0.18 * (a - b), 0.12 * (b - a))
        twist += 0.24 * (a - b)
        squash += 0.12 * (a + b)
        blow = first - 12
      }
      let miss = b.missed
      let brace = smooth(b.performanceAge, 46, 124) * weight * (1 - smooth(blow, 0, 6))
      let force = b.pressure * weight * (1 - smooth(h, 0, 12))
      let dodge = miss ? pulse(t, 48, 85, 96, 138) : 0
      let hit = pulse(blow, 0, 4, 6, 15)
      let whip = pulse(blow, 4, 9, 11, 20)
      let home = pulse(h, 17, 24, 26, 33)
      let faint = b.knockout ? smooth(h, 11, 34) : 0
      let bounce = home * (1 - faint)
      // Retain the move's knockback arc and eventual recall. A draining
      // tug, a cry or an incoming glare only bends the stems over the pads.
      if miss {
        travel.x += 0.42 * dodge
        travel.y += 0.17 * arc(t, 48, 85) + 0.11 * arc(t, 96, 138)
        skip = arc(t, 48, 85) - arc(t, 96, 138)
      } else if !b.status {
        let release = smooth(h, 0, 5)
        travel += b.move == .absorb ? stage * release : stage
        skip = min(1, max(0, travel.y * 5)) * (0.85 - 1.65 * home) * (1 - faint)
      }
      let shiver = force * sin(clock * 0.41)
      lean += V(-0.026, -0.011, 0.021) * brace + V(0.028, 0, -0.046) * hit
      lean.z -= 0.037 * force
      squash += 0.088 * brace + 0.14 * hit - 0.077 * whip + 0.091 * force
      face += V(0.14, -0.17, 0.09) * brace + V(-0.45, 0.31, 0.27) * hit
      face += V(0.18, -0.21, -0.15) * bounce + V(-0.26, -0.44, -0.33) * dodge
      face += V(-0.24 * force, 0.12 * shiver, 0.09 * force)
      bow += 0.31 * brace + 0.57 * hit - 0.64 * whip + 0.28 * bounce - 0.32 * force
      spread += 0.14 * brace - 0.36 * hit + 0.34 * whip + 0.13 * shiver
      sweep += 0.23 * brace - 0.29 * force - 0.44 * dodge
      twist += 0.19 * whip - 0.22 * hit + 0.12 * shiver
      flick += 0.49 * whip - 0.71 * home + 0.49 * dodge
      shut = max(shut, 0.38 * brace, pulse(blow, 0, 2, 9, 19), 0.75 * force)
      smile -= 0.67 * hit + 0.47 * force
      let stop = b.move == .bulletSeed ? pulse(blow, 9, 12, 13, 17) : pulse(h, 12, 16, 17, 22)
      land((0.71 * stop + pulse(h, 30, 34, 34, 37)) * (1 - faint), 0.49 * bounce)
      if b.knockout {
        // One failed attempt to straighten, then the whole rosette hangs.
        let sag = smooth(h, 18, 39)
        face += V(0.37, -0.19, 0.28) * faint
        lean.y -= 0.032 * faint
        squash += 0.21 * faint
        bow += 0.21 * faint
        wilt = sag
        smile -= 0.75 * faint
        shut = max(shut, smooth(blow, 0, 3))
      }
    }

    mutating func celebrate(_ t: Float, jump: Bool, weight: Float) {
      let dip = pulse(t, 0, 9, 10, 16) * weight
      let soar = smooth(t, 13, 39)
      let air = sin(.pi * soar) * weight
      let open = pulse(t, 15, 29, 35, 53) * weight
      let salute = pulse(t, 43, 54, 63, 78) * weight
      if jump { travel.y += 0.29 * arc(t, 13, 39) * weight }
      skip += air
      face += V(0.26, -0.38, 0.17) * dip + V(-0.39, 0.42, -0.24) * air
      face += V(-0.23, 0.26, 0.19) * salute
      heel.y += 0.31 * salute
      squash += 0.21 * dip - 0.092 * air
      spread += 0.21 * dip - 0.57 * air + 0.32 * open
      bow += 0.36 * dip - 0.13 * open + 0.28 * salute
      twist += 0.36 * air - 0.31 * salute
      flick += 0.66 * open - 0.37 * salute
      shut = max(shut, open, 0.94 * salute)
      joy += open + salute
      smile += 0.95 * open + 0.81 * salute
      land(pulse(t, 36, 42, 43, 50) * weight, pulse(t, 44, 53, 55, 66) * weight)
    }
  }

  private static func expression(
    _ joints: [RescueJoint], _ m: Motion, _ tick: Int, _ beat: BattleBeat?,
    _ actor: Float, _ out: inout [M]
  ) {
    // Match Encounter.expression. Leave the drawn crease visible during
    // an atlas blink and choose the reversed mouth only on the open cell.
    let blink = Float((tick + 43 * 13) % (160 + 43))
    var close = min(0.68, m.shut)
    var call = false
    var joy = m.joy
    if let b = beat {
      if b.side == actor {
        call = b.performanceAge >= 25 && b.impact < 8 && b.resolve < 0.8
        if b.performanceAge >= 20 && b.impact < 14 && b.resolve < 0.88 {
          joy = 0
        }
        let focus = smooth(b.performanceAge, 17, 24) * (1 - smooth(b.impact, 11, 16))
        close *= 1 - 0.48 * focus * (1 - smooth(b.resolve, 0.77, 0.92))
      } else {
        let release = b.knockout ? 0 : smooth(b.impact, 8, 13)
        close *= 1 - 0.65 * smooth(b.impact, 0, 3) * (1 - release)
      }
    } else {
      if blink < 7 { joy = 0 }
      close = max(close, 0.29 * pulse(blink, 0, 2, 5, 7))
    }
    close *= 1 - 0.66 * smooth(m.joy, 0.20, 0.71)
    let grin = max(-1, min(1, m.smile))
    let lip = joints[2].pivot
    let width = M(diagonal: SIMD4(1 + 0.29 * grin, 1, 1, 1))
    out[2] = out[1] * place(width, lip, lip + V(0, -0.005, -0.005) * grin)
    out[3] = out[1] * place(width, lip, lip + V(0, 0.008, -0.004) * grin)
    out[39] = out[2]
    if call { out[39].columns.3 += out[2].columns.2 * (10.0 / 768) }
    for i in [4, 6] {
      // The eye is painted on a 2x3 patch of quads. Contract along the
      // cheek tangent, preserving thickness normal to the curved surface.
      let pivot = joints[i].pivot
      let tangent = normalize(V(i == 4 ? -0.06 : 0.06, 1, -0.32))
      var lid = matrix_identity_float4x4
      for j in 0..<3 { lid[j] -= SIMD4(tangent, 0) * (0.94 * close * tangent[j]) }
      let centre = pivot - tangent * (0.014 * close)
      let arch = 0.018 * close * (2 * min(1, m.joy) - 1)
      out[i] = out[1] * place(lid, pivot, centre)
      out[i + 1] = out[1] * place(lid, pivot, centre + tangent * arch)
      let iris = i == 4 ? 40 : 41
      out[iris] = out[i + 1]
      if joy > 0.48 { out[iris].columns.3 += out[i + 1].columns.2 * (10.0 / 768) }
    }
  }

  private static func feet(_ joints: [RescueJoint], _ m: Motion, _ near: Float, _ out: inout [M]) {
    for i in [8, 11] {
      let s: Float = i == 8 ? 1 : -1
      let front = s == near
      let toe = joints[i + 2].pivot
      let lift = front ? m.heel.x : m.heel.y
      let stride = (front ? 1 : Float(-1)) * m.skip
      let air = abs(stride)
      let ankle = V(s * 0.106, 0.084, 0.054)
      let split = V(0.023 * s * air, 0.012 * air, 0.054 * stride)
      let swing = turn(-0.32 * stride, 0.23 * s * air, 0.14 * s * air)
      let foot = place(swing, ankle, ankle + split)
      // Contact is the complete forward sole from row 155 to 218.
      // Peel the heel about that crease, then tuck at the ankle in flight.
      out[i + 2] = foot
      out[i + 1] = foot * place(turn(lift, 0, 0), toe, toe)
      let shoot = joints[i].pivot
      let follow = V(0.61 * near * m.lean.x, max(-0.012, m.lean.y), 0.60 * m.lean.z)
      out[i] = place(matrix_identity_float4x4, shoot, shoot + follow + split * 0.26)
    }
  }

  // Five midribs, each with its own root, bend, shoulder, return and tip.
  // The crown curls in the sagittal plane. The low leaves scull forwards
  // about Y while the back pair separate about Z. Delay the return toward
  // the end of the blade so the hook can trail a fast change of direction.
  private static func foliage(_ joints: [RescueJoint], _ m: Motion, _ near: Float, _ out: inout [M]) {
    let bend: [Float] = [0.21, 0.28, 0.25, 0.17, 0.09]
    let tip: [Float] = [-0.07, -0.12, 0.09, 0.39, 0.54]
    for root in [14, 19, 24, 29, 34] {
      let crown = root == 14, low = root >= 29
      let s: Float = crown ? 0 : root == 19 || root == 29 ? 1 : -1
      let side = s * near
      let phase = (low ? 1.5 : crown ? 0 : 0.74) + side * 0.67
      for k in 0..<5 {
        let i = root + k
        let d = Float(k)
        let gust = sin(0.071 * m.clock - phase - 0.45 * d)
        let ripple = sin(0.13 * m.clock + phase - 0.71 * d)
        let flex = bend[k], end = tip[k]
        let curl = m.flick * end + flex * (0.072 * gust + 0.034 * ripple) * (1 - m.wilt)
        var pitch: Float, yaw: Float, bank: Float
        if crown {
          pitch = flex * (0.17 + m.bow + 1.70 * m.wilt) + curl + 0.60 * m.wilt * end
          yaw = near * (0.41 * m.twist * flex + 0.26 * curl)
          bank = near * (flex * (0.47 * m.twist + 0.08 * gust) + 0.18 * curl)
        } else {
          let fall = m.wilt * (low ? 1.13 : 1.77)
          let wave = 0.16 * side * m.twist + (low ? 0.08 : 0.05) * gust
          let flare = (low ? 0.91 : 0.59) * m.spread + wave + fall
          let reach = (low ? 1 : 0.58) * m.sweep - side * (low ? 0.51 : 0.26) * m.twist
          pitch = (low ? 0.18 : 0.55) * m.bow * flex + 0.36 * curl
          yaw = -s * (reach * flex + (low ? 0.41 : 0.21) * curl)
          bank = -s * (flare * flex + (low ? 0.65 : 0.42) * curl + 0.32 * m.wilt * end)
        }
        let pivot = joints[i].pivot
        let parent = out[k == 0 ? 1 : i - 1]
        out[i] = parent * place(turn(pitch, yaw, bank), pivot, pivot)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 43, joints.count == 42, joints[0].name == "Oddish",
      joints[8].name == "L_Shoot", joints[14].name == "Crown1",
      joints[24].name == "R_Plume1", joints[38].name == "R_Fan5", joints[41].name == "R_Happy"
    else { return out }
    let hero = event.ally.species == species
    let actor: Float = hero ? 1 : -1
    let near = -actor
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let end: Float = hero ? 27 : 25
    var busy = pulse(cheer, 0, 7, 64, 78)
    var weight: Float = 1
    if let b = beat {
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let last: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, last - 35, last)
      let tail: Float = b.move == .absorb ? 125 : b.knockout ? 89 : 37
      busy = max(busy, max(smooth(b.age, 0, 19) * weight, smooth(b.impact, 0, 5))
        * (1 - smooth(b.impact, tail - 17, tail)))
    } else if event.inBattle {
      busy = max(busy, pulse(entry, -1, 5, end, end + 21))
    }

    var m = Motion(event.tick, 1 - busy)
    var tilt: Float = 0, yaw: Float = 0
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: actor)
      let side = dot(stage.position, V2(-0.6, -0.8) * actor)
      let depth = dot(stage.position, V2(0.8, -0.6) * actor)
      let offset = V(side, stage.lift, depth)
      tilt = stage.tilt
      yaw = stage.yaw
      if b.side == actor {
        switch b.move {
        case .absorb, .megaDrain, .gigaDrain: m.drink(b, weight)
        case .solarBeam, .sunnyDay: m.sun(b, weight)
        case .bulletSeed: m.spit(b, weight)
        default:
          if b.ranged { m.cast(b, weight) }
          else { m.strike(b, weight) }
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 78 : 33
          m.celebrate((b.impact - start) * 1.5, jump: true, weight: 1 - smooth(cheer, 0, 8))
        }
      } else if !b.targetsSelf || b.missed {
        m.receive(b, weight, offset)
      } else if b.move == .sunnyDay {
        let bask = pulse(b.age, 56, 101, 139, 181) * weight
        m.face += V(-0.31, 0.11, 0.14) * bask
        m.spread += 0.27 * bask
        m.heel.x += 0.17 * bask
        m.smile += 0.63 * bask
        m.joy += bask
      }
      // Stage travel is in tiles, whereas Field scales the palette about
      // the ground. Keep the original recall when the model shrinks away.
      m.travel = (m.travel - offset) / max(0.5, stage.scale)
    } else if event.inBattle {
      if entry >= 0 && entry < end + 24 { m.appear(entry, end) }
      if !hero && event.finish?.won == false {
        m.face += V(-0.16, 0.23, 0.14)
        m.spread -= 0.23
        m.smile += 0.76
      }
    }
    if cheer > 0 {
      m.celebrate(cheer, jump: false, weight: 1)
      // MoveFinish already supplies the hop and a turn to the trainer.
      // Let the feet change heading only between takeoff and touchdown.
      let spin = smooth(cheer, 13, 39)
      let air = sin(.pi * spin)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (dip - air)
      yaw -= 1.38 * (smooth(cheer, 4, 45) - spin) + 0.22 * air
    }

    let foot = joints[0].pivot
    let width = 1 + 0.43 * m.squash
    let size = M(diagonal: SIMD4(width, 1 - m.squash, width, 1))
    let target = foot + V(near * m.lean.x, m.lean.y, m.lean.z)
    let pivot = joints[1].pivot
    let centre = target + (pivot - foot) * (1 - m.squash)
    let lower = turn(0.81 * m.face.x, 0.54 * near * m.face.y, 0.81 * near * m.face.z)
    let spin = turn(m.face.x, near * m.face.y, near * m.face.z)
    out[0] = place(size * lower, pivot, centre)
    out[1] = place(size * spin, pivot, centre)
    expression(joints, m, event.tick, beat, actor, &out)
    feet(joints, m, near, &out)
    foliage(joints, m, near, &out)

    // Field.metal applies pitch and yaw about the floor *after* skinning.
    // Remove those in palette space, including the stage's toe clearance.
    var origin = matrix_identity_float4x4
    origin.columns.3 = SIMD4(m.travel - z * foot.z, 1)
    let local = turn(tilt, yaw, 0).transpose * origin
    for i in out.indices { out[i] = local * out[i] }
    return out
  }
}
