import simd

// skin183 uses the centre of the pads as the mark. The belly has no legs
// under it. It changes volume over the soles while the face rolls over it.
enum MarillRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func turn(_ pitch: Float, _ yaw: Float, _ bank: Float) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: bank, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private struct Motion {
    var offset = V.zero
    var stance = V.zero
    var face = V.zero
    var squash: Float = 0
    var swell: Float = 0
    var blink: Float = 0
    var bow: Float = 0
    var gape: Float = 0
    var purse: Float = 0
    var pout: Float = 0
    // Paired values are the camera-side and far-side appendages.
    var lift = V2.zero
    var reach = V2.zero
    var fold = V2.zero
    var rimLag: Float = 0
    var spread = V2.zero
    var heels = V2.zero
    var kick = V2.zero
    var tuck: Float = 0
    var whip: BattleBeat.TailWhip?
    var sweep: Float = 0
    var buoy: Float = 0
    var coil: Float = 0
    var ripple: Float = 0
    var tailLife: Float = 1

    init(_ tick: Int, _ quiet: Float) {
      // Hear something, cock one ear, then a double sniff and a slow
      // answer from the other ear. Feet stay down through the weight shift.
      let t = Float(tick % 438)
      let breath = sin(t * (6 * .pi / 438))
      let lag = sin((t - 17) * (6 * .pi / 438))
      let listen = pulse(t, 73, 101, 144, 187) * quiet
      let prick = pulse(t, 60, 70, 78, 94) * quiet
      let check = pulse(t, 261, 302, 321, 358) * quiet
      let sniff = (pulse(t, 112, 119, 120, 127) + 0.76 * pulse(t, 128, 136, 137, 149)) * quiet
      let shake = (pulse(t, 308, 316, 318, 325) - 0.55 * pulse(t, 321, 329, 330, 343)) * quiet
      let beat = breath * (0.42 + 0.58 * quiet)
      squash = 0.012 - 0.033 * beat + 0.036 * check - 0.023 * sniff
      swell = 0.018 * lag * quiet
      face = V(-0.05 - 0.049 * beat + 0.12 * check - 0.084 * sniff,
               0.26 * listen - 0.20 * check, 0.18 * listen - 0.12 * check + 0.045 * lag * quiet)
      blink = quiet * (pulse(t, 31, 34, 37, 42) + pulse(t, 180, 183, 186, 191)
        + pulse(t, 195, 198, 198, 202) + pulse(t, 343, 347, 351, 356))
      bow = -0.37 * blink
      gape = 0.036 + 0.09 * sniff + 0.13 * check
      lift = V2(-0.57, -0.73) + V2(0.12, 0.09) * lag * quiet
      lift += V2(0.54, -0.12) * listen + V2(-0.14, 0.41) * check
      reach = V2(0.33, 0.19) + V2(0.22, 0.32) * check
      fold = V2(0.035, -0.04) + V2(0.08, 0.11) * lag * quiet
      fold += V2(-0.46, 0.13) * prick + V2(0.15, -0.15) * listen + V2(0, 0.46) * shake
      // Let the near rim trail the ear by four ticks on the listening flick.
      let rimPrick = pulse(t - 4, 60, 70, 78, 94) * quiet
      rimLag = 0.37 * 0.46 * (prick - rimPrick)
      spread = V2(-0.24, 0.12) * listen + V2(0.12, -0.16) * check
      heels = V2(0.13, 0.04) * sniff
      buoy = 0.56 + 0.13 * lag * quiet + 0.28 * listen - 0.19 * check
      sweep = 0.54 + 0.31 * sin((t - 32) * (4 * .pi / 438)) * quiet - 1.21 * check
      ripple = -0.17 * prick + 0.23 * shake
    }

