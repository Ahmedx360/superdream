import simd

// Packed axes are +Z towards the opponent, +Y up. This export is already
// nose-down with its mouth open. The brow carries the entire horn and tusks.
enum RhyhornRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let right = V(1, 0, 0), up = V(0, 1, 0), forward = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Author the leading side towards the lens. Mirror the roll, yaw and
  // foot order together for the reverse shot.
  private struct Stance {
    var travel = V.zero, shift = V.zero
    var dive: Float = 0
    var croup = V.zero, chest = V.zero, head = V.zero
    var breath: Float = 0, rattle: Float = 0, ears: Float = 0, listen: Float = 0
    var blink: Float = 0, glare: Float = 0, jaw: Float = 0, lick: Float = 0
    var paw: Float = 0, scrape: Float = 0, farPaw: Float = 0
    var tuck: Float = 0, stride: Float = 0, lead: Float = 0, spread: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 483)
      let b = Float(tick % 162)
      let draw = pulse(b, 0, 54, 63, 146)
      let blow = pulse(b, 64, 78, 82, 120)
      let ear = pulse(t, 11, 19, 21, 47) - 0.63 * pulse(t, 25, 33, 34, 54)
      let watch = pulse(t, 24, 85, 107, 163) * quiet
      let test = pulse(t, 95, 114, 117, 142) * quiet
      let rock = pulse(t, 180, 219, 256, 293) * quiet
      let rake = pulse(t, 209, 231, 233, 247) * quiet
      let gravel = pulse(t, 243, 248, 250, 266) * quiet
      let toss = pulse(t, 249, 267, 270, 307) * quiet
      let snort = (pulse(t, 336, 346, 348, 365) + 0.71 * pulse(t, 361, 368, 370, 381)) * quiet
      let scan = pulse(t, 358, 409, 420, 475) * quiet
      breath = draw - 0.24 * blow + 0.37 * rock
      shift = V(0.026 * watch - 0.061 * rock, 0.017 * draw - 0.011, 0.018 * blow)
      shift += V(0.018, -0.043, 0.046) * gravel + V(0, 0.015, -0.028) * toss
      croup = V(-0.012 * draw, 0.032 * watch - 0.044 * scan, 0.044 * rock)
      chest = V(0.025 * rock - 0.025 * toss, -0.041 * rock, -0.031 * watch)
      head = V(-0.505 - 0.043 * draw + 0.056 * blow, 0.052, 0)
      head += V(-0.084, 0.225, -0.087) * watch + V(0.162, -0.066, 0.096) * test
      head += V(0.132, -0.105, -0.039) * rock + V(0.098, 0, 0.045) * gravel
      head += V(-0.185, 0.104, 0.071) * toss + V(0.085, -0.256, 0.043) * scan
      head.x += 0.103 * snort
      ears = 0.10 * draw - 0.24 * gravel + 0.23 * toss - 0.22 * snort
      listen = ear * 0.43 * quiet + 0.26 * watch - 0.21 * scan
      jaw = -0.084 + 0.023 * blow + 0.114 * toss + 0.14 * snort
      lick = pulse(t, 266, 276, 278, 293) * quiet
      blink = (pulse(t, 127, 131, 133, 140) + pulse(t, 345, 348, 351, 358)) * quiet
      glare = 0.29 * test + 0.44 * rock + 0.37 * snort
      rattle = 0.48 * gravel - 0.23 * toss + 0.14 * blow
      paw = rake
      scrape = rake * (1 - 1.85 * smooth(t, 222, 243))
    }

    // Four feet leave together only on a bound. The leading pair reach,
    // then collect under the shoulder while the rear pair finish the kick.
    mutating func bound(_ t: Float, _ a: Float, _ b: Float, _ weight: Float, _ height: Float) {
      let lift = arc(t, a, b) * weight
      let reach = lift * (1 - 2 * smooth(t, a, b))
      travel.y += height * lift
      tuck += lift
      stride += reach
      croup.x -= 0.059 * reach
      chest.x += 0.034 * lift
      head.x -= 0.092 * reach
      ears -= 0.19 * lift
    }

    // Paw the soil, lower the horn between the pauldrons, gather behind
    // it in two strides. Never cross the final gap on the announce clock.
    mutating func charge(_ b: BattleBeat, _ target: Int32) {
      let short = b.move == .headbutt || b.move == .rockSmash || b.move == .strength
      let t = b.missed ? b.age : b.performanceAge
      let h = b.impact
      let delay: Float
      switch b.move {
      case .rockSmash: delay = 8
      case .headbutt, .rollout: delay = 6
      case .strength: delay = 13
      case .facade: delay = 7
      default: delay = b.move == .tackle && b.side < 0 ? 0 : 4
      }
      let contact = b.missed ? 0 : smooth(b.contact ?? 0, 0, max(4, delay))
      let u = h - delay
      let live = (1 - contact) * (b.missed ? 1 - b.resolve : 1 - smooth(b.age, 219, 263))
      let a: Float = short ? 39 : 79
      let step = pulse(t, 4, a * 0.41, a * 0.49, a * 0.72) * live
      let set = smooth(t, 13, a) * live
      let load = pulse(t, a * 0.51, a - 6, a, a + 12) * live
      let land = pulse(t, a + 17, a + 22, a + 24, a + 35) * live
      let next = a + 34
      let plant = pulse(t, next + 17, next + 22, next + 24, next + 41) * live
      let advance = 0.17 * smooth(t, a, a + 21) + 0.25 * smooth(t, next, next + 21)
      // Change leads on the second bound. Pick one hoof up before
      // thrust and let the opposite diagonal hang through touchdown.
      let first = pulse(t, a - 8, a + 3, a + 13, a + 22) * live
      let second = pulse(t, next - 6, next + 4, next + 15, next + 25) * live
      lead = first - second
      let check = smooth(t, next + 14, next + 27) * live
      let hold = check * sin(0.14 * (b.age - next))
      paw += step
      scrape += step * (1.06 - 1.9 * smooth(t, a * 0.4, a * 0.7))
      shift += V(-0.046, -0.047, -0.082) * load + V(-0.042, 0.011, 0) * step
      shift.y -= 0.046 * land + 0.056 * plant + 0.014 * hold
      croup.z += 0.061 * lead - 0.028 * check
      chest.y += 0.054 * lead
      head.y -= 0.11 * lead
      croup += V(0.019, 0.058, 0.043) * load + V(0, -0.037, -0.039) * land
      head += V(0.25, -0.096, -0.135) * set + V(-0.151, 0.186, 0.091) * step
      head.x += 0.042 * hold - 0.074 * check
      glare += 0.53 * set
      rattle += 0.64 * land + 0.76 * plant - 0.32 * load
      ears -= 0.35 * set
      travel.z = advance * live
      bound(t, a, a + 21, live, 0.118)
      bound(t, next, next + 21, live, 0.154)
      if !b.missed { bound(b.age, 219, 263, 1 - contact, 0.106) }

      if b.missed {
        let veer = pulse(t, a, a + 21, 101, 140)
        bound(t, 96, 144, 1, 0.15)
        travel.x -= 0.39 * veer
        head += V(-0.28, 0.35, 0.16) * veer
        croup.z -= 0.082 * veer
        return
      }
      // Allow for the deep chest and the extra reach of the point.
      let reach: Float
      switch target {
      case 111, 321, 339, 366: reach = 0.35
      case 74, 280, 283, 288, 320: reach = 0.63
      default: reach = 0.72
      }
      travel.z *= min(1, reach / 0.68)
      let strike = contact * (1 - smooth(u, 4, 10))
      let jam = pulse(u, 0, 2, 3, 8)
      let scoop = pulse(u, 1, 7, 8, 16)
      let turn = pulse(u, 4, 11, 13, 21)
      let end = min(27, 34 - delay)
      let settle = pulse(u, end - 3, end, end + 1, 37 - delay)
      travel.z += reach * contact * (1 - smooth(u, 6, end))
      bound(b.contact ?? 0, 0, max(4, delay), 1, 0.095)
      bound(u, 6, end, 1, 0.19)
      shift += V(0, -0.025, 0.074) * strike + V(-0.03, -0.031, 0.017) * jam
      shift += V(0, -0.052, -0.042) * settle
      chest.x += 0.035 * strike - 0.05 * turn
      head += V(0.31, -0.05, 0.047) * strike
      if b.move == .rockSmash {
        let hammer = arc(h, 0, 8)
        head += V(-0.42, 0.19, 0.19) * hammer + V(-0.28, -0.21, -0.12) * scoop
        croup.z += 0.074 * hammer
        paw += 0.53 * hammer
        rattle += 0.21 * jam
      } else if b.move == .strength {
        // Set the horn low, lever the target sideways and shove it away.
        let lever = pulse(h, 0, 5, 6, 9) - pulse(h, 6, 9, 10, 13)
        head += V(-0.13 * abs(lever), 0.17 * lever, -0.19 * lever)
        croup.z += 0.095 * lever
        head.x -= 0.39 * scoop
      } else {
        head += V(-0.46, 0.153, 0.17) * scoop
      }
      head += V(0.124, -0.15, -0.071) * settle
      croup += V(-0.064, -0.062, 0.073) * turn
      ears += -0.39 * strike + 0.29 * turn
      jaw += 0.26 * scoop
      blink = max(blink, 0.89 * jam)
      glare += 0.57 * strike
      rattle += 0.89 * jam - 0.62 * turn + 0.65 * settle
    }

    // Stamp on the fissure cue. Magnitude alternates pads before the
    // two-foot drop. Rock Slide finishes with a separate downward chop.
    mutating func stamp(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge, h = b.impact
      let triple = b.move == .magnitude
      let slide = b.move == .rockSlide
      let hit: Float = slide ? 6 : triple ? 3 : 4
      let at: Float = slide ? 46 : triple ? 84 : 54
      let wait = live * (1 - smooth(h, 0, hit))
      let load = pulse(t, at - 44, at - 33, at - 29, at - 20) * wait
      let rear = pulse(t, at - 33, at - 17, at - 9, at) * wait
      let crush = pulse(t, at - 5, at + 1, at + 4, at + 18) * wait
      let set = smooth(t, at + 4, at + 35) * wait
      if triple {
        let one = arc(t, 9, 28) * wait, two = arc(t, 33, 55) * wait
        paw += one
        farPaw += two
        let step = one - two
        let stomp = (pulse(t, 25, 28, 30, 38) + pulse(t, 51, 55, 57, 65)) * wait
        shift.x -= 0.056 * step
        croup.z += 0.067 * step
        shift.y -= 0.045 * stomp
        head += V(0.16 * stomp, -0.12 * step, 0.09 * step)
        rattle += 0.61 * stomp
      }
      let punch = pulse(h, 0, hit, hit + 1, hit + 9)
      let echo = triple ? pulse(h, 7, 11, 12, 20) : 0
      let drop = max(crush, punch) + 0.62 * echo
      bound(t, at - (triple ? 18 : slide ? 21 : 30), at, wait, slide ? 0.21 : 0.32)
      paw += 0.65 * rear
      farPaw += 0.79 * rear
      let after = pulse(h, hit + 3, hit + 12, hit + 14, hit + 24)
      croup.x += 0.034 * load - 0.095 * rear + 0.041 * drop
      shift += V(-0.04, -0.044, -0.048) * load + V(0, -0.064, 0.04) * drop
      chest += V(-0.05, 0.08, -0.051) * rear
      head += V(-0.19, 0.15, 0.03) * rear + V(0.19, -0.13, -0.091) * drop
      head.x -= (slide ? 0.21 : 0.1) * set + 0.123 * after
      ears += 0.23 * rear - 0.38 * drop
      rattle += 0.89 * drop - 0.4 * after
      glare += 0.48 * set
      blink = max(blink, 0.92 * drop)
      jaw += 0.3 * rear + 0.26 * after
    }

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge
      let wait = live * (1 - smooth(b.impact, 0, 13))
      let force = b.force * wait
      switch b.move {
      case .earthquake, .magnitude, .rockSlide:
        stamp(b, live)
      case .rockTomb, .rockThrow:
        // Dig the horn under a slab, twist up through one shoulder and
        // catapult it. The muzzle comes down only after the mass clears.
        let tomb = b.move == .rockTomb
        let at: Float = tomb ? 106 : 70
        let heave = pulse(t, at, at + 26, at + 34, at + 63) * wait
        let dig = pulse(t, at - 47, at - 8, at, at + 19) * wait
        let check = pulse(t, at + 36, at + 61, at + 65, at + 90) * wait
        let shove = pulse(b.impact, 0, 5, 7, 21)
        shift += V(-0.038, -0.047, -0.043) * dig + V(0.04, 0.013, 0.049) * heave
        croup += V(0.022, -0.06, 0.055) * dig + V(-0.09, 0.063, -0.063) * heave
        head += V(0.225, -0.16, 0.16) * dig + V(-0.29, 0.19, -0.14) * heave
        head.x += 0.16 * check + 0.11 * shove
        jaw += 0.29 * heave
        paw += heave
        farPaw += 0.52 * heave
        glare += 0.44 * force
        rattle += check - 0.42 * heave
      case .sandstorm, .sandAttack, .mudSlap:
        let wind = pulse(t, 4, 30, 33, 54) * wait
        let sweep = pulse(t, 31, 60, 62, 94) * wait
        let face = pulse(t, 66, 89, 140, 177) * wait
        let push = face * sin((t - 82) * .pi / 19)
        let twist = wind - sweep
        shift += V(-0.042 * twist, -0.046 * wind, 0.058 * sweep)
        croup += V(-0.013 * wind, 0.065 * twist, 0.048 * twist)
        head += V(0.191 * wind - 0.108 * sweep, 0.41 * twist, -0.129 * twist)
        head.x += 0.12 * face + 0.035 * push
        paw += 0.82 * wind
        farPaw += 0.81 * sweep
        ears -= 0.29 * face
        rattle += 0.66 * sweep + 0.27 * push
        glare += 0.6 * face
      case .leer, .harden, .defenseCurl, .block, .focusEnergy:
        let leer = b.move == .leer
        shift += V(0.028, -0.05, leer ? 0.092 : -0.038) * force
        chest.z -= 0.065 * force
        head += V(0.13, 0.115, -0.17) * force
        breath += force
        glare += (leer ? 0.39 : 0.79) * force
        ears -= 0.39 * force
      default:
        // The first bellow is deep, the answering bark shorter and higher.
        let inhale = pulse(t, 15, 59, 64, 78) * wait
        let bark = pulse(t, 68, 78, 82, 95) + 0.83 * pulse(t, 90, 98, 104, 128)
        let voice = max(bark * wait, 0.49 * force)
        shift += V(0, -0.044, -0.064) * inhale + V(0.02, 0.008, 0.078) * voice
        croup.x -= 0.053 * voice
        head += V(0.138, -0.116, 0.03) * inhale + V(-0.24, 0.138, -0.064) * voice
        breath += inhale
        rattle -= 0.51 * voice
        jaw += 0.41 * voice
        lick += voice
        ears += 0.29 * inhale - 0.33 * voice
        glare += 0.46 * voice
      }
    }

    // Fix the hind feet through the two rakes. Tip about the belly only
    // after launch so the horn breaks the surface before the hindquarters.
    mutating func burrow(_ b: BattleBeat, _ stage: V) {
      let t = b.performanceAge, h = b.impact
      let wait = 1 - smooth(h, 0, 4)
      let first = arc(t, 2, 21) * wait
      let second = arc(t, 16, 32) * wait
      let dig = pulse(t, 25, 41, 48, 58) * wait
      let rise = pulse(h, 4, 9, 11, 23)
      let land = pulse(h, 28, 31, 32, 37)
      let settle = pulse(t, 247, 253, 254, 262) * wait
      paw += first
      farPaw += second
      scrape += first * (1 - 2 * smooth(t, 9, 20))
      shift += V(-0.045 * (first - second), -0.031 * (first + second), 0)
      shift.y -= 0.055 * (land + settle)
      head += V(0.18 * (first + second) + 0.33 * dig - 0.26 * rise, 0.13 * (first - second), 0)
      head.x += 0.13 * (land + settle)
      tuck += 0.81 * dig + 0.6 * rise + 0.59 * arc(h, 9, 31)
      jaw += 0.28 * rise
      dive = 1.26 * dig - 0.27 * rise
      rattle += 0.5 * (land + settle) - 0.42 * rise
      // Keep BattleBeat's tunnel, emergence and scale, stripping the
      // support offsets it adds for a pitched, unskinned actor.
      travel = stage
      let left = pulse(t, 2, 13, 15, 22)
      let right = pulse(t, 16, 24, 25, 32)
      travel.x -= b.side * 0.072 * (left - right) * wait
      travel.z -= (0.12 * right - 0.083 * left) * wait
      travel.z -= 1.05 * smooth(h, 0, 4) * (1 - smooth(h, 12, 31))
      let support = 0.29 * (0.18 * left + 0.24 * right) + 0.21 * abs(0.094 * (left - right))
      travel.y -= support * wait + 0.04 * settle + 0.046 * land
    }

    // Impact starts on the visible strike. The head and armour lag behind
    // the blow. A faint stays at the first landing with the forelegs folded.
    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let dodge = pulse(b.age, 49, 85, 96, 138)
        bound(b.age, 48, 85, 1, 0.154)
        bound(b.age, 96, 138, 1, 0.121)
        travel.x = 0.48 * dodge
        head += V(0.18, -0.33, 0.12) * dodge
        croup.z += 0.09 * dodge
        return
      }
      let h = b.impact
      let delay: Float
      var taps: Float = 0
      switch b.move {
      case .rockSlide, .headbutt, .rollout, .spark: delay = 6
      case .rockSmash, .bide: delay = 8
      case .cut, .scratch:
        let cut = b.move == .cut
        let reach = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - reach * (1 - smooth(b.age, 217, 262)))
      case .bite: delay = 4
      case .waterGun: delay = 2
      case .mudSlap: delay = 3
      case .poisonSting, .lowKick: delay = 7
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { taps = pulse(h, 6, 8, 9, 12) - pulse(h, 12, 14, 16, 20) }
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { taps = pulse(h, 7, 10, 12, 18) }
      case .ember:
        delay = 10
        taps = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
      case .earthquake, .thunderShock: delay = 4
      case .magnitude: delay = 3
      case .facade, .dig: delay = 7
      case .strength: delay = 13
      default: delay = 0
      }
      let u = h - delay
      head += V(0.089 * abs(taps), -0.22 * taps, 0.11 * taps)
      rattle += 0.56 * taps
      blink = max(blink, abs(taps))
      shift.y -= 0.034 * abs(taps)
      let ready = smooth(b.performanceAge, 26, 107) * live * (1 - smooth(u, 0, 5))
      let top = b.move == .rockTomb || b.move == .rockSlide
      let brace = b.status ? 0 : ready
      let pressure = b.pressure * live * (1 - smooth(h, 1, 13))
      let shake = pressure * sin(b.age * 0.44)
      shift += V(-0.021, -0.04, -0.023) * brace + V(-0.032, -0.025, -0.071) * pressure
      head += V(top ? -0.17 : 0.142, -0.07, -0.083) * brace
      head += V(-0.12 * pressure, 0.065 * shake, 0.13 * pressure)
      chest.x += 0.023 * brace
      ears -= 0.33 * brace + 0.2 * pressure
      glare += 0.45 * brace
      blink = max(blink, 0.79 * pressure)
      rattle += 0.21 * shake
      if b.status { return }

      let late = b.knockout ? 1 : 1 - smooth(h, 31, 37)
      let hit = pulse(u, 0, 3, 4, 10) * late
      let whip = pulse(u, 2, 7, 8, 16) * late
      let catchFoot = pulse(u, 11, 15, 16, 22) * late
      let home = b.knockout ? 0 : pulse(h, 29, 32, 33, 37)
      let touchdown = b.knockout ? delay + 15 : min(28, delay + 15)
      let returnAt = max(18, touchdown)
      let slide = smooth(h, delay + 2, touchdown)
      let back = b.knockout ? 0 : smooth(h, returnAt, 33)
      let tossed = arc(h, delay + 2, touchdown) * late
      let recover = b.knockout ? 0 : arc(h, returnAt, 33)
      travel.z = (top ? -0.213 : delay > 15 ? -0.232 : -0.417) * slide * (1 - back) * late
      travel.x = 0.107 * slide * (1 - back) * late
      travel.y = (top ? 0.084 : 0.193) * tossed + 0.11 * recover
      tuck += 0.62 * tossed + 0.57 * recover
      stride -= 0.74 * tossed
      shift += V(0.03, -0.043, -0.067) * hit + V(0, -0.06, 0.029) * catchFoot
      shift.y -= 0.046 * home
      croup += V(-0.068, 0.058, 0.091) * whip + V(0.033, -0.026, -0.041) * catchFoot
      chest += V(top ? 0.065 : -0.043, 0.031, 0.042) * hit
      head += V(top ? 0.175 : -0.214, 0.193, 0.207) * whip
      head += V(0.17, -0.13, -0.093) * catchFoot
      jaw += 0.31 * whip
      ears += -0.46 * hit + 0.28 * catchFoot
      rattle += 0.83 * hit - 0.75 * whip + 0.66 * catchFoot + 0.45 * home
      blink = max(blink, pulse(u, 0, 2, 10, 20) * late)
      if b.knockout {
        spread = smooth(u, 4, 15)
        let fold = smooth(u, 9, 23)
        let slump = smooth(u, 13, 29)
        shift += (V(0.053, -0.135, -0.048) - shift) * fold
        croup += (V(0.033, 0, -0.042) - croup) * fold
        chest += (V(0.011, -0.032, -0.021) - chest) * fold
        head += (V(-0.268, 0.27, -0.22) - head) * slump
        jaw += (-0.029 - jaw) * slump
        blink = max(blink, smooth(u, 0, 3))
        ears -= 0.46 * slump
        rattle -= 0.39 * pulse(u, 18, 23, 24, 31)
        breath *= 1 - slump
      }
    }

    // A horn salute, forepads held unevenly, then a satisfied double nod.
    mutating func salute(_ t: Float, _ strength: Float, jump: Bool) {
      let load = pulse(t, 0, 10, 12, 21) * strength
      let rear = pulse(t, 10, 23, 31, 40) * strength
      let stomp = pulse(t, 36, 40, 42, 51) * strength
      let answer = pulse(t, 42, 53, 54, 65) * strength
      let nod = pulse(t, 55, 62, 63, 76) * strength
      shift.y += -0.059 * load - 0.061 * stomp
      shift.z -= 0.074 * rear
      croup.x -= 0.138 * rear
      head += V(0.14, -0.068, -0.086) * load + V(-0.261, 0.26, 0.108) * rear
      head += V(0.194, -0.142, -0.091) * stomp + V(-0.182, 0.18, 0.042) * answer
      head.x += 0.126 * nod
      jaw += 0.38 * rear + 0.17 * answer
      ears += 0.21 * rear - 0.34 * stomp
      rattle += 0.79 * stomp - 0.47 * answer + 0.31 * nod
      blink = max(blink, 0.94 * stomp, 0.85 * nod)
      paw += 1.19 * rear
      farPaw += 0.73 * rear
      if jump { tuck += 0.66 * sin(.pi * smooth(t, 13, 39)) * strength }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 38, joints[0].name == "Croup", joints[3].name == "Brow",
      joints[19].name == "LForePad", joints[37].name == "RHindPad"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let entering = event.inBattle && shot == nil && cheer == 0
      && (hero ? event.sending : (event.foeThrow ?? 0) >= 32)
    let enter = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
    let settle: Float = hero ? 7 : 16
    var pose = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 57, 79)
    var live: Float = 1
    if let b = shot {
      b.apply(&pose, actor: side)
      let rock = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : rock ? 382 : b.move == .absorb ? 426 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 36, end - 1)
      if b.side == side || !b.targetsSelf {
        let release = b.knockout ? (b.side == side ? smooth(b.impact, 68, 89) : 0)
          : smooth(b.impact, 26, 37)
        busy = max(busy, max(smooth(b.age, 0, 20) * live, smooth(b.impact, 0, 4)) * (1 - release))
      }
    } else if entering {
      busy = 1 - smooth(enter, 1, settle)
    }
    var p = Stance(event.tick, 1 - busy)
    let axis = SIMD2<Float>(0.8, -0.6) * side
    let stage = V(dot(pose.position, SIMD2(axis.y, -axis.x)), pose.lift, dot(pose.position, axis))
    if let b = shot {
      if b.side != side {
        p.defend(b, live)
        if b.knockout {
          // Once the body has fallen, leave the dissolve to the stage.
          p.travel.y += stage.y * smooth(b.impact, 32, 43)
        }
      } else {
        if b.ranged {
          p.cast(b, live)
        } else if b.move == .dig && !b.missed {
          p.burrow(b, stage)
        } else {
          p.charge(b, hero ? event.foe.species : event.ally.species)
        }
        if b.knockout {
          p.salute((b.impact - 34) * 1.41, 1 - smooth(cheer, 0, 9), jump: false)
        }
      }
    } else if entering {
      let land = pulse(enter, -4, 0, 1, settle)
      p.tuck += 1 - smooth(enter, -14, 0)
      p.shift.y -= 0.057 * land
      p.head.x += 0.181 * land
      p.rattle += 0.84 * land
      p.ears -= 0.39 * land
    }
    if !hero && event.finish?.won == false {
      let hold = shot.map { smooth($0.impact, 65, 89) } ?? 1
      p.head += V(-0.171, 0.143, -0.094) * hold
      p.ears += 0.18 * hold
    }
    if cheer > 0 {
      p.salute(cheer, 1, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      pose.tilt += 0.12 * (dip - spring)
      // Spend the trainer turn in the air. MoveFinish supplies the lift.
      pose.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }

    // Metal applies root pitch, yaw and travel after skinning. Replace the
    // generic stride with this much longer animal's own contact trajectory.
    let level = Q(angle: -pose.tilt, axis: right) * Q(angle: -pose.yaw, axis: up)
    let offset = level.act((p.travel - stage) / max(0.25, pose.scale))
    let pivot = V(0, 0.64, -0.17)
    let world = transform(level * Q(angle: p.dive, axis: right), pivot, offset + level.act(pivot))
    return solve(joints, p, -side).map { world * $0 }
  }

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func transform(_ q: Q, _ pivot: V, _ target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ v: V) -> V {
    let p = m * SIMD4(v, 1)
    return V(p.x, p.y, p.z)
  }

  private static func solve(_ j: [RescueJoint], _ p: Stance, _ near: Float) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func joint(_ i: Int, _ a: V, _ delta: V = .zero) {
      let pivot = j[i].pivot
      let local = transform(turn(a), pivot, pivot + delta)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    joint(0, p.croup * mirror, p.shift * V(near, 1, 1))
    joint(1, p.chest * mirror)
    let head = p.head * mirror
    joint(2, head * V(0.37, 0.38, 0.32), V(0, 0.011, 0.049 - 0.062 * head.x))
    joint(3, head * V(0.63, 0.62, 0.68), forward * (0.049 * smooth(-head.x, 0.38, 0.9)))
    joint(4, V(p.jaw, 0, 0))
    joint(5, V(-0.08 * p.lick, 0, 0), V(0, 0.009, 0.018) * p.lick)
    joint(6, V(0.035 * p.rattle, 0, -near * 0.022 * p.rattle), up * (0.009 * p.breath))
    joint(7, .zero, -up * (0.012 * p.breath))

    for base in [8, 23] {
      let s: Float = base == 8 ? 1 : -1
      let lead = near == s
      let flick = p.ears + (lead ? p.listen : -0.68 * p.listen)
      joint(base, V(-0.41 * flick, s * 0.29 * flick, -s * 0.52 * flick))
      // Collapse the two edges of each eye to the same tilted crease.
      for i in [base + 1, base + 3] {
        let gap = j[i + 1].pivot - j[i].pivot
        let close = min(1, max(p.blink, p.glare * (lead ? 1 : 0.84)))
        joint(i, .zero, gap * (0.59 * close))
        joint(i + 1, .zero, gap * (-0.41 * close))
      }
      let paw = lead ? p.paw : p.farPaw
      let flare = 0.013 * p.breath + 0.017 * p.rattle
      let catchUp = 0.064 * p.rattle - 0.053 * paw
      joint(base + 5, V(catchUp, 0, -s * flare), V(s * flare, 0.006 * p.breath, 0))
      joint(base + 6, V(0.72 * catchUp, 0, -s * 0.062 * paw),
            V(s * flare, 0.037 * paw - 0.012 * p.rattle, -0.018 * paw))
      joint(base + 7, V(-0.67 * catchUp, -s * flare, 0), V(s * flare, 0.008 * p.breath, 0))
      joint(base + 8, V(-0.51 * catchUp, 0, s * flare), V(s * flare, 0.013 * p.rattle, 0))

      for i in [base + 9, base + 12] {
        let front = i == base + 9
        let upper = j[i].pivot, hinge = j[i + 1].pivot, sole = j[i + 2].pivot
        let socket = point(m[j[i].parent], upper)
        let step = front ? paw : 0
        let tuck = p.tuck * ((lead == front) ? 1 : 0.69)
        let diagonal = p.lead * (lead == front ? 1 : -1)
        let pickup = max(0, diagonal)
        // Don't draw the sole through the carpus when an early HP
        // write catches a leg that was already off the ground.
        let want = 0.131 * step + 0.073 * tuck + 0.054 * pickup
        let lift = min(want, max(0, socket.y - (front ? 0.25 : 0.24)))
        let sweep = front && lead ? 0.136 * p.scrape : 0
        let kick = (front ? 1 : -1) * (0.133 * p.stride - 0.029 * tuck + 0.092 * pickup)
        let splay = p.spread * (front ? 0.098 : 0.061)
        let pad = sole + V(s * (0.026 * step + splay), lift, sweep + kick + (front ? splay : -splay))
        let toe = (front ? 1 : -1) * (0.22 * step + 0.14 * tuck - 0.16 * pickup) - 0.54 * sweep
        let pitch = min(lift * 2.3, max(-lift * 2.3, toe))
        let foot = turn(V(pitch, s * (0.12 * step + 0.19 * p.spread), 0))
        m[i + 2] = transform(foot, sole, pad)

        // The broad pads are rigid through the nail sockets. Shorten the
        // sleeves between their targets and the moving shoulder / hip ring,
        // folding the carpus behind the forefoot and hock outside the hip.
        let ratio = (hinge.y - sole.y) / (upper.y - sole.y)
        let span = socket - pad
        let bend = max(0, upper.y - span.y)
        let mid = hinge + (socket - upper) * ratio + (pad - sole) * (1 - ratio)
          + V(s * 0.12, 0, front ? -0.31 : -0.28) * bend
        let arm = Q(from: normalize(hinge - upper), to: normalize(mid - socket))
        let lower = Q(from: normalize(sole - hinge), to: normalize(pad - mid))
        m[i] = transform(simd_slerp(turn(.zero), arm, 0.54), upper, socket)
        m[i + 1] = transform(simd_slerp(foot, lower, 0.27), hinge, mid)
      }
    }
    return m
  }
}
