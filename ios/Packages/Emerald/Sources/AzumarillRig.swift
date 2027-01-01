import simd

// skin184 is in the dex +Z frame. The bib runs straight into the cheeks
// and there are no separate legs. Let the upper pear roll over the pads.
enum AzumarillRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: bank, axis: z)
  }

  private static func place(_ basis: M, _ pivot: V, _ to: V) -> M {
    var m = basis
    m.columns.3 = SIMD4(to, 1) - basis * SIMD4(pivot, 0)
    return m
  }

  private static func at(_ m: M, _ p: V) -> V {
    (m * SIMD4(p, 1))[SIMD3(0, 1, 2)]
  }

  private static func hinge(_ p: V, _ q: Q) -> M {
    place(M(q), p, p)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Paired channels are near/far in camera order. Positive rake throws
  // the cups forward. Curl acts later and mostly above the widest row.
  private struct Motion {
    var mark = V.zero
    var footing = V.zero
    var face = V.zero
    var squash: Float = 0
    var fill: Float = 0
    var nose: Float = 0
    var rake = V2.zero
    var curl = V2.zero
    var fan = V2.zero
    var listen = V2.zero
    var raise = V2.zero
    var reach = V2.zero
    var flick = V2.zero
    var heel = V2.zero
    var kick = V2.zero
    var tuck: Float = 0
    var whip: BattleBeat.TailWhip?
    var sweep: Float = 0
    var buoy: Float = 0
    var spring: Float = 0
    var wake: Float = 0
    var life: Float = 1

    init(_ tick: Int, quiet: Float) {
      let t = Float(tick % 516)
      let breath = sin(t * (8 * .pi / 516))
      let soft = sin((t - 17) * (8 * .pi / 516))
      let shift = sin(t * (4 * .pi / 516))
      // One ear sights the sound before the eyes follow. The other
      // sweeps for it twice. A tiny nose doublet, then resume the guard.
      let perk = beat(t, 46, 56, 72, 94) * quiet
      let seek = beat(t, 61, 92, 132, 181) * quiet
      let answer = beat(t, 91, 108, 116, 128) + beat(t, 122, 136, 139, 165)
      let sniff = beat(t, 92, 97, 98, 104) + beat(t, 104, 110, 110, 118)
      let check = beat(t, 291, 321, 343, 378) * quiet
      let swat = beat(t, 328, 344, 346, 365) * quiet
      let snap = beat(t, 352, 366, 368, 391) * quiet
      squash = 0.024 * breath + 0.058 * check - 0.029 * perk
      face = V(0.029 * soft, 0.067 * shift, -0.051 * shift)
      face += V(-0.093, 0.25, -0.17) * seek + V(0.16, -0.22, 0.13) * check
      nose = sniff * quiet
      face.x -= 0.046 * nose
      rake = V2(-0.21, -0.09) + V2(0.079, 0.054) * soft
      rake += V2(0.35, -0.09) * perk + V2(0.15, 0.37) * seek
      rake += V2(-0.52, 0.21) * check
      curl = V2(0.43, 0.18) - V2(0.13, 0.09) * breath
      curl += V2(-0.55, 0.35) * perk + V2(0, 0.48) * (answer * quiet)
      curl += V2(0.68, -0.13) * snap
      fan = V2(0.19, 0.11) + V2(0.057, -0.044) * shift
      fan += V2(-0.19, 0.17) * seek + V2(0.26, -0.11) * check
      listen = V2(0.16, 0.08) + V2(0.71, -0.29) * seek + V2(-0.24, 0.57) * check
      raise = V2(-0.57, -0.69) + V2(-0.087, 0.082) * shift
      raise += V2(0.29, -0.07) * seek + V2(-0.18, 0.74) * swat
      reach = V2(0.26, 0.18) + V2(0.05, 0.08) * soft
      flick = V2(-0.12, -0.18) + V2(0.12, 0.43) * swat
      heel = V2(0.11 * perk, 0.15 * swat)
      sweep = 0.33 + 0.24 * shift - 0.43 * seek + 0.74 * swat
      buoy = 0.51 + 0.092 * soft + 0.25 * perk + 0.37 * check
      spring = 0.068 * breath - 0.17 * snap
      wake = 0.24 * seek - 0.4 * swat + 0.27 * snap
    }

    mutating func arrive(_ t: Float, _ end: Float) {
      let open = beat(t, 0, 9, end - 6, end + 2)
      let down = beat(t, end - 5, end + 1, end + 2, end + 7)
      let lag = beat(t, end - 1, end + 3, end + 3, end + 7)
      tuck = open
      kick = V2(0.46, -0.31) * open
      squash += 0.21 * down - 0.05 * open
      face += V(-0.21, 0.29, 0.16) * open + V(0.14, 0, 0) * down
      raise += V2(1.21, 0.93) * open
      rake += V2(-0.57, -0.71) * open + V2(0.55, 0.47) * down
      curl += V2(0.63, 0.87) * lag
      buoy += 0.28 * down
      wake -= 0.34 * lag
    }

    // Spring off the broad pads, lead with the white bib, then let the
    // ears and the float overtake it on the stop. Foe Tackle has two
    // running bounds. Its contact clock starts five ticks before impact.
    mutating func charge(_ b: BattleBeat, _ stage: Pose, _ travel: V, _ live: Float) {
      let t = b.performanceAge, h = b.impact
      let running = b.move == .tackle && b.side < 0
      let hammer = b.move == .rockSmash || b.move == .focusPunch || b.move == .pound
      let ram = b.move == .headbutt
      let delay: Float = b.move == .rockSmash || b.move == .flail ? 8 : ram ? 6 : 4
      let strike = smooth(b.contact ?? 0, 0, running ? 5 : delay)
      let hold = live * (1 - strike)
      let load = beat(t, 5, 36, 64, 104) * hold
      let ready = smooth(t, 58, 121) * hold
      let drive = strike * (1 - smooth(h, 6, 18))
      let check = beat(h, delay, delay + 3, delay + 4, delay + 10)
      let back = arc(h, 10, 28)
      let land = beat(h, 25, 30, 31, 37)
      let bound = running ? b.gallop * live : 0
      let stride = bound * sin(0.5 * b.gait)
      var air = min(1, 5.6 * stage.lift)
      if b.move == .tackle {
        let spring = running ? (1 - cos(b.gait)) * 0.5 * bound : arc(t, 104, 179) * hold
        squash += 0.097 * (bound - spring) - 0.056 * spring
        mark.y += (running ? 0.082 : 0.041) * spring
        if running { mark.y += 0.079 * arc(b.contact ?? 0, 0, 7) }
        // The ally has no pre-impact display ticks. Close most of the
        // gap in the leap. The foe gets the full five-tick final bound.
        let approach = running ? 1.29 * smooth(t, 88, 197) : 1.84 * smooth(t, 104, 176)
        mark.z = (approach * hold + 1.84 * strike) * (1 - b.finish) - travel.z
        if !b.missed { mark.y += 0.17 * arc(b.age, 231, 263) * (1 - strike) }
        kick += V2(0.59, -0.55) * stride
        rake += V2(-0.31, -0.18) * spring
        raise += V2(-0.4, 0.42) * stride
      } else if ram && !b.missed {
        let meet = strike * (1 - smooth(h, 9, 23))
        let flight = arc(h, 0, 8) + arc(h, 9, 23)
        mark.y = 0.19 * flight - stage.lift
        mark.z = 1.77 * meet - travel.z
        air = flight
      } else if b.move == .rockSmash && !b.missed {
        // BattleInk's hammer is sized for a long arm. Carry the short
        // paddle into the stone on the vault and follow it into the turf.
        let vault = arc(h, 0, 8)
        let advance = smooth(h, 2, 8) * (1 - smooth(h, 12, 31))
        let hop = 0.14 * arc(t, 24, 62) * hold + 0.35 * vault + 0.23 * arc(h, 12, 31)
        mark = V(-b.side * (0.26 * advance + 0.11 * vault), hop - stage.lift, 0.50 * advance)
        mark.z -= travel.z * (1 - smooth(t, 24, 41)) * hold
        air = min(1, 6 * hop)
      } else if b.move == .pound {
        mark.z = (1.12 * b.takeoff * hold + 1.62 * strike) * (1 - b.finish) - travel.z
      }
      squash += 0.154 * load + 0.076 * ready + 0.13 * check + 0.17 * land
      squash -= 0.051 * air
      face += V(0.18, 0.34, -0.18) * load + V(-0.09, 0.14, 0.12) * ready
      face += V(ram ? 0.65 : -0.19, hammer ? -0.34 : -0.09, 0.12) * drive
      face += V(0.18, 0.12, -0.15) * check
      face += V(-0.15, 0.24, 0) * back + V(0.14, 0, 0) * land
      rake += V2(0.39, 0.28) * load - V2(0.71, 0.83) * (ready + drive)
      rake += V2(0.87, 0.58) * check + V2(0.46, 0.27) * land
      curl += V2(-0.49, -0.38) * ready + V2(0.66, 0.9) * beat(h, 7, 13, 15, 22)
      fan += V2(0.13, 0.28) * drive
      raise += V2(0.13, 0.68) * load + V2(0.25, 0.64) * ready
      reach += V2(-0.61, 0.31) * ready
      if hammer {
        let wind = smooth(t, 19, 61) * hold
        raise += V2(1.07, 0.17) * (wind + drive) - V2(0.67, 0.31) * check
        reach += V2(0.46, 0) * wind + V2(0.76, -0.47) * drive
        face.y += 0.33 * wind + 0.25 * drive
        flick.x += 0.51 * ready - 0.42 * check
        face.x += 0.39 * drive
      } else {
        raise += V2(0.84, 0.33) * drive
        reach -= V2(0.91, 0.88) * drive
      }
      raise += V2(0.71, 1.1) * back
      tuck += air
      kick += V2(0.54, 0.32) * (air * (ready + drive)) - V2(0.55, 0.23) * back
      sweep += -0.86 * load + 0.35 * ready + 0.74 * check - 0.46 * back
      buoy += 0.38 * load - 0.19 * ready + 0.49 * check + 0.26 * land
      spring += 0.21 * ready - 0.24 * check
      wake += 0.44 * back - 0.29 * land
    }

    mutating func wrap(_ b: BattleBeat, _ live: Float) {
      let roll = b.move == .rollout
      let h = b.impact
      let wind = beat(b.age, 3, 19, 23, 43) * live * (1 - smooth(h, 0, 4))
      let tumble = max(smooth(b.age, 18, 43) * live, smooth(h, 0, 3)) * (1 - smooth(h, 17, 28))
      let shell = roll ? tumble * (b.missed ? 1 - smooth(b.age, 79, 90) : 1) : b.force * live
      let open = roll ? beat(h, 20, 26, 27, 35) : beat(b.age, 169, 201, 207, 233)
      squash += 0.15 * wind + 0.24 * shell + 0.12 * open
      face.x += 0.49 * shell - 0.24 * open
      rake += V2(1.17, 1.03) * shell - V2(0.56, 0.42) * open
      curl += V2(0.65, 0.92) * shell
      fan += V2(0.21, 0.26) * shell
      reach += V2(0.92, 0.89) * shell
      raise += V2(0.96, 0.81) * shell + V2(0.72, 0.62) * open
      flick += V2(0.57, 0.52) * shell
      tuck += shell
      kick -= V2(0.36, 0.38) * shell
      buoy += 0.56 * shell
      sweep -= 0.95 * shell
      spring -= 0.36 * shell
      wake -= 0.4 * open
    }

    // The stream comes from a shared rescue socket. Put the centre of
    // the painted O on it by rotating around the chest, then advancing
    // the hips. Take up the distance in a hop and skid back under load.
    mutating func jet(_ b: BattleBeat, _ p: Pose, _ travel: V, _ live: Float, _ pivot: V) {
      let pump = b.move == .hydroPump
      let t = b.age, h = b.impact
      let hold = live * (1 - smooth(h, 7, 23))
      let intake = beat(t, 4, 37, 46, 63) * hold
      let blow = smooth(t, 47, 62) * hold
      let jolt = beat(t, 55, 64, 66, 87) * hold
      let surge = blow * (pump ? cos((t + max(0, h) - 60) * 0.46) : sin((t + max(0, h) - 63) * 0.31))
      let aimed = smooth(t, 5, 24) * hold
      let step = arc(t, 5, 24) * hold
      let back = arc(h, 12, 31)
      let settle = beat(h, 28, 31, 32, 37)
      let pumpStep = pump ? arc(t, 22, 39) : 0
      let stepUp = (0.059 * pumpStep + 0.062 * arc(t, 47, pump ? 57 : 63)) * hold
      let hop = 0.074 * step + 0.11 * back + stepUp
        + 0.078 * arc(t, 231, 263) * (1 - smooth(h, 1, 7))
      fill += 0.094 * intake + 0.047 * blow + 0.028 * surge
      squash += 0.061 * intake + 0.156 * blow + 0.066 * jolt + 0.117 * settle
      squash += 0.022 * surge - 0.071 * back
      rake += V2(0.28, 0.36) * intake - V2(0.96, 0.83) * blow
      curl += V2(0.65, 0.53) * intake - V2(0.62, 0.44) * jolt
      curl += V2(0.21, 0.18) * surge + V2(0.47, 0.68) * settle
      fan += V2(0.23, 0.32) * blow
      raise += V2(0.98, 0.84) * intake + V2(0.49, 0.23) * blow
      reach += V2(0.78, 0.69) * intake - V2(0.72, 0.69) * blow
      flick += V2(0.26, 0.34) * (surge + back)
      tuck += step + back
      kick += V2(-0.46, 0.17) * step + V2(0.31, -0.49) * back
      sweep += 0.55 * intake - 0.26 * blow
      buoy += 0.38 * intake - 0.24 * blow
      spring += 0.22 * jolt + 0.09 * surge
      wake += 0.38 * back
      guard !b.missed else { return }

      let socket = V(0, 0.448 * (1 - p.action.x), 0.617 * (1 + 0.31 * p.action.x))
      let lip = turn(p.tilt, p.yaw, p.action.z).act(socket)
      let d = V(0, 650, 562) / 768 - pivot
      let dy = (lip.y + p.lift - hop) / (1 - squash) - (pivot.y - 126.0 / 768)
      let pitch = atan2f(d.y, d.z) - asinf(min(1, max(-1, dy / length(d))))
      face += (V(pitch, 0, 0) - face) * aimed
      let depth = turn(pitch, 0, 0).act(d).z * (1 + 0.42 * squash + fill)
      mark = V(lip.x, 0, lip.z - depth - (pump ? 0.047 : 0.009)) * aimed
      mark.y = hop - travel.y
      // A fixed print during each intake and after the recoil skid.
      // Let the body shift above it as the cheeks change volume.
      let plant = pump ? V(-0.19, 0, 0.15) : V(0.082, 0, 0.095)
      let set = pump ? V(0.057, 0, 0.034) : plant
      let brace = pump ? V(0.01, 0, 0.18) : V(0.014, 0, 0.278)
      let end = pump ? V(0.044, 0, -0.116) : V(0, 0, 0.056)
      let press = smooth(t, 47, pump ? 57 : 63)
      let skid = smooth(t, pump ? 57 : 63, pump ? 80 : 82)
      var sole = plant * smooth(t, 5, 22) + (set - plant) * smooth(t, 22, 39)
      sole += (brace - set) * press + (end - brace) * skid
      if pump { sole.x *= -b.side }
      let planted = sole * (live * (1 - smooth(h, 9, 31))) - travel - mark
      // A very early HP edge can reverse the shared skid mid-step.
      // Keep the top of each pad embedded even on that shortened hop.
      let shift = V(planted.x, 0, planted.z) * (1 - back)
      footing = shift / max(1, length(shift) / 0.081)
    }

    // Three rings leave at 52/57/62. Scoop them up between the paddles
    // and beat the water outwards with a widening left, right, both.
    mutating func pulse(_ b: BattleBeat, _ live: Float, _ travel: V) {
      let t = b.age, h = b.impact
      let wait = live * (1 - smooth(h, 0, 11))
      let scoop = beat(t, 4, 33, 40, 55) * wait
      let one = beat(t, 45, 52, 52, 58) * wait
      let two = beat(t, 50, 57, 57, 63) * wait
      let all = beat(t, 56, 62, 65, 85) * wait
      let hold = smooth(t, 60, 81) * wait
      let final = beat(h, 0, 5, 8, 17)
      let recoil = beat(h, 10, 18, 20, 29)
      let drum = V2(one, two) + V2(repeating: all + final)
      squash += 0.11 * scoop + 0.084 * (one + two + all) + 0.12 * final
      fill += 0.083 * scoop + 0.045 * hold
      face += V(-0.19, 0.19, -0.13) * scoop + V(0.22, 0, 0) * (all + final)
      face.z += 0.16 * (one - two)
      raise += V2(0.48, 0.52) * scoop + 0.91 * drum + V2(1.07, 0.68) * hold
      reach += V2(0.88, 0.83) * scoop + 0.49 * drum + V2(0.45, 0.64) * hold
      flick += 0.51 * drum
      rake += V2(-0.52, -0.48) * scoop - 0.51 * drum + V2(0.5, 0.37) * recoil
      fan += 0.32 * drum
      curl += V2(0.41, 0.73) * hold
      buoy += 0.33 * scoop + 0.21 * hold
      sweep -= 0.91 * hold
      wake += 0.32 * (one - two) - 0.39 * recoil
      if !b.missed {
        let gather = arc(t, 5, 36) + arc(t, 41, 54)
        let height = 0.12 * gather * wait + 0.10 * arc(h, 0, 11) + 0.16 * arc(h, 11, 26)
        mark.y = height - travel.y
        tuck += min(1, 7 * height)
        heel.x += 0.18 * one
        heel.y += 0.18 * two
      }
    }

    mutating func ride(_ b: BattleBeat, _ p: Pose, _ live: Float) {
      let dance = b.move == .rainDance
      let t = b.age, h = b.impact
      let wait = live * (1 - smooth(h, 0, 9))
      let lift = dance ? arc(t, 70, 99) : beat(t, 23, 61, 66, 97)
      let crest = lift * wait
      let carve = (dance ? arc(t, 16, 32) - arc(t, 40, 62) : beat(t, 51, 77, 79, 95)) * wait
      let shout = dance ? beat(t, 110, 132, 139, 161) : beat(h, 0, 5, 7, 15)
      let air = dance ? crest + abs(carve) + arc(t, 153, 174) : crest + arc(h, 13, 29)
      let dip = p.action.x
      let arms = V2(carve, -carve)
      face += V(-0.27, -0.29, 0.31) * crest + V(0.12, 0.46, -0.24) * carve
      face.x += 0.91 * dip - 0.32 * shout
      squash += 0.83 * dip - 0.095 * air
      raise += V2(1.45, 0.93) * crest + arms * 0.63 + V2(1.56, 1.39) * shout
      reach += arms * 0.68 - V2(0.52, 0.46) * crest
      flick += arms * 0.43
      rake -= V2(0.57, 0.69) * crest + arms * 0.47
      curl += V2(2.6, 2.1) * dip - V2(0.59, 0.58) * shout
      fan += V2(0.17, 0.21) * (shout + crest)
      kick += V2(-0.64, 0.57) * crest + arms * 0.39
      tuck += air
      buoy += 0.43 * shout - 0.18 * crest
      sweep += 0.82 * carve - 0.93 * crest
      wake += 1.41 * dip
      // Discard the shared long-toed pitch allowance on planted beats.
      let height = dance ? 0.13 * arc(t, 16, 32) + 0.21 * arc(t, 40, 62) + 0.39 * crest
        + 0.096 * arc(t, 153, 174) : 0.471 * crest + 0.183 * carve + 0.167 * arc(h, 13, 29)
      if !b.missed { mark.y = height - p.lift }
    }

    mutating func call(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let ready = beat(t, 3, 28, 34, 66) * live * (1 - smooth(h, 0, 9))
      let sing = max(b.force, smooth(t, 35, 80) * 0.78) * live * (1 - smooth(h, 0, 22))
      let trill = sin((t - 62) * 0.19) * sing
      squash += 0.17 * ready - 0.054 * sing
      face.x += 0.24 * ready - 0.26 * sing + 0.061 * trill
      rake += V2(0.51, 0.28) * ready - V2(0.39, 0.26) * sing
      fan += V2(0.16, 0.29) * sing
      curl += V2(0.38, 0.19) * trill
      raise += V2(1.39, 1.07) * sing
      reach += V2(0.69, 0.61) * ready + V2(0.19, -0.21) * trill
      buoy += 0.43 * sing
      sweep -= 0.76 * ready
      wake += 0.19 * trill
    }

    mutating func receive(_ b: BattleBeat, _ p: Pose, _ live: Float) {
      if b.missed {
        let dodge = beat(b.age, 49, 85, 96, 138)
        face += V(-0.11, -0.55, 0.28) * dodge
        rake += V2(-0.91, 0.44) * dodge
        raise += V2(1.44, -0.24) * dodge
        sweep -= 1.24 * dodge
        mark.y += 0.14 * arc(b.age, 96, 138)
        tuck += 0.83 * dodge
        return
      }
      let h = b.impact
      let delay: Float
      switch b.move {
      case .waterGun, .scratch: delay = 2
      case .bite: delay = 4
      case .headbutt: delay = 6
      case .rollout, .facade, .lowKick, .poisonSting: delay = 7
      case .rockSmash, .bide, .flail: delay = 8
      case .cut, .mudSlap: delay = 3
      case .surf, .hydroPump:
        let pump = b.move == .hydroPump
        let held = smooth(b.age, 43, pump ? 94 : 132) * live
        delay = (pump ? 2 : 4) + (4 * (1 - held)).rounded()
      case .waterPulse: delay = 13 + (4 * (1 - smooth(b.age, 52, 98) * live)).rounded()
      case .ember: delay = 10
      case .doubleKick: delay = b.knockout ? 7 : 19
      case .armThrust: delay = b.knockout ? 6 : 20
      case .vitalThrow: delay = 22
      default: delay = 0
      }
      // Read the actual discrete flashes for the early blows of a combo.
      let t = (h - delay) * max(1, 25 / (37 - delay))
      let tap = h >= 0 && delay > 8 ? min(1, 3 * p.flash) * (1 - smooth(t, 0, 3)) : 0
      let brace = smooth(b.performanceAge, 41, 113) * live * (1 - smooth(t, 0, 5))
      let press = min(1, b.pressure) * live * (1 - smooth(t, 0, 14))
      let wince = beat(t, 0, 3, 4, 9) + 0.58 * tap
      let fling = beat(t, 2, 7, 8, 16)
      let trail = beat(t, 4, 10, 11, 18)
      let catchFoot = beat(t, 10, 16, 17, 25)
      let recover = beat(h, 24, 31, 32, 37)
      let faint = b.knockout ? smooth(t, 10, 27) : 0
      let shiver = press * sin((b.age + max(0, h)) * 0.44)
      life -= faint
      squash += 0.081 * brace + 0.166 * wince - 0.042 * fling + 0.144 * catchFoot
      squash += 0.083 * recover * life + 0.21 * faint - 0.13 * faint * catchFoot
      face += V(0.15, -0.17, -0.07) * brace + V(-0.43, 0.38, 0.24) * fling
      face += V(-0.17, 0, 0.12) * press + V(0.25, -0.16, -0.21) * catchFoot
      face += V(0.46, -0.14, -0.36) * faint
      raise += V2(0.93, 0.72) * brace + V2(1.43, 1.11) * fling
      raise += V2(0.4, 0.19) * (wince + press) + V2(0.14, -0.25) * faint
      raise.x += 0.17 * catchFoot
      reach += V2(0.71, 0.74) * brace - V2(0.72, 0.61) * trail
      flick += V2(0.25, 0.19) * faint
      rake += V2(-0.31, -0.27) * brace + V2(0.82, 0.63) * (fling + 0.57 * press)
      rake += V2(0.21, -0.16) * shiver - V2(0.84, 0.65) * catchFoot
      curl += V2(0.91, 0.56) * trail - V2(0.75, 0.59) * catchFoot
      let drop = b.knockout ? smooth(t, 15, 31) : 0
      rake += V2(1.05, 0.91) * drop
      fan += V2(0.37, 0.22) * drop + V2(0.18, 0.31) * wince
      curl += V2(0.66, 0.98) * drop
      tuck += min(1, 7 * p.lift) * life
      kick -= V2(0.64, 0.37) * fling
      buoy += 0.22 * brace - 0.39 * fling + 0.41 * catchFoot - 0.37 * faint
      sweep += -1.17 * trail + 0.67 * catchFoot + 0.31 * faint
      spring += 0.25 * wince - 0.19 * trail
      wake += 0.43 * recover * life + 0.16 * shiver
    }

    mutating func celebrate(_ t: Float, _ hold: Float, stageJump: Bool) {
      // A star jump. The tips draw in on the way down, pop apart on the
      // landing, then salute with one paddle and flick the opposite ear.
      let crouch = beat(t, 0, 10, 11, 17)
      let leap = arc(t, 13, 39)
      let star = beat(t, 11, 20, 31, 42)
      let close = beat(t, 27, 35, 36, 43)
      let land = beat(t, 34, 40, 42, 51)
      let salute = max(hold, beat(t, 41, 53, 66, 79))
      let wave = beat(t, 52, 56, 57, 62) + beat(t, 62, 67, 68, 74)
      if !stageJump { mark.y += 0.34 * leap }
      squash += 0.18 * crouch - 0.083 * leap + 0.21 * land
      face += V(-0.21, 0.18, 0.28) * star + V(0.19, 0, -0.13) * land
      face += V(-0.13, 0.27, -0.19) * salute
      raise += V2(1.51, 1.36) * star + V2(1.22, 0.29) * salute
      raise.x += 0.39 * wave
      flick += V2(0.41, 0.27) * star - V2(0.62, 0.19) * wave
      reach += V2(0.76, 0.61) * crouch - V2(0.43, 0.34) * star
      rake += V2(0.52, 0.45) * crouch - V2(0.36, 0.47) * star
      rake += V2(0.71, 0.49) * land + V2(-0.21, 0.32) * salute
      fan += V2(0.31, 0.42) * star - V2(0.67, 0.69) * close
      curl += V2(0.35, 0.17) * land + V2(-0.26, 0.61) * wave
      kick += V2(-0.61, 0.54) * leap
      tuck += 0.84 * leap
      heel.y += 0.14 * wave
      buoy += 0.42 * land - 0.31 * star + 0.23 * salute
      sweep += -1.15 * star + 0.56 * salute
      wake += 0.27 * wave - 0.31 * close
    }
  }

  private static func appendages(
    _ joints: [RescueJoint], _ m: Motion, _ first: Int, _ k: Int, _ s: Float, _ out: inout [M]
  ) {
    let cheek = joints[first].pivot
    let puff = V(s * 0.16, -0.038, 0.14) * m.fill
    out[first] = out[1] * place(matrix_identity_float4x4, cheek, cheek + puff)

    // The broad pink cups can swivel at the rim. Distribute the deep
    // fold through the whole blade so the inner and outer edges stay full.
    let rake = m.rake[k], curl = m.curl[k], spread = max(-0.30, m.fan[k])
    var frame = out[1]
    for i in 0..<5 {
      let u = Float(i) * 0.25
      let pitch = (0.4 - 0.4 * u) * rake + (0.036 + 0.328 * u) * curl
      let swivel = s * m.listen[k] * (0.36 - 0.32 * u)
      let bank = -s * spread * (0.32 - 0.24 * u)
      let j = first + 1 + i
      frame = frame * hinge(joints[j].pivot, turn(pitch, swivel, bank))
      out[j] = frame
    }

    let arm = first + 6
    let lift = min(1.11, max(-0.94, m.raise[k]))
    let pull = min(1.04, max(-0.89, m.reach[k]))
    let snap = m.flick[k]
    out[arm] = out[1] * hinge(joints[arm].pivot, turn(0, -s * pull, s * lift))
    let bend = turn(-0.16 * lift, -s * 0.37 * pull, s * (0.16 * lift + 0.41 * snap))
    out[arm + 1] = out[arm] * hinge(joints[arm + 1].pivot, bend)
    let wrist = turn(0, -s * 0.14 * pull, s * 0.64 * snap)
    out[arm + 2] = out[arm + 1] * hinge(joints[arm + 2].pivot, wrist)

    // Front three sole samples lie on z + (|x| - 144)*4/9 = 403.
    // The heel rocks about this row. The toes never inherit body scale.
    let foot = arm + 3
    let joint = joints[foot].pivot
    let ball = joints[foot + 1].pivot
    let kick = m.kick[k]
    let pad = joint - joints[0].pivot + m.mark + m.footing
    let shift = V(-s * 0.013 * m.tuck, 0.019 * m.tuck + 0.107 * abs(kick), -0.138 * kick)
    let q = turn(kick, s * 0.33 * m.tuck, -s * 0.16 * m.tuck)
    let base = place(M(q), joint, pad + shift)
    let axis = normalize(V(1, 0, -s * 4/9))
    out[foot] = base * hinge(ball, Q(angle: m.heel[k], axis: axis))
    out[foot + 1] = base * hinge(ball, Q(angle: -0.34 * kick, axis: axis))
  }

  private static func tail(_ joints: [RescueJoint], _ m: Motion, _ time: Float, _ out: inout [M]) {
    // Aim the links in world-up space. Opening alternate elbows shortens
    // the spring without stretching the cord. Keep the root inside the bib.
    var parent = out[0]
    for i in 25...31 {
      let u = Float(i - 25) / 6
      let lag = 0.13 * m.life * sin(3.6 * time - 3.2 * u)
      let drag = m.wake * u + lag
      let coil: Float = i == 25 || i == 31 ? 0 : i.isMultiple(of: 2) ? 1 : -1
      let pitch = max(0.08, min(1.37, m.buoy * (0.46 + 0.94 * u) + drag)) + coil * m.spring
      var yaw = m.sweep * (0.37 + 0.95 * u) + 0.18 * m.life * sin(2.4 * time - 2.2 * u)
      if let whip = m.whip {
        // Absolute cord angles. The float trails the anchor by eight frames.
        yaw += (0.55 + 0.48 * u) * whip.sweep(3 + 8 * u)
      }
      let p = joints[i].pivot
      let orient = turn(pitch, -yaw, u * 0.43 * m.sweep)
      parent = place(M(orient), p, at(parent, p))
      out[i] = parent
    }
    let p = joints[32].pivot
    let spin = turn(-0.56 * m.wake, 0.49 * m.sweep, -0.8 * m.spring)
    let give = m.wake * 0.089
    let size = M(diagonal: SIMD4(1 + give, 1 - 2 * give, 1 + give, 1))
    out[32] = place(parent * M(spin) * size, p, at(parent, p))
    // Even the cutout halo stays clear when the belly collapses. Swing
    // about the cord root so all seven lengths and the last join survive.
    let anchor = at(out[0], joints[25].pivot)
    let toBall = at(parent, p) - anchor
    let clearance = m.mark.y + 0.266 * max(1 + give, 1 - 2 * give) - anchor.y
    if toBall.y < clearance {
      let radius = length(toBall)
      let lift = asin(min(1, clearance / radius)) - asin(toBall.y / radius)
      let rotate = hinge(anchor, Q(angle: lift, axis: normalize(cross(toBall, y))))
      for i in 25...32 { out[i] = rotate * out[i] }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 184, joints.count == 33, joints[0].name == "Azumarill",
      joints[4].name == "L_Cup", joints[15].name == "R_Cup",
      joints[25].name == "Cord1", joints[32].name == "Float"
    else { return out }
    let hero = species == event.ally.species
    let side: Float = hero ? 1 : -1
    let near = -side
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.finish?.won == false
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let end: Float = hero ? 27 : 25
    var live: Float = 0
    var busy = max(beat(cheer, 0, 9, 66, 80), won ? 1 : 0)
    if let b = shot {
      let last: Float
      switch b.move {
      case .absorb: last = 425
      case .rockThrow, .rockTomb: last = 381
      default: last = b.status ? b.statusDuration - 1 : 263
      }
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, last - 32, last)
      busy = max(busy, smooth(b.age, 0, 16) * live * (1 - smooth(b.impact, 22, 37)))
      if b.knockout {
        let win = b.side == side
        busy = max(busy, smooth(b.impact, 0, 6) * (win ? 1 - smooth(b.impact, 73, 89) : 1))
      }
    } else if event.inBattle {
      busy = max(busy, beat(entry, 0, 6, end, end + 7))
    }
    var m = Motion(event.tick, quiet: 1 - busy)
    var tilt: Float = 0, yaw: Float = 0
    var roll: Float = 0
    if let b = shot {
      var p = Pose(position: .zero, yaw: 0)
      b.apply(&p, actor: side)
      let right = V2(-0.6, -0.8) * side, forward = V2(0.8, -0.6) * side
      let travel = V(dot(p.position, right), p.lift, dot(p.position, forward))
      // Some status poses (Bulk Up) scale the whole fighter. Field
      // applies that scale before translating it back to the stage.
      let plant = b.status && !b.missed ? travel / max(0.001, p.scale) : .zero
      tilt = p.tilt
      yaw = p.yaw
      if b.move == .tailWhip {
        let whip = BattleBeat.TailWhip(b)
        // Undo the stage turn as usual. Move the belly between fixed pads.
        m.mark -= travel
        if b.side == side {
          let hip = whip.sweep(0)
          let shift = V(-0.065 * hip, 0, -0.018 * whip.dip)
          m.mark += shift
          m.footing -= shift
          m.whip = whip
          m.squash += 0.083 * whip.dip
          m.buoy += 0.21 * whip.dip
          m.face += V(0.08 * whip.dip, near * 0.19 * hip, -near * 0.13 * hip)
          m.rake += V2(-0.32, 0.19) * whip.sweep(6)
        } else {
          m.face += V(0.19 * whip.tuck, near * 0.25 * whip.watch, 0.16 * whip.watch)
          m.rake += V2(0.56, 0.22) * whip.tuck
          m.squash += 0.055 * whip.tuck
        }
      } else if b.side != side {
        if !b.targetsSelf || b.missed {
          m.receive(b, p, live)
          m.mark -= plant
        }
      } else {
        switch b.move {
        case .waterGun, .hydroPump:
          m.jet(b, p, travel, live, joints[1].pivot)
        case .waterPulse:
          m.pulse(b, live, travel)
        case .surf, .rainDance:
          m.ride(b, p, live)
          m.face.y += near * p.yaw * 0.47
        case .defenseCurl, .rollout:
          m.wrap(b, live)
          yaw = 0
          if b.move == .rollout { roll = p.tilt }
        default:
          if b.ranged {
            m.call(b, live)
            m.mark -= plant
          } else {
            m.charge(b, p, travel, live)
            m.face.y += near * p.yaw * 0.57
          }
        }
        if b.knockout && (!hero || event.finish == nil) {
          let t = (b.impact - 35) * 1.5
          m.celebrate(t, won ? smooth(t, 53, 77) : 0, stageJump: false)
        }
      }
    } else if event.inBattle {
      m.arrive(entry, end)
      if won { m.celebrate(0, 1, stageJump: false) }
    }
    if cheer > 0 {
      m.celebrate(cheer, 0, stageJump: true)
      // MoveFinish supplies the jump and turns towards the trainer.
      // Confine the foot turn to the airborne part of the salute.
      let spin = smooth(cheer, 13, 39)
      let lift = sin(.pi * spin)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      yaw -= 1.38 * (smooth(cheer, 4, 45) - spin) + 0.22 * lift
      tilt += 0.12 * (dip - lift)
    }

    let width = 1 + 0.42 * m.squash + m.fill
    let size = M(diagonal: SIMD4(width, 1 - m.squash, width, 1))
    out[0] = place(size, joints[0].pivot, m.mark)
    out[1] = out[0] * hinge(joints[1].pivot, turn(m.face.x, near * m.face.y, near * m.face.z))
    let nose = joints[2].pivot
    let lips = M(diagonal: SIMD4(1 - 1.21 * m.fill, 1 + 0.083 * m.nose, 1, 1))
    out[2] = out[1] * place(lips, nose, nose + V(0, 0.006, 0.007) * m.nose)
    appendages(joints, m, 3, hero ? 1 : 0, 1, &out)
    appendages(joints, m, 14, hero ? 0 : 1, -1, &out)
    tail(joints, m, Float(event.tick) / 60, &out)
    // Field pitches about ground after skinning. Cancel that pivot and
    // spin the curled body around the middle of the shell instead.
    let undo = M(turn(tilt, yaw, 0).inverse) * hinge(V(0, 0.41, 0), turn(roll, 0, 0))
    for i in out.indices { out[i] = undo * out[i] }
    return out
  }
}
