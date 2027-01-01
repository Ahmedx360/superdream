import simd

// skin296.mjs, in +Z forward space. Choreograph the near side as +X, then
// reflect the performance (including the knot and the footwork) for the ally.
enum MakuhitaRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ angles: V) -> Q {
    Q(angle: angles.y, axis: up) * Q(angle: angles.x, axis: right) * Q(angle: angles.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Directions out of the shoulder and elbow in the chest frame. The
  // coloured cuff follows the wrist, leaving a soft hinge at the sleeve.
  private struct Arm {
    var upper, lower: V
    var roll, shrug: Float
    var scrape: Float = 0

    init(_ upper: V, _ lower: V, _ roll: Float = 0, _ shrug: Float = 0) {
      self.upper = upper
      self.lower = lower
      self.roll = roll
      self.shrug = shrug
    }

    mutating func aim(_ w: Float, _ target: Arm) {
      upper += (target.upper - upper) * w
      lower += (target.lower - lower) * w
      roll += (target.roll - roll) * w
      shrug += (target.shrug - shrug) * w
    }

    static let screen = Arm(V(0.46, -0.28, 0.86), V(-0.41, 0.61, 0.77), -0.25, 0.23)
    static let chamber = Arm(V(0.84, -0.53, -0.29), V(-0.07, 0.37, 0.92), 0.19, 0.07)
    static let salute = Arm(V(0.71, 0.73, 0.14), V(0.05, 0.98, 0.28), -0.14, 0.35)
    static let inward = Arm(V(0.36, -0.38, 0.89), V(-0.39, 0.06, 0.93), 0.12, 0.12)
  }

  private struct Foot {
    var travel = V.zero
    var heel: Float = 0
    var fan: Float = 0
  }

  private struct Motion {
    var shift, pelvis, chest, face, knot: V
    var pouch, smile, squint, spread: Float
    var lead, rear: Arm
    var step = Foot(), back = Foot()
    var offset = V.zero

    // Settle into the ring, test the guard, lift a leg out to the side,
    // stamp. The shoulder and head check the fall before the cloth tips.
    init(_ tick: Int, _ idle: Float) {
      let t = Float(tick % 360)
      let phase = t * (.pi / 90)
      let breath = sin(phase - 0.56)
      let weight = sin(phase * 1.5)
      let lag = sin(phase - 1.28)
      let pat = pulse(t, 45, 57, 59, 76) * idle
      let answer = pulse(t, 70, 82, 83, 103) * idle
      let brace = pulse(t, 154, 183, 188, 218) * idle
      let lean = pulse(t, 184, 223, 246, 267) * idle
      let high = pulse(t, 198, 230, 242, 259) * idle
      let stamp = pulse(t, 249, 262, 264, 285) * idle
      let nod = pulse(t, 253, 269, 271, 294) * idle
      let toss = pulse(t, 268, 285, 288, 314) * idle
      let tap = pat + answer
      shift = V(0.035 * weight - 0.078 * lean, -0.008 + 0.014 * breath, 0.012 * lag)
      shift.y += 0.024 * high - 0.042 * brace - 0.058 * stamp
      pelvis = V(0, -0.072 - 0.045 * weight, 0.135 * high - 0.018 * weight)
      chest = V(0.10 - 0.044 * breath, -0.14 + 0.09 * weight, -0.054 * weight)
      chest += V(0.16 * brace + 0.22 * stamp, 0.21 * (answer - pat), 0.24 * lean - 0.12 * stamp)
      face = V(0.016 + 0.037 * lag, -0.038 * weight, -0.029 * breath)
      face += V(0.105 * tap + 0.14 * brace + 0.29 * nod, -0.12 * lean, 0.13 * lean)
      knot = V(-0.072 * lag - 0.14 * high + 0.29 * nod - 0.23 * toss, 0.083 * weight, -0.15 * lean)
      // Let the tied ends fan out after the nod and fold back after the knot.
      let open = pulse(t, 256, 272, 274, 297) * idle
      let fold = pulse(t, 271, 288, 291, 314) * idle
      spread = 0.063 * sin(phase - 1.6) + 0.16 * open - 0.13 * fold
      pouch = 0.065 * breath + 0.083 * stamp - 0.094 * tap
      squint = 0.09 * breath + 0.49 * nod + 0.6 * pulse(t, 118, 122, 124, 130)
      smile = 0.05 * lag + 0.10 * tap
      lead = Arm(V(0.56, -0.47, 0.70 + 0.17 * weight), V(-0.36, 0.43 + 0.13 * lag, 0.88), 0.14)
      rear = Arm(V(0.86, -0.54, 0.26), V(-0.13, 0.56 - 0.15 * breath, 0.84), -0.16)
      lead.aim(pat, .inward)
      rear.aim(answer, .inward)
      lead.aim(lean, Arm(V(0.91, 0.22, 0.21), V(0.55, 0.64, 0.55), 0.27, 0.24))
      rear.aim(lean, Arm(V(0.78, -0.63, 0.09), V(0.07, 0.01, 0.98)))
      lead.aim(stamp, Arm(V(0.76, -0.59, 0.31), V(0.25, -0.28, 0.96)))
      step.travel = V(0.055, 0.154, 0.035) * high
      step.fan = 0.16 * high
      step.heel = 0.12 * high
    }

    mutating func enter(_ t: Float, _ end: Float) {
      let tuck = pulse(t, 0, 7, 12, end)
      let land = pulse(t, end - 6, end + 1, end + 3, end + 14)
      let snap = pulse(t, end, end + 6, end + 7, end + 17)
      shift.y -= 0.066 * land
      step.travel += V(0.01, 0.115, 0.06) * tuck
      back.heel += 0.42 * tuck
      chest += V(0.15, 0.41, 0.16) * tuck + V(0.31, -0.13, -0.07) * land
      face.x += 0.26 * land
      knot.x += 0.41 * snap - 0.26 * land
      spread += 0.19 * snap
      lead.aim(tuck, .salute)
      rear.aim(tuck, .chamber)
      lead.aim(land, .inward)
      rear.aim(land, .inward)
    }

    // Sink low and rock back onto the trailing leg. The cartridge can
    // pause here indefinitely. Only confirmed contact releases the palms.
    mutating func strike(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge
      let h = b.impact
      let move = b.move.rawValue
      let lift = move == "vital throw" || b.move == .pound
      let flurry = move == "arm thrust" || b.move == .bide || b.move == .doubleKick
      let reverse = move == "reversal"
      let dash = b.move == .quickAttack
      let fast = dash || b.move == .doubleKick || b.move == .bite
      let rush: Float = fast ? 47 : b.move == .bide ? 72 : 103
      let start = smooth(t, 7, rush * 0.78) * weight
      let press = smooth(t, rush - 14, fast ? 91 : 165) * weight
      let snap = smooth(b.contact ?? 0, 0, b.move == .tackle && b.side > 0 ? 3 : 5)
      let coil = start * (1 - snap)
      let sink = pulse(t, 6, rush * 0.76, rush, rush + 38) * weight * (1 - snap)
      let approach = press * (1 - snap)
      let drive = snap * (1 - smooth(h, 6, 17))
      let finish = pulse(h, 3, 10, 11, 20)
      let leap = pulse(h, 9, 17, 18, 28)
      let land = pulse(h, 23, 29, 30, 37)
      shift += V(-0.047, -0.048, -0.065) * sink
      shift.y -= 0.056 * land
      pelvis.y += 0.19 * coil - 0.115 * drive
      chest += V(0.22, 0.31, 0.09) * sink + V(0.09, 0.29, -0.03) * approach
      face += V(0.14, -0.12, -0.12) * coil
      lead.aim(coil, .chamber)
      rear.aim(coil, .screen)
      squint += 0.56 * coil + 0.76 * drive
      smile -= 0.15 * coil
      pouch += 0.14 * sink - 0.12 * drive + 0.065 * finish
      knot.x += 0.16 * sink - 0.38 * drive + 0.43 * finish - 0.21 * leap
      spread += 0.15 * coil - 0.22 * drive + 0.22 * land

      if b.move == .tackle && b.side < 0 {
        // Follow the two changes of direction of the opponent's run.
        let swing = cos(b.gait * 0.5) * b.gallop * weight
        let stride = sin(b.gait * 0.5) * b.gallop * weight
        step.travel += V(0, 0.112, 0.12 * swing) * max(0, stride)
        back.travel += V(0, 0.112, -0.12 * swing) * max(0, -stride)
        chest.y += 0.25 * swing
        lead.upper.z -= 0.46 * swing
        rear.upper.z += 0.46 * swing
      } else {
        let air = pulse(t, rush, rush + 18, rush + 31, rush + 61) * weight * (1 - snap)
        step.travel += V(0.024, 0.102, 0.066) * air
        back.travel += V(0.014, 0.06, -0.056) * air
        back.heel += 0.48 * air
      }

      if lift {
        // Get under the belt with both mitts. Scoop through and fling
        // over the near shoulder, one arm carrying the load a tick longer.
        let scoop = Arm(V(0.51, -0.64, 0.59), V(0.14, -0.22, 0.98), 0.41)
        let hoist = pulse(h, 0, 8, 10, 20)
        lead.aim(approach, scoop)
        rear.aim(approach, scoop)
        shift.y -= 0.033 * approach
        chest.x += 0.16 * approach
        chest += V(0.17, -0.24, 0.09) * drive + V(-0.39, -0.46, -0.24) * hoist
        face += V(-0.39, -0.34, -0.19) * hoist
        lead.aim(drive, .inward)
        rear.aim(drive, .inward)
        lead.aim(hoist, .salute)
        rear.aim(pulse(h, 2, 9, 12, 22), Arm(V(0.64, 0.38, 0.69), V(-0.27, 0.91, 0.35), 0.18, 0.22))
        back.heel += 0.38 * hoist
        knot.x -= 0.27 * hoist
      } else if flurry {
        // Tsuppari. Alternating palms, then the rising two-hand shove.
        let first = snap * (1 - smooth(h, 5, 10))
        let second = pulse(h, 5, 10, 11, 16)
        let push = pulse(h, 11, 17, 19, 27)
        let slap = Arm(V(0.31, -0.22, 0.96), V(-0.38, 0.19, 0.94), -0.28, 0.22)
        let thrust = Arm(V(0.21, 0.06, 0.99), V(-0.51, 0.41, 0.79), 0.27, 0.15)
        chest += V(0.24, -0.42, -0.14) * first + V(0.19, 0.65, 0.14) * second
        chest += V(0.14, 0.14, 0) * push
        lead.aim(first, slap)
        rear.aim(first, .chamber)
        lead.aim(second, .chamber)
        rear.aim(second, slap)
        lead.aim(push, thrust)
        rear.aim(push, thrust)
        back.heel += 0.37 * first + 0.29 * push
        step.heel += 0.36 * second
        knot.z += 0.28 * (first - second)
        face.x -= 0.19 * push
      } else {
        // Tackle drives the whole shoulder into the opponent. Reversal
        // winds down even further before unwinding across the body.
        let sweep = b.move == .cut || b.move == .scratch || reverse
        if reverse {
          chest += V(0.22, 0.24, 0.15) * coil
          face.x += 0.21 * coil
          lead.aim(coil, Arm(V(0.79, -0.65, -0.14), V(0.32, -0.57, 0.77)))
        }
        let punch = Arm(V(0.36, -0.21, 0.92), V(-0.46, dash ? 0.12 : 0.35, 0.87), -0.33, 0.17)
        lead.aim(drive, punch)
        rear.aim(drive, .chamber)
        chest += V(dash ? 0.17 : 0.28, -0.39, -0.12) * drive
        face += V(0.10, -0.23, -0.06) * drive
        if sweep {
          chest += V(-0.16, -0.26, 0.14) * finish
          lead.aim(finish, Arm(V(0.35, 0.25, 0.89), V(-0.32, 0.49, 0.81), 0.31, 0.24))
          rear.aim(finish, Arm(V(0.75, -0.42, 0.47), V(0.55, 0.06, 0.88)))
        } else {
          chest += V(0.04, 0.04, -0.06) * finish
          rear.aim(0.84 * finish, .inward)
        }
        back.heel += 0.31 * drive
      }
      step.travel += V(0, 0.054, 0.04) * leap
      back.travel += V(0.013, 0.069, -0.036) * leap
      chest += V(-0.12, 0.11, 0.1) * leap + V(0.23, 0, 0) * land
      face.x += 0.16 * land
      knot.x += 0.21 * land
    }

    // Put the dash through actual footfalls. Field translates the entire
    // actor along a continuous path. Take up the difference locally during
    // the plants, including a late HP write held on the last step.
    mutating func advance(_ b: BattleBeat, _ stage: V, _ w: Float) {
      let t = b.performanceAge
      let h = b.impact
      let snap = smooth(b.contact ?? 0, 0, 5)
      let home = smooth(h, 7, 30)
      let fade = (1 - w) * (1 - smooth(h, 0, 5))
      let bound = 4 * w * (1 - w) * (1 - snap)
      func arc(_ a: Float, _ d: Float) -> Float {
        let u = min(1, max(0, (t - a) / (d - a)))
        return 4 * u * (1 - u)
      }
      if b.move == .tackle && b.side < 0 {
        let first = smooth(t, 92, 128)
        let next = smooth(t, 134, 167)
        let last = smooth(t, 173, 203)
        let bank = 0.052 * first - 0.164 * next + 0.112 * last
        let air = arc(92, 128) + arc(134, 167) + 0.79 * arc(173, 203)
        let reach = 0.346 * first + 0.534 * next + 0.16 * last
        let run = V(bank, 0.139 * air, reach) * (w * (1 - snap))
        offset = run + V(0, 0, 1.49) * (snap * (1 - home)) - stage
        offset.y += 0.12 * sin(.pi * snap) + 0.16 * sin(.pi * home) + 0.18 * bound
      } else if b.move == .tackle || b.move.rawValue == "arm thrust"
        || b.move.rawValue == "vital throw" || b.move.rawValue == "reversal"
      {
        let reach = (0.79 * smooth(t, 99, 176) + 0.77 * smooth(t, 140, 181)) * w
        let rise: Float = b.move == .tackle ? 0.43 : 0.195
        let jump = rise * arc(99, 181) * (1 - snap) * w
        let push = reach + (1.67 - reach) * snap
        offset = V(0, jump, push * (1 - home)) - stage
        offset.y += 0.096 * sin(.pi * snap) + 0.27 * sin(.pi * home) + 0.18 * bound
      } else {
        offset -= V(stage.x * fade, stage.y * fade, min(0, stage.z) + max(0, stage.z) * fade)
        offset.y += 0.15 * bound
        if b.move == .pound || b.move == .cut {
          offset.y += 0.088 * sin(.pi * snap)
        }
        if b.move == .pound || b.move == .bide || b.move == .scratch || b.move == .cut {
          offset.y += 0.049 * pulse(h, 22, 26, 27, 32)
        }
        if b.move == .pound {
          // The stage starts moving home a tick before its return arc.
          offset.y += 0.013 * pulse(h, 7, 8, 9, 13)
        }
      }
    }

    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      if b.move == .focusEnergy || b.move.rawValue == "bulk up" || b.move.rawValue == "belly drum" {
        // Three quick slaps against the bib. Brace wider with each breath,
        // then stamp and pull both elbows back to swell the chest.
        let flex = Arm(V(0.95, 0.19, 0.13), V(-0.12, 0.96, 0.24), 0.46, 0.24)
        var draw: Float = 0
        var hit: Float = 0
        for i in 0..<3 {
          let a = 46 + Float(i) * 24
          let strength = (0.6 + Float(i) * 0.2) * w
          let pull = pulse(t, i == 0 ? 7 : a - 19, a - 5, a - 3, a + 5) * strength
          let slap = pulse(t, a - 4, a + 4, a + 6, a + 17) * strength
          if i != 1 {
            lead.aim(pull, flex)
            lead.aim(slap, .inward)
          }
          if i != 0 {
            rear.aim(pull, flex)
            rear.aim(slap, .inward)
          }
          draw += pull
          hit += slap
        }
        let stamp = pulse(t, 108, 115, 117, 128) * w
        let show = pulse(t, 110, 131, 153, 194) * w
        let lift = pulse(t, 82, 102, 104, 113) * w
        step.travel += V(0.06, 0.159, 0.045) * lift
        shift.x -= 0.075 * lift
        shift.y += 0.025 * draw - 0.048 * hit - 0.055 * stamp
        chest.x += 0.24 * hit - 0.16 * draw - 0.21 * show + 0.26 * stamp
        face.x += 0.15 * hit - 0.21 * show
        knot.x += 0.22 * draw - 0.17 * hit + 0.22 * stamp
        spread += 0.22 * hit - 0.16 * show
        pouch += 0.145 * draw - 0.17 * hit + 0.21 * show
        lead.aim(show, flex)
        rear.aim(show, flex)
        smile += 0.14 * show
        squint += 0.77 * hit
      } else if b.move == .sandAttack || b.move == .mudSlap || b.move == .mudSport {
        // Dig in with a low sweeping mitten, sling the grit up past
        // the other cheek. The rear foot stays on the ground.
        let a: Float = b.move == .mudSlap ? 40 : b.move == .mudSport ? 70 : 55
        let dig = pulse(t, 6, a - 8, a, a + 21) * w
        let fling = pulse(t, a, a + 23, a + 32, a + 81) * w
        let kick = pulse(t, a - 3, a + 12, a + 16, a + 34) * w
        shift += V(0.041, -0.054, 0.045) * dig
        chest += V(0.37, 0.27, -0.29) * dig + V(-0.12, -0.51, 0.18) * fling
        face += V(0.31, 0.24, -0.23) * dig + V(-0.15, -0.19, 0.18) * fling
        step.travel += V(0.03, 0.105, 0.107 * kick) * kick
        step.fan += 0.33 * kick * kick
        knot += V(0.25, 0.41, 0.16) * kick - V(0.21, 0.16, 0) * fling
        lead.aim(dig, Arm(V(0.42, -0.79, 0.38), V(0.21, 0.19, 0.97), 0.37))
        lead.scrape = dig
        rear.aim(dig, .salute)
        lead.aim(fling, Arm(V(0.51, 0.32, 0.85), V(-0.31, 0.60, 0.81), -0.33, 0.24))
        rear.aim(fling, .chamber)
      } else if b.move == .rockThrow || b.move == .rockTomb {
        let a: Float = b.move == .rockTomb ? 106 : 70
        let raise = pulse(t, 11, a, a + 6, a + 45) * w
        let heave = pulse(t, a + 5, a + 39, a + 47, a + 94) * w
        lead.aim(raise, .salute)
        rear.aim(raise, b.move == .rockTomb ? .salute : .chamber)
        lead.aim(heave, .inward)
        rear.aim(heave, .inward)
        chest += V(-0.23, 0.29, 0.09) * raise + V(0.35, -0.26, -0.08) * heave
        face.x += 0.22 * heave - 0.24 * raise
        back.heel += 0.32 * heave
        knot.x += 0.36 * pulse(t, a + 37, a + 51, a + 53, a + 76) * w
      } else {
        let call = max(b.force, pulse(t, 15, 74, 97, 161)) * w
        let narrow = b.move == .leer || b.move == .block || b.targetsSelf
        shift.y -= 0.041 * call
        chest.x += (narrow ? 0.29 : -0.19) * call
        face.x += (narrow ? 0.22 : -0.26) * call
        squint += (narrow ? 1 : -0.55) * call
        smile += (narrow ? -0.12 : 0.17) * call
        let fan = Arm(V(0.94, 0.09, 0.23), V(0.55, 0.37, 0.79), 0.31, 0.26)
        lead.aim(call, narrow ? .screen : fan)
        rear.aim(call, narrow ? .chamber : fan)
        pouch += 0.16 * call
        spread += 0.18 * call
      }
    }

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let delay: Float
      switch b.move {
      case .cut, .scratch:
        let cut = b.move == .cut
        let armed = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - armed)
      case .mudSlap: delay = 3
      case .poisonSting: delay = 7
      case .peck, .bite: delay = 4
      case .waterGun: delay = 2
      case .ember: delay = 10
      case .doubleKick: delay = b.knockout ? 7 : 19
      case .bide: delay = 8
      default: delay = 0
      }
      let h = b.impact - delay
      let guardUp = b.status || b.move == .absorb ? b.pressure : smooth(t, 29, b.ranged ? 87 : 139)
      let block = b.targetsSelf ? 0 : guardUp * w * (1 - smooth(h, 0, 5))
      let pull = b.move == .absorb ? block * smooth(t, 116, 209) : 0
      let shake = pull * sin((t + max(0, h)) * 0.54)
      shift += V(-0.016, -0.037, -0.028) * block
      chest += V(0.19, 0.27, -0.11) * block + V(-0.28 * pull, 0.09 * shake, 0.04 * shake)
      face += V(0.17 * block - 0.31 * pull, -0.13 * block, 0.13 * shake)
      lead.aim(block, .screen)
      rear.aim(block, .screen)
      lead.aim(pull, Arm(V(0.86, -0.31, 0.48), V(0.41, -0.42, 0.81)))
      squint += 0.64 * block
      smile -= 0.12 * block
      if b.missed {
        let duck = pulse(b.age, 43, 79, 93, 136)
        chest += V(-0.22, -0.45, -0.28) * duck
        face.z -= 0.22 * duck
        step.travel += V(0.05, 0.127, 0.04) * duck
        rear.aim(duck, .salute)
        return
      }
      var low: Float = 0
      if b.move == .doubleKick && !b.knockout { low = pulse(b.impact, 7, 10, 12, 19) }
      if b.move == .ember || b.move == .bide {
        let a = pulse(b.impact, 1, 3, 3, 7)
        let b = pulse(b.impact, 5, 7, 7, 11)
        chest += V(-0.14 * (a + b), 0.27 * (a - b), 0.18 * (a - b))
        knot.z += 0.37 * (b - a)
      }
      // Pack down under a vertical hit. On a lateral blow the head
      // whips back and the mitts trail the torso on the way down.
      let crush = b.move == .pound || b.move == .rockTomb
      let shock = pulse(h, 0, 4, 5, 13)
      let whip = pulse(h, 1, 7, 8, 15)
      let fall = pulse(h, 7, 14, 15, 23) + 0.71 * low
      let land = pulse(b.impact, 26, 32, 33, 37)
      let recover = 1 - smooth(b.impact, 29, 37)
      let sink = fall * recover + 0.56 * land
      shift.y += (crush ? -0.058 : 0.015) * shock - 0.048 * sink
      chest += V(crush ? 0.42 : -0.46, 0.37, 0.24) * shock + V(0.28, -0.19, -0.16) * sink
      face += V(crush ? 0.47 : -0.37, 0.34, 0.29) * whip + V(0.25, -0.09, 0.04) * sink
      knot += V(0.31, -0.4, -0.28) * shock + V(-0.39, 0.38, 0.28) * fall * recover
      spread += 0.24 * whip - 0.14 * sink
      pouch -= 0.19 * shock - 0.092 * sink
      squint += 1.04 * whip + low
      smile -= 0.17 * shock
      lead.aim(whip, Arm(V(0.85, 0.45, -0.2), V(0.46, 0.75, 0.35), -0.26, 0.22))
      rear.aim(whip, Arm(V(0.98, -0.15, 0.05), V(0.74, 0.15, 0.64), 0.38))
      lead.aim(sink, Arm(V(0.81, -0.59, 0.06), V(0.26, -0.39, 0.88)))
      step.travel += V(0.02, 0.113, 0.06) * whip
      back.heel += 0.29 * whip
      if b.knockout {
        // Sit down into the haunches, lose the guard, and let the knot
        // flop over the forehead once the chin has sunk into the bib.
        let drop = smooth(h, 10, 24)
        let limp = smooth(h, 14, 29)
        let nod = pulse(h, 21, 28, 30, 41)
        shift += (V(-0.024, -0.093, -0.014) - shift) * drop
        pelvis += (V(0, 0.04, 0.02) - pelvis) * drop
        chest += (V(0.62, -0.21, 0.26) - chest) * drop
        face += (V(0.92 + 0.17 * nod, -0.06, 0.37) - face) * limp
        knot += (V(0.31 * nod - 0.09, -0.26, 0.18) - knot) * limp
        spread += (0.19 - spread) * limp
        squint += (1 - squint) * limp
        smile += (-0.17 - smile) * limp
        pouch *= 1 - limp
        lead.aim(drop, Arm(V(0.85, -0.58, 0.12), V(0.46, -0.36, 0.81), -0.29))
        rear.aim(drop, Arm(V(0.83, -0.37, 0.42), V(0.36, 0.24, 0.87), 0.28))
      }
    }

    mutating func cheer(_ t: Float, _ hold: Float) {
      // Gather the mitts, throw both in the air, then give a wrestler's
      // bow. The near arm comes back up for the victory salute.
      let dip = pulse(t, 0, 9, 10, 17)
      let jump = pulse(t, 9, 20, 28, 41)
      let bow = pulse(t, 32, 45, 47, 58)
      let show = max(hold, pulse(t, 47, 58, 66, 80))
      let bounce = pulse(t, 39, 48, 49, 61)
      shift.y -= 0.052 * dip + 0.059 * bow
      chest.x += 0.23 * dip - 0.25 * jump + 0.34 * bow - 0.14 * show
      chest.z += 0.13 * jump - 0.14 * show
      face.x += 0.16 * dip - 0.26 * jump + 0.39 * bow - 0.14 * show
      knot.x += 0.15 * dip - 0.31 * jump + 0.41 * bounce
      spread -= 0.22 * jump - 0.18 * bow
      smile += 0.18 * jump + 0.14 * show
      step.travel += V(0.06, 0.13, 0.04) * jump
      back.heel += 0.41 * jump
      lead.aim(dip, .inward)
      rear.aim(dip, .inward)
      lead.aim(jump, .salute)
      rear.aim(jump, .salute)
      lead.aim(bow, .inward)
      rear.aim(bow, .inward)
      lead.aim(show, .salute)
      rear.aim(show, .chamber)
    }
  }

  private static func arm(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ a: Arm, _ root: V, _ q: inout [Q]
  ) {
    let mirror = V(s, 1, 1)
    let upper = normalize(j[i + 2].pivot - j[i + 1].pivot)
    let lower = normalize(j[i + 3].pivot - j[i + 2].pivot)
    q[i] = q[1] * turn(V(0, -s * 0.57 * a.upper.z, s * a.shrug))
    q[i + 1] = q[1] * Q(from: upper, to: normalize(mirror * a.upper))
    q[i + 2] = q[1] * Q(from: lower, to: normalize(mirror * a.lower))
    let waist = root + q[0].act(j[1].pivot - j[0].pivot)
    let socket = waist + q[1].act(j[i].pivot - j[1].pivot)
    let shoulder = socket + q[i].act(j[i + 1].pivot - j[i].pivot)
    let elbow = shoulder + q[i + 1].act(j[i + 2].pivot - j[i + 1].pivot)
    // A mitten covers most of the lower link. Constrain the direction
    // to its centre on the elbow arc, keeping the tangent of the stroke.
    // The cuff can press into the pouch but must pass outside the cheek.
    let reach: Float = 0.245
    var pad = q[i + 2].act(lower)
    func limit(_ axis: V, _ projection: Float) {
      let along = dot(axis, pad)
      guard along < projection else { return }
      let k = min(0.98, projection)
      let tangent = pad - axis * along
      let fallback = abs(axis.x) < 0.9 ? right : front
      let direction =
        length_squared(tangent) > 1e-8 ? normalize(tangent) : normalize(cross(axis, fallback))
      pad = axis * k + direction * sqrt(1 - k * k)
    }
    func clear(_ center: V, _ radius: Float) {
      let delta = elbow - center
      let d = length(delta)
      limit(delta / d, (radius * radius - d * d - reach * reach) / (2 * reach * d))
    }
    clear(waist + q[3].act(V(0, 0.045, 0)), 0.717)
    let neck = waist + q[1].act(j[2].pivot - j[1].pivot)
    clear(neck + q[2].act(V(0, 0.20, 0.019)), 0.608)
    // Allow the full knuckle radius on falls. On the sand sweep we
    // roll onto the flatter edge (bottom rows at 329 and 334 in packed Y).
    let radius: Float = 0.232 - (s > 0 ? 0.017 : 0.023) * a.scrape
    limit(up, (radius - elbow.y) / reach)
    q[i + 2] = Q(from: q[i + 2].act(lower), to: pad) * q[i + 2]
    q[i + 3] = q[i + 2] * Q(angle: s * a.roll, axis: lower)
    q[i + 4] = simd_slerp(q[i], q[i + 1], 0.5)
    q[i + 5] = simd_slerp(q[i + 1], q[i + 2], 0.5)
  }

  private struct Leg {
    let i: Int
    let hip, thigh, shin, ankle, pole: V
    let ball, heel: Q

    init(_ j: [RescueJoint], _ i: Int, _ s: Float, _ foot: Foot, _ pelvis: Q, _ near: Bool) {
      self.i = i
      hip = pelvis.act(j[i].pivot - j[0].pivot)
      thigh = j[i + 1].pivot - j[i].pivot
      shin = j[i + 2].pivot - j[i + 1].pivot
      ball = Q(angle: s * foot.fan, axis: up)
      heel = ball * Q(angle: foot.heel, axis: right)
      let lever = j[i + 3].pivot - j[i + 2].pivot
      let mark = j[i + 2].pivot + V(s * 0.014, 0, near ? 0.038 : -0.038)
      ankle = mark + foot.travel * V(s, 1, 1) + ball.act(lever) - heel.act(lever)
      pole = normalize(V(s * 0.54, 0, 1))
    }

    func ceiling(_ root: V) -> Float {
      let d = ankle - root - hip
      let reach = length(thigh) + length(shin) - 0.0001
      return ankle.y - hip.y + sqrt(max(0, reach * reach - d.x * d.x - d.z * d.z))
    }

    func solve(_ root: V, _ q: inout [Q]) {
      let line = ankle - root - hip
      let d = length(line)
      let axis = line / d
      let a2 = length_squared(thigh)
      let b2 = length_squared(shin)
      let along = (a2 - b2 + d * d) / (2 * d)
      let arc = normalize(pole - axis * dot(pole, axis)) * sqrt(max(0, a2 - along * along))
      let knee = axis * along + arc
      q[i] = Q(from: normalize(thigh), to: normalize(knee))
      q[i + 1] = Q(from: normalize(shin), to: normalize(line - knee))
      q[i + 2] = heel
      q[i + 3] = ball
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 37, joints[4].name == "Knot", joints[17].name == "L_Mitt",
      joints[33].name == "R_Ball"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let won = !hero && event.finish?.won == false
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let end: Float = hero ? 27 : 25
    var busy = max(pulse(cheer, 0, 9, 63, 80), won ? 1 : 0)
    var weight: Float = 0
    if let b = beat {
      let last: Float =
        b.move == .absorb
        ? 425
        : b.move == .rockThrow || b.move == .rockTomb ? 381 : b.status ? b.statusDuration - 1 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, last - 42, last)
      busy = max(busy, smooth(b.age, 0, 16) * weight * (1 - smooth(b.impact, 19, 37)))
      if b.knockout {
        let hold = smooth(b.impact, 0, 7)
        busy = max(busy, b.side == side ? hold * (1 - smooth(b.impact, 76, 89)) : hold)
      }
    } else if event.inBattle {
      busy = max(busy, pulse(entry, -1, 5, end, end + 18))
    }
    var m = Motion(event.tick, 1 - busy)
    var tilt: Float = 0
    var yaw: Float = 0
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: side)
      tilt = stage.tilt
      yaw = stage.yaw
      let x = dot(stage.position, V2(-0.6, -0.8) * side)
      let z = dot(stage.position, V2(0.8, -0.6) * side)
      let cast = b.ranged || b.move.rawValue == "bulk up" || b.move.rawValue == "belly drum"
      if b.side != side {
        m.receive(b, weight)
      } else if cast {
        m.cast(b, weight * (1 - smooth(b.impact, 0, 32)))
      } else {
        m.strike(b, weight)
      }
      if !b.missed {
        let plant = b.side == side ? cast : b.status
        if plant {
          // All torso sway and lift for these moves comes from the legs.
          m.offset -= V(x, stage.lift, z)
        } else if b.side == side {
          m.advance(b, V(x, stage.lift, z), weight)
        }
      }
      if b.knockout && b.side == side && (!hero || event.finish == nil) {
        let t = (b.impact - 34) * 1.5
        m.cheer(t, won ? smooth(t, 55, 78) : 0)
        m.offset.y += 0.22 * sin(.pi * smooth(t, 13, 39))
      }
    } else if event.inBattle {
      m.enter(entry, end)
      if won { m.cheer(0, 1) }
    }
    if cheer > 0 {
      m.cheer(cheer, 0)
      // MoveFinish supplies the jump. Complete the change of facing
      // entirely in flight and absorb its ground tilt in the knees.
      let turn = smooth(cheer, 13, 39)
      let spring = sin(Float.pi * turn)
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (dip - spring)
      yaw -= 1.38 * (smooth(cheer, 4, 45) - turn) + 0.22 * spring
    }

    let mirror = V(1, near, near)
    var q = Array(repeating: Q(angle: 0, axis: up), count: joints.count)
    q[0] = turn(m.pelvis * mirror)
    q[1] = turn(m.chest * mirror)
    q[2] = turn(m.face * mirror)
    q[3] = simd_slerp(q[0], q[1], 0.5)
    q[34] = q[3] * Q(angle: m.pouch, axis: right)
    // 35 and 36 stay level over the insteps while the heels peel up.
    q[4] = q[2] * turn(m.knot * mirror * 0.52)
    q[9] = q[2] * Q(angle: m.smile, axis: right)
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let a = 5 + 2 * i
      let fan = turn(m.knot * mirror * 0.42 + V(0, 0, -s * m.spread))
      q[a] = q[4] * fan
      q[a + 1] = q[a] * fan
      q[10 + i] = q[2] * Q(angle: -s * 0.24 * m.squint, axis: front)
      q[12 + i] = q[2] * Q(angle: s * (0.41 * m.pouch + 0.051 * m.squint), axis: up)
    }

    let lead = Leg(joints, hero ? 30 : 26, near, m.step, q[0], true)
    let rear = Leg(joints, hero ? 26 : 30, -near, m.back, q[0], false)
    var root = joints[0].pivot + m.shift * V(near, 1, 1)
    root.y = min(root.y, lead.ceiling(root), rear.ceiling(root))
    lead.solve(root, &q)
    rear.solve(root, &q)
    arm(joints, 14, 1, hero ? m.rear : m.lead, root, &q)
    arm(joints, 20, -1, hero ? m.lead : m.rear, root, &q)

    // Field applies pitch then yaw about the ground after skinning.
    // Return the level-footed solution in the frame before those rotations.
    let undo = Q(angle: -tilt, axis: right) * Q(angle: -yaw, axis: up)
    var matrices = [simd_float4x4]()
    matrices.reserveCapacity(joints.count)
    for (i, j) in joints.enumerated() {
      let rotation = undo * q[i]
      let base =
        j.parent < 0 ? SIMD4(undo.act(root + m.offset), 1) : matrices[j.parent] * SIMD4(j.pivot, 1)
      var matrix = simd_float4x4(rotation)
      matrix.columns.3 = base - SIMD4(rotation.act(j.pivot), 0)
      matrices.append(matrix)
    }
    return matrices
  }
}
