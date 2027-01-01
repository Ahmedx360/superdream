import simd

// Regular 305, cartridge species 383, on the 34 joints from skin305. A low
// iron ram: short legs under a hundred and twenty kilos of plate, the whole
// animal aimed through the helmet. Posed on a level floor with +Z down the
// lane and +X on the lens side, then mirrored for the reverse shot. Any blow
// or footfall runs back along the four plates, shoulder first, rump last.
enum LaironRig {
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
    // Travel moves the mark. Paws are placed against the lane itself, so a
    // trunk that leans, lunges or shakes cannot drag a planted one.
    // Near fore, far fore, near hind, far hind. Y is clearance.
    var travel = V.zero, shift = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var barrel = V.zero, chest = V.zero, neck = V.zero, face = V.zero
    var dive: Float = 0, fold: Float = 0, dig: Float = 0
    var breath: Float = 0, gape: Float = 0, grind: Float = 0
    // Plates stand on end in the positive, clamp flush in the negative.
    var bristle: Float = 0, sweep: Float = 0, tabs: Float = 0
    var tail = V.zero
    var jolts = [(age: Float, force: Float)]()

    mutating func jolt(_ age: Float, _ force: Float) {
      if age >= 0 && age < 48 && force > 0.01 { jolts.append((age, force)) }
    }

    mutating func step(_ i: Int, _ t: Float, _ a: Float, _ b: Float, _ d: V, _ lift: Float,
                       _ w: Float = 1) {
      paw[i] += (d * smooth(t, a, b) + up * (lift * arc(t, a, b))) * w
    }

