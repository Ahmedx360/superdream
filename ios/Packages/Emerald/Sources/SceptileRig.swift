import simd

// Regular 254 (BPEE 279). The 60 inline joints are authored in skin254.mjs.
// Pose angles are radians in a level frame, +Z toward the other battler.
// Stage the sword arm on the visible side, then reflect the performance.
enum SceptileRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: front)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Azimuth inward from the side, elevation and pronation. Twist is
  // independent of elbow flexion so a cut can turn from flat to edge-on.
  private struct Arm {
    var upper, lower: V
    var wrist, grip: Float

    mutating func reach(_ amount: Float, _ u: V, _ l: V, _ bend: Float, _ close: Float) {
      upper += (u - upper) * amount
      lower += (l - lower) * amount
      wrist += (bend - wrist) * amount
      grip += (close - grip) * amount
    }
  }

  private struct Stance {
    var hips, chest, gaze: V
    var twist, crane, jaw, blink: Float
    var sword, guardArm: Arm
    var tail: V
    var fan, snap: Float
    var stride: Float = 0
    var tuck: Float = 0
    var fall: Float = 0
    var mark = V.zero
    var support: Float = 0
    var footTurn: Float = 0

    init(_ tick: Int, quiet: Float) {
      let t = Float(tick % 443)
      let seconds = Float(tick) / 60
      let breath = sin(2.69 * seconds)
      let ribs = sin(2.69 * seconds - 0.72)
      // Hold still to listen, whip the chin around and sight down the
      // cocked wrist. A late finger squeeze runs out through the leaves.
      let listen = quiet * pulse(t, 43, 54, 91, 100)
      let fix = quiet * pulse(t, 92, 102, 106, 136)
      let inspect = quiet * pulse(t, 212, 245, 292, 334)
      let roll = quiet * pulse(t, 250, 267, 277, 303)
      let hook = quiet * pulse(t, 273, 285, 292, 315)
      let check = quiet * pulse(t, 311, 327, 328, 351)
      let shift = 0.78 * sin(1.34 * seconds) - 1.46 * listen + 1.21 * inspect
      hips = V(0.043 * shift, 0.828 + 0.019 * breath - 0.042 * fix, -0.094 + 0.019 * ribs)
      twist = -0.205 - 0.055 * shift
      chest = V(0.40 - 0.047 * ribs + 0.16 * fix, -0.43 + 0.093 * shift, -0.058 * shift)
      gaze = V(0.072 + 0.035 * breath, 0.075 - 0.061 * shift, 0.061 + 0.045 * ribs)
      gaze += V(-0.14, 0.49, 0.19) * listen + V(0.066, -0.18, -0.23) * fix
      gaze += V(0.32, 0.33, -0.23) * inspect + V(-0.10, -0.31, 0.18) * hook
      crane = 0.24 + 0.062 * breath - 0.16 * listen + 0.28 * fix
      jaw = 0.023 + 0.014 * ribs + 0.052 * hook
      blink = max(pulse(t, 94, 97, 98, 102), pulse(t, 345, 348, 349, 353)) * quiet
      sword = Arm(
        upper: V(-0.41 + 0.093 * ribs, -0.94, -0.56),
        lower: V(1.24, 0.054 + 0.12 * ribs, -0.78 + 0.14 * breath),
        wrist: -0.27 + 0.091 * ribs, grip: 0.37 + 0.076 * breath)
      guardArm = Arm(
        upper: V(-0.84, -0.45 + 0.079 * ribs, 0.36),
        lower: V(0.13 - 0.16 * shift, -0.79, 0.61),
        wrist: -0.16 - 0.12 * breath, grip: 0.47)
      sword.reach(
        inspect, V(0.21, -0.76, -0.44), V(1.83, 0.71, -0.59 - 1.15 * roll),
        0.24 - 0.46 * hook, 0.03 + 0.84 * hook)
      guardArm.lower.y += 0.19 * listen - 0.21 * fix
      tail = V(0.54 + 0.046 * ribs, 0.34 + 0.26 * shift, -0.19 + 0.077 * breath)
      tail += V(0.17, -0.51, 0.23) * listen
      fan = 0.06 + 0.058 * breath + 0.24 * roll
      snap = 0.24 * fix - 0.32 * check + 0.14 * hook
    }

    // Cut and Scratch use MoveSlash's late-result correction. Fury Cutter
    // and Pursuit close the remaining distance on MoveFlurry's hit clock.
    static func delay(_ b: BattleBeat) -> Float {
      let t = b.performanceAge
      switch b.move {
      case .cut, .scratch:
        let cut = b.move == .cut
        let set = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(b.age, 217, 262))
        return (cut ? 6 : 10) * (1 - set)
      case .furyCutter, .pursuit:
        let cut = b.move == .furyCutter
        let set = smooth(t, 32, cut ? 69 : 81) * (1 - smooth(b.age, 211, 262))
        return (cut ? 6 : 7) + 3 * (1 - set)
      default: return 0
      }
    }

    mutating func slash(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge
      let h = b.impact
      let fury = b.move == .furyCutter
      let pound = b.move == .pound
      let rake = b.move == .scratch
      let delay = Self.delay(b)
      let strike = pound ? b.smash : smooth(h, 0, delay + (fury ? 0 : rake ? 3 : 4))
      let clock = h - delay * (1 - smooth(h, delay + 5, 33))
      let wind = weight * (1 - strike)
      let gather = pulse(t, 6, fury ? 29 : 68, fury ? 32 : 79, fury ? 51 : 108) * wind
      let ready = smooth(t, fury ? 25 : 80, fury ? 61 : 145) * wind
      let step = pulse(t, fury ? 32 : 92, fury ? 49 : 124, fury ? 52 : 136, fury ? 69 : 171)
      let reach = strike * (1 - smooth(clock, 6, 16))
      let slice = pulse(clock, fury ? 0 : 2, fury ? 4 : 7, 8, 17)
      let recoil = pulse(clock, 8, 15, 16, 26)
      let settle = pulse(clock, 21, 27, 28, 36)
      let lash = pulse(clock, 5, 11, 12, 22)
      // An early HP write can freeze the approach before takeoff.
      // Carry the legs through the shortened leap on the same clock.
      let catchUp = 4 * strike * (1 - strike) * (1 - smooth(t, 20, fury ? 64 : 132))
      let bound = step * wind + catchUp
      // Landing marks in the attack lane (sideways, yaw, forward).
      mark = V(0.03, -0.14, pound ? 1.24 : rake ? 1.32 : 1.14)
      if fury { mark = V(-0.15, -0.23, 1.04) }
      tuck = 0.85 * bound + 0.77 * recoil
      stride = 0.9 * bound - 0.81 * recoil
      hips += V(-0.071, -0.124, -0.038) * gather
      hips += V(fury ? 0.13 : -0.025, -0.051, fury ? 0.47 : 0.35) * reach
      hips.z -= (fury ? 0.25 : 0.11) * slice
      hips.y -= 0.082 * settle + 0.063 * slice
      twist += 0.31 * gather + 0.24 * ready - 0.23 * reach + 0.28 * recoil
      chest += V(0.34, 0.64, 0.22) * gather + V(-0.24, 0.62, 0.13) * ready
      chest += V(0.35, -0.25, -0.14) * reach + V(0.21, -0.17, -0.22) * slice
      chest += V(-0.26, 0.33, 0.14) * recoil + V(0.32, 0.13, -0.13) * settle
      gaze += V(0.13, -0.21, -0.25) * gather + V(-0.14, 0.04, 0.15) * ready
      gaze += V(0.24, -0.11, -0.31) * slice + V(-0.19, 0.23, 0.12) * recoil
      crane += 0.21 * reach + 0.13 * settle
      jaw += 0.21 * reach + 0.074 * settle
      blink = max(blink, max(0.48 * gather, 0.62 * lash))
      tail += V(0.28, -0.48, 0.28) * gather + V(0.16, -0.39, -0.21) * ready
      tail += V(-0.14, 0.58, 0.39) * slice + V(0.21, -0.47, -0.23) * recoil
      fan += 0.27 * ready - 0.31 * reach + 0.24 * lash
      snap += -0.34 * reach + 0.38 * lash - 0.25 * settle

      // Wind low at the hip, then open the elbow. Fury Cutter hooks
      // upward from below the guard. Cut cleaves down from above the ear.
      sword.reach(gather, V(-1.05, -0.45, -0.17), V(0.12, -0.94, -0.69), -0.32, 0.86)
      if fury {
        sword.reach(ready, V(-0.92, -0.42, -0.44), V(0.15, -0.69, -1.28), 0.23, 0.81)
        sword.reach(reach, V(0.89, -0.51, -0.62), V(1.01, -0.14, -0.92), 0.21, 0.22)
        sword.reach(slice, V(1.26, 0.26, -0.66), V(1.43, 0.97, -1.44), 0.27, 0.64)
      } else {
        sword.reach(
          ready, V(-0.21, pound ? 0.32 : 0.68, -0.41),
          V(0.52, pound ? 1.03 : 1.27, -0.85), 0.26, pound ? 0.04 : 0.81)
        sword.reach(
          reach, V(1.27, -0.09, -0.51), V(1.54, rake ? -0.68 : -0.44, -1.17),
          pound ? -0.56 : 0.18, rake || pound ? 0.02 : 0.31)
        sword.reach(slice, V(1.48, -0.67, -0.78), V(1.97, -0.69, -1.61), -0.21, 0.57)
      }
      // Keep the off hand leading until the cutting wrist passes it.
      // The shoulder opens before the fingers trail out behind the turn.
      let parry = smooth(t, fury ? 25 : 80, fury ? 61 : 145) * weight
      let clear = smooth(h, 0, delay + 6)
      let guardWeight = (gather + (1 - gather) * parry) * (1 - clear)
      guardArm.reach(guardWeight, V(0.43, -0.65, -0.51), V(1.79, 0.36, -0.89), 0.15, 0.22)
      let trail = clear * (1 - smooth(clock, 7, 18))
      guardArm.reach(trail, V(-1.24, 0.31, 0.4), V(-0.74, -0.12, 0.68), 0.18, 0.19)
      sword.reach(recoil, V(0.01, -0.32, -0.31), V(1.24, 0.42, -0.76), 0.28, 0.91)
      guardArm.reach(settle, V(-0.91, -0.15, 0.41), V(-0.17, -0.63, 0.58), 0.21, 0.26)
    }

    mutating func rush(_ b: BattleBeat, _ weight: Float) {
      let pursuit = b.move == .pursuit
      let quick = b.move == .quickAttack
      let t = b.performanceAge
      let h = b.impact
      let delay = Self.delay(b)
      let time = h - delay
      let snapIn = pursuit ? smooth(h, 0, delay) : smooth(b.contact ?? 0, 0, 5)
      let hold = weight * (1 - snapIn)
      let load = pulse(t, 7, pursuit ? 28 : 59, pursuit ? 34 : 77, pursuit ? 56 : 102) * hold
      let close = smooth(t, pursuit ? 34 : 84, pursuit ? 81 : quick ? 131 : 169)
      let feint = pursuit ? close * hold : 0
      let attack = snapIn * (1 - smooth(time, 4, 12))
      let run = (pursuit ? 0 : close * hold) + attack
      let brake = pulse(time, 1, 6, 7, 13)
      let back = pulse(time, 6, 13, 15, 23)
      let plant = pulse(time, 17, 22, 23, 27) * (1 - smooth(h, 33, 37))
      mark = V(0, 0, quick ? 1.73 : 1.58)
      if pursuit {
        mark = V(-0.46, -0.29, 0.71) + V(0.79, 0.05, 0.97) * snapIn
        tuck = pulse(t, 32, 51, 58, 81) * hold + pulse(h, 0, 4, 4, delay)
      } else {
        tuck = pulse(t, quick ? 84 : 108, quick ? 101 : 134, quick ? 110 : 143, quick ? 131 : 177) * hold
      }
      stride = (pursuit ? -1 : 1) * tuck
      if b.move == .tackle && b.side < 0 {
        stride = b.gallop * sin(b.gait * 0.5) * weight
        tuck = abs(stride)
      }
      tuck += 0.7 * back
      stride -= 0.96 * back
      hips += V(-0.057, -0.14, -0.05) * load
      hips += V(0.046, -0.086, -0.15) * run
      hips.y -= 0.11 * plant + 0.052 * brake
      twist += 0.33 * load - 0.21 * run + 0.17 * back
      chest += V(0.26, 0.56, 0.21) * load + V(0.31, 0.27, -0.24) * feint
      chest += V(0.57, -0.21, -0.22) * run + V(-0.38, 0.36, 0.16) * back
      chest.x += 0.28 * plant
      gaze += V(0.16, -0.24, -0.27) * run + V(-0.21, 0.19, 0.13) * back
      gaze.x += 0.22 * plant
      jaw += 0.14 * attack + 0.08 * brake
      crane += 0.37 * run
      tail += V(0.27, -0.38, 0.24) * load + V(-0.18, -0.42, 0.19) * run
      tail += V(0.18, 0.65, -0.47) * brake
      fan += -0.37 * run + 0.31 * brake
      snap += 0.37 * back - 0.29 * plant
      sword.reach(load, V(-0.13, -0.81, -0.35), V(1.73, 0.47, -1.15), -0.24, 0.76)
      sword.reach(feint, V(0.17, -0.43, -0.49), V(1.53, 0.69, -0.88), 0.25, 0.14)
      sword.reach(run, V(-0.71, -0.38, 0.1), V(-0.62, -0.14, 0.67), 0.23, 0.36)
      guardArm.reach(run, V(-0.99, 0.11, 0.48), V(-0.86, 0.31, 0.61), 0.19, 0.24)
      guardArm.reach(brake, V(0.34, -0.47, -0.37), V(1.16, 0.09, -1.16), -0.29, 0.04)
      sword.reach(back, V(-0.14, -0.32, -0.46), V(1.33, 0.65, -0.77), 0.24, 0.85)
    }

    mutating func cast(_ b: BattleBeat, _ weight: Float) {
      let h = b.impact
      let t = b.age
      let hold = weight * (1 - smooth(h, 1, 23))
      switch b.move {
      case .absorb:
        // Unfurl from the spine out to the six pods. Hook the fingers
        // inward on the returning stream, breathing up into the last mote.
        let coil = pulse(t, 7, 45, 50, 88) * hold
        let draw = b.siphon * weight
        let catchLight = b.restore
        let close = pulse(h, 24, 48, 59, 88)
        hips.y -= 0.122 * coil + 0.062 * draw - 0.064 * catchLight
        chest += V(0.31, 0.37, 0.13) * coil + V(0.12, 0.27, -0.14) * draw
        chest += V(-0.55, 0.34, 0.13) * catchLight
        gaze += V(0.31, 0.12, -0.29) * coil + V(-0.44, -0.13, 0.15) * catchLight
        crane += 0.36 * draw - 0.34 * catchLight
        blink = max(blink, close)
        jaw += 0.13 * draw + 0.24 * catchLight
        tail += V(0.26, 0.32, 0.16) * draw + V(0.39, -0.55, -0.23) * catchLight
        fan += 0.35 * draw - 0.23 * catchLight
        snap += 0.36 * pulse(h, 43, 67, 70, 101)
        for side in 0...1 {
          var a = side == 0 ? sword : guardArm
          a.reach(coil, V(0.65, -0.99, -0.38), V(2.02, 0.08, -0.7), -0.36, 0.91)
          a.reach(
            draw, V(0.45, side == 0 ? 0.24 : -0.39, -0.37),
            V(1.36, side == 0 ? -0.14 : 0.29, -1.13), 0.36, 0.02)
          a.reach(catchLight, V(0.13, -0.86, -0.5), V(2.22, 0.57, -0.87), -0.36, 0.86)
          if side == 0 { sword = a } else { guardArm = a }
        }
      case .bulletSeed:
        let fill = pulse(t, 5, 28, 28, 38) * hold
        let fire = smooth(t, 27, 36) * hold
        let phase = t.truncatingRemainder(dividingBy: 6) + max(0, h)
        let kick = pulse(phase, 0, 2, 2, 6) * fire
        hips.y -= 0.089 * fire
        chest += V(-0.38, 0.34, 0.09) * fill + V(0.31, 0.32, -0.12) * fire
        chest.x -= 0.087 * kick
        crane += 0.38 * fire - 0.23 * kick
        gaze += V(-0.19, -0.08, -0.1) * fill + V(0.19, -0.08, -0.05) * fire
        gaze.x -= 0.125 * kick
        jaw += 0.18 * fill + 0.087 * fire + 0.19 * kick
        tail.y -= 0.38 * fire
        fan += 0.22 * fill - 0.12 * kick
        sword.reach(fire, V(-0.51, -0.85, -0.26), V(1.25, -0.31, -1.1), -0.29, 0.76)
        guardArm.reach(fire, V(-0.97, -0.18, 0.35), V(-0.48, -0.19, 0.49), 0.18, 0.29)
      default:
        let gather = b.charging * hold
        let force = b.force * hold
        let glare = b.move == .leer ? force : 0
        let call = force - glare
        let pitch = sin(0.19 * t) * call
        hips.y -= 0.076 * gather + 0.061 * glare
        chest += V(0.28, 0.35, -0.12) * glare + V(-0.41, 0.21, 0.16) * call
        gaze += V(0.19, -0.14, -0.27) * glare + V(-0.33, -0.12, 0.13) * call
        crane += 0.48 * glare - 0.18 * gather
        jaw += 0.34 * call + 0.079 * pitch
        blink = max(blink, 0.72 * glare)
        tail += V(0.23, -0.46, -0.22) * glare
        fan += 0.32 * call
        snap += 0.13 * pitch
        sword.reach(force, V(-0.44, -0.52, -0.29), V(0.72, -0.61, -0.83), -0.28, 0.81)
        guardArm.reach(force, V(-0.71, 0.11, 0.31), V(-0.29, -0.39, 0.59), 0.16, 0.26)
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        let duck = pulse(b.age, 49, 85, 96, 138)
        tuck = pulse(b.age, 48, 68, 74, 95) + 0.7 * pulse(b.age, 96, 114, 119, 138)
        stride = -tuck
        mark.x = -0.52
        chest += V(0.31, -0.58, 0.29) * duck
        gaze += V(-0.12, 0.37, -0.23) * duck
        tail.y -= 0.71 * duck
        sword.reach(duck, V(-0.39, 0.11, -0.21), V(0.11, 0.57, -1.1), 0.21, 0.13)
        return
      }
      let h = b.impact
      var delay = Self.delay(b)
      var beat: Float = 0
      switch b.move {
      case .cut: delay += 3
      case .scratch: delay += 2
      case .bite, .thunderShock: delay = 4
      case .poisonSting, .lowKick: delay = 7
      case .spark: delay = 6
      case .mudSlap: delay = 3
      case .peck: delay = 4 + (7 * (1 - smooth(b.age, 26, 73))).rounded()
      case .bide, .rockSmash: delay = 8
      case .waterGun: delay = 2
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { beat = pulse(h, 7, 10, 12, 19) }
      case .armThrust:
        delay = 20
        beat = pulse(h, 6, 8, 8, 12) - pulse(h, 12, 14, 14, 20)
      case .ember:
        beat = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
        delay = 10
      case .bulletSeed:
        let first = min(5, max(54, ceilf(b.age / 6) * 6) - b.age)
        let t = h - first
        beat = pulse(t, 0, 2, 2, 6) - pulse(t, 6, 8, 8, 12)
        delay = first + 12
      default: break
      }
      let t = h - delay
      let stay = 1 - smooth(h, 29, 37)
      let brace = smooth(b.performanceAge, 38, 108) * weight * (1 - smooth(t, 0, 6))
      let pressure = b.pressure * weight * (1 - smooth(h, 3, 23))
      let shake = pressure * sin(0.41 * (b.age + max(0, h)))
      let shock = pulse(t, 0, 4, 6, 15)
      let fling = pulse(t, 1, 8, 9, 19) * stay
      let catchFoot = pulse(t, 8, 15, 16, 26) * stay
      let stop = pulse(h, 22, 29, 30, 37)
      hips += V(-0.03, -0.077, -0.028) * brace
      hips.z -= 0.092 * shock
      hips.y -= 0.052 * pressure + 0.096 * catchFoot + 0.057 * stop
      chest += V(0.16, 0.19, -0.17) * brace + V(-0.28, 0.41, 0.19) * pressure
      chest += V(-0.68, 0.54, 0.29) * shock + V(0.36, -0.31, -0.25) * catchFoot
      chest += V(-0.21 * abs(beat), 0.29 * beat, -0.27 * beat)
      gaze += V(-0.47, 0.39, 0.41) * fling + V(0.39, -0.19, -0.24) * catchFoot
      gaze += V(0.21 * pressure, -0.24 * beat, 0.16 * shake)
      crane -= 0.43 * shock
      jaw += 0.37 * shock + 0.13 * pressure + 0.16 * abs(beat)
      blink = max(blink, max(0.85 * pressure, pulse(t, 0, 2, 11, 21) * stay))
      tail += V(0.21, 0.58, 0.32) * fling - V(0.11, 0.37, 0.24) * catchFoot
      fan += 0.29 * brace - 0.27 * fling
      snap += -0.29 * shock + 0.36 * catchFoot
      stride = -0.8 * fling + 0.47 * stop
      tuck = 0.72 * fling
      // Keep the second plant at the far end of the knockback, then
      // switch back to the home mark during the rebound.
      switch b.move {
      case .cut, .scratch:
        mark = b.move == .cut ? V(-0.19, 0.27, -0.48) : V(0.12, -0.18, -0.32)
      case .pursuit:
        mark = V(0.30, 0.53, -0.17 - 0.48 * smooth(t, 0, 10))
        tuck += pulse(b.age, 18, 37, 43, 65) * (1 - smooth(h, 0, 4)) * weight
      case .furyCutter: mark = V(-0.24, -0.23, -0.35)
      case .pound, .quickAttack, .tackle:
        mark = V(0, 0, b.side < 0 ? -0.43 : -0.51)
      default: break
      }
      sword.reach(brace, V(0.46, -0.67, -0.63), V(1.86, 0.82, -1.18), -0.27, 0.81)
      guardArm.reach(pressure, V(0.28, -0.38, -0.44), V(1.74, 0.65 + 0.11 * shake, -1.31), -0.19, 0.7)
      sword.reach(fling, V(-0.45, 0.59, -0.18), V(0.32, 0.98, -0.63), 0.27, 0.02)
      guardArm.reach(fling, V(-1.08, 0.28, 0.38), V(-0.63, -0.31, 0.79), 0.36, 0.07)
      sword.reach(catchFoot, V(0.13, -0.81, -0.34), V(0.73, -0.62, -1.18), -0.34, 0.32)

      if b.knockout {
        // The legs buckle first. The long neck folds after the weight
        // reaches the leading hand and the last tier of leaves goes slack.
        fall = smooth(t, 6, 25)
        let drop = smooth(t, 13, 33)
        hips += (V(0.052, 0.515, -0.14) - hips) * fall
        twist *= 1 - fall
        chest += (V(1.31, 0.13, -0.21) - chest) * fall
        gaze += (V(0.94, 0.47, -0.41) - gaze) * drop
        crane += (1.48 - crane) * drop
        jaw += (0.039 - jaw) * fall
        blink = max(blink, fall)
        tail += (V(0.41, -0.41, -0.08) - tail) * drop
        fan += (0.25 - fan) * drop
        snap *= 1 - drop
        sword.reach(fall, V(0.34, -1.15, -0.5), V(1.32, -0.32, -0.49), -0.31, 0.24)
        guardArm.reach(fall, V(-0.91, -0.83, 0.37), V(-0.29, -0.19, 0.62), -0.24, 0.19)
      }
    }

    mutating func victory(_ t: Float, jump: Bool, weight: Float = 1) {
      // Flick the blade clean, display both fans in the turn, then bring
      // the wrist across the heart as the trainer gets the nod.
      let dip = pulse(t, 0, 8, 9, 16) * weight
      let open = pulse(t, 7, 21, 31, 47) * weight
      let flare = pulse(t, 15, 28, 36, 54) * weight
      let bow = pulse(t, 35, 45, 47, 62) * weight
      hips.y += 0.067 * open - 0.102 * dip - 0.12 * bow
      chest += V(0.29, 0.39, -0.21) * dip + V(-0.55, 0.57, 0.17) * open
      chest += V(0.25, 0.18, -0.16) * bow
      gaze += V(-0.42, 0.29, 0.24) * flare + V(0.34, -0.21, -0.17) * bow
      crane -= 0.26 * open
      jaw += 0.29 * flare
      blink = max(blink, bow)
      sword.reach(dip, V(0.72, -0.77, -0.58), V(2.16, 0.24, -0.94), -0.34, 0.88)
      sword.reach(open, V(0.43, 0.34, -0.38), V(1.07, 1.22, -1.12), 0.37, 0.03)
      guardArm.reach(open, V(-0.47, 0.21, 0.19), V(-0.16, 0.14, 0.72), 0.11, 0.09)
      sword.reach(bow, V(0.74, -0.95, -0.36), V(2.49, 0.49, -0.83), -0.18, 0.73)
      tail += V(0.39, -0.91, 0.43) * flare
      fan += 0.36 * open
      snap += 0.35 * pulse(t, 28, 41, 42, 55) * weight
      if jump {
        tuck = pulse(t, 13, 23, 28, 39)
        stride = -tuck
        // MoveFinish turns the ally during the leap. Leave the feet
        // planted through the dip and catch up with the turn in flight.
        let yaw = 1.38 * smooth(t, 4, 45) + 0.22 * sin(.pi * smooth(t, 13, 39))
        footTurn = yaw - 1.38 * smooth(t, 14, 37)
      }
    }

    mutating func arrive(_ t: Float, hero: Bool) {
      let unfurl = 1 - smooth(t, -21, -1)
      let land = pulse(t, -6, 0, 1, hero ? 7 : 13)
      tuck = unfurl
      stride = -unfurl
      chest += V(0.56, 0.66, -0.29) * unfurl + V(0.34, -0.24, 0.14) * land
      gaze.x += 0.43 * unfurl + 0.16 * land
      hips.y -= 0.13 * land
      tail.x += 0.36 * unfurl
      fan += 0.23 * land - 0.33 * unfurl
      sword.reach(unfurl, V(0.37, -0.61, -0.39), V(2.19, 0.79, -1.28), -0.26, 0.81)
    }
  }

  // MARK: Frenzy Plant, a row of key stances on the clock of FrenzyPlantTake

  private enum Ease { case soft, snap, throwing, drift }

  private static func mix(_ a: Stance, _ b: Stance, _ t: Float) -> Stance {
    var p = a
    func m(_ k: WritableKeyPath<Stance, V>) { p[keyPath: k] = a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * t }
    func f(_ k: WritableKeyPath<Stance, Float>) { p[keyPath: k] = a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * t }
    for k in [\Stance.hips, \.chest, \.gaze, \.tail, \.sword.upper, \.sword.lower, \.guardArm.upper, \.guardArm.lower] { m(k) }
    for k in [\Stance.twist, \.crane, \.jaw, \.blink, \.fan, \.snap, \.stride, \.tuck, \.sword.wrist, \.sword.grip,
              \.guardArm.wrist, \.guardArm.grip] { f(k) }
    return p
  }

  private static func frenzy(_ tick: Int, _ own: Float) -> Stance {
    let rest = Stance(tick, quiet: 0)
    func make(_ change: (inout Stance) -> Void) -> Stance { var p = rest; change(&p); return p }
    func both(_ p: inout Stance, _ u: V, _ l: V, _ wrist: Float, _ grip: Float) {
      p.sword = Arm(upper: u, lower: l, wrist: wrist, grip: grip)
      p.guardArm = p.sword
    }
    let gather = make {
      $0.hips = V(0, 0.70, -0.10); $0.twist = 0; $0.chest = V(0.72, 0, 0); $0.gaze = V(0.35, 0, 0); $0.crane = 0.45
      both(&$0, V(0.75, -0.55, -0.4), V(1.95, -0.15, -0.6), -0.3, 0.9)
      $0.tail = V(0.30, 0, 0); $0.fan = -0.05
    }
    let roar = make {
      $0.hips = V(0, 0.84, -0.04); $0.twist = 0; $0.chest = V(0.02, 0, 0); $0.gaze = V(-0.32, 0, 0); $0.crane = 0.02; $0.jaw = 0.62
      both(&$0, V(-0.15, 0.10, -0.3), V(0.55, 0.75, -0.6), 0.35, 0.05)
      $0.tail = V(0.95, 0, 0); $0.fan = 0.85; $0.snap = 0.3
    }
    let rear = make {
      $0.hips = V(0, 0.90, -0.02); $0.twist = 0; $0.chest = V(-0.12, 0, 0); $0.gaze = V(0.10, 0, 0); $0.crane = 0.05; $0.jaw = 0.2
      both(&$0, V(0.10, 1.05, -0.3), V(0.45, 1.30, -0.4), 0.3, 0.55)
      $0.tail = V(0.75, 0, 0); $0.fan = 0.7; $0.snap = -0.2; $0.tuck = 0.75
    }
    let slam = make {
      $0.hips = V(0, 0.60, 0.02); $0.twist = 0; $0.chest = V(1.18, 0, 0); $0.gaze = V(0.30, 0, 0); $0.crane = 0.80; $0.jaw = 0.45
      both(&$0, V(0.95, -0.85, 0), V(1.10, -1.05, 0), -0.25, 0.25)
      $0.tail = V(-0.35, 0, 0); $0.fan = 0.95; $0.snap = 0.35
    }
    let strain = make {
      $0.hips = V(0, 0.64, -0.10); $0.twist = 0; $0.chest = V(1.02, 0, 0); $0.gaze = V(0.02, 0, 0); $0.crane = 0.55; $0.jaw = 0.18
      both(&$0, V(0.85, -0.95, 0), V(1.15, -0.95, 0), -0.1, 0.8)
      $0.tail = V(0.20, 0, 0); $0.fan = 0.5; $0.snap = 0.1
    }
    // It tears the tree out of the ground with both arms.
    let heave = make {
      $0.hips = V(0, 0.92, 0.06); $0.twist = 0; $0.chest = V(-0.22, 0, 0); $0.gaze = V(-0.50, 0, 0); $0.crane = -0.10; $0.jaw = 0.75
      both(&$0, V(0.45, 0.85, -0.4), V(0.75, 1.15, -0.5), 0.5, 0.75)
      $0.tail = V(1.05, 0, 0); $0.fan = 1.0; $0.snap = 0.35
    }
    // Once more: one arm down for it, and up.
    let haul = make {
      $0.hips = V(0, 0.68, -0.06); $0.twist = 0; $0.chest = V(0.62, 0.30, 0); $0.gaze = V(-0.35, 0, 0); $0.crane = 0.30; $0.jaw = 0.2
      $0.sword = Arm(upper: V(0.80, -0.95, -0.2), lower: V(1.20, -0.75, -0.3), wrist: -0.1, grip: 0.95)
      $0.guardArm = Arm(upper: V(0.35, 0.10, -0.4), lower: V(1.0, 0.35, -0.5), wrist: 0.2, grip: 0.6)
      $0.tail = V(0.25, 0.10, 0); $0.fan = 0.5
    }
    let lift = make {
      $0.hips = V(0, 0.95, 0.05); $0.twist = 0; $0.chest = V(-0.26, -0.28, 0); $0.gaze = V(-0.55, 0, 0); $0.crane = -0.12; $0.jaw = 0.7
      $0.sword = Arm(upper: V(0.10, 1.25, -0.2), lower: V(0.25, 1.50, -0.2), wrist: 0.4, grip: 0.95)
      $0.guardArm = Arm(upper: V(-0.20, -0.45, -0.4), lower: V(0.50, -0.10, -0.7), wrist: 0.1, grip: 0.8)
      $0.tail = V(1.10, -0.15, 0); $0.fan = 1.0; $0.snap = 0.4
    }
    let proud = make {
      $0.hips = V(0, 0.86, -0.04); $0.twist = -0.30; $0.chest = V(0.10, -0.55, 0); $0.gaze = V(-0.06, 0.35, 0.04); $0.crane = 0.10
      $0.sword = Arm(upper: V(-0.25, -1.05, -0.3), lower: V(0.55, -0.80, -0.6), wrist: -0.2, grip: 0.5)
      $0.guardArm = Arm(upper: V(0.20, -0.95, -0.3), lower: V(1.90, 0.10, -0.6), wrist: -0.2, grip: 0.6)
      $0.tail = V(0.60, 0.35, 0); $0.fan = 0.25
    }
    func more(_ p: Stance, _ from: Stance, _ k: Float) -> Stance { mix(from, p, 1 + k) }
    typealias T = FrenzyPlantTake
    let keys: [(Float, Stance, Ease)] = [
      (-420, rest, .soft), (T.call - 26, rest, .drift), (T.call - 6, gather, .soft), (T.call + 12, more(gather, rest, 0.08), .drift),
      (T.call + 21, roar, .snap), (T.draw, more(roar, gather, 0.05), .drift), (T.slam - 40, gather, .soft),
      (T.slam - 24, rear, .snap), (T.slam - 8, more(rear, gather, 0.05), .drift), (T.slam, slam, .throwing),
      (T.slam + 22, more(slam, rear, 0.03), .drift), (T.ring, strain, .soft), (-4, more(strain, slam, 0.10), .drift),
      (8, heave, .snap), (T.wide, more(heave, strain, 0.05), .drift), (T.under + 5, haul, .soft),
      (T.under + 15, lift, .snap), (T.wither, more(lift, haul, 0.05), .drift), (T.turn, proud, .soft), (900, proud, .drift),
    ]
    func read(_ t: Float) -> Stance {
      guard let i = keys.lastIndex(where: { $0.0 <= t }) else { return keys[0].1 }
      guard i + 1 < keys.count else { return keys[i].1 }
      let u = (t - keys[i].0) / (keys[i + 1].0 - keys[i].0), k: Float
      switch keys[i + 1].2 {
      case .soft: k = u * u * (3 - 2 * u)
      case .snap: k = 1 - pow(1 - u, 4)
      case .throwing: k = u * u * u
      case .drift: k = u
      }
      return mix(keys[i].1, keys[i + 1].1, k)
    }
    if own > 500 { return mix(proud, Stance(tick, quiet: 1), smooth(own, 1000, 1022)) }
    // Trunk first, then the arms, the leaves on the tail last.
    var p = read(own)
    let two = read(own - 2), five = read(own - 5)
    p.sword.upper = two.sword.upper; p.guardArm.upper = two.guardArm.upper
    let four = read(own - 4)
    p.sword.lower = four.sword.lower; p.guardArm.lower = four.guardArm.lower
    p.sword.wrist = five.sword.wrist; p.guardArm.wrist = five.guardArm.wrist
    p.tail = five.tail; p.fan = five.fan; p.snap = five.snap
    // The strain shows, and then the breath.
    let pull = smooth(own, T.ring, -20) * (1 - smooth(own, -2, 4)), pant = smooth(own, T.turn, T.turn + 20)
    p.chest.x += 0.020 * pull * sin(own * 1.7) + 0.06 * pant * sin(own * 0.14)
    p.guardArm.upper.y += 0.03 * pull * sin(own * 1.9)
    p.hips.y += 0.012 * pant * sin(own * 0.14)
    return p
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[0].name == "Hips", joints[13].name == "Head",
      joints[29].name == "RHand", joints[44].name == "LUpper0", joints[59].name == "RLid"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let actor: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    var root = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 6, 57, 78)
    var weight: Float = 1
    var travel: Float = 1
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let recover: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 45, end - 1)
      let faint = b.knockout && b.side != actor
      let rest: Float = b.knockout ? (b.move == .absorb ? 134 : 89) : recover
      let resume = smooth(b.impact, 0, 6)
      busy = smooth(b.age, 0, 19) * weight * (1 - smooth(b.impact, rest - 17, rest))
      if faint { busy = max(busy, resume) }
      // Age freezes at the HP write, even if still loading. Bring the
      // entire pose back to its mark before a stale announcement retires.
      if !b.missed {
        travel = weight + (1 - weight) * resume
        if !faint { travel *= 1 - smooth(b.impact, recover - 11, recover) }
      }
    }
    if let own = shot?.own {
      return solve(joints, frenzy(event.tick, own), Pose(position: .zero, yaw: 0), actor, 1, Float(event.tick) / 60)
    }
    var p = Stance(event.tick, quiet: 1 - busy)
    if let b = shot {
      if b.side == actor {
        if b.ranged {
          p.cast(b, weight)
        } else if b.move == .quickAttack || b.move == .pursuit || b.move == .tackle {
          p.rush(b, weight)
        } else {
          p.slash(b, weight)
        }
        if !b.ranged {
          let retreat = 4 * weight * (1 - weight) * (1 - smooth(b.impact, 0, 6))
          p.tuck += 0.81 * retreat
          p.stride -= 0.71 * retreat
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 26
          p.victory(b.impact - start, jump: false, weight: 1 - smooth(cheer, 0, 6))
        }
      } else {
        p.defend(b, weight)
      }
    } else if event.inBattle && cheer == 0 {
      if hero && event.sending { p.arrive(event.throwTime - 79, hero: true) }
      if !hero, let frame = event.foeThrow, frame >= 32 { p.arrive(Float(frame - 57), hero: false) }
    }
    // Subtract the unskinned bank clearance in MoveFlurry. The actual
    // vault is left intact. Quick Attack touches down at the end of the dash.
    if let b = shot, !b.missed {
      if b.move == .furyCutter || b.move == .pursuit {
        let bank = abs(sin(root.action.z)) * cos(root.tilt)
        let pitch = sin(root.tilt)
        let toe = max(0.45 * bank + 0.46 * pitch, 0.27 * bank + 0.56 * pitch)
        let clearance = max(0, toe) * (1 + 0.31 * root.action.x)
        p.support = b.side == actor ? clearance : min(clearance, root.lift)
      } else if b.move == .quickAttack && b.side == actor {
        p.support = 0.12 * b.dash
      }
    }
    if cheer > 0 {
      p.victory(cheer, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      root.lift += 0.28 * spring
      root.tilt += 0.12 * (crouch - spring)
    }
    return solve(joints, p, root, actor, travel, Float(event.tick) / 60)
  }

  // Smallest rotation that brings a point up to the ground. Express its
  // height about the hinge as a*cos(theta) + b*sin(theta) + a constant.
  private static func clearance(_ axis: V, _ lever: V, _ height: Float) -> Float {
    let fixed = axis.y * dot(axis, lever)
    let a = lever.y - fixed
    let b = cross(axis, lever).y
    let radius = max(0.0001, hypotf(a, b))
    return asin(min(1, max(-1, -(height + fixed) / radius))) - atan2f(a, b)
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Stance, _ root: Pose, _ actor: Float, _ travel: Float, _ seconds: Float
  ) -> [simd_float4x4] {
    let near = -actor
    let mirror = V(1, near, near)
    let yaw = root.yaw * travel
    let unpitch = Q(angle: -root.tilt, axis: right)
    let level = unpitch * Q(angle: yaw - root.yaw, axis: up)
    let forward = SIMD2<Float>(0.8, -0.6) * actor
    let offset = V(
      dot(root.position, SIMD2(forward.y, -forward.x)), root.lift, dot(root.position, forward))
    let correction = Q(angle: -root.yaw, axis: up).act(offset * (travel - 1)) / max(0.8, root.scale)
    let shift = offset * V(travel, 0, travel)
    let lift = root.lift * travel
    let rise = lift - p.support * travel
    let air = smooth(rise, 0.068, 0.15)
    let sink = (lift - max(0, rise) * air) * (1 - p.fall) / max(0.8, root.scale)
    var center = p.hips * V(near, 1, 1) - up * sink
    var rot = Array(repeating: Q(angle: 0, axis: up), count: j.count)
    let live = 1 - p.fall
    let tilt = root.tilt * travel * live
    let pelvic = turn(V(0.072 + 0.11 * p.tuck, near * p.twist, 0))
    let chest = turn(p.chest * mirror + V(0.38 * tilt, -0.43 * yaw, 0))
    let face = turn(p.gaze * mirror + V(0.21 * tilt, -0.84 * yaw, 0))
    let throat = turn(V(p.crane, near * p.gaze.y - 0.72 * yaw, near * p.gaze.z))
    rot[0] = pelvic
    rot[9] = simd_slerp(pelvic, chest, 0.61)
    rot[10] = chest
    rot[11] = simd_slerp(chest, throat, 0.68)
    rot[12] = simd_slerp(throat, face, 0.32)
    rot[13] = face
    rot[14] = face * Q(angle: p.jaw, axis: right)

    // A planted foot has a fixed mark in the battle lane, independent of
    // the chest's yaw and pitch. Transfer the contact in the airborne part
    // of a stride. Sceptile's toe pads are 10/768 above the bind tail.
    let mark = p.mark * V(near, 0, 1)
    let transfer = smooth(dot(shift, mark) / max(0.01, length_squared(mark)), 0.15, 0.68)
    let lock = 1 - smooth(max(p.tuck, smooth(rise, 0.067, 0.24)), 0, 0.94)
    let plant = (mark * transfer - shift) * lock
    let plantYaw = Q(angle: (p.mark.y * near * transfer - yaw + p.footTurn) * lock, axis: up)
    let toLocal = Q(angle: -yaw, axis: up)
    var targets = [V]()
    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let k = 1 + 4 * i
      let sign = s * near
      let step = sign * p.stride
      let ankle = j[k + 2].pivot
      let base = V(0.396 * s, ankle.y - 10 / 768 - sink, -0.102 + sign * 0.126)
      var target = plantYaw.act(base) + toLocal.act(plant)
      target += V(-s * 0.094, 0.17 + 0.053 * sign, -0.035) * p.tuck
      target += V(0, 0.064 * abs(step), 0.21 * step)
      let toe = 0.28 * p.tuck - 0.17 * step
      rot[k + 2] = plantYaw * turn(V(toe, -0.57 * s + 0.22 * s * p.tuck, -0.09 * s * p.tuck))
      rot[k + 3] = rot[k + 2] * turn(V(-0.24 * p.tuck, 0.12 * s * p.tuck, 0))
      let socket = pelvic.act(j[k].pivot - j[0].pivot)
      let delta = (target - center - socket) * V(1, 0, 1)
      let reach = length(j[k + 1].pivot - j[k].pivot) + length(ankle - j[k + 1].pivot)
      let span = min(length(delta), 0.635)
      target -= delta * (1 - span / max(0.0001, length(delta)))
      center.y = min(center.y, target.y - socket.y + sqrt(reach * reach - span * span - 0.0004))
      targets.append(target)
    }

    for i in 0...1 {
      let s: Float = i == 0 ? 1 : -1
      let k = 1 + 4 * i
      let hip = center + pelvic.act(j[k].pivot - j[0].pivot)
      let reach = targets[i] - hip
      let d = length(reach)
      let axis = reach / d
      let pole = V(s * (0.72 + 0.52 * p.fall), 0, 1)
      let out = normalize(pole - axis * dot(pole, axis))
      let u = j[k + 1].pivot - j[k].pivot
      let v = j[k + 2].pivot - j[k + 1].pivot
      let along = (length_squared(u) + d * d - length_squared(v)) / (2 * d)
      let knee = axis * along + out * sqrt(max(0, length_squared(u) - along * along))
      rot[k] = Q(from: normalize(u), to: normalize(knee))
      rot[k + 1] = Q(from: normalize(v), to: normalize(reach - knee))

      let arm = s == near ? p.sword : p.guardArm
      let a = 15 + 11 * i
      func aim(_ index: Int, _ angles: V) -> Q {
        let shaft = normalize(j[index + 1].pivot - j[index].pivot)
        let swing = turn(V(0, -s * angles.x, s * angles.y))
        return swing * Q(angle: angles.z, axis: right) * Q(from: shaft, to: s * right)
      }
      rot[a + 1] = aim(a + 1, arm.upper)
      rot[a] = simd_slerp(chest, rot[a + 1], 0.23)
      let lower = aim(a + 2, arm.lower)
      rot[a + 2] = lower
      let hand = lower * turn(V(0, -s * 0.14, s * arm.wrist))
      rot[a + 3] = hand
      for f in 0...2 {
        let lane: Float = f == 0 ? 0 : f == 1 ? 1 : -1
        let close = arm.grip * (0.87 - 0.1 * lane)
        let point = V(0.13 * lane * close, s * lane * (0.37 * close - 0.12), -s * close)
        rot[a + 4 + f] = hand * turn(point)
      }
      if p.fall > 0 && s == near {
        // Catch the collapse on the leading hand. Use the actual three
        // talon tips and the dipping shoulder, preserving both bone lengths.
        let spine = center + rot[9].act(j[10].pivot - j[9].pivot)
        let socket = spine + chest.act(j[a].pivot - j[10].pivot)
        let shoulder = socket + rot[a].act(j[a + 1].pivot - j[a].pivot)
        let elbow = shoulder + rot[a + 1].act(j[a + 2].pivot - j[a + 1].pivot)
        let lever = lower.act(j[a + 3].pivot - j[a + 2].pivot)
        let hinge = Q(angle: -s * arm.lower.x, axis: up).act(s * front)
        let tips = [V(s * 845, 854, 490), V(s * 826, 859, 560), V(s * 826, 860, 421)]
        var bend: Float = -0.32
        for f in 0...2 {
          let joint = j[a + 4 + f].pivot
          let palm = hand.act(joint - j[a + 3].pivot)
          let claw = rot[a + 4 + f].act(tips[f] / 768 - joint)
          bend = max(bend, clearance(hinge, lever + palm + claw, elbow.y + sink - 0.004))
        }
        let liftHand = Q(angle: min(0.42, bend) * smooth(p.fall, 0.35, 0.71), axis: hinge)
        for k in (a + 2)...(a + 6) { rot[k] = liftHand * rot[k] }
      }
      for f in 0...1 {
        let sign: Float = f == 0 ? 1 : -1
        let ripple = live * 0.064 * sin(3.62 * seconds - 0.82 * sign + s)
        let leaf = rot[a + 2] * turn(V(sign * (0.08 + 0.38 * p.fan), s * 0.23 * p.snap, 0))
        rot[a + 7 + f * 2] = leaf
        rot[a + 8 + f * 2] = leaf * turn(V(sign * p.fan + ripple, 0, -s * (p.snap + ripple)))
        let lidAxis = normalize(V(0.46, 0, -s * 0.89))
        rot[56 + 2 * i + f] = face * Q(angle: sign * p.blink * 0.126, axis: lidAxis)
      }
    }

    // Sweep from the thick tail base to the tapered end. The broad fan is
    // carried by three separate vertebrae, with the bottom leaves opening
    // toward the sides on a deep crouch.
    for i in 0..<7 {
      let f = Float(i) / 6
      let wave = live * sin(2.04 * seconds - 3.4 * f)
      let drag = live * sin(2.69 * seconds - 2.9 * f)
      var angle = p.tail
      angle.x += 0.14 * drag * f + (0.12 + p.snap) * f
      angle.y += 0.52 * wave * f + p.snap * (2 * f - 1)
      angle.z += 0.16 * drag * f
      let orientation = turn(angle * mirror + V(0, -0.49 * yaw, 0))
      rot[37 + i] = simd_slerp(pelvic, orientation, min(1, 0.52 + f * 1.8))
    }
    var base = center + pelvic.act(j[37].pivot - j[0].pivot)
    for i in 37...38 { base += rot[i].act(j[i + 1].pivot - j[i].pivot) }
    for tier in 0..<3 {
      let stem = 39 + tier
      for k in 0..<4 {
        let side: Float = k < 2 ? 1 : -1
        let high: Float = k % 2 == 0 ? 1 : -1
        let trail = 0.083 * live * sin(3.4 * seconds - Float(tier) * 0.79 + high + side)
        let flare = p.fan + trail + (high < 0 ? 0.19 + 0.59 * p.fall : 0)
        let rib = V(0.23 * high * p.snap, side * (0.21 * p.snap + trail), -side * high * flare)
        let joint = 44 + 4 * tier + k
        var q = rot[stem] * turn(rib)
        if high < 0 {
          // Test both serrations: the near one can dip lower than the tip
          // of the tail when the fan banks through a turn.
          let f = Float(tier)
          let pin = j[joint].pivot
          let y = base.y + rot[stem].act(pin - j[stem].pivot).y + sink
          let first = V(side * (311 - 18 * f), 74 - 30 * f, -7 - 205.5 * f)
          let last = V(side * (302 - 18 * f), 60 - 30 * f, -103 - 205.5 * f)
          let hinge = rot[stem].act(front * side)
          let a = clearance(hinge, q.act(first / 768 - pin), y - 0.026)
          let b = clearance(hinge, q.act(last / 768 - pin), y - 0.026)
          q = Q(angle: min(1.1, max(0, a, b)), axis: hinge) * q
        }
        rot[joint] = q
      }
      base += rot[stem].act(j[stem + 1].pivot - j[stem].pivot)
    }

    // Absolute rotations, parent-relative positions. Only Hips translates.
    // Field will apply the stage tilt, lift and travel after skinning.
    var result = [simd_float4x4]()
    result.reserveCapacity(j.count)
    for (index, joint) in j.enumerated() {
      let q = level * rot[index]
      let pivot = SIMD4<Float>(joint.pivot, 1)
      let position = joint.parent < 0
        ? SIMD4(level.act(center) + unpitch.act(correction), 1)
        : result[joint.parent] * pivot
      var m = simd_float4x4(q)
      m.columns.3 = position - SIMD4(q.act(joint.pivot), 0)
      result.append(m)
    }
    return result
  }
}