    mutating func dropIn(_ t: Float, _ end: Float) {
      let open = pulse(t, -1, 7, end - 10, end)
      let down = pulse(t, end - 4, end + 3, end + 4, end + 12)
      let up = pulse(t, end + 6, end + 12, end + 13, end + 21)
      squash += 0.19 * down - 0.05 * up
      face.x += 0.19 * down - 0.15 * open
      lift += V2(1.47, 1.24) * open - V2(0.22, 0.24) * down
      fold += V2(0.46, 0.53) * down - V2(0.28, 0.16) * up
      kick += V2(-0.47, 0.35) * open
      tuck += 0.64 * open
      blink += down
      buoy += 0.34 * open - 0.27 * down
      ripple += 0.46 * up
    }

    mutating func charge(_ b: BattleBeat, _ weight: Float, _ stage: Pose, _ travel: V) {
      let t = b.performanceAge, h = b.impact
      let run = b.move == .tackle && b.side < 0
      let leap = b.move == .tackle && !run
      let leave = weight * (1 - smooth(h, 0, 6))
      let crouch = pulse(t, 16, 74, 86, 109) * leave
      let rush = smooth(t, 86, 146) * leave
      let snap = smooth(b.contact ?? 0, 0, run ? 5 : 3)
      let strike = snap * (1 - smooth(h, 4, 15))
      let back = pulse(h, 7, 15, 19, 30)
      let land = pulse(h, 25, 30, 31, 37)
      let gait = b.gallop * leave
      let bound = run ? (1 - cos(b.gait)) * 0.5 * gait : 0
      let stride = run ? sin(b.gait * 0.5) * gait : 0
      let fly = leap ? arc(t, 114, 177) * leave : bound
      let plant = run ? gait - bound : 0
      let dart = pulse(t, 110, 156, 169, 192) * leave

      if leap || run {
        // Keep the stance on its mark through the windup. Short preparatory
        // bound before the ally's big leap. The foe bounds on the gait clock.
        let lock = 1 - smooth(t, run ? 92 : 99, run ? 108 : 114)
        offset -= V(travel.x, 0, travel.z) * lock
        if leap { offset.y += 0.074 * arc(t, 99, 114) * leave }
        if run {
          // The enemy closes another 0.45 units between contact and
          // impact. Push off rather than sliding through the five ticks.
          offset.y += 0.093 * arc(b.contact ?? 0, 0, 5)
        }
        if !b.missed {
          // A long unanswered announcement times out with the stage still
          // advanced. Bound home before the pose dictionary resets.
          offset.z -= travel.z * (1 - weight) * (1 - snap)
          offset.y += 0.21 * arc(b.age, 231, 263) * (1 - smooth(h, 0, 10))
        }
      }
      squash += 0.18 * crouch + 0.092 * plant - 0.085 * fly
      squash += 0.13 * strike + 0.17 * land - 0.052 * back
      face += V(0.25, -0.35, 0.16) * crouch + V(0.22, 0.12, -0.11) * rush
      face += V(-0.35, -0.29, 0.24) * fly + V(0.12, 0, 0.16) * stride
      // Turn the near shoulder into the hit, skip back with both pads out.
      face += V(0.16, -0.53, -0.25) * strike + V(-0.28, 0.22, 0.15) * back
      face.x += 0.17 * land
      lift += V2(-0.27, 0.42) * crouch + V2(0.95, 0.26) * fly
      lift += V2(0.74, 0.29) * strike + V2(1.36, 1.22) * back
      reach += V2(-0.81, 0.22) * crouch + V2(-0.64, -0.87) * dart
      reach += V2(0.68, -0.56) * strike + V2(0.43, -0.53) * stride
      fold += V2(0.42, 0.33) * crouch - V2(0.71, 0.62) * (rush + 0.32 * fly)
      fold += V2(0.62, 0.39) * pulse(h, 1, 7, 8, 16) + V2(0.38, 0.46) * land
      spread += V2(0.22, 0.15) * (dart + strike)
      blink += 0.38 * crouch + 0.94 * pulse(h, 0, 2, 4, 9) + 0.42 * land
      gape += 0.16 * fly + 0.22 * back
      heels += V2(0.20, 0.12) * pulse(t, 80, 93, 96, 106) * leave
      let air = min(1, max(0, (stage.lift + offset.y) * 10))
      tuck += air * 0.72
      kick += (V2(0.43, 0.68) * dart + V2(-0.54, 0.62) * stride - V2(0.52, 0.38) * back) * air
      buoy += 0.43 * crouch - 0.35 * dart + 0.21 * bound + 0.40 * back
      sweep += -0.92 * crouch + 0.53 * strike - 0.84 * back
      coil += 0.16 * fly - 0.23 * strike
      ripple += 0.36 * pulse(h, 4, 11, 12, 23) - 0.28 * land
    }

