import simd

// Normal #253, Emerald 278. See skin253.mjs for the two thirteen-joint
// branches following the crown. Poses are authored facing +Z, with the
// leading limbs on the camera side. Angles are in radians.
enum GrovyleRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ v: V) -> Q {
    Q(angle: v.y, axis: up) * Q(angle: v.x, axis: right) * Q(angle: v.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Azimuth from the outstretched bind, elevation, then twist down
  // the shaft. Set the cutting plane independently of the upper arm.
  private struct Arm {
    var upper, lower: V
    var wrist: Float
    var grip: Float

    mutating func aim(_ w: Float, _ u: V, _ l: V, _ bend: Float, _ close: Float) {
      upper += (u - upper) * w
      lower += (l - lower) * w
      wrist += (bend - wrist) * w
      grip += (close - grip) * w
    }
  }

  private struct Stance {
    var hips: V
    var turnHip: Float
    var chest, face: V
    var jaw, squint: Float
    var lead, trail: Arm
    var plume, tail: V
    var spread, flick: Float
    var stride = Float.zero
    var tuck = Float.zero
    var step = Float.zero
    var fall = Float.zero
    var crestLag = Float.zero

    init(_ tick: Int, _ quiet: Float) {
      // Watch, check the near edge of the clearing, then cock the head
      // back at the opponent. Later, turn the leading wrist to test the edge.
      let t = Float(tick % 367)
      let time = Float(tick) / 60
      let glance = pulse(t, 42, 52, 77, 87) * quiet
      let fix = pulse(t, 80, 88, 90, 110) * quiet
      let hone = pulse(t, 188, 221, 248, 282) * quiet
      let roll = pulse(t, 213, 229, 230, 243) * quiet
      let tension = pulse(t, 235, 247, 248, 266) * quiet
      let breath = sin(3.28 * time)
      let ease = sin(3.28 * time - 0.92)
      let weight = sin(1.61 * time) + 1.42 * glance - 1.17 * hone
      hips = V(0.023 * weight, 0.414 + 0.013 * breath, -0.063 + 0.016 * ease)
      turnHip = -0.20 - 0.064 * weight
      chest = V(0.46 - 0.043 * ease, -0.31 + 0.081 * weight, -0.075 * weight)
      face = V(
        0.006 + 0.033 * breath + 0.23 * roll - 0.11 * glance,
        0.06 + 0.39 * glance - 0.13 * fix + 0.21 * hone, 0.073 + 0.19 * fix - 0.22 * roll)
      jaw = -0.042 + 0.017 * ease + 0.074 * tension
      squint = max(pulse(t, 84, 86, 88, 92), pulse(t, 287, 289, 291, 295))
      lead = Arm(
        upper: V(-0.31, -0.72, 0.34), lower: V(1.13, 0.14, 1.01),
        wrist: -0.24 + 0.09 * breath, grip: 0.32)
      trail = Arm(
        upper: V(-1.02, -0.42, 0.36), lower: V(0.26, -0.71, 0.81),
        wrist: -0.17, grip: 0.54)
      lead.upper.x += 0.096 * ease
      lead.lower.y += 0.10 * ease
      trail.lower.x -= 0.145 * weight
      trail.wrist += 0.10 * ease
      lead.aim(
        hone, V(-0.15, -0.59, 0.21), V(1.69, 0.51, 0.29 + 0.96 * roll),
        0.31 - 0.6 * tension, 0.09 + 0.85 * tension)
      plume = V(0.209 + 0.036 * ease, -0.48 + 0.081 * weight, 0.25 + 0.08 * breath)
      tail = V(0.19 + 0.085 * breath, 0.40 + 0.16 * sin(2.35 * time), 0.13 * ease)
      spread = 0.10 + 0.068 * ease + 0.13 * roll
      flick = 0.085 * sin(3.28 * time - 1.74) + 0.24 * tension - 0.16 * fix
    }

    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge
      let h = b.impact
      let dash = b.move == .quickAttack
      let cut = b.move == .cut
      let pound = b.move == .pound
      // Match the short-announcement correction used by the slash effect.
      let loaded = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
      let delay = (cut || b.move == .scratch) ? (cut ? 6 : 10) * (1 - loaded) : 0
      let clock = h - delay * (1 - smooth(h, 5 + delay, 33))
      let release = pound ? smooth(b.contact ?? 0, 0, 5) : smooth(h, 0, delay + (cut ? 4 : 3))
      let wind = weight * (1 - release)
      let crouch = pulse(t, 14, dash ? 62 : 79, dash ? 77 : 91, dash ? 99 : 116) * wind
      let reach = smooth(t, dash ? 77 : 86, dash ? 126 : 146) * wind
      let drive = release * (1 - smooth(clock, 7, 19))
      let sweep = pulse(clock, 2, 7, 8, 18)
      let back = pulse(clock, 8, 16, 18, 27)
      let land = pulse(clock, 22, 28, 29, 37)
      let spring = dash ? b.dash * wind : b.spring * wind
      hips += V(-0.045, cut ? -0.061 : -0.091, -0.044) * crouch
      hips.y += 0.038 * spring - 0.049 * sweep - 0.078 * land
      turnHip += 0.21 * crouch - 0.32 * drive + 0.25 * back
      chest += V(0.28, 0.69, 0.13) * crouch + V(-0.26, 0.31, -0.12) * back
      chest.x += 0.29 * land
      face += V(0.12, -0.16, -0.19) * crouch + V(-0.13, 0.17, 0.09) * back
      face.x += 0.19 * land
      jaw += 0.18 * drive + 0.076 * land
      squint = max(squint, 0.61 * crouch)
      plume += V(0.19, 0.09, 0.04) * crouch + V(0.07, 0.09, -0.09) * reach
      tail += V(0.17, -0.15, 0.17) * crouch + V(0.15, 0.33, -0.18) * sweep
      spread += 0.34 * drive - 0.16 * reach + 0.17 * back
      flick += 0.29 * pulse(clock, 3, 10, 11, 21) - 0.19 * back + 0.16 * land
      tuck += spring + 0.79 * back
      stride += spring - 0.73 * back
      if cut {
        // Step into the diagonal approach. Recover on the opposite foot
        // as the hip swings past the edge and the root changes direction.
        step = pulse(t, 78, 104, 109, 127) * wind
        stride -= 0.46 * sweep
        tuck += 0.31 * sweep
      }

      if dash || b.move == .tackle {
        // Stream both blades back, lead with the low shoulder and brake
        // with the far hand. A running tackle alternates feet on each bound.
        let rush = reach + drive
        hips.z -= 0.124 * rush
        chest += V(0.36, -0.08, -0.10) * rush
        face += V(0.13, 0.09, -0.23) * rush
        plume.x += 0.22 * rush
        tail.x -= 0.18 * rush
        lead.aim(crouch, V(0.03, -0.86, 0.4), V(1.62, 0.31, 0.64), -0.31, 0.8)
        lead.aim(rush, V(-0.78, -0.21, 0.49), V(-0.51, 0.19, 0.68), 0.23, 0.34)
        trail.aim(rush, V(-1.05, 0.29, 0.43), V(-0.67, 0.42, 0.58), -0.34, 0.28)
        trail.aim(sweep, V(0.31, -0.48, 0.28), V(1.13, 0.51, 0.7), 0.1, 0.18)
        if dash {
          stride += 0.54 * drive
          tuck += 0.58 * drive
        }
        if b.move == .tackle && b.side < 0 {
          let bound = b.gallop * wind
          stride = bound * sin(b.gait * 0.5) - 0.73 * back
          tuck = (1 - cos(b.gait)) * 0.46 * bound + 0.79 * back
          chest.z += 0.21 * stride
        }
      } else {
        // Cut turns the forearm fan edge-on above the ear. Pound chambers
        // an open palm beside the cheek and strikes down with the heel.
        let high = smooth(t, cut ? 91 : 103, cut ? 138 : 157) * weight
        let raise = high * (1 - release)
        let cross = cut ? sweep : 0.62 * sweep
        chest += V(-0.29, 0.58, 0.19) * raise + V(0.19, -0.32, -0.15) * drive
        chest += V(0.19, -0.27, -0.17) * cross
        face += V(-0.14, 0.13, 0.15) * raise + V(0.14, -0.18, -0.25) * cross
        lead.aim(crouch, V(-1.02, -0.34, 0.15), V(0.41, -0.96, 0.49), -0.23, 0.76)
        // Keep the elbow high until the wrist passes the apex. Blending
        // both keys down at once would route the stroke through rest.
        lead.aim(
          high * (1 - smooth(clock, 1, 6)), V(-0.67, cut ? 0.64 : 0.27, 0.25),
          V(0.19, cut ? 1.32 : 1.03, cut ? 0.56 : 0.41), 0.24, cut ? 0.67 : 0.05)
        lead.aim(
          drive, V(1.12, cut ? 0.63 : 0.43, 0.15), V(1.55, cut ? 0.36 : -0.09, cut ? 1.31 : 0.26),
          pound ? -0.51 : -0.11, 0.08)
        lead.aim(cross, V(1.57, -0.49, 0.36), V(2.05, -0.49, 0.83), -0.26, 0.52)
        trail.aim(
          crouch + reach * (1 - crouch), V(0.48, -0.56, 0.36),
          V(1.73, 0.39, 0.47), 0.08, 0.22)
        trail.aim(drive, V(-1.05, 0.24, 0.26), V(-0.71, -0.22, 0.52), -0.29, 0.21)
      }
      lead.aim(back, V(0.15, -0.35, 0.35), V(1.28, 0.51, 0.8), 0.36, 0.84)
      trail.aim(land, V(-0.83, -0.21, 0.48), V(-0.57, -0.31, 0.52), 0.17, 0.19)
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let age = b.age
      let h = b.impact
      let hold = weight * (1 - smooth(h, 1, 23))
      if b.move == .absorb {
        // Cup the hands, part the two fans, then scoop the returning
        // parcels of light into the red throat as the chest rises.
        let draw = pulse(age, 8, 43, 48, 89) * hold
        let open = b.siphon * weight
        let close = b.restore
        let pull = pulse(h, 28, 54, 60, 85)
        hips.y -= 0.067 * draw + 0.032 * open - 0.045 * close
        chest += V(0.19, 0.18, 0.15) * draw + V(-0.12, 0.31, 0.06) * open
        chest += V(-0.42, 0.17, 0.12) * close
        face += V(0.26, -0.16, 0.16) * draw + V(-0.3, -0.18, -0.17) * close
        jaw += 0.19 * open + 0.12 * close
        tail += V(0.12, -0.13, 0.09) * open
        plume.x += 0.11 * draw + 0.23 * close
        spread += 0.36 * open - 0.11 * close
        flick += 0.18 * pulse(h, 48, 67, 71, 107)
        squint = max(squint, 0.98 * pull)
        for i in 0...1 {
          var arm = i == 0 ? lead : trail
          arm.aim(draw, V(0.42, -1.02, 0.29), V(1.96, 0.32, 0.21), 0.21, 0.78)
          arm.aim(
            open, V(0.42, i == 0 ? 0.17 : -0.25, 0.15),
            V(1.21, i == 0 ? 0.26 : 0.08, 0.91), 0.27, 0.04)
          arm.aim(close, V(0.24, -0.76, 0.34), V(2.24, 0.61, 0.6), -0.13, 0.89)
          if i == 0 { lead = arm } else { trail = arm }
        }
      } else if b.move == .bulletSeed {
        let inhale = pulse(age, 5, 28, 28, 38) * hold
        let fire = smooth(age, 27, 36) * hold
        let phase = age.truncatingRemainder(dividingBy: 6) + max(h, 0)
        let kick = pulse(phase, 0, 2, 2, 6) * fire
        hips.y -= 0.061 * fire
        chest.x += 0.22 * fire - 0.32 * inhale - 0.095 * kick
        face += V(-0.21, -0.13, -0.14) * inhale + V(0.11, -0.065, -0.08) * fire
        face.x -= 0.135 * kick
        jaw += 0.19 * inhale + 0.107 * fire + 0.17 * kick
        plume.x += 0.093 * fire - 0.064 * kick
        flick += 0.09 * kick
        lead.aim(fire, V(-0.83, -0.44, 0.28), V(0.63, -0.56, 0.51), -0.42, 0.65)
        trail.aim(fire, V(-1.21, -0.22, 0.32), V(-0.84, -0.21, 0.71), 0.15, 0.25)
      } else {
        let force = b.force * hold
        let glare = b.move == .leer ? force : 0
        let call = force - glare
        let inhale = b.charging * hold
        hips.y -= 0.048 * inhale + 0.038 * glare
        chest += V(-0.34, 0.17, 0.18) * call + V(0.32, 0.09, -0.16) * glare
        face += V(-0.23, -0.11, 0.07) * call + V(0.16, -0.18, -0.26) * glare
        jaw += (0.28 + 0.086 * sin(age * 0.19)) * call - 0.01 * glare
        squint = max(squint, 0.78 * glare)
        plume += V(0.15, -0.21, 0.11) * glare
        spread += 0.36 * call
        lead.aim(force, V(-0.46, -0.24, 0.29), V(0.62, -0.56, 0.83), -0.31, 0.6)
        trail.aim(force, V(-0.93, 0.04, 0.21), V(-0.45, -0.43, 0.65), -0.13, 0.45)
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        let slip = pulse(b.age, 49, 85, 96, 138)
        chest += V(0.28, -0.57, 0.28) * slip
        face += V(-0.14, 0.39, -0.15) * slip
        tail.y -= 0.51 * slip
        tuck = pulse(b.age, 49, 69, 75, 95)
        stride = -tuck
        return
      }

      // The flash and the physical blow can trail the HP write. Respond to
      // the individual volleys and both kicks before catching the weight.
      var delay: Float = 0
      var checks: Float = 0
      switch b.move {
      case .cut, .scratch:
        let cut = b.move == .cut
        let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        let wind = ready * (1 - smooth(b.age, 217, 262))
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - wind)
      case .bite: delay = 4
      case .poisonSting: delay = 7
      case .mudSlap: delay = 3
      case .bide: delay = 8
      case .peck: delay = 4 + (7 * (1 - smooth(b.age, 26, 73))).rounded()
      case .waterGun: delay = 2
      case .ember:
        checks = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
        delay = 10
      case .bulletSeed:
        let start = min(5, max(54, ceilf(b.age / 6) * 6) - b.age)
        let t = h - start
        checks = pulse(t, 0, 2, 2, 6) - pulse(t, 6, 8, 8, 12)
        delay = start + 12
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { checks = pulse(h, 7, 10, 12, 19) }
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 54, 119) * weight * (1 - smooth(t, 0, 6))
      let press = b.pressure * weight * (1 - smooth(h, 4, 26))
      let shudder = press * sin(0.37 * (b.age + max(0, h)))
      let blow = pulse(t, 0, 4, 5, 14)
      let thrown = pulse(t, 1, 8, 9, 18) * (1 - smooth(h, 29, 37))
      let catchFoot = pulse(t, 8, 15, 16, 25) * (1 - smooth(h, 29, 37))
      let settle = pulse(h, 23, 29, 30, 37)
      hips += V(-0.023, -0.051, -0.024) * brace
      hips.y -= 0.036 * press + 0.063 * catchFoot + 0.037 * settle
      hips.z -= 0.059 * blow
      chest += V(0.13, 0.16, -0.11) * brace + V(-0.24, 0.28, 0.17) * press
      chest += V(-0.48, 0.37, 0.29) * blow + V(0.25, -0.19, -0.22) * catchFoot
      chest += V(0.26 * abs(checks), 0.24 * checks, -0.21 * checks)
      face += V(-0.33, 0.27, 0.43) * thrown + V(0.29, -0.12, -0.13) * catchFoot
      face += V(0.16 * press, -0.21 * checks, 0.13 * shudder)
      jaw += 0.28 * blow + 0.093 * press + 0.12 * abs(checks)
      let blink = pulse(t, 0, 2, 10, 19) * (1 - smooth(h, 33, 37))
      squint = max(squint, max(0.8 * press, blink))
      plume += V(0.28, -0.37, -0.15) * thrown + V(0.16, 0.23, 0.21) * catchFoot
      tail += V(0.13, 0.54, 0.19) * thrown - V(0.07, 0.12, 0.13) * press
      spread += 0.18 * brace - 0.14 * thrown
      flick -= 0.15 * blow - 0.29 * catchFoot
      stride = -0.71 * thrown + 0.37 * settle
      tuck = 0.75 * thrown
      lead.aim(brace, V(0.18, -0.59, 0.24), V(1.73, 0.69, 0.75), -0.31, 0.74)
      trail.aim(press, V(0.32, -0.23, 0.44), V(1.71, 0.78 + 0.13 * shudder, 1.1), -0.25, 0.65)
      lead.aim(thrown, V(-0.46, 0.69, 0.25), V(0.41, 0.85, 0.51), 0.36, 0.03)
      trail.aim(thrown, V(-0.96, 0.19, 0.41), V(-0.65, -0.56, 0.83), 0.41, 0.06)
      lead.aim(catchFoot, V(0.13, -0.83, 0.32), V(1.15, -0.46, 0.47), -0.27, 0.19)

      if b.knockout {
        // Fold onto the haunches; the chin and the wilted crown fall last.
        fall = smooth(t, 7, 28)
        let wilt = smooth(t, 13, 34)
        hips += (V(-0.052, 0.273, -0.09) - hips) * fall
        chest += (V(1.02, 0.09, 0.29) - chest) * fall
        face += (V(0.78, 0.32, 0.41) - face) * wilt
        jaw += (0.042 - jaw) * fall
        squint = max(squint, fall)
        plume += (V(0.385, -0.64, 0.47) - plume) * wilt
        tail += (V(-0.046, 0.06, 0.05) - tail) * fall
        spread -= 0.09 * fall
        lead.aim(fall, V(0.13, -1.04, 0.19), V(1.02, -0.34, 0.29), -0.19, 0.19)
        trail.aim(fall, V(-0.61, -0.69, 0.21), V(-0.05, -0.29, 0.36), -0.31, 0.16)
      }
    }

