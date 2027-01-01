import simd

// The dex pose faces +Z. The lead hand is the one nearest the battle camera.
// In a guard the hips and chest are quarter-turned, the eyes still on target.
enum MachopRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func feintSweep(_ t: Float, hold: Float = 0) -> Float {
    0.36 * pulse(t, 178, 190, 192 + hold, 219)
  }

  // Directions from shoulder to elbow, then elbow to wrist, in the
  // fighter's frame (+x out on either arm). The wrist can pronate separately.
  private struct Arm {
    var upper, lower: V
    var roll, grip, shrug: Float

    init(_ upper: V, _ lower: V, _ roll: Float = 0, _ grip: Float = 1, _ shrug: Float = 0) {
      self.upper = upper
      self.lower = lower
      self.roll = roll
      self.grip = grip
      self.shrug = shrug
    }

    mutating func aim(_ w: Float, _ a: Arm) {
      upper += (a.upper - upper) * w
      lower += (a.lower - lower) * w
      roll += (a.roll - roll) * w
      grip += (a.grip - grip) * w
      shrug += (a.shrug - shrug) * w
    }
  }

  private struct Step {
    var offset = V.zero
    var pitch: Float = 0
    var heel: Float = 0
    var sweep: Float = 0
  }

  private struct Motion {
    var shift, belt, chest, look, tail: V
    var jaw, blink, focus: Float
    var lead, rear: Arm
    var step = Step(), back = Step()

    init(_ tick: Int, _ idle: Float) {
      // Shift between the feet twice, fake a jab on the third transfer,
      // check the guard with the other glove, then reset with a long breath.
      let t = Float(tick % 318)
      let beat = t * (2 * .pi / 106)
      let breath = sin(beat - 0.46)
      let rock = sin(beat * 2 / 3)
      let jab = pulse(t, 171, 181, 183, 198) * idle
      let draw = pulse(t, 143, 166, 168, 180) * idle
      let check = pulse(t, 218, 241, 248, 279) * idle
      let sink = (pulse(t, 17, 38, 42, 68) + pulse(t, 258, 281, 284, 310)) * idle
      shift = V(0.029 * rock, -0.069 + 0.016 * breath - 0.026 * sink, 0.013 * rock)
      shift.z += 0.045 * jab - 0.024 * draw
      belt = V(0.028, -0.18 + 0.051 * rock - 0.14 * jab, -0.032 * rock)
      chest = V(0.087 - 0.047 * breath, -0.29 + 0.089 * rock, -0.066 * rock)
      chest += V(0.14, -0.18, -0.09) * jab + V(-0.08, 0.13, 0.08) * draw
      look = V(0.047 + 0.038 * sin(beat - 1.1), 0.044 * rock, 0.033 * breath)
      look += V(0.095, 0.088, -0.10) * check + V(-0.05, 0.025, -0.065) * jab
      tail = V(0.13 * sin(beat - 1.34), 0.24 * cos(beat * 2 / 3), 0.04 * rock)
      tail.y += feintSweep(t) * idle
      jaw = -0.085 + 0.035 * breath + 0.09 * sink - 0.07 * jab
      blink = pulse(t, 70, 73, 75, 79) + pulse(t, 253, 256, 258, 262)
      focus = 0.24 + 0.32 * draw + 0.44 * jab
      lead = Arm(V(0.52, -0.76, 0.43), V(-0.21, 0.61 + 0.12 * breath, 0.78), 0.12, 0.97)
      rear = Arm(V(0.65, -0.78, -0.04), V(-0.03, 0.77 - 0.084 * breath, 0.68), -0.14, 0.92)
      lead.upper.z += 0.12 * rock - 0.35 * draw
      rear.upper.x += 0.15 * breath
      lead.aim(jab, Arm(V(0.43, -0.31, 0.85), V(-0.36, 0.36, 0.87), -0.49, 1, 0.18))
      rear.aim(check, Arm(V(0.84, -0.55, 0.05), V(0.04, 0.93, 0.41), 0.19, 0.7, 0.21))
      back.heel = 0.19 * jab
    }

    // Lean over the back leg before the step. Keep the shoulder loaded
    // until the HP write or a timeout, then let the hand overtake it.
    mutating func strike(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let h = b.impact
      let move = b.move.rawValue
      let chop = move == "karate chop" || b.move == .cut || b.move == .pound
      let kick = move == "low kick" || b.move == .doubleKick || b.move == .scratch
      let fast = b.move == .quickAttack
      let counter = b.move == .bide
      let double = b.move == .doubleKick
      let start: Float = double ? 26 : fast ? 73 : counter ? 87 : 99
      let end: Float = double ? 65 : fast ? 123 : counter ? 145 : 171
      let load = pulse(t, 5, start * 0.72, start, start + 26) * w
      let approach = smooth(t, start - 14, end) * w
      let hook = b.move == .tackle && b.side > 0
      let span: Float = hook ? 3 : counter ? 9 : double ? 7 : b.move == .pound ? 4 : 5
      let snap = smooth(b.contact ?? 0, 0, span)
      let hold = 1 - smooth(h, 0, 8)
      let cock = max(load, approach) * (1 - snap)
      let rush = approach * (1 - snap)
      let chamber = load * hold
      shift += V(-0.048, -0.09, -0.058) * chamber
      belt.y += 0.34 * cock
      chest += V(0.27, 0.64, 0.16) * chamber + V(0.05, 0.48, 0.08) * rush
      look += V(0.13, -0.08, -0.06) * chamber
      tail += V(0.22, -0.48, 0) * cock
      focus += 0.78 * max(chamber, rush)
      jaw -= 0.12 * chamber
      rear.aim(cock, Arm(V(0.37, -0.6, 0.68), V(-0.36, 0.68, 0.69), 0.26))
      lead.aim(cock, Arm(V(0.67, -0.53, -0.54), V(0.08, 0.51, 0.84), 0.16, 0.98, 0.15))
      back.heel += 0.26 * rush
      if b.move == .tackle && b.side < 0 {
        // Alternate pushing legs on the two bounds in the foe's run-in.
        let phase = b.gait * 0.5
        let stride = b.gallop * w * (1 - snap)
        let swing = cos(phase) * stride
        let pass = sin(phase) * stride
        step.offset += V(0, max(0, pass) * 0.108, 0.13 * swing - 0.09 * stride)
        back.offset += V(0, max(0, -pass) * 0.108, -0.13 * swing + 0.09 * stride)
        step.offset.y += 0.065 * max(0, -swing)
        back.offset.y += 0.065 * max(0, swing)
        chest.y += 0.34 * swing
        lead.upper.z -= 0.49 * swing
        rear.upper.z += 0.45 * swing
      } else {
        let bound = pulse(t, start, start + 23, end - 17, end) * w * (1 - snap)
        step.offset += V(0.02, 0.115, 0.054) * bound
        back.offset += V(0, 0.093, -0.083) * bound
        back.pitch += 0.41 * bound
      }

      let last: Float = double && !b.knockout ? 19 : counter ? 12 : 7
      let hit = snap * (1 - smooth(h, last + 1, last + 10))
      let through = pulse(h, last - 3, last + 2, last + 3, last + 13)
      let hop = pulse(h, last + 1, last + 8, last + 10, double && !b.knockout ? 33 : 28)
      let land = double && !b.knockout ? pulse(h, 30, 33, 34, 37) : b.landing
      blink *= 1 - max(cock, hit)
      focus += 0.75 * hit
      jaw += 0.34 * hit
      if kick {
        // Fold the knee in tight, scythe the instep out, then fold it
        // back as the second foot comes up. A lethal low kick ends here.
        let high = double && !b.knockout ? pulse(h, 13, 19, 20, 27) : 0
        let low = snap * (1 - smooth(h, 8, double ? 13 : 16))
        let raise = pulse(h, 6, 13, 14, 19) * (double && !b.knockout ? 1 : 0)
        let tuck = rush + pulse(h, 8, 12, 13, 19)
        let reach = max(low, high)
        step.offset += V(0.046, 0.155, 0.032) * tuck
        step.offset += (double ? V(-0.23, 0.1546, 0.265) : V(-0.16, 0.19, 0.35)) * low
        step.pitch -= 0.51 * low
        step.sweep += (double ? -0.14 : 0.47) * low
        back.offset += V(0.01, 0.11, 0.09) * raise + V(-0.23, 0.148, 0.39) * high
        back.sweep -= 0.46 * high
        back.pitch -= 0.72 * high
        shift += V(-0.065, 0.01, 0.018) * low + V(0.071, 0, 0.052) * high
        belt.y += -0.34 * low + 0.62 * high
        chest += V(-0.52, 0.68, 0.29) * low + V(-0.56, -0.46, -0.27) * high
        look.x += 0.13 * reach
        lead.aim(low, Arm(V(0.93, -0.25, -0.36), V(0.73, 0.04, 0.56), 0.52, 0.61))
        lead.aim(high, Arm(V(0.84, -0.31, -0.28), V(0.09, 0.91, 0.57), 0.17))
        rear.aim(high, Arm(V(0.98, 0.09, -0.25), V(0.84, -0.11, 0.38), 0.23, 0.41))
        tail += V(0.28, 0.58, 0) * (low - high)
      } else {
        // The ridge of the open hand leads a descending chop. A straight
        // punch finishes palm down, with the other elbow past the ribs.
        let drop = chop ? hit : 0
        let reach = hit - 0.22 * through
        shift += V(0.028, -0.032, 0.093) * hit
        belt.y -= 0.28 * hit
        chest += V(0.31, -0.41, -0.12) * hit + V(0.14, -0.18, -0.055) * through
        look += V(0.16, 0.06, -0.09) * hit
        if chop {
          lead.aim(rush, Arm(V(0.97, 0.42, 0.2), V(0.03, 0.92, 0.44), 0.34, 0.06, 0.27))
        }
        let drive =
          hook || fast
          ? Arm(V(0.82, -0.44, 0.42), V(-0.63, 0.04 - 0.21 * through, 0.81), -0.54, 1, 0.14)
          : Arm(
            V(0.13, -0.18 - 0.43 * drop, 0.94),
            V(-0.29, -0.16 - 0.27 * through, 0.98), chop ? 0.33 : -0.81, chop ? 0.045 : 1, 0.14)
        lead.aim(max(0, reach) + (hook ? 0.29 * rush : 0), drive)
        rear.aim(
          hit,
          counter
            ? Arm(V(0, -0.12, 1), V(-0.13, -0.06, 1), 0.15, 0.14)
            : Arm(V(0.56, -0.67, -0.49), V(-0.09, 0.38, 0.94), 0.24))
        back.heel += 0.42 * hit
        tail += V(0.09, 0.55, 0) * through
      }
      step.offset += V(0, 0.045, 0.038) * hop
      back.offset += V(0, 0.067, 0.042) * hop
      shift.y -= 0.09 * land
      chest += V(-0.22, 0.26, 0.13) * hop + V(0.21, 0.04, 0) * land
      look.x += 0.15 * land - 0.11 * hop
      tail.x += 0.22 * hop - 0.24 * land
      lead.aim(hop, Arm(V(0.81, -0.28, 0.49), V(-0.29, 0.52, 0.85), -0.15, 0.68))
      rear.upper.z -= 0.36 * hop
    }

    mutating func cast(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let power = max(b.force, pulse(t, 24, 87, 137, 203)) * w
      if b.move == .focusEnergy || b.move.rawValue == "bulk up" {
        // Breathe in through the fists, drive the elbows apart with each
        // of the three jets in MovePsyche, stamp, then hold the flex.
        var pull: Float = 0
        var burst: Float = 0
        for i in 0..<3 {
          let a = 46 + 24 * Float(i)
          let strength = (0.56 + 0.22 * Float(i)) * w
          pull += strength * pulse(t, i == 0 ? 6 : a - 20, a - 5, a - 2, a + 6)
          burst += strength * pulse(t, a - 2, a + 6, a + 8, a + 18)
        }
        let lock = pulse(t, 108, 129, 151, 192) * w
        let stamp = pulse(t, 108, 114, 116, 130) * w
        let open = max(burst, lock)
        shift.y += 0.043 * burst - 0.094 * pull - 0.096 * stamp
        chest += V(0.29, 0.29, -0.05) * pull + V(-0.21, 0.2, 0.08) * open
        look.x += 0.25 * pull - 0.21 * burst
        lead.aim(pull, Arm(V(0.33, -0.76, 0.58), V(-0.48, 0.58, 0.69), 0.28, 1, 0.19))
        rear.aim(pull, Arm(V(0.38, -0.77, 0.57), V(-0.47, 0.54, 0.71), 0.28, 1, 0.19))
        let flex = Arm(V(0.96, -0.26 + 0.39 * lock, 0.03), V(-0.17, 0.93, 0.25), 0.43, 1, 0.24)
        lead.aim(open, flex)
        rear.aim(open, flex)
        back.heel += 0.34 * burst
        step.offset.y += 0.126 * pulse(t, 89, 101, 105, 112) * w
        jaw += 0.42 * burst - 0.13 * pull
        focus += power
        tail.x += 0.38 * pull - 0.2 * burst
      } else if b.move == .rockThrow || b.move == .rockTomb {
        let tomb = b.move == .rockTomb
        let heave = pulse(t, 15, 68, tomb ? 228 : 100, tomb ? 292 : 156) * w
        let pitch = (tomb ? pulse(t, 230, 270, 279, 353) : pulse(t, 76, 112, 115, 169)) * w
        let raise = Arm(V(0.91, 0.5, 0.02), V(0.11, 1, 0.21), 0.34, 0.09, 0.3)
        lead.aim(heave, raise)
        if tomb { rear.aim(heave, raise) }
        let push = Arm(V(0.32, -0.27, 1), V(-0.23, -0.47, 0.89), -0.41, 0.16)
        lead.aim(pitch, push)
        if tomb { rear.aim(pitch, push) }
        chest += V(-0.24, 0.48, 0.09) * heave + V(0.45, -0.33, -0.19) * pitch
        shift.y -= 0.078 * pitch
        look.x += -0.27 * heave + 0.23 * pitch
        jaw += 0.31 * pitch
        tail.y -= 0.45 * pitch
      } else if b.move == .leer {
        chest += V(0.24, 0.16, -0.06) * power
        look += V(0.14, 0.04, -0.14) * power
        focus += 1.1 * power
        jaw -= 0.15 * power
        let curl = pulse(t, 91, 103, 105, 117) + pulse(t, 121, 133, 136, 151)
        lead.aim(power, Arm(V(0.43, -0.52, 0.79), V(-0.09, 0.31, 0.95), 0.95, 0.18 + 0.67 * curl))
        rear.aim(power, Arm(V(0.68, -0.79, -0.29), V(-0.43, 0.19, 0.86), 0.3))
      } else {
        let rise = smooth(t, 51, 93)
        let brace = b.targetsSelf
        let fan = Arm(V(0.88, -0.46, 0.11), V(0.27, 0.66, 0.78), 0.47, brace ? 1 : 0.21)
        let cast = Arm(V(0.42, -0.45, 0.83), V(-0.16, 0.24, 0.96), -0.17, 0.11)
        lead.aim(power, brace ? fan : cast)
        rear.aim(power, fan)
        shift.y -= 0.066 * power
        chest.x += (0.31 - 0.45 * rise) * power
        look.x -= 0.14 * power
        jaw += 0.36 * power
        tail.x += 0.24 * power
      }
    }

    mutating func react(_ b: BattleBeat, _ w: Float) {
      let time = b.performanceAge
      let double = b.move == .doubleKick
      let delay: Float
      switch b.move {
      case .cut, .mudSlap: delay = 3
      case .scratch: delay = 2
      case .bite: delay = 4
      case .poisonSting: delay = 7
      case .bide: delay = 8
      case .doubleKick: delay = b.knockout ? 7 : 19
      default: delay = 0
      }
      let h = b.impact - delay
      let ready = b.ranged ? (b.targetsSelf ? 0 : b.pressure) : smooth(time, 46, 122)
      let guardUp = ready * w * (1 - smooth(h, 0, 6))
      let block = Arm(V(0.56, -0.48, 0.71), V(-0.35, 0.87, 0.48), -0.32, 1, 0.21)
      lead.aim(guardUp, block)
      rear.aim(guardUp, block)
      shift += V(-0.027, -0.046, -0.045) * guardUp
      chest += V(0.18, 0.17, -0.04) * guardUp
      look.x += 0.13 * guardUp
      focus += 0.73 * guardUp
      if b.move == .absorb {
        // Strain against the pull. The grip gives out one hand at a time.
        let drain = guardUp * smooth(time, 98, 214)
        let shake = sin(Float.pi * (time + max(0, h)) / 9)
        let reach = Arm(V(0.58, -0.31, 0.76), V(0.08, -0.19, 0.93), 0.26, 0.19)
        lead.aim(drain, reach)
        rear.aim(drain * smooth(time, 160, 249), reach)
        chest.z += drain * shake * 0.062
        jaw += 0.24 * drain
        tail.x -= 0.43 * drain
      }
      if b.missed {
        let slip = pulse(b.age, 42, 83, 87, 139)
        chest += V(-0.27, -0.53, -0.32) * slip
        look.z += 0.18 * slip
        step.offset += V(0, 0.13, 0.076) * slip
        rear.aim(slip, Arm(V(0.99, 0, 0.11), V(0.79, -0.12, 0.59), 0, 0.37))
      }
      let low = double && !b.knockout ? pulse(b.impact, 7, 10, 12, 19) : 0
      let shock = pulse(h, 0, 4, 5, 13)
      let fling = pulse(h, 2, 7, 8, 16)
      let catchWeight = pulse(h, 8, 14, 15, 18)
      let recover = pulse(b.impact, 19, 25, 26, 33) * (double ? 0 : 1)
      let land = pulse(b.impact, 28, 33, 33, 37)
      let crush = b.move == .rockTomb || b.move == .pound
      shift += V(-0.033, crush ? -0.11 : 0.03, -0.042) * shock
      shift.y -= 0.112 * catchWeight + 0.055 * land + 0.062 * low
      chest += V(crush ? 0.53 : -0.43, 0.46, 0.31) * shock
      chest += V(0.38, -0.16, -0.23) * (catchWeight + low) + V(-0.14, 0.14, 0) * recover
      look += V(crush ? 0.43 : -0.48, 0.48, 0.24) * fling
      look.x += 0.34 * (catchWeight + low) + 0.15 * land
      jaw += 0.43 * shock + 0.19 * catchWeight
      blink = max(blink, pulse(h, 0, 2, 8, 14), low)
      lead.aim(fling, Arm(V(0.89, 0.27, -0.29), V(0.58, 0.79, 0.24), -0.21, 0.15, 0.19))
      rear.aim(fling, Arm(V(0.99, -0.13, 0.24), V(0.78, 0.17, 0.59), 0.22, 0.28))
      lead.aim(catchWeight, Arm(V(0.52, -0.85, 0.02), V(0.17, -0.4, 0.87), -0.26, 0.5))
      step.offset += V(0, 0.073, 0.042) * fling
      back.offset += V(0, 0.082, 0.047) * recover
      tail += V(-0.31, -0.54, 0) * fling + V(0.32, 0.34, 0) * catchWeight
      if b.knockout {
        // Buckle onto the legs and lose the guard. The head nods a beat
        // after the shoulders stop. Stay down through the recall flash.
        let drop = smooth(h, 11, 27)
        let limp = smooth(h, 16, 32)
        let nod = pulse(h, 23, 31, 32, 41)
        shift += (V(-0.028, -0.221, -0.025) - shift) * drop
        belt += (V(0.07, -0.11, 0.02) - belt) * drop
        chest += (V(0.86, -0.16, 0.23) - chest) * drop
        look += (V(1.13 + 0.22 * nod, 0.13, 0.31) - look) * limp
        jaw += (0.021 - jaw) * limp
        blink = max(blink, smooth(h, 7, 11))
        lead.aim(drop, Arm(V(0.77, -0.64, 0.17), V(0.33, -0.57, 0.76), -0.48, 0.42))
        rear.aim(drop, Arm(V(0.79, -0.42, 0.38), V(0.24, -0.43, 0.89), 0.12, 0.22))
        tail += (V(-0.29, -0.44, 0) - tail) * limp
      }
    }

    mutating func cheer(_ t: Float) {
      let dip = pulse(t, 0, 9, 10, 17) + pulse(t, 36, 44, 45, 54)
      let pop = pulse(t, 10, 23, 26, 40)
      let show = pulse(t, 32, 45, 61, 80)
      shift.y -= 0.092 * dip
      chest += V(0.26, 0.13, 0) * dip + V(-0.22, 0.29, 0.18) * pop
      look.x += 0.18 * dip - 0.28 * pop
      jaw += 0.37 * pop + 0.13 * show
      blink = max(blink, 0.98 * pop)
      lead.aim(pop, Arm(V(0.73, 0.65, 0.19), V(0.19, 1, 0.11), 0.29, 1, 0.28))
      rear.aim(pop, Arm(V(0.83, -0.42, -0.31), V(0.48, 0.52, 0.7), -0.28))
      step.offset += V(0, 0.137, 0.057) * pop
      back.offset += V(0.06, 0.076, -0.034) * pop
      back.pitch += 0.31 * pop
      tail.x += 0.27 * dip - 0.37 * pop
      // Check one biceps, then answer the trainer with a double flex.
      let flex = Arm(V(0.98, 0.05, 0.09), V(-0.23, 0.94, 0.16), 0.4, 1, 0.21)
      lead.aim(show, flex)
      rear.aim(pulse(t, 43, 54, 63, 80), flex)
      look.y += 0.63 * pulse(t, 36, 48, 49, 62)
      chest.y += 0.34 * show
    }

    mutating func holdWin(_ w: Float) {
      // On a loss MoveFinish doesn't expose a jump clock for the foe.
      // Keep the winning arm up during the trainer's return.
      lead.aim(w, Arm(V(0.96, 0.19, 0.13), V(-0.19, 0.95, 0.2), 0.42, 1, 0.2))
      rear.aim(w, Arm(V(0.79, -0.68, -0.11), V(-0.47, 0.34, 0.82), 0.52))
      chest.y += 0.31 * w
      look.x -= 0.16 * w
      jaw += 0.13 * w
    }
  }

  // B,C,D,E are ring, middle, index, little. Fold across the actual
  // knuckle row. A rolls over the first two fingers after the pads tuck.
  private static func hand(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ arm: Arm, _ q: inout [Q]
  ) {
    let along = normalize(j[i + 4].pivot - j[i + 3].pivot)
    let palm = s * normalize(cross(along, j[i + 9].pivot - j[i + 12].pivot))
    let across = s * cross(palm, along)
    q[i] = q[i - 1] * Q(angle: s * arm.roll, axis: along)
    let grip = min(1, max(0, arm.grip))
    for k in 0..<4 {
      let b = i + 3 + k * 3
      let first: Float = k == 2 ? 1.12 : k == 3 ? 1.34 : 1.23
      let curl = min(1, grip * (k == 3 ? 1.14 : k == 2 ? 0.97 : 1.04))
      q[b] = q[i] * Q(angle: -s * first * curl, axis: across)
      q[b + 1] = q[b] * Q(angle: -s * 1.29 * curl, axis: across)
      q[b + 2] = q[b + 1] * Q(angle: -s * 1.06 * curl, axis: across)
    }
    let thumb = normalize(j[i + 2].pivot - j[i + 1].pivot)
    let wrap = smooth(grip, 0.18, 0.94)
    let base = normalize(along * 0.73 + palm * 0.68 - across * 0.12)
    let tip = normalize(along * 0.24 - across - palm * 0.19)
    let rest = Q(angle: 0, axis: up)
    q[i + 1] = q[i] * simd_slerp(rest, Q(from: thumb, to: base), wrap)
    q[i + 2] = q[i] * simd_slerp(rest, Q(from: thumb, to: tip), wrap)
  }

  private static func arm(
    _ j: [RescueJoint], _ i: Int, _ s: Float, _ a: Arm, _ q: inout [Q]
  ) {
    let mirror = V(s, 1, 1)
    q[i] = q[12] * turn(V(0, -s * 0.26 * a.upper.z, s * a.shrug))
    let upper = normalize(j[i + 2].pivot - j[i + 1].pivot)
    let lower = normalize(j[i + 3].pivot - j[i + 2].pivot)
    let shoulder = Q(from: upper, to: normalize(mirror * a.upper))
    // Keep the glove clear of the cheek even as the spine folds under a
    // blow. Limit the angle at the elbow using the triangle from elbow to
    // the centre of the fist and the centre of the skull.
    var aim = normalize(mirror * a.lower)
    let head = q[12].act(j[13].pivot - j[i].pivot) + q[13].act(V(0, 0.226, 0.061))
    let elbow =
      q[i].act(j[i + 1].pivot - j[i].pivot) + shoulder.act(j[i + 2].pivot - j[i + 1].pivot)
    let d = head - elbow
    let axis = normalize(d)
    let limit = (length_squared(d) + 0.36 * 0.36 - 0.387 * 0.387) / (0.72 * length(d))
    let projection = dot(axis, aim)
    if projection > limit {
      let tangent = normalize(aim - axis * projection)
      aim = axis * limit + tangent * sqrt(max(0, 1 - limit * limit))
    }
    let hinge = Q(from: lower, to: shoulder.inverse.act(aim))
    q[i + 1] = shoulder
    q[i + 2] = shoulder * hinge
    hand(j, i + 3, s, a, &q)
  }

  private struct Leg {
    let hip, ankle: V
    let thigh, shin: V
    let foot, toe: Q
    let pole: V
    let i: Int

    init(_ j: [RescueJoint], _ i: Int, _ s: Float, _ lead: Bool, _ step: Step, _ belt: Q) {
      self.i = i
      hip = belt.act(j[i].pivot - j[0].pivot)
      thigh = j[i + 1].pivot - j[i].pivot
      shin = j[i + 2].pivot - j[i + 1].pivot
      let yaw = s * ((lead ? 0.15 : 0.46) + step.sweep)
      toe = turn(V(step.pitch, yaw, 0))
      foot = toe * Q(angle: step.heel, axis: right)
      // Rock about the ball of the foot. Counter-rotate the toe pad to
      // leave its three foremost sole samples on the same patch of turf.
      let lever = j[i + 3].pivot - j[i + 2].pivot
      let height = j[i + 2].pivot.y
      let mark = V(s * 0.229, height + 0.001, lead ? 0.087 : -0.093)
      // During takeoff the toe pitches down before the heel has cleared.
      // Limit pitch penetration using the extreme packed toe and heel.
      let sole = max(height, -toe.act(V(0, -height, 0.246)).y, -toe.act(V(0, -height, -0.115)).y)
      let lift = max(step.offset.y, sole - height)
      ankle = mark + V(s * step.offset.x, lift, step.offset.z) + toe.act(lever) - foot.act(lever)
      pole = turn(V(0, s * (lead ? 0.37 : 0.57), 0)).act(right)
    }

    // Lower the common root if a planted ankle would otherwise be out of reach.
    func ceiling(_ root: V) -> Float {
      let d = ankle - root - hip
      let span = length(thigh) + length(shin) - 0.001
      return ankle.y - hip.y + sqrt(max(0, span * span - d.x * d.x - d.z * d.z))
    }

    func solve(_ root: V, _ q: inout [Q]) {
      let a = length(thigh)
      let b = length(shin)
      let target = ankle - root - hip
      let d = min(a + b - 0.0002, max(abs(a - b) + 0.0002, length(target)))
      let axis = normalize(target)
      let along = (a * a - b * b + d * d) / (2 * d)
      let knee = axis * along + normalize(cross(axis, pole)) * sqrt(max(0, a * a - along * along))
      q[i] = Q(from: normalize(thigh), to: normalize(knee))
      q[i + 1] = Q(from: normalize(shin), to: normalize(d * axis - knee))
      q[i + 2] = foot
      q[i + 3] = toe
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[0].name == "Hips", joints[11].parent == 0,
      joints[51].name == "LUpperLid", joints[59].name == "Iris"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let near = -side
    let beat = event.inBattle ? event.shot : nil
    let cheer = event.finish?.cheer ?? 0
    var busy = pulse(cheer, 0, 12, 57, 80)
    var weight: Float = 0
    if let b = beat {
      let end: Float =
        b.move == .absorb
        ? 425
        : b.move == .rockTomb || b.move == .rockThrow ? 381 : b.status ? b.statusDuration - 1 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 43, end)
      busy = max(busy, smooth(b.age, 0, 18) * weight * (1 - smooth(b.impact, 18, 37)))
    }
    var m = Motion(event.tick, 1 - busy)
    var tipLag: Float = 0
    var offset = V.zero
    var tilt: Float = 0
    var yaw: Float = 0
    if let b = beat {
      var stage = Pose(position: .zero, yaw: 0)
      b.apply(&stage, actor: side)
      tilt = stage.tilt
      let z = dot(stage.position, V2(0.8, -0.6) * side)
      if b.side != side {
        m.react(b, weight)
        if b.status && !b.missed {
          offset = V(0, -stage.lift, -z)
          yaw = stage.yaw
        }
      } else if (b.ranged && b.move.rawValue != "low kick") || b.move.rawValue == "bulk up" {
        m.cast(b, weight * (1 - smooth(b.impact, 0, 27)))
        // Focus Energy's jets already have their own stage motion. Plant
        // the soles and put the recoil through the legs and shoulders.
        if !b.missed {
          yaw = stage.yaw
          offset = V(0, -stage.lift, -z)
        }
      } else {
        m.strike(b, weight)
        if b.move == .doubleKick {
          // MoveCounter places the two sparks on opposite sides of the
          // target. Pull the hips back as each sole travels through one.
          let low = pulse(b.impact, 0, 7, 8, 13)
          let high = b.knockout ? 0 : pulse(b.impact, 13, 19, 20, 27)
          yaw = stage.yaw
          offset.x -= 0.11 * low
          offset.z -= 0.18 * low + 0.26 * high
        } else if b.move == .pound || (b.move == .tackle && !hero) {
          // There is still a short dash between the HP write and impact.
          // Clear both soles, then catch the lunge on the leading foot.
          offset.y += 0.092 * sin(.pi * b.smash)
        }
        if !b.missed {
          // Put the anticipation over the back leg without dragging the
          // stance off its mark. Unconfirmed approaches also time out.
          let fade = (1 - weight) * (1 - smooth(b.impact, 0, 6))
          offset.z -= min(0, z) + max(0, z) * fade
          offset.y -= stage.lift * fade
        }
      }
      if b.knockout && b.side == side && (!hero || event.finish == nil) {
        let t = (b.impact - 34) * 1.49
        m.cheer(t)
        offset.y += 0.19 * sin(.pi * smooth(t, 13, 39))
        if !hero && event.finish?.won == false {
          m.holdWin(smooth(t, 57, 80))
        }
      }
    } else if event.inBattle {
      if !hero && event.finish?.won == false { m.holdWin(1) }
      let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
      let duration: Float = hero ? 27 : 25
      // In settled guard only, let the tip linger as the tail base
      // starts back. Both finish on the original recovery tick.
      if event.finish == nil && entry >= duration + 7 {
        let t = Float(event.tick % 318)
        tipLag = feintSweep(t, hold: 4) - feintSweep(t)
      }
      let fold = pulse(entry, -2, 8, 13, duration)
      let land = pulse(entry, duration - 6, duration, duration, duration + 7)
      m.step.offset += V(0, 0.11, 0.04) * fold
      m.back.pitch += 0.26 * fold
      m.back.offset.y += 0.09 * fold
      m.shift.y -= 0.116 * land
      m.chest += V(0.38, 0.46, 0.13) * fold + V(0.31, 0.16, 0) * land
      m.look.x += 0.37 * fold + 0.26 * land
      m.lead.aim(fold, Arm(V(1, 0, 0), V(0.27, 0.92, 0.38), 0.29, 0.31))
      m.rear.aim(fold, Arm(V(0.93, -0.27, 0), V(0.43, 0.79, 0.4), 0.16, 0.15))
    }
    if hero && cheer > 0 {
      m.cheer(cheer)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      tilt += 0.12 * (crouch - spring)
      yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39))
    }
    // Field tilts about the ground after skinning. Solve level, then
    // put the palette back into that pre-tilt frame.
    let undo = Q(angle: -tilt, axis: right) * Q(angle: -yaw, axis: up)

    let mirror = V(1, near, near)
    var q = Array(repeating: Q(angle: 0, axis: up), count: joints.count)
    q[0] = turn(m.belt * mirror)
    q[11] = simd_slerp(q[0], turn(m.chest * mirror), 0.46)
    q[12] = turn(m.chest * mirror)
    q[13] = turn(m.look * mirror)
    q[14] = q[13] * Q(angle: min(0.37, max(-0.22, m.jaw)), axis: right)
    let tail = m.tail * mirror
    q[9] = q[0] * turn(tail)
    var tip = tail
    tip.y += near * tipLag
    q[10] = q[9] * turn(tip * 0.69 + V(0.064 * sin(Float(event.tick) * 0.07), 0, 0))
    arm(joints, 15, 1, hero ? m.rear : m.lead, &q)
    arm(joints, 33, -1, hero ? m.lead : m.rear, &q)

    var root = joints[0].pivot + m.shift * V(near, 1, 1)
    let lead = Leg(joints, hero ? 5 : 1, near, true, m.step, q[0])
    let rear = Leg(joints, hero ? 1 : 5, -near, false, m.back, q[0])
    root.y = min(root.y, lead.ceiling(root), rear.ceiling(root))
    lead.solve(root, &q)
    rear.solve(root, &q)
    for i in [51, 53] {
      let axis = V(sqrt(1 - 0.69 * 0.69), 0, i == 51 ? -0.69 : 0.69)
      let shut = min(1, m.blink)
      let upper = shut + 0.46 * min(1, m.focus) * (1 - shut)
      q[i] = q[13] * Q(angle: 0.51 * upper, axis: axis)
      q[i + 1] = q[13] * Q(angle: -0.51 * shut, axis: axis)
    }
    for (k, i) in [2, 6, 17, 35].enumerated() {
      q[55 + k] = simd_slerp(q[i - 1], q[i], 0.5)
    }
    q[59] = q[13] * Q(angle: 0.34 * smooth(m.blink, 0.81, 1), axis: right)

    var palette = [simd_float4x4]()
    palette.reserveCapacity(joints.count)
    for (i, joint) in joints.enumerated() {
      let rotation = undo * q[i]
      let p = SIMD4(joint.pivot, 1)
      let base = joint.parent < 0 ? SIMD4(undo.act(root + offset), 1) : palette[joint.parent] * p
      var matrix = simd_float4x4(rotation)
      matrix.columns.3 = base - SIMD4(rotation.act(joint.pivot), 0)
      palette.append(matrix)
    }
    return palette
  }
}