    mutating func smash(_ b: BattleBeat, _ weight: Float, _ travel: V) {
      // Rock Smash winds up with both paddles, one well ahead of the other.
      // Bring them down together at the hammer cue, eight ticks after HP.
      let t = b.age, h = b.impact
      let load = pulse(t, 4, 22, 24, 43) * weight * (1 - smooth(h, 0, 5))
      let high = smooth(t, 23, 57) * weight * (1 - smooth(h, 4, 9))
      let dive = pulse(h, 4, 8, 11, 18)
      let rebound = arc(h, 12, 31)
      let land = pulse(h, 27, 31, 32, 37)
      if !b.missed {
        let step = arc(t, 24, 62) * (1 - smooth(h, 0, 8))
        let height = 0.18 * step + 0.34 * arc(h, 0, 8) + 0.23 * rebound
        offset.y += height - travel.y
        offset -= V(travel.x, 0, travel.z) * (1 - smooth(t, 24, 40)) * (1 - smooth(h, 0, 8))
        tuck += min(1, height * 6)
        kick += V2(-0.51, 0.49) * step + V2(0.53, 0.61) * arc(h, 0, 8)
      }
      squash += 0.18 * load - 0.05 * high + 0.19 * dive + 0.13 * land
      face += V(-0.19, 0.37, -0.14) * high + V(0.43, -0.42, 0.17) * dive
      face.x -= 0.15 * rebound
      lift += V2(1.63, 1.11) * high + V2(0.71, 0.93) * rebound
      reach += V2(0.76, 0.69) * dive - V2(0.31, 0.54) * high
      fold += V2(0.61, 0.45) * pulse(h, 7, 12, 13, 21) - V2(0.32, 0.51) * high
      blink += dive
      gape += 0.23 * high
      buoy += 0.34 * load - 0.33 * high + 0.37 * dive
      sweep += -1.07 * high + 0.32 * rebound
      ripple += 0.32 * pulse(h, 10, 16, 18, 29)
    }

    mutating func fountain(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let live = weight * (1 - smooth(h, 7, 26))
      let fill = pulse(t, 4, 41, 47, 62) * live
      let spout = smooth(t, 46, 62) * live
      let buck = pulse(t, 60, 69, 71, 86) * live
      let pump = spout * sin((t - 63) * 0.31)
      let gulp = pulse(h, 10, 16, 17, 25)
      let catchUp = pulse(h, 23, 29, 30, 37)
      // Draw a bubble between the paws, brace against the jet and swallow
      // the last bead. The muzzle socket is solved after the jaw opens.
      squash += 0.07 * fill + 0.12 * spout + 0.024 * pump + 0.11 * catchUp
      swell += 0.076 * fill + 0.034 * spout + 0.024 * gulp
      face.x += -0.15 * fill + 0.20 * spout - 0.14 * buck - 0.19 * gulp
      lift += V2(0.72, 0.68) * fill + V2(0.37, 0.73) * spout + V2(0.39, 0.15) * buck
      reach += V2(0.62, 0.69) * fill - V2(0.75, 0.56) * spout
      fold += V2(0.38, 0.49) * fill - V2(0.36, 0.29) * spout
      fold += V2(0.66, 0.43) * buck + V2(0.11, 0.07) * pump
      spread += V2(0.11, 0.21) * spout
      blink += 0.84 * fill + 0.37 * spout + 0.55 * buck + gulp
      bow += 0.72 * fill
      gape += 0.17 * fill + 0.34 * spout + 0.035 * pump
      purse += 0.23 * fill + 0.31 * spout
      buoy += 0.44 * fill - 0.34 * spout + 0.52 * gulp
      sweep += -0.64 * fill + 0.27 * spout
      coil += 0.17 * fill - 0.20 * buck
      ripple += 0.12 * pump + 0.28 * catchUp
    }