    mutating func salute(_ t: Float, jump: Bool, weight: Float = 1) {
      // Short blade salute on a finishing blow, full leap and a bow
      // when MoveFinish turns the partner to the trainer.
      let rise = pulse(t, 7, 24, 33, 55) * weight
      let dip = pulse(t, 0, 9, 10, 15) * weight
      let bow = pulse(t, 36, 44, 46, 64) * weight
      let fan = pulse(t, 12, 28, 36, 54) * weight
      hips.y -= 0.065 * dip + 0.076 * bow - 0.037 * rise
      chest += V(0.31, 0.19, 0.12) * dip + V(-0.48, 0.49, 0.18) * rise
      chest += V(0.24, 0.25, -0.16) * bow
      face += V(-0.29, 0.19, -0.23) * rise + V(0.26, -0.31, 0.18) * bow
      jaw += 0.21 * fan
      squint = max(squint, bow)
      lead.aim(rise, V(0.54, 0.43, 0.42), V(1.22, 1.01, 0.87), 0.27, 0.14)
      trail.aim(rise, V(-0.72, 0.08, 0.29), V(-0.49, -0.24, 0.42), 0.37, 0.2)
      lead.aim(bow, V(0.51, -0.67, 0.24), V(2.18, 0.51, 0.31), -0.21, 0.67)
      tail += V(0.29, -0.57, -0.33) * fan
      plume += V(0.14, 0.27, 0.19) * fan + V(0.22, 0, 0.08) * dip
      spread += 0.35 * fan
      flick += 0.32 * pulse(t, 36, 47, 48, 62) * weight
      if jump {
        tuck = pulse(t, 13, 23, 28, 39)
        stride = -tuck
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 52, joints[2].name == "Pelvis_02", joints[21].name == "Crest0",
      joints[39].name == "RTailTip", joints[51].name == "RCheek"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let actor: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 7, 55, 77)
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end - 1)
      let rest: Float = b.move == .absorb ? 112 : 37
      busy = max(busy, smooth(b.age, 0, 21) * weight * (1 - smooth(b.impact, rest - 14, rest)))
      let resume = smooth(b.impact, 0, 6)
      if b.knockout && b.side != actor {
        busy = max(busy, smooth(b.impact, 0, 7))
        motion = weight + (1 - weight) * resume
      } else if !b.missed {
        // An unanswered lunge can retire with the actor still at the
        // opponent's mark. Also, an early HP write can freeze the load.
        // Ease out that residual transform before the shot disappears.
        let endHit: Float = stone ? (b.move == .rockTomb ? 55 : 43) : rest
        motion = (weight + (1 - weight) * resume) * (1 - smooth(b.impact, endHit - 12, endHit))
      }
    }
    var p = Stance(event.tick, 1 - busy)
    if let b = shot {
      if b.side != actor {
        p.defend(b, weight)
      } else {
        if b.ranged { p.cast(b, weight) } else { p.strike(b, weight) }
        if !b.ranged && !b.missed && weight < 1 {
          let retreat = 4 * weight * (1 - weight) * (1 - smooth(b.impact, 0, 6))
          p.tuck += 0.85 * retreat
          p.stride -= 0.57 * retreat
        }
        if b.knockout {
          p.salute(
            b.impact - (b.move == .absorb ? 65 : 25), jump: false,
            weight: 1 - smooth(cheer, 0, 7))
        }
      }
    } else if event.inBattle && cheer == 0 {
      let mat = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 {
        let unfold = 1 - smooth(mat, -18, -1)
        let rest: Float = hero ? 7 : 14
        let catchFoot = pulse(mat, -6, 1, 2, rest)
        p.tuck = unfold
        p.stride = -unfold
        p.chest += V(0.51, 0.56, -0.26) * unfold + V(0.31, -0.23, 0.12) * catchFoot
        p.face.x += 0.39 * unfold
        p.hips.y -= 0.084 * catchFoot
        p.spread += 0.26 * catchFoot
        p.plume.x += 0.26 * catchFoot
        // The crown checks with the hips. Let the outer leaf lift two ticks later
        // and settle before the send-out pose is released.
        p.crestLag = 0.14 * (pulse(mat, -4, 3, 3, rest) - catchFoot)
      }
    }
    if cheer > 0 {
      p.salute(cheer, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      root.tilt += 0.12 * (crouch - spring)
      root.lift += 0.28 * spring
    }
    return solve(joints, p, root, actor, Float(event.tick) / 60, motion)
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Stance, _ root: Pose, _ actor: Float, _ time: Float, _ motion: Float
  ) -> [simd_float4x4] {
    let near = -actor
    let mirror = V(1, near, near)
    let unpitch = Q(angle: -root.tilt, axis: right)
    let level = unpitch * Q(angle: -root.yaw * (1 - motion), axis: up)
    let forward = SIMD2<Float>(0.8, -0.6) * actor
    let offset = V(
      dot(root.position, SIMD2(forward.y, -forward.x)), root.lift, dot(root.position, forward))
    let correction = Q(angle: -root.yaw, axis: up).act(offset * (motion - 1))
    let travel = offset * V(motion, 0, motion)
    let lift = root.lift * motion

    // Work in a level frame. The pose already supplies the vault and
    // the return hop. Keep the small load/inhale lifts on the ground.
    let release = smooth(lift, 0.055, 0.119)
    let airborne = max(release, p.tuck)
    let plant = (1 - smooth(length(travel), 0.18, 0.34)) * (1 - airborne)
    let sink = min(lift, 0.064) * (1 - release)
    let pelvis = turn(V(0.16 + 0.1 * p.tuck, near * p.turnHip, 0))
    let spine = turn((p.chest + V(0.53 * root.tilt, 0, 0) * motion) * mirror)
    let face = turn(p.face * mirror + V(0.29 * root.tilt, -0.68 * root.yaw, 0) * motion)
    var center = p.hips * V(near, 1, 1) - up * sink
    // Bound the horizontal reach before lowering the pelvis to the
    // shorter leg. A deep split must never stretch a shin or float a toe.
    var targets = [V]()
    var rotations = Array(repeating: Q(angle: 0, axis: up), count: j.count)
    rotations[2] = pelvis
    rotations[9] = spine
    rotations[13] = simd_slerp(spine, face, 0.41)
    rotations[14] = face
    rotations[15] = face * Q(angle: max(-0.056, p.jaw), axis: right)
    let alive = 1 - p.fall
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let sign = s * near
      let k = i == 0 ? 3 : 6
      let foot = k + 2
      let socket = pelvis.act(j[k].pivot - j[2].pivot)
      let base = V(0.292 * s, j[foot].pivot.y - sink, -0.032 + 0.109 * sign)
      let advance: Float = sign > 0 ? p.step : 0
      let anchor = plant * (1 - advance)
      let yaw = Q(angle: -root.yaw * motion * anchor, axis: up)
      var ankle = yaw.act(base - anchor * travel)
      let step = sign * p.stride
      let lift = max(0, p.tuck * (0.109 + 0.029 * sign) + 0.042 * abs(step))
      ankle.y += lift + 0.095 * advance
      ankle.z += 0.112 * step + 0.073 * advance
      ankle.x -= s * 0.057 * p.tuck
      let reach = length(j[k + 1].pivot - j[k].pivot) + length(j[foot].pivot - j[k + 1].pivot)
      let flat = (ankle - center - socket) * V(1, 0, 1)
      let span = min(length(flat), 0.336)
      ankle -= flat * (1 - span / max(0.0001, length(flat)))
      center.y = min(center.y, ankle.y - socket.y + sqrt(reach * reach - span * span - 0.0001))
      targets.append(ankle)
      let toe = 0.26 * p.tuck - 0.16 * step
      rotations[foot] = yaw * turn(V(toe, -0.31 * s + 0.16 * s * p.tuck, -0.055 * s * p.tuck))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let leading = s == near
      let k = i == 0 ? 3 : 6
      let a = i == 0 ? 10 : 16
      let b = 26 + 13 * i
      let hip = center + pelvis.act(j[k].pivot - j[2].pivot)
      let reach = targets[i] - hip
      let d = length(reach)
      let axis = reach / d
      let pole = V(s * (0.43 + 0.39 * p.fall), 0, 1)
      let out = normalize(pole - dot(pole, axis) * axis)
      let u = j[k + 1].pivot - j[k].pivot
      let v = j[k + 2].pivot - j[k + 1].pivot
      let along = (length_squared(u) + d * d - length_squared(v)) / (2 * d)
      let knee = along * axis + sqrt(max(0, length_squared(u) - along * along)) * out
      rotations[k] = Q(from: normalize(u), to: normalize(knee))
      rotations[k + 1] = Q(from: normalize(v), to: normalize(reach - knee))
      let foot = rotations[k + 2]
      rotations[b + 9] = foot * turn(V(-0.23 * p.tuck, -s * 0.1 * p.tuck, 0))
      rotations[b + 10] = foot * turn(V(-0.17 * p.tuck, s * 0.09 * p.tuck, s * 0.14 * p.tuck))

      // Undo each link's baked azimuth before aiming it, so the blades
      // stay on the outside of the wrist as the elbow passes the ribs.
      let arm = leading ? p.lead : p.trail
      func aim(_ link: Int, _ v: V) -> Q {
        let shaft = normalize(j[link + 1].pivot - j[link].pivot)
        return turn(V(0, -s * v.x, s * v.y)) * Q(angle: v.z, axis: right)
          * Q(from: shaft, to: right * s)
      }
      rotations[a] = aim(a, arm.upper)
      var forearm = aim(a + 1, arm.lower)
      var hand = forearm * turn(V(-0.14 * arm.grip, -s * 0.26, s * arm.wrist))
      for f in 0...1 {
        let hook: Float = f == 0 ? 1 : -1
        rotations[b + 7 + f] =
          hand
          * turn(
            V(
              0, s * hook * (0.18 * arm.grip - 0.07),
              -s * arm.grip * (0.79 - 0.12 * hook)))
      }
      if leading && p.fall > 0 {
        // Three-point catch. Hinge the whole forearm about the elbow,
        // bringing the hooked knuckle to the same plane as the two feet
        // even as the battle recoil tips forward. Keep the final KO lift.
        let shoulder =
          center + pelvis.act(j[9].pivot - j[2].pivot)
          + spine.act(j[a].pivot - j[9].pivot)
        let elbow = shoulder + rotations[a].act(j[a + 1].pivot - j[a].pivot)
        let claw = V(s * 622, 640, 363) / 768
        let lever =
          forearm.act(j[a + 2].pivot - j[a + 1].pivot)
          + hand.act(j[b + 7].pivot - j[a + 2].pivot)
          + rotations[b + 7].act(claw - j[b + 7].pivot)
        let hinge = Q(angle: -s * arm.lower.x, axis: up).act(s * front)
        let horizontal = dot(lever, cross(up, hinge))
        let contact = asin(max(-1, (0.002 - sink - elbow.y) / hypotf(horizontal, lever.y)))
        let adjust = min(0.31, max(-0.22, contact - atan2f(lever.y, horizontal)))
        let bend = Q(angle: adjust * smooth(p.fall, 0.52, 0.93), axis: hinge)
        forearm = bend * forearm
        hand = bend * hand
        rotations[b + 7] = bend * rotations[b + 7]
        rotations[b + 8] = bend * rotations[b + 8]
      }
      rotations[a + 1] = forearm
      rotations[a + 2] = hand
      for f in 0...2 {
        let lane = Float(1 - f)
        let ripple = 0.058 * alive * sin(4.38 * time + lane * 0.64 + s)
        let edge =
          forearm
          * turn(
            V(
              0.16 * lane + 0.34 * p.flick,
              -s * lane * p.spread, -0.18 * s * lane))
        rotations[b + 1 + f] = edge
        rotations[b + 4 + f] = edge * turn(V(ripple + p.flick, -0.38 * s * lane * p.spread, 0))
      }
      let side = s * near
      let fan = turn(p.tail * mirror + V(side * 0.056, -s * (0.09 + 0.21 * p.spread), s * 0.14))
      rotations[19 + i] = fan
      let lag = 0.18 * alive * sin(2.35 * time - 1.2 + side * 0.36)
      rotations[b] = fan * turn(V(p.flick * 0.72, near * lag - 0.11 * s, -s * 0.13))
      // The atlas is fixed in the dex pass. Narrow the actual socket
      // around its sloping lid line without moving the cheek seam.
      let lid = normalize(V(-0.43, 0, s * 0.9))
      rotations[b + 11] = face * Q(angle: -0.124 * p.squint, axis: lid)
      rotations[b + 12] = face * Q(angle: 0.159 * p.squint, axis: lid)
    }

    // Release the midrib progressively from the head's aim. The end
    // continues through the reversal after the base has checked its fall.
    for i in 0..<5 {
      let f = Float(i) / 4
      let bend = sin(3.28 * time - 2.6 * f) * alive
      let sweep = sin(1.61 * time - 2.1 * f) * alive
      let pitch = 0.085 * bend + p.flick * f + p.crestLag
      let wave = V(pitch, 0.18 * sweep, 0.16 * bend) * f
      let target = turn((p.plume + wave) * mirror)
      rotations[21 + i] = simd_slerp(face, target, min(1, 0.51 + 1.6 * f))
    }

    // Absolute orientations, parent-relative pivots. Only the root
    // translates. Remove the pitch that Field will apply after skinning.
    var result = [simd_float4x4]()
    result.reserveCapacity(j.count)
    for (index, joint) in j.enumerated() {
      let q = level * rotations[index]
      let pivot = SIMD4<Float>(joint.pivot, 1)
      let pos =
        joint.parent < 0
        ? SIMD4(level.act(center + joint.pivot - j[2].pivot) + unpitch.act(correction), 1)
        : result[joint.parent] * pivot
      var m = simd_float4x4(q)
      m.columns.3 = pos - SIMD4(q.act(joint.pivot), 0)
      result.append(m)
    }
    return result
  }
}