    // Wet-dog shake of a suit of armour. It starts in the helmet, and the
    // rest of the animal is still catching up when the head has finished.
    mutating func shake(_ t: Float, _ a: Float, _ w: Float) {
      let u = t - a
      if u < 0 || u > 70 || w < 0.01 { return }
      let swing = sin(u * 0.42) * pulse(u, 0, 7, 24, 40) * w
      let late = sin((u - 6) * 0.42) * pulse(u, 6, 15, 31, 49) * w
      let last = sin((u - 12) * 0.42) * pulse(u, 12, 21, 38, 60) * w
      face += V(0.05 * abs(swing), 0.20 * swing, 0.30 * swing)
      neck += V(0, 0.09 * swing, 0.07 * swing)
      chest.z += 0.060 * late
      barrel.z += 0.045 * last
      shift.x -= 0.014 * late
      sweep += last
      tabs += 0.5 * abs(swing)
      tail.y -= 0.34 * last
      bristle += 0.55 * pulse(u, 6, 18, 34, 58) * w
    }

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 646), b = Float(tick % 158)
      let draw = pulse(b, 0, 52, 62, 122)
      let huff = pulse(b, 62, 73, 77, 108)
      // Cracks ore between its molars: three uneven bites and a swallow.
      let bite = (pulse(t, 22, 31, 33, 39) + 0.7 * pulse(t, 47, 54, 56, 61)
        + 0.85 * pulse(t, 72, 82, 84, 90)) * quiet
      let mill = (pulse(t, 37, 43, 45, 51) - pulse(t, 59, 66, 67, 74) + 0.8 * pulse(t, 88, 95, 97, 106)) * quiet
      let gulp = pulse(t, 112, 122, 124, 142) * quiet
      // Rakes the turf with the near forepaw and leans on it.
      let load = pulse(t, 168, 192, 243, 268) * quiet
      let one = smooth(t, 199, 208) - smooth(t, 208, 224) + smooth(t, 226, 233) - smooth(t, 233, 249)
      // Hones the beak on the ground, two strokes, then inspects the rival.
      let bow = pulse(t, 286, 322, 382, 414) * quiet
      let hone = (smooth(t, 326, 337) - 2 * smooth(t, 341, 353) + smooth(t, 359, 374)) * quiet
      let glare = pulse(t, 416, 446, 482, 512) * quiet
      breath = draw - 0.2 * huff
      shift = V(0, 0.009 * draw - 0.010 - 0.008 * huff, 0.004 * draw)
      chest.x = -0.013 * draw
      neck = V(0.03 - 0.028 * draw + 0.032 * huff, 0, 0)
      face = V(0.02 + 0.012 * huff, 0.05, 0)
      tabs = 0.16 * huff
      bristle = 0.10 * draw - 0.06 * huff
      gape = 0.30 * bite + 0.10 * huff * quiet
      grind = mill
      face += V(0.05 * bite - 0.09 * gulp, 0.04 * mill, 0.05 * mill)
      neck.x -= 0.05 * gulp
      jolt(t - 38, 0.22 * quiet)
      jolt(t - 89, 0.26 * quiet)

      shift += V(-0.032, -0.012, -0.026) * load
      barrel += V(0.018, 0.02, -0.022) * load
      neck.x += 0.09 * load
      face += V(0.08, -0.08, 0.05) * load
      paw[0] += V(0.012, 0, 0.10) * (smooth(t, 176, 194) * quiet)
      paw[0].y += (0.085 * arc(t, 176, 194) + 0.075 * (arc(t, 206, 227) + arc(t, 231, 252))) * quiet
      paw[0].z += (0.155 * one - 0.10 * smooth(t, 256, 272)) * quiet
      paw[0].x -= 0.012 * smooth(t, 256, 272) * quiet
      paw[0].y += 0.05 * arc(t, 256, 272) * quiet
      dig += 0.8 * pulse(t, 188, 196, 250, 262) * quiet

      shift += V(0, -0.040, 0.030) * bow
      barrel.x += 0.030 * bow
      neck += V(0.20, 0.10 * hone, 0) * bow
      face += V(0.08, 0.17 * hone, 0.20 * hone) * bow
      tail.x -= 0.13 * bow
      neck.x -= 0.07 * glare
      face += V(-0.06, 0.13, -0.09) * glare
      bristle += 0.35 * glare
      tail += V(0.05 * draw, 0.30 * (pulse(t, 450, 459, 461, 472) - pulse(t, 464, 474, 476, 490)) * quiet, 0)
      shake(t, 540, 0.85 * quiet)
      step(3, t, 604, 621, .zero, 0.055, quiet)
      jolt(t - 621, 0.4 * quiet)
      step(2, t, 414, 430, .zero, 0.05, quiet)
      jolt(t - 430, 0.35 * quiet)
    }

    // Settle on the belly. The elbows go first and the rump drops after.
    mutating func kneel(_ fore: Float, _ hind: Float) {
      let both = 0.5 * (fore + hind)
      fold = max(fold, both)
      shift.y -= 0.185 * both
      barrel.x += 0.10 * (fore - hind)
      paw[0] += V(0.085, 0, 0.12) * fore
      paw[1] += V(-0.085, 0, 0.07) * fore
      paw[2] += V(0.09, 0, -0.02) * hind
      paw[3] += V(-0.09, 0, 0.05) * hind
    }

    // Tear the turf, bring the crest down to the line of the spine, then hit
    // like a dropped anvil. The body stays low from first step to last.
    mutating func charge(_ b: BattleBeat, _ target: Int32) {
      let short = b.move == .headbutt || b.move == .rockSmash || b.move == .strength || b.move == .bite
      let t = b.missed ? b.age : b.performanceAge
      let h = b.impact
      let delay: Float
      switch b.move {
      case .rockSmash: delay = 8
      case .headbutt, .rollout, .spark: delay = 6
      case .strength: delay = 13
      case .facade, .doubleEdge, .bodySlam: delay = 7
      default: delay = b.move == .tackle && b.side < 0 ? 0 : 4
      }
      let drive = max(5, delay)
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, drive)
      let u = h - delay
      let live = (1 - hit) * (b.missed ? 1 - b.resolve : 1 - smooth(b.age, 219, 263))
      let a: Float = short ? 36 : 74
      let reach: Float
      switch target {
      case 111, 321, 339, 340, 366, 384, 313: reach = 0.70
      case 277, 280, 283, 288, 320: reach = 1.00
      default: reach = 0.90
      }

      // Two rakes, the second shorter and meaner, with a grunt on each.
      let rake = b.missed ? 0 : live
      let p = a / 74
      step(0, t, 4 * p, 17 * p, V(0.015, 0, 0.11), 0.10, rake)
      paw[0].z -= 0.23 * smooth(t, 18 * p, 29 * p) * rake
      step(0, t, 31 * p, 42 * p, V(0, 0, 0.21), 0.10, rake)
      paw[0].z -= 0.20 * smooth(t, 43 * p, 51 * p) * rake
      step(0, t, 55 * p, 68 * p, V(-0.015, 0, 0.11), 0.06, rake)
      dig += pulse(t, 12 * p, 18 * p, 50 * p, 58 * p) * rake
      jolt(t - 18 * p, 0.40 * rake)
      jolt(t - 43 * p, 0.55 * rake)
      let scrape = pulse(t, 6 * p, 20 * p, 50 * p, 64 * p) * live
      let grunt = (pulse(t, 17 * p, 24 * p, 27 * p, 35 * p) + pulse(t, 42 * p, 48 * p, 51 * p, 60 * p)) * live
      let coil = pulse(t, a - 22, a - 3, a + 4, a + 22) * live
      let set = smooth(t, a - 26, a + 34) * live
      travel.z += 0.24 * smooth(t, a, a + 47) * live
      // Trot in: diagonal pairs, claws clear, each landing rung on the plates.
      let pace: [Float] = [30, 6, 10, 34]
      for i in 0..<4 {
        let at = a - 3 + pace[i]
        step(i, t, at, at + 14, V(0, 0, 0.24), 0.095, live)
        jolt(t - at - 14, 0.36 * live)
      }
      let roll = pulse(t, a, a + 9, a + 13, a + 25) - pulse(t, a + 24, a + 35, a + 39, a + 52)
      shift += V(-0.030, -0.022, -0.050) * scrape + V(0, -0.050, -0.085) * coil
      shift += V(-0.020 * roll * live, -0.040 * set, 0.045 * set)
      barrel += V(0.034 * set - 0.02 * coil, 0.03 * scrape, 0.035 * roll * live)
      chest += V(0.02 * set, -0.035 * scrape, -0.02 * roll * live)
      neck += V(0.12 * set + 0.07 * scrape - 0.04 * grunt, -0.06 * scrape, 0)
      face += V(0.20 * set + 0.06 * scrape + 0.05 * grunt, -0.05, 0.05 * scrape)
      gape += 0.32 * grunt
      tabs += 0.6 * grunt - 0.45 * set
      bristle += 0.65 * scrape + 0.35 * coil - 0.25 * smooth(t, a, a + 40) * live
      tail += V(0.24 * set + 0.12 * coil, 0.26 * roll * live, 0)

      if b.missed {
        // Hits nothing, ploughs a furrow with the beak and has to dig in.
        let over = pulse(b.age, 60, 86, 96, 140)
        let plough = pulse(b.age, 68, 84, 91, 112)
        travel += V(-0.22, 0, 0.20) * over
        for i in 0..<4 {
          let late = Float(i) * 3
          paw[i] += V(-0.22, 0, 0.20) * pulse(b.age, 60 + late, 84 + late, 97 + late, 136 + late)
          paw[i].y += 0.08 * (arc(b.age, 60 + late, 77 + late) + arc(b.age, 99 + late, 134 + late))
        }
        barrel += V(0.075, -0.09, 0.05) * plough
        neck += V(0.16, 0.05, 0) * plough
        face += V(0.12, 0.14, 0.12) * plough
        jolt(b.age - 84, 1.0)
        shake(b.age, 104, 0.6 * (1 - smooth(b.age, 132, 144)))
        gape += 0.25 * over
        return
      }
      if b.contact == nil {
        for i in 0..<4 { paw[i].y += 0.07 * arc(b.age, 219 + Float(i) * 4, 247 + Float(i) * 5) }
      }

      let strike = hit * (1 - smooth(u, 2, 8))
      let ram = pulse(u, -2.5, 0.5, 2, 8)
      let hoist = pulse(u, 1, 6, 9, 18)
      let home = min(27, 35 - delay)
      let gone = smooth(u, 8, home)
      let full = min(1, max(0, (b.contact ?? 0) / 6))
      travel.z += reach * hit * (1 - gone)
      for i in 0..<4 {
        let late: Float = i < 2 ? 0 : 0.7
        let forth = smooth(b.contact ?? 0, late, drive + 1.4 * late)
        let slip = Float(i) * 1.1
        let away = smooth(u, 8 + slip, home - 3.3 + slip)
        paw[i].z += reach * forth * (1 - away)
        paw[i].y += (i < 2 ? 0.11 : 0.08) * arc(b.contact ?? 0, late, drive + late)
        paw[i].y += (i < 2 ? 0.10 : 0.075) * arc(u, 8 + slip, home - 3.3 + slip)
      }
      jolt(u, 1.5)
      jolt(u - home + 3, 0.65)
      let settle = pulse(u, home - 5, home - 1, home, 37.5 - delay)
      shift += V(0, -0.040, 0.10) * strike + V(0, 0.028, -0.025) * hoist
      shift.z -= 0.035 * pulse(u, 0.5, 3, 4, 9)
      shift.y -= 0.045 * settle
      barrel += V(0.055, 0.02, -0.015) * strike + V(-0.075, -0.03, 0.02) * hoist
      chest.x += 0.045 * strike - 0.05 * hoist
      neck += V(0.10, 0, 0) * strike + V(-0.12, 0.03, 0) * hoist
      face += V(0.20 * strike + 0.05 * settle, 0, 0)
      switch b.move {
      case .strength:
        // Beak underneath, shoulder it from side to side, then toss.
        let heave = pulse(h, 0, 4, 6, 9) - pulse(h, 5, 9, 10, 14)
        shift.x += 0.030 * heave
        barrel.z += 0.09 * heave
        face += V(0.10 * full * (1 - smooth(h, 9, 14)), 0.12 * heave, -0.16 * heave)
        neck.x -= 0.10 * hoist
        face.x -= 0.33 * hoist
      case .bite:
        gape += 0.95 * (pulse(b.contact ?? 0, 0, 2, 3, 5.5)) + 0.6 * pulse(t, 60, 90, 180, 220) * live
        face.x -= 0.20 * strike
        let worry = pulse(u, 2, 5, 6, 9) - pulse(u, 7, 10, 11, 15)
        face += V(-0.10 * hoist, 0.18 * worry, 0.16 * worry)
      case .rockSmash:
        let cock = arc(h, 0, 9)
        shift.y += 0.045 * cock
        barrel.x -= 0.13 * cock
        neck.x -= 0.22 * cock
        face.x -= 0.18 * cock + 0.14 * hoist
        paw[0] += V(0, 0.16, 0.04) * cock
        paw[1] += V(0, 0.12, 0.02) * cock
      default:
        face += V(-0.27, 0.10, 0.09) * hoist
      }
      gape += 0.26 * hoist
      tabs += 1.0 * pulse(u, 0, 3, 6, 15) - 0.5 * ram
      bristle += -0.7 * ram + 0.9 * pulse(u, 1, 5, 9, 22)
      tail += V(-0.26 * strike + 0.42 * hoist, 0.18 * settle, 0)
      if b.move == .doubleEdge || b.move == .rockSmash {
        shake(u, 12, 0.5 * (1 - smooth(u, 22, 30)))
      }
    }

    // Three hooked claws on a wrist that never needed to be quick. Rock back,
    // hang the near paw beside the helmet and tear down across the lane.
    mutating func rake(_ b: BattleBeat, _ target: Int32) {
      let t = b.performanceAge
      let c = b.contact ?? 0
      let cut = b.move != .scratch
      let live = (1 - smooth(b.age, 219, 263)) * (b.missed ? 1 - b.resolve : 1)
      let ready = smooth(t, 40, 88) * live
      let close = 0.36 * smooth(t, 74, 118) * live
      let delay: Float = cut ? 3 : 2
      let hit = b.contact == nil ? 0 : smooth(c, 0, delay + 2)
      let u = b.impact - delay
      let home = smooth(u, 9, 28)
      let far: Float = target == 340 || target == 384 || target == 313 ? 0.28 : 0.46
      let keep = b.contact == nil ? 1 : 1 - home
      travel.z += close * keep + far * hit * (1 - home)
      for i in 0..<4 {
        let at: Float = [92, 70, 78, 100][i], late = Float(i) * 1.2
        let there = 0.36 * smooth(t, at, at + 16) * live
        let back = b.contact == nil ? 1 : 1 - smooth(u, 8 + late, 25 + late)
        paw[i].z += there * back + far * smooth(c, 0.3 * late, delay + 2 + 0.5 * late) * (b.contact == nil ? 0 : back)
        paw[i].y += 0.085 * arc(t, at, at + 16) * live + 0.08 * arc(u, 8 + late, 25 + late)
        if i > 0 { paw[i].y += 0.05 * arc(c, 0.3 * late, delay + 2 + 0.5 * late) }
        jolt(t - at - 16, 0.3 * live)
      }
      let lifted = ready * (b.contact == nil ? 1 : 1 - smooth(u, -1, 2))
      let tear = pulse(u, -2, 1.5, 4, 12)
      let creep = pulse(t, 96, 126, 400, 401) * live * keep
      barrel += V(-0.21 * lifted + 0.05 * tear, 0.05 * lifted - 0.10 * tear, -0.09 * lifted + 0.07 * tear)
      shift += V(-0.055 * lifted + 0.02 * tear, 0.045 * lifted - 0.045 * tear, -0.03 * lifted + 0.06 * tear)
      paw[0] += V(0.075, 0.37, 0.03) * lifted + V(-0.10, 0.035, 0.13) * tear
      paw[0].y += 0.018 * creep
      neck.x += 0.13 * lifted + 0.05 * tear
      face += V(0.06 * lifted, -0.10 * lifted + 0.16 * tear, 0.09 * lifted - 0.09 * tear)
      dig += 0.9 * lifted + 1.1 * tear
      gape += 0.28 * lifted + 0.34 * tear
      bristle += 0.6 * lifted - 0.4 * tear
      tabs += 0.4 * lifted + 0.7 * tear
      tail += V(-0.12 * lifted, 0.32 * lifted - 0.42 * tear, 0)
      jolt(u - 4, 1.0)
      jolt(u - 28, 0.4)
    }

    // Rear on the hind pair, show the soles, and bring the anvil down.
    mutating func stamp(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge, h = b.impact
      let triple = b.move == .magnitude, slide = b.move == .rockSlide
      let strike: Float = slide ? 6 : triple ? 3 : 4
      let at: Float
      switch b.move {
      case .rockSlide: at = 46
      case .magnitude: at = 84
      case .rockTomb: at = 106
      case .rockThrow: at = 70
      default: at = 54
      }
      let lob = b.move == .rockTomb || b.move == .rockThrow
      let wait = live * (1 - smooth(h, 0, strike))
      let load = pulse(t, at - 47, at - 34, at - 30, at - 20) * wait
      var rear = pulse(t, at - 34, at - 13, at - 7, at) * wait
      let pose = lob ? 0 : smooth(t, at + 13, at + 50) * wait
      rear += 0.58 * pose
      if triple {
        for i in 0..<2 {
          let down: Float = i == 0 ? 28 : 55, side: Float = i == 0 ? 1 : -1
          let up = arc(t, down - 18, down) * wait * (0.8 + 0.2 * Float(i))
          paw[i].y += 0.16 * up
          shift.x -= 0.040 * side * up
          barrel.z += 0.055 * side * up
          face += V(0.05, -0.10 * side, 0.07 * side) * up
          jolt(t - down, (0.6 + 0.25 * Float(i)) * wait)
        }
      }
      let crush = pulse(t, at - 3, at + 2, at + 5, at + 20) * wait
      let smash = lob ? 0 : pulse(h, strike - 3, strike, strike + 3, strike + 15)
      let echo = triple ? pulse(h, 8, 11, 13, 21) : 0
      let drop = crush + smash + 0.6 * echo
      jolt(t - at, 1.35 * wait)
      if !lob { jolt(h - strike, 1.7) }
      if triple { jolt(h - 11, 1.1) }
      barrel.x += 0.045 * load - 0.40 * rear + 0.045 * drop
      shift += V(0, -0.055, -0.050) * load + V(0, 0.070, -0.075) * rear + V(0, -0.070, 0.03) * drop
      chest.x -= 0.05 * rear - 0.03 * drop
      neck.x += 0.08 * load + 0.08 * rear + 0.09 * drop
      face += V(0.08 * load + 0.10 * rear + 0.10 * drop, 0.06 * rear, 0.04 * rear)
      paw[0] += V(0.020, 0.46, 0.055) * rear
      paw[1] += V(-0.020, 0.39, 0.005) * rear
      // The held rear trembles in the near wrist, a spring rather than a loop.
      let strain = pose * (arc(t, at + 34, at + 43) - 0.7 * arc(t, at + 61, at + 72) + 0.9 * arc(t, at + 92, at + 101))
      paw[0].y += 0.030 * strain
      dig += 0.7 * rear
      gape += 0.34 * rear + 0.12 * drop
      tabs += 0.6 * rear + 0.9 * smash
      bristle += 0.55 * load + 0.35 * rear - 0.5 * drop + 1.0 * pulse(h, strike + 2, strike + 7, strike + 11, strike + 25)
      if lob {
        // Stay planted under the falling stone and follow it with the beak.
        let watch = pulse(t, at + 24, at + 46, at + 80, at + 118) * live
        neck.x -= 0.10 * watch
        face += V(-0.12, 0.07, -0.06) * watch
        bristle += 0.4 * watch
      }
      tail += V(0.36 * rear + 0.20 * drop, 0.1 * strain, 0)
    }

    // Feet wide, claws in, throat open. The recoil goes down the spine.
    mutating func spit(_ b: BattleBeat, _ live: Float) {
      let h = b.impact, t = b.age + max(0, h)
      let burst = b.move == .waterGun || b.move == .waterPulse || b.move == .weatherBall
        || b.move == .shadowBall || b.move == .fireBlast || b.move == .sonicBoom
      let hold = live * (1 - smooth(h, burst ? 8 : 14, 31))
      let load = pulse(t, 3, 26, 32, 49) * hold
      let fill = pulse(t, 15, 43, 46, 57) * hold
      let blast = (burst ? max(pulse(t, 50, 58, 66, 92) * 0.8, pulse(h, 0, 3, 8, 20))
        : smooth(t, 48, 60) * (1 - smooth(h, 9, 23))) * hold
      let kick = (pulse(t, 51, 59, 63, 82) + pulse(h, 0, 4, 8, 19)
        + (burst ? 0 : 0.7 * pulse(t, 92, 107, 112, 134) + 0.9 * pulse(t, 146, 158, 164, 184))) * hold
      let brace = max(load, smooth(t, 26, 52) * hold)
      step(0, t, 22, 36, V(0.040, 0, 0.075), 0.07, hold)
      step(1, t, 31, 44, V(-0.040, 0, -0.030), 0.06, hold)
      if h > 14 { for i in 0..<2 { paw[i].y += 0.055 * arc(h, 14, 31) } }
      jolt(t - 36, 0.35 * hold)
      jolt(t - 44, 0.4 * hold)
      shift += V(0, -0.045, -0.045) * load + V(0, 0.012, -0.025) * fill
      shift += V(0, -0.040, 0.045) * blast - V(0, 0.006, 0.050) * kick
      shift.y -= 0.02 * brace
      barrel.x += 0.03 * load - 0.055 * fill + 0.035 * blast - 0.022 * kick
      neck.x += 0.09 * load - 0.18 * fill + 0.03 * blast - 0.05 * kick
      face.x += 0.08 * load - 0.16 * fill - 0.14 * blast - 0.04 * kick
      gape += 0.10 * fill + 0.95 * blast + 0.08 * kick
      breath += 1.2 * fill - 0.4 * blast
      dig += 0.5 * brace
      tabs += 0.8 * blast + 0.4 * kick
      bristle += 0.9 * fill + 0.45 * blast + 0.5 * kick
      tail += V(0.30 * fill - 0.2 * blast + 0.2 * kick, 0, 0)
    }

    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let hold = live * (1 - smooth(h, 0, 22))
      let force = min(1, b.force) * hold
      switch b.move {
      case .earthquake, .magnitude, .rockSlide, .rockTomb, .rockThrow:
        stamp(b, live)
      case .sandstorm, .sandAttack, .mudSlap, .mudSport:
        // Scoop with the near paw, shoulder behind it, and follow it out.
        let at: Float = b.move == .mudSlap ? 53 : b.move == .sandAttack ? 72 : 60
        let cock = pulse(t, at - 46, at - 16, at - 10, at) * hold
        let flick = pulse(t, at - 7, at + 2, at + 7, at + 25) * hold
        let squint = pulse(t, at + 20, at + 42, at + 80, at + 116) * hold
        paw[0] += V(0.035, 0.055, -0.13) * cock + V(-0.03, 0.20, 0.24) * flick
        shift += V(-0.050, -0.032, -0.03) * cock + V(-0.040, 0.0, 0.030) * flick
        barrel += V(0.03, -0.05, 0.045) * cock + V(-0.06, 0.06, 0.02) * flick
        neck += V(0.09, -0.07, 0) * cock + V(-0.06, 0.08, 0) * flick
        face += V(0.09, -0.08, -0.07) * cock + V(-0.07, 0.10, 0.09) * flick + V(0.09, 0, 0) * squint
        dig += 1.0 * (cock + flick)
        jolt(t - at - 25, 0.7 * hold)
        bristle += 0.5 * cock - 0.5 * squint
        gape += 0.22 * flick
        tail.y += 0.42 * cock - 0.40 * flick
      case .harden, .defenseCurl, .protect, .block, .bide, .reflect, .lightScreen, .substitute:
        // Every plate stands, front to back, then slams shut. The helmet
        // comes down over the forepaws and nothing soft is left showing.
        let end: Float = b.move == .protect ? 199 : 206
        let lock = pulse(t, 52, 61, end - 36, end - 4) * hold
        let open = pulse(t, 14, 42, 48, 58) * hold
        let guardUp = max(lock, b.move == .bide || b.move == .block ? force : 0)
        step(0, t, 12, 28, V(0.055, 0, 0.045), 0.075, hold * (1 - smooth(t, end - 30, end)))
        step(1, t, 22, 38, V(-0.055, 0, 0.045), 0.07, hold * (1 - smooth(t, end - 30, end)))
        paw[0].y += 0.045 * arc(t, end - 30, end) * hold
        paw[1].y += 0.045 * arc(t, end - 30, end) * hold
        jolt(t - 28, 0.4 * hold)
        jolt(t - 38, 0.45 * hold)
        jolt(t - 58, 1.35 * hold)
        shift += V(0, 0.022, -0.015) * open + V(0, -0.105, -0.028) * guardUp
        barrel.x += -0.02 * open + 0.018 * guardUp
        chest.x -= 0.03 * open
        neck.x += -0.09 * open + 0.09 * guardUp
        face.x += -0.10 * open + 0.09 * guardUp
        bristle += 1.35 * open - 1.0 * guardUp
        tabs += 1.0 * open - 0.7 * guardUp
        breath += 1.1 * open
        dig += 0.8 * guardUp
        // One small shiver of the seams as the shell takes the strain.
        bristle += 0.5 * (pulse(t, 96, 100, 101, 108) + 0.7 * pulse(t, 118, 122, 123, 131)) * hold
        tail.x += 0.25 * open - 0.38 * guardUp
      case .rest:
        let fore = pulse(t, 18, 45, 172, 193) * hold
        let hind = pulse(t, 36, 64, 182, 208) * hold
        kneel(fore, hind)
        let sleep = pulse(t, 58, 88, 163, 184) * hold
        let snore = pulse(t, 88, 107, 112, 128) + 0.9 * pulse(t, 129, 147, 151, 166)
        neck += V(0.10, 0.10, 0.03) * sleep
        face += V(0.07, 0.12, 0.08) * sleep
        breath += 1.2 * snore * hold
        gape += 0.14 * pulse(t, 110, 118, 122, 133) * hold
        bristle += (0.45 * snore - 0.35) * sleep
        tabs += 0.5 * pulse(t, 110, 117, 121, 134) * hold
        jolt(t - 45, 0.6 * hold)
        jolt(t - 64, 0.8 * hold)
        tail += V(-0.20, 0.28, 0) * sleep
      case .screech, .supersonic:
        // Metal on metal. The plates saw against each other under a high
        // helmet and the sound comes off the whole back at once.
        let rise = pulse(t, 14, 54, 150, 200) * hold
        let voice = max(pulse(t, 58, 74, 132, 172) * hold, 0.8 * force)
        shift += V(0, -0.028, -0.03) * rise
        chest.x -= 0.05 * rise
        neck.x -= 0.13 * rise
        face.x -= 0.10 * rise - 0.05 * voice
        sweep += 1.15 * voice * sin(t * 0.83)
        bristle += 0.7 * rise + 0.35 * voice * sin(t * 0.83 + 1.2)
        face.z += 0.035 * voice * sin(t * 0.83 - 0.8)
        gape += 0.62 * voice
        tabs += voice
        tail.x += 0.30 * rise
      case .focusEnergy, .bulkUp, .swordsDance, .howl, .curse:
        // Knocks the beak on the ground three times. Louder every time.
        for i in 0..<3 {
          let f = t - 48 - Float(i) * 25, size = (0.55 + 0.25 * Float(i)) * hold
          let raise = pulse(f, -21, -7, -4, 1) * size, knock = pulse(f, -3, 1, 3, 13) * size
          shift.y += 0.022 * raise - 0.042 * knock
          barrel.x += -0.045 * raise + 0.035 * knock
          neck.x += -0.16 * raise + 0.17 * knock
          face.x += -0.15 * raise + 0.13 * knock
          paw[i % 2].y += 0.09 * arc(f, -18, 0) * size
          bristle += 0.8 * raise - 0.3 * knock
          tabs += 0.7 * knock
          jolt(f, 1.25 * size)
        }
        let glare = pulse(t, 112, 128, 160, 203) * hold
        neck.x += 0.05 * glare
        face += V(0.05, 0.02, -0.06) * glare
        bristle += 0.9 * glare
        tail.x += 0.35 * glare
      case .leer, .taunt, .attract, .confuseRay, .hypnosis:
        // Low, unhurried, one shoulder forward. It lets the metal do the work.
        let press = max(force, pulse(t, 20, 62, 150, 200) * hold)
        step(0, t, 18, 38, V(0.02, 0, 0.12), 0.07, hold * (1 - smooth(t, 168, 200)))
        paw[0].y += 0.05 * arc(t, 168, 200) * hold
        jolt(t - 38, 0.5 * hold)
        shift += V(-0.02, -0.040, 0.075) * press
        neck += V(0.05, 0.04, 0) * press
        face += V(0.02, 0.05, -0.17) * press
        bristle += 0.8 * press
        tail.x += 0.2 * press
        gape += 0.18 * pulse(t, 104, 112, 118, 134) * hold
        tabs += 0.6 * pulse(t, 104, 112, 118, 134) * hold
      case .amnesia:
        // Forgets what it was chewing.
        let blank = pulse(t, 34, 58, 138, 164) * hold
        let tipped = pulse(t, 66, 86, 122, 148) * hold
        gape += 0.34 * blank
        neck.x -= 0.05 * blank
        face += V(-0.04, 0.06, 0.03) * blank + V(0, 0.03, 0.18) * tipped
        grind += pulse(t, 172, 178, 181, 188) * hold - pulse(t, 184, 190, 193, 201) * hold
        jolt(t - 164, 0.4 * hold)
      case .yawn:
        let fill = pulse(t, 6, 56, 76, 97) * hold
        let slump = pulse(t, 91, 131, 158, 201) * hold
        shift.y += 0.015 * fill - 0.045 * slump
        barrel.x -= 0.03 * fill
        neck.x += -0.15 * fill + 0.09 * slump
        face += V(-0.20, 0.06, -0.08) * fill + V(0.08, 0.05, 0.07) * slump
        gape += 1.1 * pulse(t, 26, 65, 82, 104) * hold
        tabs += 0.8 * pulse(t, 30, 65, 82, 108) * hold
        breath += fill
        bristle += 0.5 * fill - 0.4 * slump
        tail.x += 0.28 * fill - 0.1 * slump
      case .growl, .roar:
        // Fill the barrel, crouch over it, then empty it at floor level.
        let inhale = pulse(t, 13, 52, 60, 77) * hold
        let voice = max(pulse(t, 64, 77, 118, 158) * hold, 0.6 * force)
        let second = pulse(t, 97, 107, 118, 139) * hold
        shift += V(0, -0.030, -0.055) * inhale + V(0, -0.022, 0.070) * voice
        barrel.x += -0.03 * inhale + 0.012 * voice
        neck.x += -0.05 * inhale - 0.06 * voice - 0.05 * second
        face += V(0.07 * inhale - 0.13 * voice - 0.06 * second, 0.09 * voice - 0.17 * second, 0.06 * second)
        gape += 0.82 * voice + 0.22 * second
        breath += 1.2 * inhale - 0.4 * voice
        tabs += 0.4 * inhale + 0.9 * voice + 0.4 * second
        bristle += 0.5 * inhale + 0.8 * voice
        jolt(t - 68, 0.8 * hold)
        jolt(t - 99, 0.7 * hold)
        tail.x += 0.34 * voice
      default:
        if b.status {
          // Weather and slow work. Lifts the beak and rattles out a call.
          let raise = pulse(t, 18, 58, 128, 186) * hold
          let call = max(pulse(t, 62, 78, 112, 148) * hold, 0.5 * force)
          shift += V(0, 0.018, -0.03) * raise
          barrel.x -= 0.08 * raise
          neck.x -= 0.14 * raise
          face.x -= 0.17 * raise
          gape += 0.55 * call
          tabs += 0.7 * call
          bristle += 0.9 * raise
          tail.x -= 0.15 * raise
          shake(t, 134, 0.6 * hold)
        } else {
          spit(b, live)
        }
      }
    }

    // BattleBeat owns the tunnel. Two scoops, in beak first, and out under
    // the opponent with the crest of the helmet leading.
    mutating func burrow(_ b: BattleBeat, _ stage: V) {
      let t = b.performanceAge, h = b.impact
      let wait = 1 - smooth(h, 0, 4)
      let one = arc(t, 2, 17) * wait, two = arc(t, 15, 30) * wait
      let sink = pulse(t, 26, 41, 48, 58) * wait
      let rise = pulse(h, 4, 9, 12, 24)
      let land = pulse(h, 28, 31, 32, 37)
      travel = stage
      travel.y *= max(smooth(t, 27, 36), smooth(h, 0, 4)) * (1 - smooth(h, 24, 30))
      travel.z -= 0.80 * smooth(h, 0, 4) * (1 - smooth(h, 12, 30))
      for i in 0..<4 { paw[i] += travel }
      paw[0] += V(0.01, 0.12, 0.10) * one
      paw[1] += V(-0.01, 0.12, 0.10) * two
      dig += 1.1 * (one + two) + rise
      shift += V(-0.03 * (one - two), -0.03 * (one + two) - 0.05 * land, 0)
      barrel.z += 0.035 * (one - two)
      neck.x += 0.10 * (one + two) + 0.12 * sink - 0.10 * rise + 0.08 * land
      face += V(0.10 * (one + two) + 0.15 * sink - 0.18 * rise, 0.09 * (one - two), 0)
      dive = 0.92 * sink - 0.26 * rise
      gape += 0.3 * rise
      bristle += 0.9 * rise - 0.5 * sink
      jolt(h - 31, 1.3)
      tail.x += 0.36 * sink
    }

    // It does not flinch so much as get moved. The helmet drops to meet the
    // blow, the claws drag, and the plates carry the ring of it to the tail.
    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        let out = V(0.40, 0, -0.06)
        for (i, late) in [Float(0), 5, 12, 15].enumerated() {
          step(i, b.age, 47 + late, 66 + late, out, 0.105)
          step(i, b.age, 95 + late, 120 + late, -out, 0.085)
        }
        travel += out * (smooth(b.age, 48, 83) - smooth(b.age, 97, 137))
        let duck = pulse(b.age, 48, 72, 93, 127)
        let lead = pulse(b.age, 47, 60, 66, 84) - 0.8 * pulse(b.age, 95, 108, 114, 134)
        shift.y -= 0.045 * duck
        barrel += V(0.01, 0.10 * lead, 0.05 * lead)
        neck += V(0.05, -0.12, 0) * duck
        face += V(0.04, -0.16, 0.10) * duck
        jolt(b.age - 66, 0.6)
        jolt(b.age - 81, 0.7)
        jolt(b.age - 135, 0.5)
        bristle += 0.6 * duck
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
      let brace = b.status ? 0 : smooth(b.performanceAge, 28, 108) * live * (1 - smooth(u, 0, 5))
      let press = min(1, b.pressure) * live * (1 - smooth(h, 1, 13))
      if !b.status {
        let set = live * (1 - smooth(h, 12, 24))
        step(0, b.performanceAge, 41, 59, V(0.035, 0, 0.065), 0.065, set)
        step(1, b.performanceAge, 53, 70, V(-0.035, 0, 0.035), 0.06, set)
        jolt(b.performanceAge - 59, 0.3 * set)
      }
      shift += V(0, -0.055, 0.026) * brace + V(0, -0.028, -0.045) * press
      neck += V(0.09, -0.02, 0) * brace + V(0.04, 0.05, 0) * press
      face += V(0.10, 0, 0) * brace + V(-0.05, 0.12, 0.09) * press
      face += V(0.05 * abs(taps), -0.16 * taps, 0.09 * taps)
      dig += 0.6 * brace
      bristle += -0.6 * brace + 0.5 * press
      tabs += 0.5 * press - 0.4 * brace
      if b.status { return }

      let late = b.knockout ? 1 : 1 - smooth(h, 30, 37)
      let hit = pulse(u, 0, 2.5, 4, 11) * late
      let whip = pulse(u, 1, 6, 9, 19) * late
      let catchWeight = pulse(u, 9, 15, 16, 25) * late
      let top = b.move == .rockTomb || b.move == .rockSlide || b.move == .rockThrow
      let slid = smooth(u, 0, 13)
      let back = b.knockout ? 0 : smooth(h, 21, 34)
      let far: Float = top ? -0.10 : -0.23
      travel.z += far * slid * (1 - back)
      for i in 0..<4 {
        let lag: Float = i < 2 ? 0 : 1.5
        let home = b.knockout ? 0 : smooth(h, 19.5 + Float(i) * 1.6, 29.6 + Float(i) * 1.6)
        paw[i].z += far * smooth(u, lag, 13 + lag) * (1 - home)
        if !b.knockout { paw[i].y += 0.07 * arc(h, 19.5 + Float(i) * 1.6, 29.6 + Float(i) * 1.6) }
      }
      let toss = (top ? 0.2 : 1) * arc(u, 1, 13)
      paw[0].y += 0.12 * toss
      paw[1].y += 0.075 * toss
      jolt(u, 1.35)
      jolt(u - 13, 0.8)
      if !b.knockout { jolt(h - 34, 0.35) }
      shift += V(0, top ? -0.085 : -0.015, -0.045) * hit
      shift.y += 0.028 * toss - 0.055 * catchWeight
      barrel += V(-0.105 * toss, 0.05 * whip, 0.05 * whip) + V(0.03, 0, -0.02) * catchWeight
      chest.x += (top ? 0.05 : -0.035) * hit
      neck += V(top ? 0.10 : -0.13, 0.09, 0.03) * whip + V(0.10, -0.03, 0) * catchWeight
      face += V(top ? 0.11 : -0.15, 0.17, 0.17) * whip + V(0.08, -0.08, -0.07) * catchWeight
      gape += 0.40 * whip
      tabs += 1.1 * hit
      bristle += -0.5 * hit + 1.0 * whip
      tail += V(-0.36 * hit + 0.30 * catchWeight, 0.34 * whip, 0)

      if b.knockout {
        // Elbows, then the helmet strikes the floor and rings. It tries once
        // to push up, the hind legs go, and the plates settle shut one by one.
        let fore = smooth(u, 8, 16) - 0.38 * pulse(u, 19, 25, 26, 32), hind = smooth(u, 26, 35)
        let droop = smooth(u, 14, 20)
        for i in 0..<4 { paw[i].y *= 1 - smooth(u, 10, 15) }
        let calm = 1 - smooth(u, 8, 18)
        shift *= calm
        barrel *= calm
        chest *= calm
        kneel(fore, hind)
        jolt(u - 16, 1.35)
        jolt(u - 31, 0.9)
        jolt(u - 35, 1.2)
        let rolled = smooth(u, 28, 40)
        barrel += V(0, 0.03, -0.060) * rolled
        shift += V(0.015, 0, 0) * rolled
        neck += (V(0.14, 0.05, 0.02) - neck) * droop
        face += (V(0.12, 0.05, 0.04) + V(0, 0.09, 0.15) * rolled - face) * droop
        face.x -= 0.10 * arc(u, 18, 25) + 0.04 * arc(u, 25, 31)
        gape = gape * (1 - droop) + 0.20 * smooth(u, 34, 44)
        tabs *= 1 - rolled
        breath = breath * calm + 0.7 * pulse(u, 36, 41, 43, 58)
        bristle = bristle * (1 - droop) + 0.35 * pulse(u, 17, 24, 27, 36) - 0.6 * smooth(u, 38, 52)
        dig *= 1 - droop
        tail = V(-0.26 * hind, 0.22 * rolled, 0) + tail * calm
      }
    }

    // Slams the ground in triumph, then rattles every plate it owns.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      let sit = pulse(t, 0, 10, 12, 20) * w
      let high = pulse(t, 11, 24, 30, 40) * w
      let land = pulse(t, 35, 40, 42, 54) * w
      let proud = pulse(t, 46, 57, 64, 79) * w
      shift += V(0, -0.066, -0.02) * sit + V(0, -0.070, 0) * land
      neck.x += 0.08 * sit - 0.12 * high + 0.07 * land - 0.08 * proud
      face += V(0.07, 0, 0) * sit + V(-0.19, 0.07, -0.05) * high
      face += V(0.09, 0, 0) * land + V(-0.12, 0.12, -0.11) * proud
      gape += 0.70 * high + 0.14 * land + 0.35 * pulse(t, 55, 61, 65, 74) * w
      tabs += 0.8 * high + 0.6 * land
      bristle += 0.6 * sit + 0.9 * high - 0.5 * land + 1.0 * proud
      tail += V(0.38 * high - 0.3 * land, 0.32 * proud, 0)
      jolt(t - 38, (jump ? 1.7 : 1.4) * w)
      if jump {
        let air = sin(.pi * smooth(t, 13, 39)) * w
        for i in 0..<4 { paw[i] += V(0, 0.08, i < 2 ? 0.06 : -0.05) * air }
        dig += 0.6 * air
        barrel.x -= 0.10 * air * (1 - 1.7 * smooth(t, 13, 39))
      } else {
        barrel.x -= 0.30 * high
        shift += V(0, 0.06, -0.06) * high
        paw[0] += V(0.02, 0.38, 0.055) * high
        paw[1] += V(-0.02, 0.31, 0.01) * high
        dig += 0.8 * high
        shake(t, 50, 0.55 * w)
      }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 34, joints[0].name == "Barrel", joints[11].name == "PlateShoulder",
      joints[15].name == "LForeHip", joints[33].name == "RHindClaws"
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
          // Down before the stage starts to dissolve it.
          let rise = stage.y * smooth(b.impact, 34, 45)
          p.travel.y += rise
          for i in 0..<4 { p.paw[i].y += rise }
        }
      } else {
        let target = hero ? event.foe.species : event.ally.species
        if b.ranged {
          p.cast(b, live)
        } else if b.move == .dig && !b.missed {
          p.burrow(b, stage)
        } else if !b.missed && [.scratch, .cut, .falseSwipe, .furyCutter, .dragonClaw].contains(b.move) {
          p.rake(b, target)
        } else {
          p.charge(b, target)
        }
        if b.knockout {
          p.celebrate((b.impact - 34) * 1.41, 1 - smooth(cheer, 0, 9), jump: false)
        }
      }
    } else if entering {
      // Out of the ball like a dropped safe, all four paws already reaching.
      let hang = 1 - smooth(enter, -13, 0)
      let land = pulse(enter, -3, 1, 2, settle)
      for i in 0..<4 { p.paw[i] += V(0, 0.05, i < 2 ? 0.05 : -0.04) * hang }
      p.dig += hang
      p.shift.y -= 0.095 * land
      p.neck.x += 0.08 * land - 0.06 * hang
      p.face.x += 0.08 * land - 0.05 * hang
      p.bristle += 0.8 * hang - 0.8 * land
      p.jolt(enter, 1.8)
    }
    if !hero && event.finish?.won == false {
      let gloat = shot.map { smooth($0.impact, 65, 89) } ?? 1
      p.neck.x -= 0.07 * gloat
      p.face += V(-0.08, 0.12, -0.10) * gloat
      p.bristle += 0.6 * gloat
    }
    if cheer > 0 {
      p.celebrate(cheer, 1, jump: true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      pose.tilt += 0.12 * (dip - spring)
      // Turn to the trainer only while the paws are off the ground.
      pose.yaw -= 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
    }

    // Field pitches, turns and moves the finished skin. Undo the generic
    // stage motion and put this animal's own contacts in its place.
    let level = Q(angle: -pose.tilt, axis: right) * Q(angle: -pose.yaw, axis: up)
    let offset = level.act((p.travel - stage) / max(0.25, pose.scale))
    let pivot = V(0, 0.6, -0.1)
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

  // A struck plate: sharp, fast and dead in under a second.
  private static func ring(_ jolts: [(age: Float, force: Float)], _ delay: Float, _ pace: Float,
                           _ fade: Float) -> Float {
    var sum: Float = 0
    for j in jolts where j.age > delay {
      let t = j.age - delay
      sum += j.force * exp(-t / fade) * sin(t * pace) * (1 - smooth(j.age, 34, 48))
    }
    return max(-1.6, min(1.6, sum))
  }

  private static func solve(_ j: [RescueJoint], _ p: Motion, _ near: Float) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func joint(_ i: Int, _ a: V, _ delta: V = .zero, size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot
      let local = place(turn(a), pivot, pivot + delta, size)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    let sag = ring(p.jolts, 0, 0.46, 7)
    var shift = p.shift
    shift.x *= near
    shift.y -= 0.014 * max(0, sag)
    joint(0, p.barrel * mirror, shift)
    joint(1, p.chest * mirror)
    let nod = ring(p.jolts, 1, 0.42, 8)
    let neck = p.neck * mirror + V(0.018 * nod, 0, 0), face = p.face * mirror + V(0.020 * nod, 0, 0)
    let gape = min(1.15, max(0, p.gape))
    let open = V(0.36 * gape, 0.06 * p.grind * near, 0.05 * p.grind * near)
    // The chin and the beak rest on the turf, never in it. Give way at the
    // neck first so a low charge skims instead of digging.
    // A raised helmet slides out over the shoulder plate instead of into it.
    let clear = smooth(-(p.neck.x + p.face.x), -0.02, 0.34)
    var lift: Float = 0
    for _ in 0..<3 {
      joint(2, neck - V(0.55 * lift, 0, 0), V(0, 0.45 * lift, 0.045 * clear))
      joint(3, face - V(0.45 * lift, 0, 0), V(0, 0.15 * lift + 0.030 * clear, 0.075 * clear))
      joint(4, open, V(0.012 * p.grind * near, 0, 0))
      var floor = point(m[3], V(0, 0.533, 1.42)).y
      for x: Float in [-0.24, 0, 0.24] {
        floor = min(floor, point(m[4], V(x, 0.335, 1.12)).y)
        floor = min(floor, point(m[4], V(1.7 * x, 0.37, 0.78)).y)
      }
      if p.dive > 0.01 || floor > 0.012 { break }
      lift += 0.016 - floor
    }

    let wag = ring(p.jolts, 7, 0.38, 9)
    joint(5, V(p.tail.x + 0.11 * wag, p.tail.y * near, 0))
    joint(6, V(0.5 * p.tail.x + 0.15 * wag, 0.7 * p.tail.y * near, 0))
    let sunk = max(0, -p.shift.y - 0.155)
    joint(7, .zero, V(0, sunk + 0.010 * max(0, sag) - 0.012 * p.breath, 0))

    // Plates pivot over their own horns. Each answers a blow two frames
    // after the one in front, rises as it tips, and clamps when told to.
    let stand = max(-1, min(1.5, p.bristle))
    for (i, k) in [11, 10, 9, 8].enumerated() {
      let late = ring(p.jolts, 1.5 + 2.1 * Float(i), 0.62, 7.5)
      let high = 0.026 * stand + 0.017 * late + 0.005 * p.breath
      let saw = p.sweep * (i % 2 == 0 ? 1 : -1)
      let girth = 1 + 0.028 * max(0, stand) + 0.012 * late
      joint(k, V(-0.085 * stand - 0.085 * late, 0.030 * saw * near, 0.055 * saw * near),
            V(0, high, -0.012 * stand + 0.010 * saw), size: V(girth, 1 + 0.03 * stand, 1))
    }

    for (base, s) in [(12, Float(1)), (23, -1)] {
      let lead = s == near
      for i in 0..<3 {
        let late = ring(p.jolts, 2 + 1.8 * Float(i), 0.52, 7)
        let flare = max(-0.35, min(1.3, p.tabs)) * (1 - 0.2 * Float(i)) + 0.45 * late
        joint(base + i, V(-0.10 * late, 0, s * 0.24 * flare + 0.10 * p.sweep * near))
      }
      for (front, i) in [(true, base + 3), (false, base + 7)] {
        var step = p.paw[(front ? 0 : 2) + (lead ? 0 : 1)] - p.travel
        step.x *= near
        leg(j, i, front, s, lead, p, step, &m)
      }
    }
    return m
  }

  // Three short links in two loose collars. The sole is the truth: aim the
  // hip and the knee collar at it and let the sleeves take up the slack.
  private static func leg(_ j: [RescueJoint], _ i: Int, _ front: Bool, _ s: Float, _ lead: Bool,
                          _ p: Motion, _ step: V, _ m: inout [M]) {
    let upper = j[i].pivot, hinge = j[i + 1].pivot, sole = j[i + 2].pivot
    var socket = point(m[j[i].parent], upper)
    // Collar and boot are solid. When the paw comes up under the hip the
    // shoulder shrugs first, then the paw swings out in front of it.
    let tight = max(0, 0.51 - (socket.y - max(0, step.y)))
    let shrug = 0.13 * (1 - exp(-tight / 0.10))
    socket.y += shrug
    let squeeze = max(0, tight - shrug)
    var step = step
    step.x += s * 0.38 * squeeze
    step.z += (front ? 0.62 : -0.40) * squeeze
    let lift = max(0, step.y - 0.55 * squeeze)
    let hang = min(1, lift * 5)
    // Off the floor a paw hangs from the wrist and shows its claws.
    let curl = (front ? 0.34 : -0.24) * hang + 0.08 * hang * step.z
    let foot = turn(V(curl, s * 0.20 * p.fold, s * 0.03 * p.fold))
    let pad = sole + V(step.x, lift + 0.20 * abs(sin(curl)) * hang, step.z)
    m[i + 2] = place(foot, sole, pad)
    let ratio = (hinge.y - sole.y) / (upper.y - sole.y)
    let slack = max(0, (upper.y - sole.y) - (socket.y - pad.y))
    let mid = pad + (socket - pad) * ratio + (hinge - sole - (upper - sole) * ratio)
      + V(s * 0.22, 0, front ? 0.12 : -0.10) * slack
    let thigh = Q(from: normalize(hinge - upper), to: normalize(mid - socket))
    let shin = Q(from: normalize(sole - hinge), to: normalize(pad - mid))
    m[i] = place(simd_slerp(turn(.zero), thigh, 0.6), upper, socket)
    // The upper collar rides proud and drops back a beat after the step.
    let slap = ring(p.jolts, 1 + (front ? 0 : 1.5), 0.55, 6)
    // Folded flat, the collar tucks down over the boot, clear of the hip.
    let tuck = max(0, slack - 0.10) * 0.55
    m[i + 1] = place(simd_slerp(foot, shin, 0.45), hinge, mid + V(0, 0.010 * slap - tuck, 0))
    // Claws bite forward on the floor and hook under in the air.
    let grip = min(1.2, p.dig) * (front && (lead || p.dig > 0.45) ? 1 : 0.5)
    let hook = 0.30 * hang + 0.34 * grip * hang
    let claws = j[i + 3].pivot
    let spread = 1 + 0.07 * grip + 0.05 * hang
    m[i + 3] = m[i + 2] * place(turn(V(hook, 0, 0)), claws, claws + V(0, 0, 0.020 * grip), V(spread, 1, 1))
  }
}