    mutating func curl(_ b: BattleBeat, _ weight: Float) {
      let t = b.age
      let dip = pulse(t, 3, 20, 22, 37) * weight
      let shell = b.force * weight
      let wind = pulse(t, 16, 39, 41, 59) * weight
      let spin = pulse(t, 42, 73, 141, 172) * weight
      let peek = pulse(t, 154, 170, 176, 201) * weight
      let land = pulse(t, 196, 217, 221, 238) * weight
      // One complete turn is supplied by Defense Curl. Pull the feet into
      // the bib and wind the zigzag up behind the ear, then peek out.
      squash += 0.16 * dip + 0.115 * shell + 0.12 * land
      face += V(0.45, 0, 0.11) * shell + V(-0.32, -0.34, 0.17) * peek
      lift += V2(0.65, 0.63) * shell + V2(0.61, 0.16) * peek
      reach += V2(0.89, 0.96) * shell
      fold += V2(0.82, 0.79) * shell - V2(0.83, 0.24) * peek
      spread += V2(0.19, 0.22) * shell
      blink += shell - 0.61 * peek
      gape += 0.16 * peek
      tuck += shell
      kick -= V2(0.49, 0.42) * shell
      buoy += 0.41 * shell + 0.10 * spin
      sweep += -1.38 * wind + 0.42 * spin - 0.73 * peek
      coil -= 0.22 * spin
      ripple += 0.26 * peek - 0.14 * land
    }

