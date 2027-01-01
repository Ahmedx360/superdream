import simd

// Regular 323, cartridge species 340, on the 60 joints from skin323. Work on
// a level floor with +Z down the lane and +X on the camera side, then mirror
// the performance for the reverse shot. Two loaded vents ride on this animal.
// Every footfall reaches the stones a few frames after it reaches the hoof.
enum CameruptRig {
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

  private struct Motion {
    // Travel moves the mark. The four hooves are placed against the lane
    // itself, so a body that leans or walks cannot drag a planted one.
    // Near fore, far fore, near hind, far hind. Y is clearance.
    var travel = V.zero, shift = V.zero
    var hoof = Array(repeating: V.zero, count: 4)
    var barrel = V.zero, chest = V.zero, neck = V.zero, face = V.zero
    var dive: Float = 0, fold: Float = 0
    var breath: Float = 0, gape: Float = 0, chew: Float = 0, smirk: Float = 0, sniff: Float = 0
    var lid = SIMD2<Float>.zero, squint: Float = 0
    var ears: Float = 0, listen: Float = 0, tail = V.zero
    // Charge swells a vent, blow flares its rim. Front in x, rear in y.
    var charge = SIMD2<Float>.zero, blow = SIMD2<Float>.zero
    var seethe: Float = 0, clock: Float = 0
    var jolts = [(age: Float, force: Float)]()

    mutating func jolt(_ age: Float, _ force: Float) {
      if age >= 0 && age < 44 && force > 0.01 { jolts.append((age, force)) }
    }

