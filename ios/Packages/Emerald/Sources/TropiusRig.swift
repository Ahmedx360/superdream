import simd

// Regular 357 (BPEE 369). +Z is down the lane. Choreography is written
// with +X on the camera side and reflected onto the appropriate limbs.
enum TropiusRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func turn(_ angles: V) -> Q {
    Q(angle: angles.y, axis: up) * Q(angle: angles.x, axis: right) * Q(angle: angles.z, axis: forward)
  }

  private static func place(_ q: Q, _ pivot: V, _ target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private struct Motion {
    // travel carries all four contacts. shift and chest work above them.
    var travel = V.zero, shift = V.zero, chest = V.zero
    var bend = V.zero, gaze = V.zero
    var curl: Float = 0, jaw: Float = 0, hood: Float = 0, cheek: Float = 0
    var shake: Float = 0, swing: Float = 0, stamp: Float = 0, trail: Float = 0
    var raise: Float = 0, sweep: Float = 0, twist: Float = 0, fan: Float = 0
    var bank: Float = 0, cut: Float = 0, cross: Float = 0
    var rear: Float = 0, reach: Float = 0, faint: Float = 0, fall: Float = 0

    mutating func watch(_ t: Float, _ free: Float) {
      let cycle = (t + 480).truncatingRemainder(dividingBy: 480)
      // A long look out from under the hood. Check the fruit, swallow,
      // then shake out one side of the canopy and reset a forefoot.
      let look = pulse(cycle, 29, 67, 105, 157) * free
      let check = pulse(cycle, 205, 248, 262, 314) * free
      let chew = pulse(cycle, 247, 254, 255, 267) * free
      let toss = pulse(cycle, 275, 293, 298, 329) * free
      let flick = pulse(cycle, 339, 354, 355, 377) * free
      let settle = pulse(cycle, 362, 382, 383, 422) * free
      let breath = sin(t * 0.038)
      let drift = sin(t * 0.023 - 0.8)
      let quiet = 0.24 + 0.76 * free
      shift.x += 0.018 * drift * quiet - 0.048 * settle
      shift.y += 0.011 * breath * quiet
      chest += V(-0.022 * breath, 0.028 * drift, 0.021 * drift) * quiet
      bend += V(0.076 + 0.058 * sin(t * 0.038 - 1), 0.086 * drift, -0.034 * drift) * quiet
      bend += V(-0.13, 0.18, -0.11) * look + V(0.38, -0.22, 0.17) * check
      curl += 0.15 * look - 0.24 * check + 0.16 * toss
      gaze += V(0.145 + 0.059 * breath, 0.083 * drift, -0.063 * drift) * quiet
      gaze += V(-0.23, 0.68, 0.22) * look + V(0.45, -0.38, -0.22) * check
      gaze += V(-0.22, -0.09, 0.11) * toss
      jaw += 0.15 * chew + 0.083 * toss + 0.015 * (1 + breath) * quiet
      hood += (pulse(cycle, 84, 87, 89, 96) + pulse(cycle, 257, 261, 267, 274)
        + pulse(cycle, 416, 419, 420, 426)) * free
      cheek += 0.31 * look + 0.48 * flick - 0.16 * settle
      swing += 0.22 * toss - 0.14 * check
      shake += 0.15 * flick - 0.075 * settle
      stamp += pulse(cycle, 365, 377, 380, 391) * free
      raise += 0.054 * sin(t * 0.038 - 0.6) + 0.12 * look - 0.091 * check
      bank += 0.04 * drift + 0.28 * flick - 0.11 * settle
      sweep += 0.21 * check - 0.12 * toss
      twist += 0.13 * breath + 0.43 * flick
      fan += 0.081 * sin(t * 0.031 - 1.1) - 0.18 * look + 0.22 * toss
    }

    mutating func fly(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let fly = b.move == .fly
      let ace = b.move == .aerialAce
      let ready = fly ? smooth(a, 27, 69) : smooth(a, 20, ace ? 68 : 88)
      let delay: Float = (fly ? 8 : 5) + ((fly || ace ? 5 : 4) * (1 - ready * live)).rounded()
      let t = b.missed ? a - 79 : h
      let dive = smooth(t, 0, delay)
      let hold = live * (1 - dive)
      let load = pulse(a, 2, 18, 22, 34) * hold
      let leap = smooth(a, 22, 52) * hold
      let glide = smooth(a, 50, 84) * hold
      let wheel = sin((a - 81) * 0.071) * glide
      let beat = sin((a - 59) * 0.145) * glide
      let first = pulse(a, 4, 22, 25, 39) * hold
      let push = pulse(a, 23, 38, 41, 59) * hold
      let lift = pulse(a, 39, 60, 63, 86) * hold
      let finish: Float = fly ? 31 : 22
      let brake = pulse(t, delay + 1, delay + 7, delay + 8, finish)
      let close = dive * (1 - smooth(t, delay + 2, finish))
      let land = pulse(t, finish - 2, finish + 1, finish + 1, 37)
      let vault = arc(t, 0, delay)
      travel.y += (fly ? 1.06 : 0.46) * leap + 0.095 * beat + 0.16 * push
      travel.y += (fly ? 0.19 : 0.22) * close + 0.49 * brake + 0.35 * vault
      travel.x += 0.29 * leap - 0.32 * wheel - 0.26 * brake
      travel.z += 0.27 * leap + 0.11 * glide + (ace ? 0.83 : 0.35) * close
      shift.y -= 0.047 * load + 0.048 * land
      chest += V(0.08, 0, -0.05) * load + V(-0.14, -0.23, 0.15) * push
      chest += V(0.02, 0.14, 0.19) * wheel + V(-0.13, 0.19, 0.15) * brake
      bend.x += 0.46 * leap + 0.24 * glide + 0.23 * load + 0.3 * land
      gaze.x += 0.29 * leap + 0.11 * glide + 0.39 * land - 0.23 * brake
      gaze.y -= 0.25 * wheel
      raise += 0.67 * first - 0.85 * push + 0.25 * lift + 0.27 * beat
      sweep += 0.29 * leap - 0.13 * glide + 0.39 * brake
      twist += 0.71 * push - 0.31 * lift + 0.22 * beat - 0.38 * brake
      fan += 0.26 * push - 0.18 * lift + 0.11 * beat
      trail += leap + close + 0.49 * brake
      hood += 0.39 * leap + 0.59 * close
      if fly {
        // Trade altitude for neck extension. The hood leads the drop,
        // both sails trail behind, then cup the air on the pullout.
        let spear = dive * (1 - smooth(t, delay + 1, delay + 8))
        chest += V(0.24, -0.08, -0.09) * spear
        bend += V(1.16, 0.11, -0.03) * spear
        gaze += V(0.62, 0.08, -0.09) * spear
        raise += 0.22 * spear - 0.61 * brake
        sweep += 0.61 * spear - 0.77 * brake
        bank -= 0.12 * spear
        fan += 0.29 * spear
        swing -= 0.3 * spear
      } else {
        // Show the rib, slice across, then lead with the opposite blade
        // seven frames later. Aerial Ace passes through on just one edge.
        let pass = smooth(t, delay + 1, delay + 6)
        cut = dive - pass
        cross = ace ? 0 : pass * (1 - smooth(t, delay + 9, delay + 15))
        let swap = cut - cross
        chest += V(0.03, 0.28, 0.06) * glide + V(0, -0.34, -0.12) * swap
        bend += V(-0.26, -0.36, 0.03) * swap
        gaze += V(0.34, 0.32, -0.14) * swap
        bank += 0.18 * glide - 0.37 * swap
        raise -= 0.16 * glide + 0.12 * brake
        twist += 0.45 * close
        shake += 0.24 * swap
      }
    }

    mutating func strike(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let blade = b.move == .cut || b.move == .leafBlade || b.move == .furyCutter || b.move == .scratch
      let cutDelay = 4 + 6 * (1 - smooth(a, 70, 146) * live)
      let leafDelay = 3 + (3 * (1 - smooth(a, 103, 170) * live)).rounded()
      let delay: Float
      switch b.move {
      case .cut: delay = cutDelay
      case .leafBlade: delay = leafDelay
      case .strength: delay = 13
      case .facade: delay = 7
      default: delay = TropiusRig.delay(b)
      }
      let hit = b.missed ? a - 87 : h
      let rush = smooth(hit, 0, delay)
      let wait = live * (1 - rush)
      let gather = pulse(a, 4, 27, 33, 56) * wait
      let load = smooth(a, 28, 69) * wait
      let stampFoot = pulse(a, 35, 53, 55, 68) * wait
      let press = rush * (1 - smooth(hit, delay + 2, 24))
      let snap = rush * (1 - smooth(hit, delay + 1, delay + 10))
      let hop = arc(hit, 0, delay) + 0.82 * arc(hit, delay, 24)
      let back = pulse(hit, delay + 1, delay + 8, delay + 9, 26)
      let plant = pulse(hit, 21, 25, 26, 34)
      shift += V(-0.046, -0.036, 0.028) * gather + V(0, 0.009, -0.052) * load
      shift.y -= 0.045 * plant
      stamp += stampFoot
      travel.y += 0.14 * hop
      travel.z += (blade ? 0.36 : 0.32) * press
      chest += V(0.08, 0.11, 0.045) * gather + V(-0.045, 0.13, -0.04) * load
      bend.x += 0.37 * gather - 0.31 * load - 0.21 * back + 0.23 * plant
      curl += 0.31 * load - 0.18 * snap
      gaze += V(0.35, -0.29, 0.11) * load + V(0.31, 0.09, -0.21) * plant
      hood += 0.38 * load + 0.74 * snap
      raise += 0.36 * gather - 0.19 * load + 0.33 * back - 0.23 * plant
      sweep += 0.28 * load - 0.35 * back
      fan += 0.17 * gather + 0.24 * snap - 0.12 * back
      trail += 0.52 * hop
      if blade {
        cut = snap
        chest.y += 0.21 * load - 0.39 * snap
        bend.y -= 0.29 * load + 0.23 * snap
        bank += 0.31 * load - 0.49 * snap
        twist += 0.76 * snap
      } else {
        // Pull the lower neck back into an S before uncoiling. Tuck the
        // snout so it is the thick midrib of the cap that makes contact.
        chest.x += 0.115 * snap
        bend.x += 1.28 * snap
        gaze.x += 0.61 * snap - 0.37 * back
        jaw += 0.22 * back
        sweep += 0.49 * snap
        raise -= 0.27 * snap
        swing -= 0.25 * snap
      }
    }

    mutating func cast(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      let wait = live * (1 - smooth(h, 0, 7))
      let t = a + max(0, h)
      let settle = pulse(h, 17, 24, 26, 35)
      switch b.move {
      case .solarBeam, .hyperBeam, .sunnyDay:
        let sun = b.move == .sunnyDay
        let solar = b.move == .solarBeam
        let scoop = pulse(a, 3, 22, 28, 47) * wait
        let rise = pulse(a, 26, 52, 59, sun ? 101 : 86) * wait
        let lock = smooth(a, solar ? 45 : 34, solar ? 91 : 77)
        let draw = lock * wait
        let pull = pulse(a, 91, 110, 114, 140) + pulse(a, 149, 165, 169, 186)
        let fire = h - (4 * (1 - lock * live)).rounded()
        let pour = pulse(fire, 0, 3, 12, 21)
        let kick = pulse(fire, 1, 6, 6, 12)
        let throb = cos(fire * (.pi / 2)) * pour
        // Broad surfaces turn toward the sun. Funnel the light down the
        // neck into the collar, gathering the two tips around the beam.
        shift.y += 0.028 * rise - 0.039 * scoop - 0.031 * pour
        chest += V(0.082, 0.18, -0.05) * scoop + V(-0.09, -0.1, 0.04) * rise
        shift.z += 0.051 * pour - 0.059 * kick
        bend.x += 0.52 * scoop - 0.35 * rise + 0.18 * settle
        gaze += V(0.41, -0.34, 0.12) * scoop + V(-0.71, 0.31, -0.18) * rise
        bend.x -= (sun ? 0.29 : 0.13 + 0.13 * pull) * draw
        gaze.x += (sun ? -0.62 : 0.32 - 0.23 * pull) * draw
        curl += 0.21 * draw + 0.26 * pour
        bend.x += 0.29 * pour - 0.19 * kick
        gaze.x += 0.42 * pour + 0.05 * throb
        jaw += 0.21 * rise + 0.39 * pour + 0.053 * throb
        cheek += 0.45 * draw + 0.53 * pour
        hood += 0.68 * rise + 0.34 * draw + 0.63 * pour
        raise += 0.21 * scoop + 0.62 * rise + (0.26 + 0.21 * pull) * draw
        raise -= 0.41 * pour - 0.22 * settle
        sweep -= 0.25 * rise + 0.29 * draw + 0.91 * pour
        twist += 0.54 * rise + 0.44 * draw - 0.48 * pour + 0.06 * throb
        fan += 0.29 * rise + 0.19 * draw - 0.21 * pour
        swing += 0.16 * kick
        if sun {
          travel.y += 0.28 * arc(a, 43, 77) * wait
          let land = pulse(a, 73, 80, 83, 97) * wait
          shift.y -= 0.047 * land
          bend.x += 0.38 * land
          raise -= 0.57 * land
          bank += 0.19 * sin((a - 96) * 0.117) * draw
        }
      case .earthquake, .magnitude:
        let ready = pulse(a, 2, 19, 22, 33) * wait
        let leap = arc(a, 24, 54) * (1 - smooth(h, 0, 4))
        let land = pulse(a, 48, 55, 58, 76) * wait
        let crush = land + pulse(h, 0, 4, 5, 15)
        let heave = pulse(h, 5, 12, 13, 24)
        let strain = smooth(a, 54, 72) * wait
        travel.y += 0.49 * leap + 0.16 * arc(h, 7, 28)
        shift.y -= 0.048 * (ready + crush)
        chest.x += 0.063 * crush - 0.096 * leap
        bend.x += 0.42 * ready - 0.32 * leap + 0.73 * crush - 0.19 * heave
        gaze.x += 0.64 * crush - 0.22 * leap
        curl += 0.19 * strain
        raise += 0.61 * ready - 0.72 * leap + 0.69 * crush - 0.49 * heave
        sweep += 0.43 * leap + 0.29 * strain
        twist += 0.77 * crush
        fan -= 0.19 * crush
        jaw += 0.32 * heave
        hood += 0.91 * crush
        trail += leap
      case .gust:
        let lift = pulse(t, 24, 46, 48, 60)
        let gust = pulse(t, 45, 59, 61, 79) + 0.79 * pulse(t, 75, 87, 90, 107)
        let ready = pulse(t, 5, 24, 29, 42) * wait
        let hover = smooth(t, 79, 105) * wait
        let w = live * (1 - smooth(h, 4, 25))
        travel.y += (0.38 * lift + 0.18 * gust) * w + 0.17 * hover
        shift.y -= 0.042 * ready
        bend.x += 0.25 * ready + (0.51 * gust - 0.27 * lift) * w
        gaze.x += 0.31 * gust * w
        raise += (0.72 * lift - 0.84 * gust) * w + 0.16 * sin(t * 0.17) * hover
        sweep += (0.31 * lift - 0.91 * gust) * w
        twist += 0.85 * gust * w
        fan += 0.23 * gust * w
      case .gigaDrain, .megaDrain, .absorb:
        let stampTime: Float = b.move == .gigaDrain ? 52 : 41
        let wind = pulse(a, 4, 24, 28, 45) * wait
        let reach = smooth(a, 25, stampTime) * wait
        let pull = pulse(h, 0, 6, 9, 19)
        let feed = b.move == .absorb ? pulse(h, 31, 56, 68, 104) : pulse(h, 16, 21, 23, 32)
        shift += V(-0.04, -0.033, -0.02) * wind + V(0, 0, 0.052) * reach
        bend += V(0.27, -0.45, 0.11) * wind + V(0.51, 0.24, -0.09) * reach
        bend.x -= 0.31 * pull
        gaze.x += 0.13 * reach - 0.36 * feed
        raise += 0.23 * wind - 0.24 * reach + 0.59 * feed
        sweep += 0.32 * wind - 0.83 * reach + 0.45 * pull
        bank += 0.26 * wind - 0.14 * reach
        twist += 0.42 * sin(t * 0.14) * reach
        fan += 0.27 * pull
        jaw += 0.28 * pull
        hood += 0.72 * feed
        cheek += 0.34 * feed
      default:
        // The low growl is a succession of throat pulses. For Bullet
        // Seed the jaw cuts off each kernel on the six-frame volley.
        let seeds = b.move == .bulletSeed
        let growl = b.move == .growl || b.move == .roar
        let inhale = pulse(a, 4, seeds ? 24 : 36, seeds ? 26 : 43, seeds ? 39 : 69) * wait
        let aim = smooth(a, seeds ? 27 : 42, seeds ? 36 : 72) * wait
        let bark = pulse(h, 0, 4, 11, 23)
        let power = max(aim, bark)
        let phase = t.truncatingRemainder(dividingBy: seeds ? 6 : 24)
        let syllable = pulse(phase, 0, seeds ? 2 : 7, seeds ? 2 : 10, seeds ? 6 : 24) * power
        if b.move == .mudSlap {
          // Hook the turf with the lead sole and fling it on each volley.
          stamp += 0.55 * power + 0.45 * syllable
          chest += V(-0.05, -0.12, -0.05) * power
          bend.x -= 0.34 * power
          gaze.x -= 0.1 * power
          jaw -= 0.38 * power
        }
        shift.y -= 0.033 * inhale
        shift.z += 0.036 * power
        bend.x += (seeds ? 0.78 : 0.39) * power - 0.27 * inhale - 0.091 * syllable
        gaze.x += (growl ? -0.32 : 0.19) * power - 0.12 * syllable
        curl += 0.11 * syllable
        jaw += (growl ? 0.39 : 0.17) * power + 0.21 * syllable
        cheek += 0.44 * syllable
        hood += 0.37 * power
        raise += 0.43 * inhale - 0.19 * power + 0.16 * syllable
        sweep -= 0.32 * power
        fan += 0.17 * inhale + 0.11 * syllable
      }
    }
    mutating func brace(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      // Protect closes the two broad sails in front of the breast. Rest
      // lays the neck round to one side, with the canopy for a blanket.
      if b.move == .protect {
        let gather = pulse(a, 3, 19, 24, 41) * live
        let shield = smooth(a, 25, 49) * live
        let bump = pulse(a, 51, 57, 59, 74) * live
        raise += 0.51 * gather - 0.13 * shield + 0.09 * bump
        sweep += 0.27 * gather - 1.94 * shield - 0.08 * bump
        twist += 0.41 * shield
        shift += V(0, -0.031, -0.045) * shield + V(0, -0.015, -0.026) * bump
        curl += 0.55 * shield
        bend.x -= 0.21 * gather + 0.27 * shield
        gaze.x += 0.47 * shield + 0.16 * bump
        hood += 0.61 * shield
        cheek += 0.3 * bump
        fan -= 0.12 * shield
      } else {
        let yawn = pulse(a, 7, 29, 37, 58) * live
        let down = smooth(a, 34, 91) * live
        let breath = sin((a - 91) * 0.058) * down
        bend.x += -0.36 * yawn + 1.39 * down
        bend.y += 0.95 * down
        gaze += V(-0.31, 0, 0) * yawn + V(-0.67, 0.34, 0.1) * down
        jaw += 0.93 * yawn
        hood += 0.35 * yawn + 0.93 * down
        shift.y -= (0.049 + 0.006 * breath) * down
        raise += 0.31 * yawn + (-0.66 + 0.035 * breath) * down
        sweep += 0.68 * down
        fan += -0.17 * down + 0.024 * breath
        faint = max(faint, 0.42 * down)
      }
    }

    mutating func stomp(_ b: BattleBeat, _ a: Float, _ h: Float, _ live: Float) {
      // Get the heavy front end up on a downstroke, then drop through
      // the lead sole. The neck counterweights the barrel throughout.
      let delay: Float = b.move == .rockSmash ? 8 : b.move == .pound ? 4 : 5
      let hit = b.missed ? a - 87 : h
      let rush = smooth(hit, 0, delay)
      let wait = live * (1 - rush)
      let gather = pulse(a, 5, 29, 34, 58) * wait
      let tower = smooth(a, 37, 79) * wait
      let sway = sin((a - 79) * 0.087) * smooth(a, 79, 100) * wait
      let drop = rush * (1 - smooth(hit, delay + 5, 27))
      let hop = 0.62 * arc(hit, 0, delay) + arc(hit, delay + 3, 27)
      let up = arc(hit, -1, delay + 1)
      let jolt = pulse(hit, delay - 1, delay + 1, delay + 2, delay + 10)
      let plant = pulse(hit, 24, 28, 29, 37)
      shift.y -= 0.045 * gather + 0.042 * plant
      shift += V(0.02 * sway, 0, -0.07 * tower)
      travel.y += 0.17 * hop
      travel.z += 0.76 * drop
      rear += tower + up * 0.7 + 0.24 * drop
      reach += 0.29 * tower + drop
      chest += V(0.07, 0.1, 0) * gather + V(-0.43, 0.06, 0.035 * sway) * tower
      chest.x += -0.21 * up + 0.1 * jolt
      bend.x += 0.31 * gather + 0.24 * tower - 0.26 * drop + 0.21 * plant
      gaze.x += 0.27 * tower + 0.32 * jolt + 0.18 * plant
      curl += 0.31 * tower - 0.18 * drop
      jaw += 0.42 * jolt
      hood += 0.36 * tower + 0.5 * jolt
      raise += -0.44 * gather + 0.68 * tower + 0.14 * sway - 0.95 * jolt - 0.21 * plant
      sweep += -0.2 * tower + 0.32 * jolt
      twist += 0.46 * jolt
      fan += -0.2 * tower + 0.36 * jolt
      trail += 0.6 * arc(hit, delay + 3, 27)
    }

    mutating func evade(_ b: BattleBeat, _ casting: Bool) {
      let t = b.age
      let slip = pulse(t, 48, 72, 84, 118)
      let look = pulse(t, 86, 103, 116, 143)
      let plant = pulse(t, 91, 98, 101, 121)
      if casting {
        // The missed strike above already moved the body. Look for the
        // target that should have been there, then shake the hood clear.
        gaze += V(-0.09, 0.51, -0.17) * look
        bend.y += 0.21 * look
        shake += 0.31 * look
        return
      }
      travel.y += 0.05 * slip
      chest += V(-0.08, 0.21, -0.17) * slip + V(0.05, 0, 0.05) * plant
      bend += V(-0.41, -0.33, -0.39) * slip + V(0.21, 0.12, 0) * plant
      gaze += V(0.26, 0.21, 0.27) * slip - V(0, 0.24, 0) * look
      raise += 0.46 * slip - 0.31 * plant
      bank += 0.49 * slip
      sweep += 0.19 * slip
      trail += pulse(t, 46, 60, 74, 94)
      hood += 0.26 * slip
      shift.y -= 0.042 * plant
    }

    mutating func react(_ b: BattleBeat, _ stage: Pose, _ live: Float) {
      let h = b.impact
      let lag = TropiusRig.delay(b)
      let u = (h - lag) * 37 / (37 - lag)
      let ready = smooth(b.age, 21, 82) * live * (1 - smooth(u, 0, 5))
      let ward = ready * (b.status ? 0.38 : 1)
      let strain = min(1, b.pressure) * live * (1 - smooth(u, 0, 8))
      // Swing the neck back from the threat, with one sail drawn round.
      shift += V(-0.022, -0.031, -0.038) * ward
      chest += V(0.03, 0.14, 0.03) * ward - V(0.07, 0, 0.04) * strain
      bend += V(-0.17, 0.12, -0.05) * ward - V(0.21, 0.17, 0.12) * strain
      gaze += V(0.21, -0.23, 0.06) * ward + V(0.11, 0.14, -0.11) * strain
      curl += 0.26 * ward
      raise += 0.13 * ward + 0.16 * strain
      sweep -= 0.22 * ward
      bank += 0.14 * ward
      hood += 0.32 * ward + 0.36 * strain
      cheek += 0.3 * strain
      trail += 0.55 * smooth(stage.lift, 0.01, 0.19)
      guard b.contact != nil else { return }
      let double = b.move == .futureSight || b.move == .wingAttack || b.move == .doubleKick
      let second = double ? pulse(h - lag, 7, 10, 11, 18) : 0
      let ko: Float = b.knockout ? 1 : 0
      // The barrel is knocked out from under the head. The neck arrives
      // late, cracks over the back and has to be walked upright again.
      let hit = pulse(u, 0, 3, 3, 9)
      let whip = pulse(u, 3, 9, 10, 20)
      let catchUp = pulse(u, 13, 20, 21, 30)
      let settle = pulse(u, 23, 30, 31, 37) * (1 - ko)
      let flap = pulse(u, 5, 11, 12, 19)
      shift.y -= 0.041 * hit + 0.046 * catchUp
      chest += V(-0.15, -0.16, 0.13) * hit + V(0.09, 0.08, -0.07) * catchUp
      chest += V(-0.07, 0.2, -0.13) * second
      bend += V(0.53, 0.31, -0.13) * hit - V(0.61, 0.29, 0.19) * whip
      bend += V(0.39, 0.1, 0.12) * catchUp - V(0.11, 0, 0) * settle
      bend += V(0.31, -0.4, 0.2) * second
      gaze += V(0.33, -0.21, 0.24) * hit - V(0.37, 0.27, 0.42) * whip
      gaze += V(0.32, 0.31, 0.18) * catchUp + V(0.1, -0.32, 0.34) * second
      curl += 0.24 * whip - 0.17 * catchUp
      jaw += 0.92 * pulse(u, 1, 4, 8, 17) + 0.5 * second
      hood += 1.2 * smooth(u, 0, 2) * max(ko, 1 - smooth(u, 13, 22)) + second
      cheek += 0.7 * hit - 0.31 * whip
      raise += 0.53 * hit - 0.72 * flap + 0.37 * catchUp
      sweep += -0.45 * hit + 0.38 * whip
      twist += 0.47 * flap
      bank += 0.41 * hit - 0.33 * whip
      fan += 0.51 * hit - 0.23 * catchUp
      swing += 0.41 * whip - 0.23 * catchUp
      stamp += 0.7 * pulse(u, 14, 20, 21, 26) * (1 - ko)
      if b.knockout {
        // The near knees go first. Roll over them onto the shoulder, then
        // the long neck swings down to the turf and the leaves settle last.
        let knees = smooth(u, 9, 19)
        let topple = smooth(u, 14, 27)
        let lay = smooth(u, 16, 31)
        let wilt = smooth(u, 17, 35)
        let bounce = pulse(u, 27, 30, 30, 35)
        faint = max(faint, topple)
        fall = topple
        shift.y -= 0.045 * knees * (1 - topple)
        chest += V(0.09 * knees * (1 - topple), 0.13 * topple, -0.09 * knees - 1.07 * topple + 0.06 * bounce)
        bend += V(0.9 * lay, 0.98 * lay - 0.11 * bounce, 0.04 * lay)
        gaze += V(-0.19, -0.27, 0.36) * lay
        jaw += 0.31 * lay + 0.17 * bounce
        raise -= 0.47 * wilt
        bank += 0.93 * wilt
        sweep += 0.14 * wilt
        fan -= 0.34 * wilt
        cheek -= 0.26 * wilt
      }
    }

    mutating func emerge(_ t: Float, _ end: Float) {
      // Fall under four open leaves, cup them just above the turf and
      // let the weight run up through the neck after the feet are down.
      let sail = pulse(t, -4, 5, end - 9, end - 1)
      let flare = pulse(t, end - 13, end - 4, end - 2, end + 6)
      let land = pulse(t, end - 3, end + 3, end + 5, end + 18)
      let proud = pulse(t, end + 8, end + 23, end + 29, end + 52)
      let ruffle = pulse(t, end + 19, end + 24, end + 24, end + 31)
        - pulse(t, end + 25, end + 30, end + 31, end + 40)
      raise += 0.73 * sail - 0.56 * flare - 0.24 * land + 0.31 * proud + 0.12 * ruffle
      sweep += -0.18 * sail - 0.34 * flare + 0.12 * land
      twist += -0.29 * flare + 0.25 * ruffle
      fan += 0.29 * sail + 0.31 * flare - 0.23 * land
      trail += pulse(t, -5, 0, end - 6, end + 1)
      shift.y -= 0.047 * land
      chest.x += -0.09 * flare + 0.045 * land
      bend.x += -0.23 * sail + 0.67 * land - 0.28 * proud
      gaze.x += 0.36 * sail + 0.19 * land - 0.11 * proud
      gaze.y += 0.21 * proud
      curl += 0.19 * proud
      swing -= 0.33 * land
      hood += 0.8 * land
      jaw += 0.55 * pulse(t, end + 17, end + 23, end + 29, end + 38)
      cheek += 0.4 * proud
    }

    mutating func triumph(_ t: Float, _ weight: Float, _ held: Float, staged: Bool) {
      // Fold down, bound up on one great wingbeat and stand in the sun
      // with every leaf lit. Finish by lowering the bunch of fruit to the
      // trainer. The held pose is the same offer, given a longer breath.
      let crouch = pulse(t, 0, 10, 13, 20) * weight
      let stroke = pulse(t, 12, 20, 23, 33) * weight
      let land = pulse(t, 34, 41, 43, 53) * weight
      let bask = pulse(t, 24, 42, 52, 68) * weight
      let call = pulse(t, 36, 43, 52, 60) * weight
      let offer = pulse(t, 53, 66, 68, 81) * weight + held
      if !staged { travel.y += 0.28 * sin(.pi * smooth(t, 13, 39)) * weight }
      trail += pulse(t, 13, 20, 30, 39) * weight
      shift.y -= 0.045 * (crouch + land)
      chest.x += 0.05 * crouch - 0.1 * stroke - 0.05 * bask
      bend.x += 0.48 * crouch - 0.19 * stroke - 0.2 * bask + 0.24 * land + 0.66 * offer
      bend.y += 0.23 * offer
      curl += 0.24 * bask + 0.33 * offer
      gaze += V(0.24, 0, 0) * crouch - V(0.37, 0, 0) * bask + V(-0.31, 0.13, -0.17) * offer
      jaw += 0.86 * call + 0.2 * offer
      hood += 0.62 * bask - 0.1 * offer
      cheek += 0.51 * call + 0.22 * offer
      raise += 0.66 * crouch - 0.79 * stroke + 0.61 * bask + 0.2 * offer
      sweep += -0.23 * bask - 0.12 * offer + 0.21 * stroke
      twist += 0.58 * stroke - 0.27 * bask
      fan += 0.36 * bask + 0.1 * offer
      swing += 0.41 * pulse(t, 60, 64, 65, 71) * weight - 0.29 * pulse(t, 66, 70, 71, 79) * weight
    }
  }

  // Extra frames between the damage write and the visible contact.
  private static func delay(_ b: BattleBeat) -> Float {
    let t = b.performanceAge
    switch b.move {
    case .fly:
      return 8 + (5 * (1 - smooth(t, 27, 69) * (1 - smooth(t, 215, 262)))).rounded()
    case .wingAttack, .aerialAce:
      let ace = b.move == .aerialAce
      let ready = smooth(t, 20, ace ? 68 : 88) * (1 - smooth(t, 216, 263))
      return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
    case .pursuit, .furyCutter: return 6
    case .cut, .scratch, .leafBlade, .karateChop, .bite: return 4
    case .poisonSting, .facade, .futureSight, .focusPunch, .lowKick, .dig: return 7
    case .rockSmash, .psychic, .bide: return 8
    case .headbutt, .rockSlide, .rollout, .spark, .armThrust: return 6
    case .strength: return 13
    default: return 0
    }
  }

  // The performance is a pure function of its clocks, so run it a few
  // frames late for everything that trails. This gives the leaves, neck
  // and fruit honest overlap at any speed, with no history to keep.
  private static func perform(_ event: Encounter, _ side: Float, _ lag: Float)
    -> (Motion, Pose, Bool)
  {
    let hero = side > 0
    let finish = event.inBattle ? event.finish : nil
    let raw = hero ? finish?.cheer ?? 0 : 0
    let cheer = raw > 0 ? max(0.001, raw - lag) : 0
    let won = !hero && finish?.won == false
    var stage = Pose(position: .zero, yaw: 0)
    var live: Float = 0
    var busy = pulse(cheer, 0, 11, 58, 80)
    var replace = false
    var beat = event.inBattle ? event.shot : nil
    if let contact = beat?.contact, contact >= lag {
      beat?.contact = contact - lag
    } else if let b = beat {
      // Damage stops the announcement clock. Rewind through that edge.
      beat?.contact = nil
      beat?.age = max(0, b.age - (lag - (b.contact ?? 0)))
    }
    if let b = beat {
      b.apply(&stage, actor: side)
      let rock = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 47, end - 1)
      let engage = max(smooth(b.age, 0, 16) * live, smooth(b.impact, 0, 4))
      let release = b.knockout ? smooth(b.impact, 70, 89) : smooth(b.impact, 20, 37)
      if b.side == side || !b.targetsSelf { busy = max(busy, engage * (1 - release)) }
      replace = b.side == side || b.targetsSelf || (b.status && !b.missed)
    }
    var m = Motion()
    m.watch(Float(event.tick) - lag, 1 - busy)
    if let b = beat {
      let casting = b.side == side
      let a = b.performanceAge, h = b.impact
      if casting {
        switch b.move {
        case .fly, .wingAttack, .aerialAce: m.fly(b, a, h, live)
        case .rockSmash, .pound, .tackle: m.stomp(b, a, h, live)
        case .protect, .rest: m.brace(b, a, h, live)
        case _ where b.ranged: m.cast(b, a, h, live)
        default: m.strike(b, a, h, live)
        }
        if b.missed { m.evade(b, true) }
        if b.knockout && !b.missed {
          let t = (b.impact - (b.move == .absorb ? 78 : 36)) * 1.5
          let hold = won ? smooth(t, 53, 79) : 0
          m.triumph(t, (1 - hold) * (1 - smooth(cheer, 0, 8)), hold, staged: false)
        }
      } else if !b.targetsSelf {
        if b.missed { m.evade(b, false) } else { m.react(b, stage, live) }
      }
    } else if won {
      m.triumph(0, 0, 1, staged: false)
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 52 : Float(event.foeThrow ?? 160) - 32) - lag
      if t >= -lag { m.emerge(max(0, t), hero ? 27 : 25) }
    }
    if cheer > 0 {
      m.triumph(cheer, 1, 0, staged: true)
      let turn = smooth(cheer, 13, 39)
      let spring = sin(.pi * turn)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - spring)
      // MoveFinish turns through the hop. Hold the soles until take-off.
      stage.yaw -= 1.38 * (smooth(cheer, 4, 45) - turn) + 0.22 * spring
    }
    return (m, stage, replace)
  }

  private static func soft(_ v: Float, _ low: Float, _ high: Float) -> Float {
    v > 0 ? high * tanh(v / high) : low * tanh(v / low)
  }

  // Each blade is a flat sheet with a fan of cut fingers at the end. The
  // stalk leads, the rib carries the bend outward and the notches flick.
  private static func canopy(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ near: Float, _ m: [Motion], _ out: inout [M]
  ) {
    let lead = s == near
    func aim(_ m: Motion) -> V {
      let hand: Float = lead ? 1 : -1
      let slash = lead ? m.cut : m.cross
      // The slash is a flat pass from the outside to just across the lane.
      let lift = m.raise + hand * (0.62 * m.bank + 0.35 * m.shake) + 0.09 * slash
      let back = m.sweep + 0.2 * hand * m.shake - 1.47 * slash + (lead ? 0 : 0.79 * m.fall)
      return V(m.twist + 0.4 * hand * m.shake, soft(back, -2.2, 0.98), soft(lift, -1.05, 1.02))
    }
    let axis = normalize(V(0.87, 0.28 * s, -0.42 * s))
    let share: [Float] = [0.8, 0.14, 0.12, 0.1]
    let delayed: [Float] = [0, 0.47, 0.4, 0.42]
    let a = m.map(aim)
    for k in 0..<4 {
      let v = a[0] * share[k]
      // The difference between two moments bends the sheet against its
      // own travel. It vanishes by itself as soon as the stroke stops.
      let bend = k == 0 ? V.zero : (a[k] - a[k - 1]) * delayed[k]
      let droop: Float = [0, -0.02, -0.05, -0.07][k] * (1 + 3.1 * m[0].faint)
      let q = Q(angle: s * (v.y + soft(bend.y, -0.4, 0.4)), axis: up)
        * Q(angle: s * (v.z + droop + soft(bend.z, -0.42, 0.42)), axis: forward)
        * Q(angle: v.x * (k == 0 ? 0.6 : 1.1) + 0.5 * bend.x, axis: axis)
      out[i + k] = out[j[i + k].parent] * place(q, j[i + k].pivot, j[i + k].pivot)
    }
    // Lay a falling blade on the turf. Raise only its stalk until the
    // lowest of the outer edges is clear.
    let hull = [V(1562, 1212, -430), V(1480, 1258, -555), V(1330, 1040, -190), V(1050, 960, -330)]
    let base = out[i]
    let root = point(base, j[i].pivot)
    let rest = out
    var lo: Float = 0, hi: Float = 1.35
    func low(_ angle: Float) -> Float {
      let hinge = place(turn(V(0, 0, s * angle)), root, root)
      return min(point(hinge * rest[i + 3], hull[0] * V(s, 1, 1) / 768).y,
                 point(hinge * rest[i + 3], hull[1] * V(s, 1, 1) / 768).y,
                 point(hinge * rest[i + 2], hull[2] * V(s, 1, 1) / 768).y,
                 point(hinge * rest[i + 2], hull[3] * V(s, 1, 1) / 768).y)
    }
    if low(0) < 0.018 {
      for _ in 0..<9 {
        let mid = (lo + hi) / 2
        if low(mid) < 0.018 { lo = mid } else { hi = mid }
      }
      let hinge = place(turn(V(0, 0, s * hi)), root, root)
      for k in 0..<4 { out[i + k] = hinge * out[i + k] }
    }

    // The rear pair hang over the rump like a split train.
    let r = i + 4
    let tail: [Float] = [0.62, 0.22, 0.2, 0.18]
    func trainLift(_ m: Motion) -> Float {
      soft(m.fan + 0.12 * (lead ? 1 : -1) * m.shake - 0.6 * m.chest.x, -0.36, 0.72)
    }
    for k in 0..<4 {
      let now = trainLift(m[0])
      let late = k == 0 ? 0 : (trainLift(m[k]) - trainLift(m[k - 1])) * 0.6
      let splay = 0.05 + 0.3 * max(0, now) + 0.12 * m[k].twist + 0.12 * m[k].faint
      let q = Q(angle: -s * splay * tail[k], axis: up)
        * Q(angle: now * tail[k] + soft(late, -0.35, 0.35), axis: right)
        * Q(angle: s * 0.13 * m[k].twist * tail[k], axis: forward)
      out[r + k] = out[j[r + k].parent] * place(q, j[r + k].pivot, j[r + k].pivot)
    }
    // Rearing or toppling, let the train slide along the turf.
    let hem = [V(22, 457, -1180), V(252, 457, -1180), V(140, 690, -1301)]
    let stem = point(out[r], j[r].pivot)
    let train = out
    func drag(_ angle: Float) -> Float {
      let hinge = place(Q(angle: angle, axis: right), stem, stem)
      return hem.map { point(hinge * train[r + 3], $0 * V(s, 1, 1) / 768).y }.min()!
    }
    if drag(0) < 0.014 {
      lo = 0
      hi = 1.2
      for _ in 0..<9 {
        let mid = (lo + hi) / 2
        if drag(mid) < 0.014 { lo = mid } else { hi = mid }
      }
      let hinge = place(Q(angle: hi, axis: right), stem, stem)
      for k in 0..<4 { out[r + k] = hinge * out[r + k] }
    }
  }

  // Four short columns. Solve them back to their marks from the moving
  // sockets. In flight they swing with the barrel, hind feet trailing.
  private static func leg(
    _ j: [RescueJoint], _ i: Int, _ front: Bool, _ s: Float, _ lead: Bool, _ m: Motion,
    _ body: Q, _ out: inout [M]
  ) {
    let hip = j[i].pivot, knee = j[i + 1].pivot, sole = j[i + 2].pivot
    let tuck = min(1, max(0, m.trail)) * (lead ? 1 : 0.9)
    let step = front && lead ? min(1, max(0, m.stamp)) : 0
    let rear = front ? min(1, max(0, m.rear)) * (lead ? 1 : 0.86) : 0
    let paw = front ? m.reach * rear * (lead ? 1 : 0.55) : 0
    let limp = smooth(m.fall, 0.05, 0.75)
    let air = min(1, tuck + rear + limp)
    let socket = point(out[j[i].parent], hip)
    var ground = m.travel + sole
    ground.x += s * 0.075 * m.faint
    ground.z += (front ? 0.13 : -0.085) * m.faint
    let slack = V(-s * 0.02, 0.015, (front ? 0.07 : -0.09) * (lead ? 1 : 0.4)) * limp
    ground += V(0, 0.105, 0.035) * step
    let hang = V(s * 0.012, 0.055 - (front ? 0.05 : 0.02) * tuck, front ? -0.105 : -0.16) * tuck
      + V(0, 0.03 + 0.03 * paw, 0.035 + 0.17 * paw) * rear
    let carried = socket + body.act(sole - hip + hang + slack)
    var pad = ground + (carried - ground) * air
    let pitch = (front ? 0.34 : 0.55) * tuck - 0.35 * paw * rear + 0.23 * step
    let frame = simd_slerp(Q(angle: 0, axis: up), body, air)
    let foot = frame * turn(V(pitch, s * 0.21 * m.faint, 0))
    // Toe and heel of the thick sole.
    let toe = foot.act(V(0, -sole.y, front ? 0.13 : 0.12)).y
    let heel = foot.act(V(0, -sole.y, -0.08)).y
    pad.y = max(pad.y, -min(toe, heel, foot.act(V(0, -sole.y, 0)).y))
    let f = (hip.y - knee.y) / (hip.y - sole.y)
    let line = pad - socket
    let flex = min(0.16, max(0, (hip.y - sole.y) - simd_length(line)))
    let bow = body.act(V(s * 0.12 * flex, 0, (front ? -0.42 : 0.4) * flex))
    let joint = socket + line * f + (knee - hip - (sole - hip) * f) + bow
    let align = Q(from: normalize(sole - hip), to: normalize(line))
    let shoulder = simd_slerp(body, align, 0.72)
    out[i] = place(shoulder, hip, socket)
    out[i + 1] = place(simd_slerp(shoulder, foot, 0.55), knee, joint)
    out[i + 2] = place(foot, sole, pad)
  }

  private static func solve(
    _ j: [RescueJoint], _ takes: [Motion], _ near: Float, _ stage: Pose, _ replace: Bool
  ) -> [M] {
    let side = V(near, 1, 1), mirror = V(1, near, near)
    let m = takes.map { take -> Motion in
      var m = take
      m.travel *= side
      m.shift *= side
      m.chest *= mirror
      m.bend *= mirror
      m.gaze *= mirror
      return m
    }
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    let p = m[0]
    // On the ground the haunches resist most of the turn. Airborne, the
    // barrel swings as one piece from the roots of the leaves.
    let free = min(1, max(0, p.trail))
    let share = min(1, 0.3 + 0.55 * free + 0.4 * min(1, max(0, p.rear)) * (1 - free) + 0.65 * p.fall)
    let hips = turn(p.chest * share)
    let mantle = turn(p.chest * (1 - share))
    // Rear about the hind feet, never through the middle of the belly.
    let heel = V(0, 0.27, -0.21) * (min(1, max(0, p.rear)) * (1 - free))
    let lean = heel - hips.act(heel)
    out[0] = place(hips, j[0].pivot, j[0].pivot + p.shift + p.travel + lean)
    if p.fall > 0 {
      // Roll about the outline of the barrel instead of a fixed axle.
      let low = [V(369, 330, 60), V(330, 170, 300), V(330, 170, -220), V(300, 20, 470), V(300, 20, -110),
                 V(250, 640, 60), V(290, 560, 200), V(0, 51, 100)]
        .map { point(out[0], $0 * V(near, 1, 1) / 768).y }.min()!
      out[0].columns.3.y += (0.012 - low) * smooth(p.fall, 0, 0.4)
    }
    out[1] = out[0] * place(mantle, j[1].pivot, j[1].pivot)
    let body = hips * mantle

    // Spread every bend through five vertebrae. Later links use earlier
    // moments, so the blow runs up the neck and the hood arrives last.
    let part: [Float] = [0.27, 0.25, 0.21, 0.16, 0.11]
    let arch: [Float] = [-0.62, -0.46, 0.28, 0.44, 0.36]
    let when = [0, 0, 1, 1, 1]
    func neck(_ extra: Float) {
      for k in 0..<5 {
        let q = m[when[k]]
        var v = (q.bend + V(extra * (1 - 0.6 * p.fall), extra * near * p.fall, 0)) * part[k]
        v.x += q.curl * arch[k]
        // Take back part of the barrel's pitch at the collar.
        if k == 0 { v.x -= 0.4 * p.chest.x }
        if k == 4 { v += q.gaze }
        out[2 + k] = out[1 + k] * place(turn(v), j[2 + k].pivot, j[2 + k].pivot)
      }
    }
    func chin() -> Float {
      [V(0, 1546, 1301), V(0, 1497, 1250), V(0, 1432, 1080), V(90, 1460, 950), V(-90, 1460, 950),
       V(0, 1716, 1010), V(150, 1560, 960), V(-150, 1560, 960)]
        .map { point(out[6], $0 / 768).y }.min()!
    }
    neck(0)
    if chin() < 0.02 {
      var lo: Float = -2.2, hi: Float = 0
      for _ in 0..<10 {
        let mid = (lo + hi) / 2
        neck(mid)
        if chin() < 0.02 { hi = mid } else { lo = mid }
      }
      neck(lo)
    }

    func add(_ i: Int, _ angles: V) {
      out[i] = out[j[i].parent] * place(turn(angles), j[i].pivot, j[i].pivot)
    }
    let gape = min(1, max(0, p.jaw))
    add(7, V(0.5 * gape, 0, 0))
    // The hood doubles as a pair of eyelids. Flare it as it slides over
    // the brow, or the lash line would show through the leaf.
    let shade = min(1.2, max(-0.3, p.hood))
    var visor = M(turn(V(0.17 * shade - 0.1 * gape, 0, 0)))
    visor.columns.0 *= 1 + 0.2 * max(0, shade)
    visor.columns.2 *= 1 + 0.09 * max(0, shade)
    visor.columns.3 += SIMD4(j[8].pivot + up * (0.012 * max(0, shade)) - point(visor, j[8].pivot), 0)
    out[8] = out[6] * visor
    // The bunch hangs from under the chin on a stiff stalk. Let gravity
    // straighten it, but stop at the lower jaw and at the throat.
    let dropped = Q(out[6]).inverse.act(-up)
    let plumb = atan2f(-dropped.z, -dropped.y)
    let roll = atan2f(dropped.x, max(0.35, -dropped.y))
    let kick = (m[3].gaze.x + m[3].bend.x) - (m[1].gaze.x + m[1].bend.x)
    let yaw = (m[3].gaze.y + m[3].bend.y) - (m[1].gaze.y + m[1].bend.y)
    let hang = soft((plumb > 0 ? 1.2 : 0.8) * plumb + 0.5 * p.swing + 0.7 * kick, -0.5,
                    0.36 + 1.3 * max(0, -p.gaze.x))
    add(9, V(hang, 0, soft(0.6 * roll + 0.6 * yaw, -0.45, 0.45)))
    let loose = m[3].swing - m[1].swing + 0.7 * kick
    add(10, V(soft(0.8 * loose, -0.2, 0.2), 0, 0))
    for (i, s) in [(11, Float(1)), (27, Float(-1))] {
      let flare = soft(0.8 * abs(loose) + 0.5 * abs(yaw), -0.3, 0.3)
      add(i, V(soft(0.6 * loose, -0.18, 0.18), 0, s * flare))
      let lead: Float = s == near ? 1 : 0.7
      let cheek = soft(p.cheek * lead, -0.25, 0.8)
      add(i + 1, V(-0.12 * cheek - 0.34 * max(0, shade), s * 0.52 * cheek, s * 0.1 * cheek))
      canopy(j, i + 2, s, near, m, &out)
      leg(j, i + 10, true, s, s == near, p, body, &out)
      leg(j, i + 13, false, s, s == near, p, body, &out)
    }

    // The field shader applies the lane pose after skinning. Undo its tilt
    // and yaw, and its travel too for moves this rig choreographs itself.
    let undo = Q(angle: -stage.tilt, axis: right) * Q(angle: -stage.yaw, axis: up)
    var offset = V.zero
    if replace && stage.scale > 0 {
      let axis = V2(0.8, -0.6) * -near
      offset = -V(dot(stage.position, V2(axis.y, -axis.x)), stage.lift,
                  dot(stage.position, axis)) / stage.scale
    }
    let level = M(undo) * place(Q(angle: 0, axis: up), .zero, offset)
    return out.map { level * $0 }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 369, joints.count == 43, joints[0].name == "Haunches",
      joints[6].name == "Skull", joints[13].name == "LPetiole", joints[21].name == "LShoulder",
      joints[29].name == "RPetiole", joints[42].name == "RHindPad"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let side: Float = event.ally.species == species ? 1 : -1
    let (now, stage, replace) = perform(event, side, 0)
    let takes = [now] + [2.5, 5, 7.5].map { perform(event, side, $0).0 }
    return solve(joints, takes, -side, stage, replace)
  }
}