    mutating func call(_ b: BattleBeat, _ weight: Float) {
      let gather = b.charging * weight
      let sing = b.force * weight
      let trill = sin(b.age * 0.19) * sing
      squash += 0.13 * gather - 0.055 * sing
      gape += 0.31 * sing + 0.052 * trill
      face.x += 0.16 * gather - 0.23 * sing
      lift += V2(1.22, 0.84) * sing
      fold += V2(0.42, 0.31) * gather - V2(0.22, 0.37) * sing
      spread += V2(0.13, 0.21) * trill
      heels += V2(0.18, 0.12) * sing
      buoy += 0.46 * sing
      ripple += 0.18 * trill
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float, _ air: Float) {
      let h = b.impact
      if b.missed {
        let dodge = pulse(b.age, 46, 77, 95, 139)
        face += V(0.09, -0.46, 0.34) * dodge
        lift += V2(0.82, -0.27) * dodge
        fold -= V2(0.58, 0.26) * dodge
        tuck += 0.65 * air
        sweep -= 1.23 * dodge
        offset.y += 0.13 * arc(b.age, 96, 138)
        return
      }
      let guardUp = smooth(b.performanceAge, 58, 122) * weight * (1 - smooth(h, 0, 6))
      let press = min(1, b.pressure) * weight * (1 - smooth(h, 0, 12))
      let shiver = press * sin(b.age * 0.37)
      var small: Float = 0
      let delay: Float
      switch b.move {
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { small = pulse(h, 7, 9, 10, 16) }
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { small = pulse(h, 6, 8, 8, 12) + pulse(h, 12, 14, 14, 18) }
      case .bite: delay = 4
      case .poisonSting: delay = 7
      case .cut, .mudSlap: delay = 3
      case .waterGun, .scratch: delay = 2
      case .bide: delay = 8
      case .rockSmash: delay = 8
      case .ember:
        delay = 10
        small = pulse(h, 2, 4, 4, 8) + pulse(h, 6, 8, 8, 12)
      case .vitalThrow: delay = 22
      case .lowKick: delay = 7
      default: delay = 0
      }
      // Late combinations still have to return to idle before tick 38.
      let t = (h - delay) * max(1, 25 / (37 - delay))
      let slap = pulse(t, 0, 3, 4, 10) + 0.58 * small
      let thrown = pulse(t, 2, 7, 8, 17) + 0.41 * small
      let lag = pulse(t, 4, 10, 11, 21)
      let foldUp = pulse(t, 10, 16, 17, 25)
      let catchWeight = pulse(h, 26, 32, 33, 37)
      let faint = b.knockout ? smooth(t, 9, 29) : 0
      squash += 0.083 * guardUp + 0.17 * slap - 0.06 * thrown + 0.13 * foldUp
      squash += 0.09 * catchWeight * (1 - faint) + 0.20 * faint
      face += V(0.11, -0.13, 0) * guardUp + V(-0.42, 0.39, 0.28) * thrown
      face += V(0.24, -0.13, -0.17) * foldUp + V(-0.21, 0, 0.11) * press
      face += V(0.56, -0.18, -0.34) * faint
      lift += V2(0.92, 0.54) * guardUp + V2(1.48, 1.17) * thrown
      lift += V2(0.51, 0.94) * press - V2(0.38, 0.32) * faint
      reach += V2(0.62, 0.68) * guardUp + V2(0.45, 0.61) * press
      reach -= V2(0.85, 0.56) * lag
      fold += V2(0.64, 0.81) * thrown - V2(0.71, 0.48) * foldUp
      fold += V2(0.46, 0.28) * press + V2(0.15, -0.15) * shiver
      fold += V2(0.91, 0.74) * faint
      spread += V2(0.14, 0.27) * faint
      blink += 0.21 * guardUp + 0.66 * press + 1.14 * (slap + thrown)
      if b.knockout { blink = max(blink, smooth(t, 1, 5)) }
      pout = min(1, 0.56 * guardUp + 0.52 * press + 0.77 * thrown + faint)
      bow -= 0.83 * pout
      gape += 0.24 * thrown + 0.12 * press + 0.067 * faint
      gape *= 1 - faint
      tuck += air * (0.93 - 0.64 * faint)
      kick += V2(-0.62, -0.32) * air * thrown
      buoy += 0.28 * guardUp - 0.36 * thrown + 0.33 * foldUp - 0.41 * faint
      sweep -= 1.16 * lag + 0.47 * faint
      coil -= 0.27 * lag
      ripple += 0.26 * foldUp + 0.17 * shiver
      tailLife -= faint
    }

    mutating func celebrate(_ t: Float, _ hold: Float, jump: Bool) {
      let dip = pulse(t, 0, 10, 11, 16)
      let leap = arc(t, 13, 39)
      let fling = pulse(t, 11, 21, 31, 44)
      let land = pulse(t, 33, 41, 42, 50)
      let wave = pulse(t, 41, 51, 66, 79)
      let flap = pulse(t, 49, 54, 55, 59) + pulse(t, 58, 63, 64, 70)
      let proud = max(hold, wave)
      if jump { offset.y += 0.30 * leap }
      squash += 0.18 * dip - 0.088 * leap + 0.17 * land
      face += V(-0.22, 0.22, 0.31) * leap + V(0.19, 0, -0.11) * land
      face += V(-0.11, 0.18, -0.15) * proud
      lift += V2(1.55, 1.32) * fling + V2(1.38, 0.28) * proud
      lift.x += 0.44 * flap
      reach.x -= 0.50 * flap
      fold += V2(0.42, 0.37) * dip - V2(0.54, 0.41) * fling + V2(0.66, 0.55) * land
      spread += V2(-0.21, -0.17) * fling + V2(0.19, -0.13) * flap
      blink += fling + 0.83 * land
      bow += fling
      gape += 0.34 * fling + 0.22 * proud
      tuck += leap * 0.72
      kick += V2(-0.65, 0.57) * leap
      heels.x += 0.19 * flap
      buoy += -0.36 * leap + 0.51 * land + 0.23 * proud
      sweep += -1.36 * fling + 0.31 * proud
      ripple += 0.29 * flap
    }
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