    // Lift one hoof, swing it by d and set it down again on b.
    mutating func step(_ i: Int, _ t: Float, _ a: Float, _ b: Float, _ d: V, _ lift: Float,
                       _ w: Float = 1) {
      hoof[i] += (d * smooth(t, a, b) + up * (lift * arc(t, a, b))) * w
    }

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 574)
      let b = Float(tick % 176)
      clock = Float(tick)
      let draw = pulse(b, 0, 63, 74, 137)
      let sigh = pulse(b, 71, 94, 101, 151)
      // Work the cud to one side, swallow. Eye the opponent down the nose.
      let cud = pulse(t, 18, 33, 118, 131) * quiet
      let grind = (t - 18) * (2 * .pi / 25)
      let gulp = pulse(t, 127, 137, 140, 155) * quiet
      let sneer = pulse(t, 158, 197, 254, 293) * quiet
      let lean = pulse(t, 262, 294, 338, 366) * quiet
      // A bubble climbs the front vent. The burp surprises its owner, who
      // checks over the shoulder and pretends that nothing happened.
      let gas = pulse(t, 356, 397, 402, 409) * quiet
      let burp = pulse(t, 402, 407, 411, 431) * quiet
      let check = pulse(t, 417, 441, 463, 489) * quiet
      let doze = pulse(t, 494, 536, 548, 561) * quiet
      let start = pulse(t, 548, 556, 558, 571) * quiet
      breath = draw - 0.22 * sigh
      shift = V(0.038 * lean, 0.010 * draw - 0.012 - 0.017 * sigh, 0.008 * draw)
      shift.y -= 0.027 * burp + 0.016 * doze
      barrel = V(-0.010 * draw, 0.028 * lean, -0.042 * lean)
      chest = V(0.014 * draw - 0.02 * burp, 0.036 * sneer - 0.05 * check, 0.022 * lean)
      neck = V(0.024 - 0.043 * draw + 0.031 * sigh, 0.12 * sneer - 0.17 * check, -0.034 * lean)
      neck.x += -0.075 * sneer + 0.16 * doze - 0.09 * start + 0.055 * gulp
      face = V(0.035 * sigh, 0.055, 0.0)
      face += V(-0.11, 0.18, -0.12) * sneer + V(-0.05, -0.31, 0.16) * check
      face += V(0.17, 0.03, 0.12) * doze + V(-0.13, 0, -0.04) * start
      face.x += 0.028 * cud * cos(grind) - 0.075 * gulp - 0.12 * burp
      chew = cud * sin(grind)
      gape = 0.17 * cud * (0.5 - 0.5 * cos(grind)) + 0.12 * sigh * quiet + 0.42 * burp
      smirk = 0.88 * sneer + 0.53 * pulse(t, 463, 477, 492, 520) * quiet
      sniff = 0.6 * pulse(t, 176, 184, 186, 198) * quiet
      lid = SIMD2(0.14, 0.14) + SIMD2(0.38, -0.08) * sneer - SIMD2(0.21, 0.29) * check
      lid += SIMD2(0.80, 0.86) * doze - SIMD2(0.24, 0.24) * start - SIMD2(0.32, 0.32) * burp
      squint = 0.19 * sneer + 0.24 * doze
      ears = -0.12 * sigh - 0.33 * doze + 0.51 * start + 0.27 * burp
      listen = (pulse(t, 141, 149, 151, 167) - 0.7 * pulse(t, 155, 163, 165, 181)) * quiet
      listen += (0.66 * pulse(t, 301, 309, 310, 322) - pulse(t, 312, 320, 322, 337)) * quiet
      listen -= 0.55 * check
      let swat = pulse(t, 306, 317, 318, 331) - 0.8 * pulse(t, 322, 333, 335, 350)
      tail = V(0.07 * draw + 0.22 * burp - 0.12 * doze, 0.62 * swat * quiet, 0)
      charge = SIMD2(0.28 * draw + 0.94 * gas, 0.28 * pulse(b, 14, 77, 88, 151) + 0.2 * gas)
      blow = SIMD2(0.20 * sigh + 1.06 * burp, 0.27 * pulse(b, 80, 103, 110, 160))
      seethe = 0.36 * gas
      jolt(t - 405, 0.62 * quiet)
      // Ease one hip, then plant the hoof again.
      step(2, t, 274, 299, .zero, 0.075, quiet)
      step(2, t, 340, 359, .zero, 0.045, quiet)
      jolt(t - 359, 0.24 * quiet)
      step(1, t, 549, 559, .zero, 0.055, quiet)
      jolt(t - 559, 0.33 * quiet)
    }

    // Fold like a camel. The knees go first and the rump follows.
    mutating func kneel(_ fore: Float, _ hind: Float) {
      let both = 0.5 * (fore + hind)
      fold = max(fold, both)
      shift.y -= 0.205 * both
      barrel.x += 0.098 * (fore - hind)
      hoof[0] += V(0.105, 0, 0.20) * fore
      hoof[1] += V(-0.09, 0, 0.14) * fore
      hoof[2] += V(0.13, 0, 0.03) * hind
      hoof[3] += V(-0.12, 0, 0.10) * hind
    }

    // Rake the turf, walk in on the diagonals and lean on the last step.
    // The shove belongs to the damage clock, however long that takes.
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
      let drive = max(5, delay)
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let u = h - delay
      let live = (1 - hit) * (b.missed ? 1 - b.resolve : 1 - smooth(b.age, 219, 263))
      let a: Float = short ? 32 : 74
      // Rough distance left between the brow and the opponent's chest.
      let reach: Float
      switch target {
      case 111, 321, 339, 340, 366, 384, 313: reach = 0.31
      case 277, 280, 283, 288, 320: reach = 0.60
      default: reach = 0.52
      }

      let rake = b.missed ? 0 : live
      let back = a * 0.31, end = a * 0.62
      step(0, t, 3, back * 0.8, V(0.01, 0, 0.105), 0.10, rake)
      hoof[0].z -= 0.23 * smooth(t, back * 0.85, end - 3) * rake
      step(0, t, end - 1, a - 2, V(-0.01, 0, 0.125), 0.075, rake)
      jolt(t - back, 0.42 * rake)
      let scrape = pulse(t, back * 0.7, back, end - 5, end + 2) * live
      let sink = pulse(t, a * 0.55, a - 3, a + 3, a + 19) * live
      let set = smooth(t, a * 0.4, a + 38) * live
      let advance = 0.24 * smooth(t, a, a + 47) * live
      let pace: [Float] = [33, 11, 22, 0]
      for i in 0..<4 {
        let at = a - 3 + pace[i] * 0.94
        step(i, t, at, at + 15, V(0, 0, 0.24), 0.088, live)
        jolt(t - at - 15, 0.33 * live)
      }
      let roll = pulse(t, a - 3, a + 6, a + 10, a + 21) - pulse(t, a + 9, a + 19, a + 23, a + 35)
        + 0.8 * pulse(t, a + 22, a + 31, a + 34, a + 49)
      travel.z += advance
      shift += V(-0.034, -0.030, -0.055) * scrape + V(-0.012, -0.044, -0.088) * sink
      shift += V(-0.025 * roll * live, -0.045 * set, 0.055 * set)
      barrel += V(-0.026 * sink + 0.05 * set, 0.035 * sink, 0.041 * roll * live)
      chest += V(0.026 * set, -0.05 * scrape, -0.03 * roll * live)
      neck += V(0.17 * set + 0.10 * scrape, -0.10 * scrape, 0)
      face += V(0.20 * set + 0.12 * scrape, -0.055, 0.075 * scrape)
      lid += SIMD2(0.21, 0.21) * set
      ears -= 0.72 * set
      sniff += pulse(t, end - 2, end + 5, end + 7, end + 19) * live
      charge += SIMD2(0.42, 1.05) * set
      blow += SIMD2(0.62, 0.39) * (pulse(t, back - 4, back + 2, back + 6, back + 22) * live)
      blow += SIMD2(0.42, 0.58) * (pulse(t, a + 11, a + 17, a + 21, a + 36) * live)
      seethe += 0.62 * smooth(t, a + 16, a + 47) * live
      tail += V(0.32 * set, 0.3 * roll * live, 0)

      if b.missed {
        // Too much animal to stop. Slew past the mark on the front hooves,
        // catch the weight and back up with a sour look at the target.
        let veer = pulse(b.age, 62, 87, 98, 138)
        travel += V(-0.24, 0, 0.12) * veer
        for i in 0..<4 {
          hoof[i] += V(-0.24, 0, 0.12) * veer
          let late = Float(i) * 3
          hoof[i].y += 0.085 * (arc(b.age, 62 + late, 79 + late) + arc(b.age, 99 + late, 135 + late))
        }
        shift.y += 0.03 * (arc(b.age, 62, 88) + arc(b.age, 99, 144))
        jolt(b.age - 88, 0.8)
        jolt(b.age - 144, 0.5)
        barrel += V(0.045, -0.11, 0.065) * veer
        neck += V(-0.08, 0.12, 0) * veer
        face += V(-0.18, 0.26, 0.17) * veer
        gape += 0.33 * veer
        return
      }
      if b.contact == nil {
        for i in 0..<4 { hoof[i].y += 0.075 * arc(b.age, 219 + Float(i) * 4, 247 + Float(i) * 5) }
      }

      let strike = hit * (1 - smooth(u, 3, 9))
      let jam = pulse(u, -1, 1, 3, 9)
      let hoist = pulse(u, 1, 7, 9, 18)
      let home = min(27, 35 - delay)
      let gone = smooth(u, 7, home)
      travel.z += reach * hit * (1 - gone)
      for i in 0..<4 {
        // Throw the forehand in. Drive off the rear pair and drag them up.
        let late: Float = i < 2 ? 0 : 1.6
        let forth = smooth(b.contact ?? 0, late, drive + 1.4 * late)
        let slip = Float(i) * 1.1
        let away = smooth(u, 7 + slip, home - 3.3 + slip)
        hoof[i].z += reach * forth * (1 - away)
        hoof[i].y += (i < 2 ? 0.12 : 0.035) * arc(b.contact ?? 0, late, drive + late)
        hoof[i].y += (i < 2 ? 0.105 : 0.08) * arc(u, 7 + slip, home - 3.3 + slip)
      }
      jolt(u, 1.35)
      jolt(u - home + 3, 0.72)
      let settle = pulse(u, home - 5, home - 1, home, 37.5 - delay)
      shift += V(0, -0.052, 0.098) * strike + V(0, 0.034, -0.03) * hoist
      shift.y -= 0.05 * settle
      shift.y += 0.028 * arc(u, 7, home)
      barrel += V(0.082, 0.03, -0.02) * strike + V(-0.075, -0.03, 0.02) * hoist
      chest.x += 0.05 * strike - 0.052 * hoist
      neck += V(0.17, -0.03, 0) * strike + V(-0.17, 0.05, 0) * hoist
      face += V(0.27, -0.04, 0) * strike + V(0.12, -0.05, 0) * settle
      if b.move == .strength {
        // Get under it, take the weight on alternate shoulders, then heave.
        let heave = pulse(h, 0, 4, 6, 9) - pulse(h, 5, 9, 10, 14)
        shift.x += 0.036 * heave
        barrel.z += 0.10 * heave
        face += V(-0.07 * abs(heave), 0.13 * heave, -0.19 * heave)
        face.x -= 0.34 * hoist
      } else if b.move == .rockSmash {
        let cock = arc(h, 0, 9)
        shift.y += 0.05 * cock
        barrel.x -= 0.14 * cock
        neck.x -= 0.24 * cock
        face += V(-0.24, 0.11, 0.1) * cock
        face.x -= 0.17 * hoist
      } else {
        face += V(-0.29, 0.13, 0.13) * hoist
      }
      gape += 0.30 * hoist
      ears += 0.50 * hoist - 0.55 * strike
      lid += SIMD2(0.36, 0.36) * jam
      squint += 0.5 * jam
      blow += SIMD2(1.05, 1.25) * pulse(u, 0, 4, 8, 23)
      seethe += 0.7 * pulse(u, 0, 3, 7, 16)
      tail += V(-0.32 * strike + 0.46 * hoist, 0.2 * settle, 0)
    }

    // Rear up over the hind hooves, hang, then drop two tons on the court.
    // Between the cue and the hit the forehand comes back up and waits.
    mutating func stamp(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge, h = b.impact
      let triple = b.move == .magnitude, slide = b.move == .rockSlide
      let strike: Float = slide ? 6 : triple ? 3 : 4
      let at: Float = slide ? 46 : triple ? 84 : 54
      let wait = live * (1 - smooth(h, 0, strike))
      let load = pulse(t, at - 47, at - 36, at - 31, at - 21) * wait
      var rear = pulse(t, at - 36, at - 14, at - 8, at) * wait
      let pose = smooth(t, at + 13, at + 50) * wait
      rear += 0.62 * pose
      if triple {
        // Left, right, then both together. Each one lands harder.
        for (i, foot) in [0, 1].enumerated() {
          let down: Float = i == 0 ? 28 : 55, side: Float = i == 0 ? 1 : -1
          let up = arc(t, down - 19, down) * wait * (0.8 + 0.2 * Float(i))
          hoof[foot].y += 0.17 * up
          shift.x -= 0.044 * side * up
          barrel.z += 0.056 * side * up
          chest.x -= 0.044 * up
          face += V(0.05, -0.14 * side, 0.07 * side) * up
          jolt(t - down, (0.62 + 0.22 * Float(i)) * wait)
        }
      }
      let crush = pulse(t, at - 3, at + 2, at + 5, at + 19) * wait
      let smash = pulse(h, strike - 3, strike, strike + 3, strike + 14)
      let echo = triple ? pulse(h, 8, 11, 13, 21) : 0
      let drop = crush + smash + 0.6 * echo
      jolt(t - at, 1.25 * wait)
      jolt(h - strike, 1.65)
      if triple { jolt(h - 11, 1.15) }
      barrel.x += 0.036 * load - 0.31 * rear + 0.055 * drop
      shift += V(0, -0.048, -0.055) * load + V(0, 0.092, -0.062) * rear
      shift += V(0, -0.076, 0.03) * drop
      chest.x -= 0.055 * rear - 0.03 * drop
      neck.x += 0.10 * load + 0.12 * rear + 0.10 * drop
      face += V(0.12 * load + 0.05 * rear + 0.16 * drop, 0.09 * rear, 0.05 * rear)
      hoof[0] += V(0.022, 0.40, 0.065) * rear
      hoof[1] += V(-0.022, 0.34, 0.018) * rear
      // The held rear quivers in the near knee, a wound spring, not a loop.
      let strain = pose * (arc(t, at + 34, at + 43) - 0.7 * arc(t, at + 61, at + 72) + 0.9 * arc(t, at + 92, at + 101))
      hoof[0].y += 0.033 * strain
      ears += 0.28 * rear - 0.55 * drop
      gape += 0.30 * rear + 0.17 * drop
      lid += SIMD2(0.12, 0.12) * pose + SIMD2(0.4, 0.4) * drop
      squint += 0.42 * drop
      charge += SIMD2(0.76, 1.1) * (load + rear)
      blow += SIMD2(1.2, 1.2) * min(1.2, crush + smash) + SIMD2(0.9, 0.3) * echo
      seethe += 0.35 * pose + 0.95 * pulse(h, strike, strike + 2, strike + 12, strike + 24)
      tail += V(-0.24 * rear + 0.38 * drop, 0.12 * strain, 0)
    }

    // Stoke both vents and pour it out through the mouth. Fire leaves at
    // half a unit off the turf, so the chin stays level under the blast.
    mutating func breathe(_ b: BattleBeat, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let coals = b.move == .ember, ball = b.move == .fireBlast
      let flood = b.move == .overheat || b.move == .hyperBeam || b.move == .solarBeam
      let hold = live * (1 - smooth(h, ball ? 8 : 14, 31))
      let fire: Float = ball ? 62 : 51
      let load = pulse(t, 3, 26, 32, 49) * hold
      let fill = pulse(t, 15, fire - 9, fire - 6, fire + 5) * hold
      let blast: Float
      if coals { blast = pulse(t, 48, 56, 70, 101) * hold }
      else if ball { blast = max(pulse(t, 57, 65, 72, 96) * 0.55, pulse(h, 0, 4, 9, 22)) * hold }
      else { blast = smooth(t, 48, 60) * (1 - smooth(h, 9, 23)) * hold }
      var kick: Float = 0
      if coals {
        for frame: Float in [56, 60, 64] { kick += pulse(t, frame - 1.6, frame, frame + 0.6, frame + 3.4) }
      } else if ball {
        kick = pulse(t, 61, 65, 67, 82) + 1.35 * pulse(h, 3, 6, 8, 19)
      } else {
        // The three surges of the jet, unevenly spaced.
        kick = pulse(t, 51, 62, 66, 86) + 0.74 * pulse(t, 90, 108, 113, 135) + pulse(t, 143, 157, 164, 186)
        kick += 0.9 * pulse(h, 0, 4, 9, 20)
      }
      kick *= hold
      let spent = pulse(t, coals ? 88 : 400, coals ? 104 : 410, 112, 139) * hold + pulse(h, 19, 27, 28, 37)
      let brace = max(load, smooth(t, 26, 52) * hold)
      // Set the forefeet apart before the thrust arrives.
      step(0, t, 22, 36, V(0.035, 0, 0.085), 0.075, hold)
      step(1, t, 31, 44, V(-0.03, 0, -0.045), 0.065, hold)
      if h > 14 {
        hoof[0].y += 0.06 * arc(h, 14, 31)
        hoof[1].y += 0.06 * arc(h, 14, 31)
      }
      jolt(t - 36, 0.34 * hold)
      jolt(t - 44, 0.4 * hold)
      shift += V(0, -0.036, -0.052) * load + V(0, 0.018, -0.03) * fill
      shift += V(0, -0.040, 0.052) * blast - V(0, 0.004, 0.044) * kick
      shift.y -= 0.018 * brace + 0.036 * spent
      barrel.x += 0.03 * load - 0.058 * fill + 0.038 * blast - 0.02 * kick
      chest.x += -0.06 * fill + 0.036 * blast
      neck += V(0.11 * load - 0.25 * fill + 0.03 * blast - 0.055 * kick + 0.1 * spent, 0, 0)
      face += V(0.10 * load - 0.22 * fill - 0.17 * blast - 0.045 * kick, 0.07 * load, 0)
      face.y -= 0.055 * blast
      gape += 0.10 * fill + 0.92 * blast + 0.10 * kick + 0.24 * spent
      breath += 1.15 * fill - 0.4 * blast
      ears += 0.27 * fill - 0.74 * blast - 0.16 * kick
      lid += SIMD2(0.24, 0.24) * blast
      squint += 0.3 * blast
      charge += SIMD2(1.05, 1.05) * fill + SIMD2(0.35, 0.62) * blast
      let power: Float = flood ? 1.25 : coals ? 0.8 : 1
      blow += SIMD2(0.72, 0.52) * (kick * power) + SIMD2(0.3, 0.42) * blast
      blow += SIMD2(0.5, 0.9) * spent
      seethe += (0.24 * fill + 0.62 * blast + 0.25 * kick) * power
      tail += V(0.34 * fill - 0.24 * blast + 0.17 * kick, 0.18 * spent, 0)
    }

    // Both vents go off in turn while the hind end bucks under them.
    mutating func erupt(_ t: Float, _ at: Float, _ hold: Float) {
      let load = pulse(t, at - 49, at - 13, at - 8, at + 1) * hold
      let one = pulse(t, at - 3, at + 2, at + 8, at + 29) * hold
      let two = pulse(t, at + 9, at + 14, at + 20, at + 43) * hold
      shift += V(0, -0.082, -0.032) * load + V(0, 0.038, 0.012) * one - V(0, 0.050, 0) * two
      barrel.x += 0.045 * load + 0.052 * one - 0.026 * two
      chest.x += 0.032 * load - 0.045 * one
      neck.x += 0.18 * load - 0.13 * one + 0.05 * two
      face += V(0.19 * load - 0.20 * one, 0.05, 0.05 * two)
      jolt(t - at, 1.05 * hold)
      jolt(t - at - 12, 1.35 * hold)
      charge += SIMD2(1.2, 1.2) * load
      blow += SIMD2(1.35, 0.25) * one + SIMD2(0.35, 1.45) * two
      seethe += 0.62 * load + 0.72 * max(one, two)
      ears += -0.44 * load + 0.34 * one
      squint += 0.33 * load
      lid += SIMD2(0.36, 0.36) * load
      gape += 0.34 * one + 0.16 * two
      tail.x += 0.36 * one - 0.2 * load
    }

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let hold = live * (1 - smooth(h, 0, 22))
      let force = min(1, b.force) * hold
      switch b.move {
      case .earthquake, .magnitude, .rockSlide:
        stamp(b, live)
      case .ember, .flamethrower, .fireSpin, .fireBlast, .overheat, .solarBeam, .hyperBeam,
        .dragonBreath, .weatherBall:
        breathe(b, live)
      case .rockThrow, .rockTomb, .sunnyDay:
        // Lob it straight out of the back, then hold still underneath it.
        let sun = b.move == .sunnyDay
        let at: Float = sun ? 55 : b.move == .rockTomb ? 106 : 70
        erupt(sun ? t : b.performanceAge, at, hold)
        let admire = pulse(sun ? t : b.performanceAge, at + 26, at + 48, at + 78, at + 118) * hold
        neck.x -= 0.15 * admire
        face += V(-0.17, 0.12, -0.06) * admire
        smirk += 0.8 * admire
        lid += SIMD2(0.2, 0) * admire
      case .sandstorm, .sandAttack, .mudSlap, .mudSport:
        // Two flat swipes of a forehoof, with the shoulder behind them.
        let at: Float = b.move == .mudSlap ? 53 : b.move == .sandAttack ? 72 : 60
        let cock = pulse(t, at - 47, at - 17, at - 11, at) * hold
        let flick = pulse(t, at - 7, at + 2, at + 7, at + 25) * hold
        let face2 = pulse(t, at + 20, at + 42, at + 80, at + 116) * hold
        hoof[0] += V(0.04, 0.09, -0.12) * cock + V(-0.035, 0.17, 0.24) * flick
        shift += V(-0.05, -0.034, -0.032) * cock + V(-0.04, 0.0, 0.028) * flick
        barrel += V(0.028, -0.05, 0.045) * cock + V(-0.045, 0.06, 0.02) * flick
        neck += V(0.15, -0.09, 0) * cock + V(-0.09, 0.10, 0) * flick
        face += V(0.18, -0.09, -0.08) * cock + V(-0.10, 0.12, 0.10) * flick + V(0.08, 0.05, 0) * face2
        jolt(t - at - 25, 0.62 * hold)
        blow += SIMD2(0.7, 0.45) * flick
        charge += SIMD2(0.5, 0.5) * cock
        lid += SIMD2(0.36, 0.36) * face2
        ears -= 0.45 * face2
        tail.y += 0.42 * cock - 0.38 * flick
      case .focusEnergy, .bulkUp:
        // Three pumps, each building on the last, then dead still.
        for i in 0..<3 {
          let f = t - 46 - Float(i) * 24, size = (0.55 + 0.25 * Float(i)) * hold
          let suck = pulse(f, -21, -6, -3, 3) * size
          let push = pulse(f, -2, 4, 8, 19) * size
          let foot = i % 2
          hoof[foot].y += 0.13 * arc(f, -15, 5) * size
          shift.y += 0.014 * suck - 0.05 * push
          shift.x += (i % 2 == 0 ? -0.03 : 0.03) * arc(f, -15, 5) * size
          neck.x += -0.09 * suck + 0.12 * push
          face.x += 0.05 * suck + 0.07 * push
          charge += SIMD2(1, 1) * suck
          blow += (i == 1 ? SIMD2(0.3, 1.2) : SIMD2(1.2, 0.5)) * push
          jolt(f - 5, 0.95 * size)
        }
        let lock = pulse(t, 107, 124, 157, 203) * hold
        neck.x += 0.12 * lock
        face += V(0.12, 0.03, -0.07) * lock
        lid += SIMD2(0.34, 0.34) * lock
        smirk += 0.6 * lock
        seethe += 0.55 * lock
        ears -= 0.35 * lock
      case .leer, .harden, .defenseCurl, .block, .protect, .bide:
        // Drop the shoulders, spread the forefeet, let the vents do the rest.
        let hush = b.move == .leer
        let guardUp = b.move == .protect ? pulse(t, 14, 47, 150, 199) * hold : force
        step(0, t, 14, 31, V(0.052, 0, 0.055), 0.075, hold * (1 - smooth(t, 168, 200)))
        step(1, t, 23, 40, V(-0.052, 0, 0.05), 0.07, hold * (1 - smooth(t, 168, 200)))
        hoof[0].y += 0.05 * arc(t, 168, 200) * hold
        hoof[1].y += 0.05 * arc(t, 168, 200) * hold
        jolt(t - 31, 0.42 * hold)
        jolt(t - 40, 0.45 * hold)
        shift += V(0, hush ? -0.032 : -0.075, hush ? 0.07 : -0.035) * guardUp
        barrel.x += 0.036 * guardUp
        neck.x += (hush ? 0.06 : 0.17) * guardUp
        face += V(hush ? 0.05 : 0.17, 0.05, hush ? -0.15 : 0) * guardUp
        lid += SIMD2(hush ? 0.40 : 0.55, hush ? 0.08 : 0.55) * guardUp
        smirk += (hush ? 1 : 0.2) * guardUp
        ears -= 0.52 * guardUp
        charge += SIMD2(0.7, 0.7) * guardUp
        blow += SIMD2(0.75, 0.75) * pulse(t, 66, 77, 83, 113) * hold
        seethe += 0.28 * guardUp
        tail.x -= 0.27 * guardUp
      case .rest:
        // Camels lie down in three movements and so does this one.
        let fore = pulse(t, 18, 47, 170, 193) * hold
        let hind = pulse(t, 37, 66, 181, 209) * hold
        kneel(fore, hind)
        let sleep = pulse(t, 60, 88, 163, 184) * hold
        let snore = pulse(t, 88, 107, 112, 128) + 0.9 * pulse(t, 129, 147, 151, 166)
        neck += V(0.17, 0.10, 0.03) * sleep
        face += V(0.15, 0.15, 0.10) * sleep
        neck.x -= 0.055 * snore * hold
        lid += SIMD2(0.74, 0.74) * sleep
        squint += sleep
        ears -= 0.44 * sleep
        breath += 1.1 * snore * hold
        charge += SIMD2(0.5, 0.3) * snore * hold
        blow += SIMD2(0.55, 0.4) * (pulse(t, 108, 119, 122, 137) + pulse(t, 148, 158, 160, 174)) * hold
        jolt(t - 47, 0.4 * hold)
        jolt(t - 66, 0.55 * hold)
        tail.x -= 0.32 * sleep
      case .amnesia:
        // The chewing stops. Nothing at all happens. Then it starts again.
        let blank = pulse(t, 34, 63, 131, 161) * hold
        let tip = pulse(t, 63, 83, 122, 148) * hold
        let back = pulse(t, 148, 161, 165, 190) * hold
        neck += V(-0.05, 0.05, 0) * blank
        face += V(-0.06, 0.09, 0.05) * blank + V(0, 0.03, 0.17) * tip + V(0.10, -0.08, -0.06) * back
        gape += 0.33 * blank
        lid -= SIMD2(0.34, 0.12) * tip
        chew += sin((t - 148) * 0.32) * pulse(t, 148, 156, 185, 203) * hold
        ears += 0.21 * tip
        listen += pulse(t, 91, 98, 99, 113) * hold
        blow += SIMD2(0.2, 0.75) * pulse(t, 104, 114, 118, 142) * hold
        jolt(t - 111, 0.3 * hold)
      case .yawn:
        let fill = pulse(t, 6, 58, 76, 97) * hold
        let slump = pulse(t, 91, 131, 158, 201) * hold
        shift.y += 0.018 * fill - 0.035 * slump
        barrel.x -= 0.032 * fill
        neck.x += -0.21 * fill + 0.14 * slump
        face += V(-0.29, 0.10, -0.08) * fill + V(0.13, 0.05, 0.08) * slump
        gape += 1.12 * pulse(t, 26, 65, 82, 104) * hold
        lid += SIMD2(0.72, 0.72) * pulse(t, 31, 63, 86, 110) * hold + SIMD2(0.74, 0.7) * slump
        ears += 0.33 * fill - 0.4 * slump
        breath += 1.1 * fill
        charge += SIMD2(0.8, 0.6) * fill
        blow += SIMD2(0.65, 0.45) * pulse(t, 80, 92, 97, 126) * hold
        tail.x += 0.3 * fill
      default:
        // Growl, roar and their kin. A foghorn, not a bark. The answering
        // note comes out of the back.
        let inhale = pulse(t, 13, 52, 60, 77) * hold
        let voice = max(pulse(t, 64, 79, 118, 158) * hold, 0.6 * force)
        let second = pulse(t, 97, 107, 118, 139) * hold
        shift += V(0, -0.038, -0.05) * inhale + V(0, 0.012, 0.062) * voice
        barrel.x += 0.022 * inhale - 0.05 * voice
        neck += V(0.12 * inhale - 0.19 * voice - 0.05 * second, 0, 0)
        face += V(0.13 * inhale - 0.20 * voice - 0.10 * second, 0.10 * voice - 0.13 * second, 0.05 * second)
        gape += 0.68 * voice + 0.21 * second
        breath += inhale
        lid += SIMD2(0.28, 0.28) * voice
        ears += 0.27 * inhale - 0.48 * voice
        charge += SIMD2(0.95, 0.95) * inhale
        blow += SIMD2(0.72, 0.32) * voice + SIMD2(0.3, 0.85) * second
        seethe += 0.52 * voice
        jolt(t - 70, 0.42 * hold)
        jolt(t - 99, 0.5 * hold)
        tail.x += 0.36 * voice
      }
    }

    // BattleBeat owns the tunnel. Shovel first, then go in nose down and
    // come up under the opponent with the front vent leading.
    mutating func burrow(_ b: BattleBeat, _ stage: V) {
      let t = b.performanceAge, h = b.impact
      let wait = 1 - smooth(h, 0, 4)
      let one = arc(t, 2, 17) * wait, two = arc(t, 15, 30) * wait
      let dig = pulse(t, 26, 41, 48, 58) * wait
      let rise = pulse(h, 4, 9, 12, 24)
      let land = pulse(h, 28, 31, 32, 37)
      // Drop the lift it adds for a stiff body while the hooves are down, and
      // surface short of the mark. This animal is a yard longer than most.
      travel = stage
      travel.y *= max(smooth(t, 27, 36), smooth(h, 0, 4)) * (1 - smooth(h, 24, 30))
      travel.z -= 1.0 * smooth(h, 0, 4) * (1 - smooth(h, 12, 30))
      for i in 0..<4 { hoof[i] += travel }
      hoof[0] += V(0.01, 0.13, 0.10) * one
      hoof[1] += V(-0.01, 0.13, 0.10) * two
      shift += V(-0.032 * (one - two), -0.03 * (one + two) - 0.052 * land, 0)
      barrel.z += 0.035 * (one - two)
      neck.x += 0.13 * (one + two) + 0.15 * dig - 0.12 * rise + 0.10 * land
      face += V(0.14 * (one + two) + 0.17 * dig - 0.21 * rise, 0.09 * (one - two), 0)
      dive = 0.92 * dig - 0.24 * rise
      gape += 0.27 * rise
      squint += 0.6 * dig
      lid += SIMD2(0.7, 0.7) * dig
      blow += SIMD2(1.1, 1.2) * rise
      seethe += 0.8 * rise + 0.4 * dig
      jolt(h - 31, 1.25)
      tail.x += 0.42 * dig
    }

    // Low and square, it skids where lighter animals fly. Only the
    // forehand comes off the ground, and the stones arrive last.
    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Not a leap. Swing the forehand out, then drag the rump round.
        let out = V(0.42, 0, -0.05)
        for (i, late) in [Float(0), 4, 11, 15].enumerated() {
          step(i, b.age, 47 + late, 68 + late, out, 0.115)
          step(i, b.age, 95 + late, 122 + late, -out, 0.09)
        }
        travel += out * (smooth(b.age, 48, 83) - smooth(b.age, 97, 139))
        let duck = pulse(b.age, 48, 72, 93, 127)
        let lead = pulse(b.age, 47, 60, 66, 84) - 0.8 * pulse(b.age, 95, 108, 114, 134)
        shift.y -= 0.036 * duck
        barrel += V(0.012, 0.10 * lead, 0.045 * lead)
        neck += V(0.07, -0.14, 0) * duck
        face += V(0.07, -0.18, 0.10) * duck
        jolt(b.age - 68, 0.5)
        jolt(b.age - 83, 0.72)
        jolt(b.age - 137, 0.5)
        lid -= SIMD2(0.24, 0.24) * lead
        smirk += pulse(b.age, 100, 112, 127, 143)
        return
      }
      var delay: Float = 0, taps: Float = 0
      switch b.move {
      case .rockSlide, .headbutt, .rollout, .spark: delay = 6
      case .rockSmash, .bide: delay = 8
      case .cut, .scratch:
        let cut = b.move == .cut
        let reach = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        delay = (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - reach * (1 - smooth(b.age, 217, 262)))
      case .bite, .earthquake, .thunderShock: delay = 4
      case .waterGun: delay = 2
      case .mudSlap, .magnitude: delay = 3
      case .poisonSting, .lowKick, .facade, .dig: delay = 7
      case .strength: delay = 13
      case .fireBlast: delay = 5
      case .armThrust:
        delay = b.knockout ? 6 : 20
        if !b.knockout { taps = pulse(h, 6, 8, 9, 12) - pulse(h, 12, 14, 16, 20) }
      case .doubleKick:
        delay = b.knockout ? 7 : 19
        if !b.knockout { taps = pulse(h, 7, 10, 12, 18) }
      case .ember:
        delay = 10
        taps = pulse(h, 2, 4, 4, 8) - pulse(h, 6, 8, 8, 12)
      default: break
      }
      let u = h - delay
      let water = b.move == .waterGun || b.move == .hydroPump || b.move == .surf
        || b.move == .muddyWater || b.move == .waterPulse
      let brace = b.status ? 0
        : smooth(b.performanceAge, 28, 108) * live * (1 - smooth(u, 0, 5))
      let press = min(1, b.pressure) * live * (1 - smooth(h, 1, 13))
      // Shuffle the near forehoof back under the load.
      if !b.status {
        let set = live * (1 - smooth(h, 12, 24))
        step(0, b.performanceAge, 41, 59, V(0.028, 0, 0.075), 0.068, set)
        step(1, b.performanceAge, 53, 70, V(-0.028, 0, 0.04), 0.06, set)
      }
      shift += V(0, -0.05, 0.028) * brace + V(0, -0.028, -0.05) * press
      barrel.x += 0.024 * brace - 0.022 * press
      neck += V(0.13, -0.03, 0) * brace + V(-0.10, 0.06, 0) * press
      face += V(0.12, 0, 0) * brace + V(-0.13, 0.13, 0.09) * press
      face += V(0.06 * abs(taps), -0.19 * taps, 0.10 * taps)
      ears -= 0.45 * brace + 0.55 * press
      lid += SIMD2(0.3, 0.3) * brace + SIMD2(0.42, 0.6) * press
      charge += SIMD2(0.48, 0.48) * brace
      jolt(h - delay + 8, taps == 0 && delay < 10 ? 0 : 0.4)
      if b.status { return }

      let late = b.knockout ? 1 : 1 - smooth(h, 30, 37)
      let hit = pulse(u, 0, 3, 4, 11) * late
      let whip = pulse(u, 1, 7, 9, 19) * late
      let catchWeight = pulse(u, 9, 15, 16, 25) * late
      let top = b.move == .rockTomb || b.move == .rockSlide
      let slid = smooth(u, 0, 13)
      let back = b.knockout ? 0 : smooth(h, 21, 34)
      let far: Float = top ? -0.13 : -0.27
      travel.z += far * slid * (1 - back)
      for i in 0..<4 {
        let lag: Float = i < 2 ? 0 : 1.5
        let home = b.knockout ? 0 : smooth(h, 19.5 + Float(i) * 1.6, 29.6 + Float(i) * 1.6)
        hoof[i].z += far * smooth(u, lag, 13 + lag) * (1 - home)
        if !b.knockout { hoof[i].y += 0.072 * arc(h, 19.5 + Float(i) * 1.6, 29.6 + Float(i) * 1.6) }
      }
      let toss = (top ? 0.25 : 1) * arc(u, 1, 14)
      hoof[0].y += 0.13 * toss
      hoof[1].y += 0.09 * toss
      jolt(u, 0.95)
      jolt(u - 14, 0.9)
      if !b.knockout { jolt(h - 34, 0.35) }
      shift += V(0, top ? -0.07 : -0.018, -0.046) * hit
      shift.y -= 0.058 * catchWeight
      shift.y += 0.034 * toss
      barrel += V(-0.115 * toss, 0.055 * whip, 0.052 * whip) + V(0.03, 0, -0.02) * catchWeight
      chest.x += (top ? 0.06 : -0.045) * hit
      neck += V(top ? 0.12 : -0.18, 0.11, 0.03) * whip + V(0.13, -0.04, 0) * catchWeight
      face += V(top ? 0.17 : -0.23, 0.21, 0.19) * whip + V(0.12, -0.09, -0.08) * catchWeight
      gape += 0.42 * whip
      ears += -0.62 * hit + 0.33 * catchWeight
      blow += SIMD2(0.85, 0.65) * whip + SIMD2(0.3, 0.6) * catchWeight
      if water { blow += SIMD2(0.75, 0.9) * pulse(u, 5, 13, 19, 31) * late }
      seethe += 0.6 * hit
      tail += V(-0.45 * hit + 0.32 * catchWeight, 0.36 * whip, 0)
      lid -= SIMD2(0.2, 0.2) * catchWeight

      if b.knockout {
        // Knees, a beat of stubbornness, then the haunches. The chin comes
        // down last and the vents cough out what is left.
        let fore = smooth(u, 8, 17), hind = smooth(u, 17, 27)
        let droop = smooth(u, 15, 29)
        for i in 0..<4 { hoof[i].y *= 1 - smooth(u, 10, 15) }
        shift *= 1 - fore
        barrel *= 1 - fore
        chest *= 1 - fore
        kneel(fore, hind)
        jolt(u - 16, 1.05)
        jolt(u - 26, 1.3)
        barrel += V(0.006, 0.05, -0.062) * hind
        shift += V(0.02, -0.012, 0) * hind
        neck += (V(0.25, 0.12, 0.03) - neck) * droop
        face += (V(0.12, 0.17, 0.20) - face) * droop
        face.x -= 0.07 * arc(u, 28, 37)
        gape = gape * (1 - droop) + 0.21 * droop
        ears += (-0.82 - ears) * droop
        lid *= 1 - smooth(u, 0, 4)
        squint *= 1 - smooth(u, 0, 4)
        charge *= 1 - droop
        breath *= 1 - droop
        seethe *= 1 - droop
        blow = blow * (1 - droop) + SIMD2(0.95, 0) * pulse(u, 30, 34, 37, 51)
        blow.y += 0.62 * pulse(u, 38, 42, 45, 58)
        tail = V(-0.52 * droop, 0.14 * droop, 0) + tail * (1 - droop)
      }
    }

    // A full salute. Crouch, let both barrels go, land and look smug.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      let sit = pulse(t, 0, 10, 12, 20) * w
      let high = pulse(t, 11, 25, 31, 42) * w
      let land = pulse(t, 36, 41, 43, 54) * w
      let proud = pulse(t, 45, 57, 64, 79) * w
      shift += V(0, -0.066, -0.02) * sit + V(0, -0.066, 0) * land
      neck.x += 0.10 * sit - 0.17 * high + 0.10 * land - 0.11 * proud
      face += V(0.09, 0, 0) * sit + V(-0.23, 0.09, -0.05) * high
      face += V(0.13, 0, 0) * land + V(-0.12, 0.14, -0.12) * proud
      gape += 0.62 * high + 0.16 * land
      ears += 0.47 * high - 0.52 * land + 0.2 * proud
      charge += SIMD2(1.1, 1.1) * sit
      blow += SIMD2(1.4, 0.8) * pulse(t, 13, 19, 25, 41) * w + SIMD2(0.7, 1.45) * pulse(t, 38, 43, 49, 68) * w
      seethe += 0.8 * high + 0.42 * land
      smirk += proud
      lid += SIMD2(0.36, 0.05) * proud + SIMD2(0.3, 0.3) * land
      listen += pulse(t, 60, 65, 66, 75) * w
      tail += V(0.42 * high - 0.32 * land, 0.35 * proud, 0)
      jolt(t - 39, (jump ? 1.5 : 1.1) * w)
      if jump {
        // MoveFinish throws the whole actor up. Gather the hooves under it.
        let air = sin(.pi * smooth(t, 13, 39)) * w
        for i in 0..<4 { hoof[i] += V(0, 0.10, i < 2 ? 0.075 : -0.055) * air }
        barrel.x -= 0.10 * air * (1 - 1.7 * smooth(t, 13, 39))
      } else {
        barrel.x -= 0.24 * high
        chest.x -= 0.05 * high
        shift += V(0, 0.07, -0.05) * high
        hoof[0] += V(0.02, 0.33, 0.07) * high
        hoof[1] += V(-0.02, 0.27, 0.02) * high
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 60, joints[0].name == "Barrel", joints[27].name == "FrontRim",
      joints[43].name == "RLidLower", joints[59].name == "Stone15"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let cheer = hero ? event.finish?.cheer ?? 0 : 0
    let entering = event.inBattle && shot == nil && cheer == 0
      && (hero ? event.sending : (event.foeThrow ?? 0) >= 32)
    let enter = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 90) - 57
    let settle: Float = hero ? 9 : 16
    var pose = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 61, 79)
    var live: Float = 1
    if let b = shot {
      b.apply(&pose, actor: side)
      let rock = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : rock ? 382 : b.move == .absorb ? 426 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 36, end - 1)
      if b.side == side || !b.targetsSelf {
        let release = b.knockout ? (b.side == side ? smooth(b.impact, 68, 89) : 0)
          : smooth(b.impact, 25, 37)
        busy = max(busy, max(smooth(b.age, 0, 20) * live, smooth(b.impact, 0, 4)) * (1 - release))
      }
    } else if entering {
      busy = 1 - smooth(enter, 1, settle)
    }
    var p = Motion(event.tick, 1 - busy)
    let axis = SIMD2<Float>(0.8, -0.6) * side
    let stage = V(dot(pose.position, SIMD2(axis.y, -axis.x)), pose.lift, dot(pose.position, axis))
    if let b = shot {
      if b.side != side {
        p.defend(b, live)
        if b.knockout {
          // The body is down before the stage starts to dissolve it.
          let rise = stage.y * smooth(b.impact, 34, 45)
          p.travel.y += rise
          for i in 0..<4 { p.hoof[i].y += rise }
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
          p.celebrate((b.impact - 34) * 1.41, 1 - smooth(cheer, 0, 9), jump: false)
        }
      }
    } else if entering {
      // Falls out of the ball with all four hooves already reaching.
      let hang = 1 - smooth(enter, -13, 0)
      let land = pulse(enter, -3, 1, 2, settle)
      for i in 0..<4 { p.hoof[i] += V(0, 0.07, i < 2 ? 0.05 : -0.04) * hang }
      p.shift.y -= 0.07 * land
      p.neck.x += 0.12 * land - 0.07 * hang
      p.face.x += 0.12 * land
      p.ears += 0.5 * hang - 0.5 * land
      p.blow += SIMD2(1.1, 0.9) * pulse(enter, 0, 4, 7, settle + 9)
      p.jolt(enter, 1.5)
    }
    if !hero && event.finish?.won == false {
      let gloat = shot.map { smooth($0.impact, 65, 89) } ?? 1
      p.neck.x -= 0.10 * gloat
      p.face += V(-0.11, 0.13, -0.10) * gloat
      p.smirk += gloat
      p.lid += SIMD2(0.32, 0.06) * gloat
    }
    if cheer > 0 {
      p.celebrate(cheer, 1, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      pose.tilt += 0.12 * (dip - spring)
      // Turn to the trainer only while the hooves are off the ground.
      pose.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }

    // Field pitches, turns and moves the finished skin. Undo the generic
    // stage motion and put this animal's own contacts in its place.
    let level = Q(angle: -pose.tilt, axis: right) * Q(angle: -pose.yaw, axis: up)
    let offset = level.act((p.travel - stage) / max(0.25, pose.scale))
    let pivot = V(0, 0.75, -0.1)
    let world = place(level * Q(angle: p.dive, axis: right), pivot, offset + level.act(pivot))
    return solve(joints, p, -side).map { world * $0 }
  }

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func place(_ q: Q, _ pivot: V, _ target: V, _ size: V = V(1, 1, 1)) -> M {
    var m = M(q)
    m.columns.0 *= size.x
    m.columns.1 *= size.y
    m.columns.2 *= size.z
    m.columns.3 = SIMD4(target - q.act(pivot * size), 1)
    return m
  }

  private static func point(_ m: M, _ v: V) -> V {
    let p = m * SIMD4(v, 1)
    return V(p.x, p.y, p.z)
  }

  // Loose parts answer a footfall, overshoot once or twice and stop.
  private static func ring(_ jolts: [(age: Float, force: Float)], _ delay: Float, _ pace: Float,
                           _ fade: Float) -> Float {
    var sum: Float = 0
    for j in jolts where j.age > delay {
      let t = j.age - delay
      sum += j.force * exp(-t / fade) * sin(t * pace) * (1 - smooth(j.age, 32, 44))
    }
    return max(-1.4, min(1.4, sum))
  }

  // A boulder leaves its seat, drops back and skips once more.
  private static func hop(_ jolts: [(age: Float, force: Float)], _ delay: Float) -> Float {
    var high: Float = 0
    for j in jolts {
      let t = j.age - delay, span = 9 + 3 * min(1.5, j.force)
      let bounce = arc(t, 0, span) + 0.27 * arc(t, span, 1.55 * span)
      high = max(high, j.force * bounce)
    }
    return high
  }

  private static func solve(_ j: [RescueJoint], _ p: Motion, _ near: Float) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func joint(_ i: Int, _ a: V, _ delta: V = .zero, size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot
      let local = place(turn(a), pivot, pivot + delta, size)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    let sag = ring(p.jolts, 0, 0.44, 7)
    let flap = ring(p.jolts, 2, 0.39, 8)
    let tip = ring(p.jolts, 5, 0.41, 9)
    var shift = p.shift
    shift.x *= near
    shift.y -= 0.013 * max(0, sag)
    joint(0, p.barrel * mirror, shift)
    joint(1, p.chest * mirror)
    // The skull hangs off a very short neck. Slide it forward as it lifts
    // so the nape does not fold into the ruff.
    let neck = p.neck * mirror, face = p.face * mirror
    joint(2, neck + V(0.022 * flap, 0, 0), V(0, 0, 0.02 * smooth(-neck.x, 0, 0.3)))
    joint(3, face + V(0.030 * tip, 0, 0), V(0, 0, 0.03 * smooth(-face.x, 0, 0.35)))
    // The chin hangs lower than the knees. Rest it on the turf, not in it.
    var floor: Float = 1
    for y in [V(0, 0.305, 1.27), V(0, 0.385, 1.64)] { floor = min(floor, point(m[3], y).y) }
    let buried = max(0, 0.012 - floor) * (p.dive > 0.01 ? 0 : 1)
    if buried > 0 {
      joint(2, neck + V(0.022 * flap - 0.7 * buried, 0, 0), V(0, 0.45 * buried, 0))
      joint(3, face + V(0.030 * tip - 0.5 * buried, 0, 0), V(0, 0.2 * buried, 0))
    }

    // The supplied grin is already ajar. Negative angles press the lips.
    let gape = min(1.15, p.gape)
    let open = V(-0.055 + 0.63 * gape, 0.075 * p.chew * near, 0.055 * p.chew * near)
    joint(4, open, V(0.014 * p.chew * near, 0, 0))
    joint(5, V(0.07 * gape + 0.05 * flap, 0, 0))
    joint(6, V(-0.10 * p.sniff - 0.05 * gape, 0, -0.02 * p.chew * near), V(0, 0.012 * p.sniff, 0))
    for (i, s) in [(7, Float(1)), (8, -1)] {
      // The near cheek does the sneering. Both corners split the opening.
      let curl = p.smirk * (s == near ? 1 : 0.25)
      let hinge = j[4].pivot
      m[i] = m[3] * place(turn(open * 0.5), hinge, hinge + V(s * 0.010, 0.024, -0.012) * curl)
    }
    joint(9, V(-0.23 * flap - 0.10 * p.breath - 0.35 * p.blow.x * 0.2, 0, 0.05 * flap * near))
    joint(10, V(-0.33 * tip, 0, 0.07 * tip * near))

    let charge = simd_min(p.charge, SIMD2(1.4, 1.4)), blow = simd_min(p.blow, SIMD2(1.6, 1.6))
    joint(19, V(p.tail.x + 0.20 * flap, p.tail.y * near, 0))
    joint(20, V(0.6 * p.tail.x + 0.27 * tip, 0.7 * p.tail.y * near, 0))
    let drop = max(0, -p.shift.y - 0.19 + 0.4 * abs(p.barrel.z))
    joint(21, V(0, 0, -0.45 * p.barrel.z * near), V(0, drop + 0.011 * max(0, sag) - 0.008 * p.breath, 0))
    let swell = 0.013 * p.breath
    joint(22, .zero, V(0, swell + 0.034 * charge.y - 0.024 * blow.y - 0.008 * sag, 0))
    joint(23, .zero, V(0, swell + 0.034 * charge.x - 0.024 * blow.x - 0.008 * sag, 0))
    for (i, k, s) in [(24, 1, Float(-1)), (26, 0, 1)] {
      let c = charge[k], b = blow[k]
      // Bulge as pressure builds, stretch on the shot, kick on the recoil.
      let girth = 1 + 0.055 * c + 0.018 * b
      joint(i, V(0.030 * flap - 0.022 * s * b - 0.4 * p.barrel.x * 0.2, 0, -0.030 * tip * near),
            V(0, 0.007 * c, 0), size: V(girth, 1 - 0.040 * c + 0.088 * b, girth))
      let rim = 1 - 0.085 * c + 0.185 * b
      joint(i + 1, .zero, V(0, 0.010 * b, 0), size: V(rim, 1, rim))
    }

    for (n, i) in (44...59).enumerated() {
      let seat = j[i].pivot
      // Scatter the timing with a fixed draw for each stone.
      let dice = Float((n * 37 + 11) % 16) / 15
      let axis = V(seat.x, 0, seat.z - (seat.z < -0.05 ? -0.41 : 0.32))
      let away = simd_length(axis) > 0.01 ? normalize(axis) : up
      let source: Float = seat.z < -0.05 ? blow.y : blow.x
      let span = 17 + 13 * dice
      let beat = (p.clock + 61 * dice).truncatingRemainder(dividingBy: span)
      let boil = min(1.4, p.seethe) * arc(beat, 0, 0.52 * span) * (0.45 + 0.55 * dice)
      let high = hop(p.jolts, 1 + 3.4 * dice) * (0.62 + 0.6 * dice)
      let lift = 0.082 * high + 0.036 * boil + 0.026 * source
      let tilt = (0.21 * high + 0.10 * boil) * (n % 2 == 0 ? 1 : -1)
      joint(i, V(-tilt * away.z, 0.6 * tilt, tilt * away.x), up * lift + away * (0.016 * high + 0.018 * source))
    }

    for (i, s) in [(11, Float(1)), (15, -1)] {
      let lead = s == near
      joint(i, V(-0.24 * flap, 0, -s * (0.10 * flap + 0.05 * p.breath)))
      joint(i + 1, V(-0.31 * tip, 0, -s * 0.17 * tip))
      // Heavy leaves on a loose hinge. Raise, sweep back, then lag.
      let twitch = lead ? p.listen : -0.42 * p.listen
      let raise = max(-1.1, min(0.8, p.ears + 0.55 * twitch))
      joint(i + 2, V(0.25 * twitch, s * (0.30 * max(0, -raise) + 0.33 * twitch), s * (0.47 * raise - 0.21 * flap)))
      joint(i + 3, V(0, s * 0.17 * twitch, s * (0.21 * raise - 0.36 * tip)))
    }
    for (i, s) in [(34, Float(1)), (42, -1)] {
      // Lash line down, cheek up. They meet along the slant of the eye.
      let lid = max(-0.42, min(1, s == near ? p.lid.x : p.lid.y))
      joint(i, .zero, V(s * 0.012 * lid, -0.118 * lid, 0.006 * lid))
      joint(i + 1, .zero, V(0, 0.022 * max(0, min(1, p.squint + 0.3 * max(0, lid))), 0))
    }

    for (n, i) in [28, 36, 31, 39].enumerated() {
      let front = n < 2, s: Float = i < 34 ? 1 : -1
      let lead = s == near
      var step = p.hoof[(front ? 0 : 2) + (lead ? 0 : 1)] - p.travel
      step.x *= near
      leg(j, i, front, s, p, step, &m)
    }
    return m
  }

  // Hooves are stiff to the ankle. Aim the two short links between each one
  // and its moving socket, folding the slack out of a very thick sleeve.
  private static func leg(_ j: [RescueJoint], _ i: Int, _ front: Bool, _ s: Float, _ p: Motion,
                          _ step: V, _ m: inout [M]) {
    let upper = j[i].pivot, hinge = j[i + 1].pivot, sole = j[i + 2].pivot
    let socket = point(m[j[i].parent], upper)
    // Leave the ankle room under the belly however late the lift is cut.
    let lift = max(0, min(step.y, socket.y - (front ? 0.33 : 0.35)))
    let hang = min(1, lift * 5.5)
    let curl = (front ? 0.36 : -0.26) * hang + 0.10 * hang * step.z
    let foot = turn(V(curl, s * 0.16 * p.fold, s * 0.035 * p.fold))
    // Clear the toe by the depth of the pad when it hangs.
    let pad = sole + V(step.x, lift + 0.21 * abs(sin(curl)) * hang, step.z)
    m[i + 2] = place(foot, sole, pad)
    let ratio = (hinge.y - sole.y) / (upper.y - sole.y)
    let slack = max(0, (upper.y - sole.y) - (socket.y - pad.y))
    let mid = pad + (socket - pad) * ratio + (hinge - sole - (upper - sole) * ratio)
      + V(s * 0.15, 0, front ? 0.27 : -0.20) * slack
    let thigh = Q(from: normalize(hinge - upper), to: normalize(mid - socket))
    let shin = Q(from: normalize(sole - hinge), to: normalize(pad - mid))
    m[i] = place(simd_slerp(turn(.zero), thigh, 0.5), upper, socket)
    m[i + 1] = place(simd_slerp(foot, shin, 0.35), hinge, mid)
  }
}