  // The jet is emitted from a shared battle socket (MoveElement). Aim the
  // actual opening there, compensating for the stage tilt and compression.
  private static func aim(
    _ stage: Pose, _ b: BattleBeat, _ m: inout Motion, _ joints: [RescueJoint], _ travel: V
  ) {
    let h = b.impact, t = b.age
    // Two little hops into a wide brace. The recoil actually skids the pads
    // back, then they stay planted even as the pressure pulses in the cheeks.
    let fill = smooth(t, 6, 24)
    let push = smooth(t, 47, 62)
    let skid = smooth(t, 62, 83)
    let home = (1 - smooth(h, 9, 29)) * (1 - smooth(t, 231, 263))
    var height = (0.051 * arc(t, 6, 24) + 0.064 * arc(t, 47, 62)) * home
    height += 0.092 * arc(h, 9, 29) + 0.071 * arc(t, 231, 263) * (1 - smooth(h, 0, 9))
    let mark = V(0.065 * (fill - push), 0, 0.072 * fill + 0.18 * push - 0.20 * skid)
    let flow = smooth(b.age, 9, 25) * (1 - smooth(b.age, 231, 263)) * (1 - smooth(h, 9, 23))
    let squeeze = stage.action.x
    let socket = V(0, 0.448 * (1 - squeeze), 0.617 * (1 + 0.31 * squeeze))
    let lip = turn(stage.tilt, stage.yaw, stage.action.z).act(socket) - 0.014 * z
    let middle = V(0, 535, 635) / 768
    let center = joints[1].pivot, jaw = joints[3].pivot
    let upper = turn(-0.26 * m.gape, 0, 0).act(middle - jaw)
    let lower = turn(0.74 * m.gape, 0, 0).act(middle - jaw)
    let d = (upper + lower) * 0.5 + jaw - center
    let dy = (lip.y + stage.lift - height) / (1 - m.squash) - center.y
    let pitch = atan2f(d.y, d.z) - asinf(min(1, max(-1, dy / length(d))))
    m.face += (V(pitch, 0, 0) - m.face) * flow
    let depth = turn(pitch, 0, 0).act(d).z * (1 + 0.42 * m.squash + m.swell)
    let plant = mark * home + y * height - travel
    let aim = V(lip.x, plant.y, lip.z - depth)
    m.stance = (plant - aim) * flow
    m.offset += plant - m.stance
  }

  private static func pads(
    _ joints: [RescueJoint], _ m: Motion, _ foot: Int, _ s: Float, _ k: Int, _ out: inout [M]
  ) {
    let pivot = joints[foot].pivot, base = joints[0].pivot
    let tuck = m.tuck
    let kick = m.kick[k]
    let hingePoint = joints[foot + 1].pivot
    let outside = normalize(V(1, 0, -s * 0.386))
    var shift = pivot - base + m.offset + m.stance
    shift.x -= s * (0.012 * tuck - 0.029 * abs(kick))
    shift.y += 0.016 * tuck + 0.028 * abs(kick)
    shift.z -= 0.165 * kick
    let pad = place(M(turn(kick, s * 0.24 * tuck, -s * 0.20 * tuck)), pivot, shift)
    out[foot] = pad * hinge(hingePoint, Q(angle: m.heels[k], axis: outside))
    out[foot + 1] = pad * hinge(hingePoint, Q(angle: -kick * 0.40, axis: outside))
  }

  private static func tail(
    _ joints: [RescueJoint], _ m: Motion, _ t: Float, _ out: inout [M]
  ) {
    // Use absolute link directions. Alternating bends open the zigzag
    // without stretching it. The first link must leave the rump backwards
    // before the distal links can rise up and carry the float past the ears.
    var parent = out[0]
    for i in 18...25 {
      let u = Float(i - 18) / 7
      let angle = (i % 2 == 0 ? -m.coil : m.coil)
      let lag = m.tailLife * 0.12 * sin(t * 3.5 - 2.9 * u)
      let rise = m.buoy * (0.31 + 1.02 * u) + u * m.ripple + lag + angle
      var side = m.sweep * (0.46 + 0.83 * u) + m.tailLife * 0.16 * sin(t * 2.5 - 2.8 * u)
      if let whip = m.whip {
        // Absolute cord angles. The float trails the anchor by eight frames.
        side += (0.55 + 0.48 * u) * whip.sweep(3 + 8 * u)
      }
      let q = turn(max(0.08, min(1.52, rise)), -side, u * 0.41 * m.sweep)
      let p = joints[i].pivot
      parent = place(M(q), p, at(parent, p))
      out[i] = parent
    }
    let p = joints[26].pivot
    let wobble = 0.16 * m.ripple
    let scale = M(diagonal: SIMD4(1 + wobble, 1 - 2 * wobble, 1 + wobble, 1))
    let spin = turn(-m.ripple, m.sweep * 0.53, m.coil)
    out[26] = place(parent * M(spin) * scale, p, at(parent, p))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    guard species == 183, joints.count == 31, joints[0].name == "Marill",
      joints[4].name == "L_Lid", joints[18].name == "Tail1", joints[26].name == "Float",
      joints[30].name == "R_Lash"
    else { return out }
    let hero = species == event.ally.species
    let side: Float = hero ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.finish?.won == false
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let end: Float = hero ? 27 : 25
    var busy = max(pulse(cheer, 0, 10, 63, 80), won ? 1 : 0)
    var weight: Float = 0
    if let b = beat {
      let last: Float
      switch b.move {
      case .absorb: last = 425
      case .rockThrow, .rockTomb: last = 381
      default: last = b.status ? b.statusDuration - 1 : 263
      }
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, last - 32, last)
      busy = max(busy, smooth(b.age, 0, 16) * weight * (1 - smooth(b.impact, 19, 37)))
      if b.knockout {
        let finish = smooth(b.impact, 0, 8)
        busy = max(busy, b.side == side ? finish * (1 - smooth(b.impact, 72, 89)) : finish)
      }
    } else if event.inBattle {
      busy = max(busy, pulse(entry, -1, 5, end, end + 21))
    }
    var m = Motion(event.tick, 1 - busy)
    var tilt: Float = 0, yaw: Float = 0
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: side)
      tilt = stage.tilt
      yaw = stage.yaw
      let dx = dot(stage.position, V2(-0.6, -0.8) * side)
      let dz = dot(stage.position, V2(0.8, -0.6) * side)
      let travel = V(dx, stage.lift, dz)
      if b.move == .tailWhip {
        let whip = BattleBeat.TailWhip(b)
        // Undo the stage turn as usual. Move the belly between fixed pads.
        m.offset -= travel
        if b.side == side {
          let hip = whip.sweep(0)
          let shift = V(-0.065 * hip, 0, -0.018 * whip.dip)
          m.offset += shift
          m.stance -= shift
          m.whip = whip
          m.squash += 0.083 * whip.dip
          m.buoy += 0.21 * whip.dip
          m.face += V(0.08 * whip.dip, near * 0.19 * hip, -near * 0.13 * hip)
          m.fold += V2(-0.32, 0.19) * whip.sweep(6)
        } else {
          m.face += V(0.19 * whip.tuck, near * 0.25 * whip.watch, 0.16 * whip.watch)
          m.fold += V2(0.56, 0.22) * whip.tuck
          m.squash += 0.055 * whip.tuck
        }
      } else if b.side != side {
        if !b.targetsSelf {
          let planted = b.status && !b.missed
          m.receive(b, weight, planted ? 0 : min(1, max(0, stage.lift * 11)))
          if planted { m.offset -= travel }
        }
      } else if b.move == .waterGun {
        m.fountain(b, weight)
        if !b.missed { aim(stage, b, &m, joints, travel) }
      } else if b.move == .defenseCurl {
        yaw = 0
        m.curl(b, weight)
      } else if b.move == .rockSmash {
        m.smash(b, weight, travel)
      } else if b.ranged {
        m.call(b, weight * (1 - smooth(b.impact, 0, 31)))
        if b.status && !b.missed { m.offset -= travel }
      } else {
        m.charge(b, weight, stage, travel)
      }
      if b.knockout && b.side == side && (!hero || event.finish == nil) {
        let t = (b.impact - 34) * 1.5
        m.celebrate(t, won ? smooth(t, 52, 77) : 0, jump: true)
      }
    } else if event.inBattle {
      m.dropIn(entry, end)
      if won { m.celebrate(0, 1, jump: false) }
    }
    if cheer > 0 {
      m.celebrate(cheer, 0, jump: false)
      // MoveFinish supplies lift. Turn only between takeoff and touchdown.
      let spin = smooth(cheer, 13, 39)
      let spring = sin(.pi * spin)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (dip - spring)
      yaw -= 1.38 * (smooth(cheer, 4, 45) - spin) + 0.22 * spring
    }

    let width = 1 + 0.42 * m.squash + m.swell
    let size = M(diagonal: SIMD4(width, 1 - m.squash, width, 1))
    out[0] = place(size, joints[0].pivot, m.offset)
    out[1] = out[0] * hinge(joints[1].pivot, turn(m.face.x, near * m.face.y, near * m.face.z))
    let roll = turn(0.82 * m.face.x, 0.55 * near * m.face.y, 0.79 * near * m.face.z)
    out[27] = out[0] * hinge(joints[27].pivot, roll)
    let lip = joints[2].pivot
    let mouth = M(diagonal: SIMD4(1 - m.purse, 1, 1, 1))
    let smile = hinge(joints[3].pivot, turn(-0.26 * m.gape, 0, 0))
    out[2] = out[1] * place(mouth, lip, lip) * smile
    out[3] = out[2] * hinge(joints[3].pivot, turn(m.gape, 0, 0))
    out[28] = out[2] * place(matrix_identity_float4x4, lip, lip + V(0, -13, 5) * (m.pout / 768))
    for i in [4, 11] {
      let s: Float = i == 4 ? 1 : -1
      let k = s == near ? 0 : 1
      let eye = joints[i].pivot
      let tangent = normalize(V(-0.15 * s, 0.86, -0.49))
      let close = min(1, max(0, m.blink))
      var lid = matrix_identity_float4x4
      let normal = normalize(V(0.33 * s, 0.51, 0.80))
      let seal = close * close * close
      for j in 0..<3 {
        lid[j] -= SIMD4(tangent * (0.94 * close * tangent[j]), 0)
        lid[j] -= SIMD4(normal * (0.67 * seal * normal[j]), 0)
      }
      let seat = eye - normal * (0.005 * seal)
      out[i] = out[1] * place(lid, eye, seat)
      // Raise the middle of a shut lid for delight, lower it on a flinch.
      let arch = tangent * (0.007 * m.bow * close)
      out[i == 4 ? 29 : 30] = out[1] * place(lid, eye, seat + arch)
      let bend = m.fold[k], flare = m.spread[k]
      out[i + 1] = out[1] * hinge(joints[i + 1].pivot, turn(bend, s * flare, -s * flare))
      let flex = 0.37 * bend + 0.19 * m.ripple + (k == 0 ? m.rimLag : 0)
      out[i + 2] = out[i + 1] * hinge(joints[i + 2].pivot, turn(flex, 0, -s * flare * 0.3))
      let paddle = turn(0, -s * m.reach[k], s * m.lift[k])
      out[i + 3] = out[1] * hinge(joints[i + 3].pivot, paddle)
      let paw = turn(-0.17 * m.lift[k], -s * 0.48 * m.reach[k], s * 0.32 * m.lift[k])
      out[i + 4] = out[i + 3] * hinge(joints[i + 4].pivot, paw)
      pads(joints, m, i + 5, s, k, &out)
    }
    tail(joints, m, Float(event.tick) / 60, &out)
    // Field.metal pitches about the ground after skinning. Return our
    // level pads and centred body in that pre-rotation space.
    let undo = M(turn(tilt, yaw, 0).inverse)
    for i in out.indices { out[i] = undo * out[i] }
    return out
  }
}
