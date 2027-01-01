import simd

// National 378, BPEE 402, packed by skin378.mjs. A standing stone of ice on
// two needles. Nothing bends: blocks swing, slide in their sockets and stop
// dead. It moves like something woken after ten thousand years, one part at
// a time, and thinks with the seven lights.
enum RegiceRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Ice gives way at once and rings: a jump, a small rebound, then still.
  private static func tick(_ t: Float, _ at: Float) -> Float {
    smooth(t, at, at + 3) - 0.34 * pulse(t, at + 2, at + 5, at + 6, at + 11)
  }
  private static func turn(_ x: Float, _ y: Float, _ z: Float) -> Q {
    Q(angle: y, axis: V(0, 1, 0)) * Q(angle: x, axis: V(1, 0, 0)) * Q(angle: z, axis: V(0, 0, 1))
  }
  private static func place(_ pivot: V, _ at: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(at - q.act(pivot), 1)
    return m
  }

  // Directions are outward, up, forward from the shoulder. At rest the arms
  // hang along `hang`. The first limb of each pair is the one near the camera.
  private static let hang = simd_normalize(V(0.80, -0.60, 0))
  private struct Arm {
    var aim = V.zero
    var loose: Float = 0
    var roll: Float = 0
    var slide: Float = 0
    var claws = V.zero   // thumb, fore and rear icicle, out of their bores
    var grip: Float = 0
    mutating func reach(_ w: Float, _ d: V, _ r: Float = 0, _ s: Float = 0) {
      let w = min(1, max(0, w))
      aim += (simd_normalize(d) - aim) * w
      loose += (1 - loose) * w
      roll += (r - roll) * w
      slide += (s - slide) * w
    }
  }

  private struct Block {
    var travel = V.zero             // needles and trunk together
    var shift = V.zero              // trunk alone, over the needles
    var angles = V.zero             // pitch, yaw to the camera, roll to it
    var arm = [Arm(), Arm()]
    var foot = [V.zero, V.zero]     // outward, up, forward from the mark
    var horn = SIMD4<Float>.zero    // near horn and spur, far horn and spur
    var fan: Float = 0
    // Crown, middle, chin, near inner and outer, far inner and outer.
    var light = [Float](repeating: 1, count: 7)
    var topple: Float = 0

    mutating func lights(_ w: Float, _ level: Float) {
      for i in 0..<7 { light[i] += (level - light[i]) * w }
    }
    // Follow the cross out from the middle, or back in again.
    mutating func chase(_ t: Float, _ step: Float, _ w: Float, _ gain: Float, inward: Bool = false) {
      let ring: [Float] = [1, 0, 1, 1, 2, 1, 2]
      for i in 0..<7 {
        let k = inward ? 2 - ring[i] : ring[i]
        light[i] += gain * w * pulse(t - k * step, 0, step * 0.55, step * 0.7, step * 2.1)
      }
    }
    mutating func claws(_ w: Float, _ out: Float, _ grip: Float = 0) {
      for i in 0..<2 {
        arm[i].claws += V(repeating: out * w)
        arm[i].grip += grip * w
      }
    }

    // Long stillness between deliberate acts. Each ends with a hard stop.
    mutating func idle(_ now: Int, _ w: Float) {
      guard w > 0 else { return }
      let t = Float(now % 720)

      // Dims to embers and back in a slow wave from the outside in.
      for start: Float in [6, 372, 651] { chase(t - start, 9, w, -0.72, inward: true) }

      // The lights slide to one side first. The stone follows, too far.
      let look = pulse(t, 48, 57, 132, 146), back = pulse(t, 150, 159, 196, 208)
      let swing = pulse(t, 66, 106, 138, 176), check = pulse(t, 168, 200, 206, 236)
      for (i, s) in [(3, 1), (4, 1), (5, -1), (6, -1)] as [(Int, Float)] {
        light[i] += w * (s * (look - 0.8 * back) * (i % 2 == 0 ? 0.42 : 0.28) - (look + back) * 0.10)
      }
      angles.y += w * (0.27 * swing - 0.17 * check)
      angles.z += w * (0.035 * swing - 0.02 * check)
      angles.x += w * 0.028 * pulse(t, 106, 109, 111, 125)
      for i in 0..<2 {
        let lag = pulse(t, 76, 113, 141, 185) - 0.7 * pulse(t, 178, 208, 212, 247)
        arm[i].reach(0.5 * w * abs(lag), V(0.80, -0.60, (i == 0 ? 1 : -1) * 0.42 * (lag < 0 ? -1 : 1)))
      }

      // Pressure builds behind the horns until each one cracks forward.
      let settle = 1 - smooth(t, 318, 366)
      horn += w * settle * SIMD4(0.075 * tick(t, 262), 0.06 * tick(t, 288), 0.075 * tick(t, 271), 0.06 * tick(t, 302))
      for at: Float in [262, 271, 288, 302] {
        let jolt = pulse(t, at, at + 2, at + 3, at + 11) * w
        angles.x += 0.017 * jolt
        shift.y -= 0.012 * jolt
        light[1] += 0.20 * jolt
      }

      // Pick up one needle, test the ground further out, and come home.
      let lean = pulse(t, 392, 424, 432, 452) - 0.72 * pulse(t, 462, 484, 490, 512)
      let near = arc(t, 420, 446), home = arc(t, 480, 505)
      let out = smooth(t, 422, 443) * (1 - smooth(t, 482, 502))
      shift.x -= w * 0.15 * lean
      angles.z -= w * 0.10 * lean
      foot[0] += w * V(0.17 * out, 0.12 * near + 0.10 * home, 0.12 * out)
      let plant = pulse(t, 444, 448, 449, 463) + 0.7 * pulse(t, 503, 507, 508, 522)
      shift.y -= w * 0.030 * plant
      angles.x += w * 0.030 * plant
      arm[1].reach(w * 0.4 * (near + 0.6 * home), V(1, -0.32, 0))

      // Runs the icicles out one after another, looks, and clacks them in.
      let show = pulse(t, 548, 580, 610, 634) * w
      arm[0].reach(0.72 * show, V(0.62, -0.42, 0.72), 0.35)
      for k in 0..<3 {
        arm[0].claws[k] += w * 0.11 * tick(t, 578 + 7 * Float(k)) * (1 - smooth(t, 618, 621))
      }
      angles.y += 0.13 * show
      angles.x += 0.055 * show + 0.02 * w * pulse(t, 619, 622, 623, 634)
      light[3] += 0.2 * show
    }

    // Two stiff strides on the needles. A foot is planted or in the air,
    // never sliding, and the trunk rocks over whichever one is down.
    mutating func march(_ t: Float, _ a: Float, _ span: Float, _ far: Float, _ w: Float) {
      let step = span / 3
      let gone = far * smooth(t, a, a + span * 0.94)
      let first = far * 0.52 * smooth(t, a, a + step), second = far * smooth(t, a + step, a + 2 * step)
      let third = first + (far - far * 0.52) * smooth(t, a + 2 * step, a + span)
      travel.z += gone * w
      foot[1] += w * V(0, 0.10 * (arc(t, a, a + step) + arc(t, a + 2 * step, a + span)), third - gone)
      foot[0] += w * V(0, 0.12 * arc(t, a + step, a + 2 * step), second - gone)
      let rock = arc(t, a, a + step) - 1.1 * arc(t, a + step, a + 2 * step) + 0.8 * arc(t, a + 2 * step, a + span)
      shift.x += 0.10 * rock * w
      angles.z += 0.10 * rock * w
      for k in 1...3 {
        let at = a + step * Float(k)
        let thud = pulse(t, at - 1, at + 2, at + 3, at + 11) * w
        shift.y -= 0.035 * thud
        angles.x += 0.03 * thud
      }
    }

    // Anything that connects. Haul one arm (or both) up out of the way,
    // walk in, hang there straining until the cartridge commits, then fall
    // on the target with the whole mass behind it.
    enum Blow { case hammer, rake, both, ram }
    mutating func strike(_ b: BattleBeat, _ w: Float, _ blow: Blow) {
      let quick = b.move == .quickAttack
      let t = b.performanceAge * (quick ? 1.4 : 1), h = b.impact
      let miss = b.missed ? pulse(b.age, 76, 96, 101, 134) : 0
      let hit = b.missed ? miss : smooth(b.contact ?? 0, 0, delay(b) + 5)
      let wait = w * (1 - hit)
      let h2 = h - delay(b)
      let over = 2.6 * hit * (1 - hit) * cockWeight(b, w)   // round the shoulder, not through it
      let press = hit * (b.missed ? 1 : 1 - smooth(h2, 10, 27))
      let crush = pulse(h2, 2, 5, 7, 16)
      let recoil = arc(h2, 11, 30), land = pulse(h2, 26, 31, 32, 38)
      let gather = pulse(t, 4, 30, 38, 60) * wait
      let cock = smooth(t, 22, 70) * wait
      let strain = smooth(t, 128, 176) * wait
      let shiver = sin(t * 0.83) * 0.011 * strain

      march(t, 58, 66, 0.52, wait)
      shift.y -= 0.075 * gather + 0.05 * strain
      shift.z -= 0.06 * gather + 0.05 * strain
      angles.x += -0.12 * cock - 0.05 * strain + shiver
      travel.y += 0.13 * 4 * w * (1 - w) * (1 - hit)
      travel += V(0.24 * miss, 0.23 * recoil, (blow == .ram ? 0.96 : 0.98) * press)
      foot[0] += V(0.02, 0.03 * press * (1 - crush), 0.13) * press
      foot[1] += V(0.02, 0.07 * press, -0.21) * press
      for i in 0..<2 { foot[i].y += 0.045 * recoil * (i == 0 ? 1 : 0.3) }
      shift.y -= 0.095 * crush + 0.10 * land
      angles.x += 0.08 * land - 0.16 * recoil
      lights(cock, 0.62)
      light[1] += 0.65 * cock + 0.2 * strain
      lights(press, 1.28)
      horn += SIMD4(repeating: -0.05 * cock + 0.11 * pulse(h2, 2, 4, 6, 20))

      switch blow {
      case .hammer:
        angles.y += 0.42 * cock - 0.44 * press + 0.12 * recoil
        angles.z += 0.13 * cock - 0.12 * press
        angles.x += 0.26 * press
        arm[0].reach(cock, V(0.86, 0.80, -0.30), -0.25 + shiver * 4)
        arm[0].reach(press, V(0.24, -0.16 - 0.5 * smooth(h2, 3, 10), 1), 0.3, 0.05)
        arm[1].reach(0.75 * cock, V(0.80, -0.25, 0.62))
        arm[1].reach(0.9 * press, V(0.85, 0.12, -0.62))
      case .rake:
        angles.y += 0.52 * cock - 0.50 * press + 0.14 * recoil
        angles.x += 0.17 * press
        arm[0].reach(cock, V(0.98, 0.22, -0.42), 0.5)
        let through = smooth(h2, 1, 9)
        arm[0].reach(press, V(0.52 - 0.85 * through, 0.10 - 0.42 * through, 1), 0.9, 0.05)
        arm[0].reach(over, V(0.72, 0.62, 0.80))
        arm[0].claws += V(repeating: 0.13 * smooth(t, 60, 66) * wait + 0.13 * press)
        arm[1].reach(0.8 * cock, V(0.80, -0.35, 0.55))
        arm[1].reach(press, V(0.9, -0.05, -0.55))
        arm[0].reach(over, V(1, 0.10, 0.45), 0.7)
      case .both:
        angles.x += -0.10 * cock + 0.36 * press
        for i in 0..<2 {
          arm[i].reach(cock, V(0.40, 1, -0.24), shiver * 5)
          arm[i].reach(press, V(0.12, -0.05 - 0.45 * smooth(h2, 3, 10), 1), 0.15, 0.05)
          arm[i].reach(over, V(0.40, 0.80, 0.80))
        }
        shift.y += 0.06 * cock
      case .ram:
        angles.x += 0.10 * cock + 0.50 * press - 0.12 * recoil
        angles.y += 0.10 * cock - 0.10 * press
        shift.z += 0.05 * press
        for i in 0..<2 {
          arm[i].reach(cock, V(0.72, -0.42, -0.52))
          arm[i].reach(press, V(0.55, -0.12, -0.85))
        }
      }
      for i in 0..<2 {
        // Mass keeps going after the trunk has stopped.
        arm[i].reach(0.55 * recoil, V(0.80, -0.10, 0.66))
        arm[i].reach(0.6 * land, V(0.74, -0.66, 0.10))
      }
      if b.missed {
        // Ploughs on past, overbalances on one needle and finds itself.
        angles.z += 0.26 * miss
        foot[1].y += 0.13 * miss
        lights(pulse(b.age, 96, 101, 118, 130) * w, 0.35)
      }
    }

    // Cold breath. Needles dig in, the arms open like doors and the lights
    // count inward. The discharge shoves the whole stone back.
    mutating func beam(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let wait = w * (1 - smooth(h, 0, 6))
      let draw = pulse(t, 3, 34, 46, 62) * wait, pour = smooth(t, 48, 66) * wait
      let burst = pulse(h, 0, 4, 12, 23), spent = pulse(h, 17, 25, 28, 37)
      let wide = b.move == .blizzard || b.move == .surf || b.move == .muddyWater || b.scriptMove == 196
      let sweep = wide ? sin((t - 56) * 0.06) * pour : 0
      let hum = sin((t + max(0, h)) * 1.13) * (0.4 * pour + burst)
      let on = max(pour, burst)
      foot[0] += V(0.07, 0.03 * arc(t, 6, 20) * w, 0.07) * smooth(t, 6, 20) * w
      foot[1] += V(0.07, 0.03 * arc(t, 18, 32) * w, -0.09) * smooth(t, 18, 32) * w
      shift.y -= 0.05 * draw + 0.085 * pour + 0.075 * spent
      shift.z += -0.10 * draw + 0.09 * pour - 0.13 * burst
      angles.x += -0.15 * draw + 0.17 * pour + 0.02 * burst + 0.10 * spent + 0.006 * hum
      angles.y += 0.24 * sweep
      angles.z += 0.05 * sweep
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].reach(draw, V(0.72, -0.55, 0.55), -0.2)
        arm[i].reach(on, wide ? V(0.80, 0.34 + 0.30 * s * sweep, 0.62) : V(1, 0.02, -0.34), 0.35 + 0.02 * hum)
        arm[i].reach(0.7 * spent, V(0.72, -0.74, 0.16))
      }
      claws(on, 0.09, -0.12)
      horn += SIMD4(0.10, 0.08, 0.10, 0.08) * (on + 0.35 * burst) + 0.012 * hum
      fan += 0.8 * on
      lights(draw, 0.30)
      chase(t - 14, 12, wait, 1.0, inward: true)
      lights(pour, 1.18 + 0.05 * hum)
      lights(burst, 1.42)
      lights(spent, 0.45)
    }

    // Lifts both arms, jumps off the needles and drives them home. Rock
    // moves borrow the first half and bring the arms down on the damage.
    mutating func quake(_ b: BattleBeat, _ w: Float, leap: Bool) {
      let t = b.age, h = b.impact
      let slam = b.contact == nil ? 0 : smooth(h, 0, 4)
      let wait = w * (1 - slam)
      let crouch = pulse(t, 2, 20, 26, 38) * wait
      let up = smooth(t, 24, 58) * wait
      let seat = pulse(h, 1, 4, 13, 31), ring = pulse(h, 8, 13, 14, 24)
      let float = leap ? 0.40 * up + 0.012 * sin(t * 0.21) * up : 0
      travel.y += float
      shift.y += -0.15 * crouch + (leap ? 0 : 0.03) * up - (leap ? 0.27 : 0.12) * seat + 0.05 * ring
      angles.x += 0.10 * crouch - 0.16 * up + 0.19 * seat - 0.06 * ring
      angles.z += 0.04 * ring
      for i in 0..<2 {
        foot[i] += V(-0.03 * up, 0, leap ? -0.05 * up : 0) + V(0.09 * seat, 0, 0)
        arm[i].reach(crouch, V(0.72, -0.72, 0.30))
        arm[i].reach(up, V(0.52, leap ? 0.85 : 1, 0.10 + 0.04 * sin(t * 0.17 + Float(i))), 0.25)
        arm[i].reach(seat, V(0.74, -0.32, 0.72), -0.2)
      }
      claws(seat, 0.08, 0.2)
      horn += SIMD4(repeating: -0.05 * up + 0.14 * pulse(h, 2, 5, 9, 26))
      lights(up, 0.75)
      chase(t - 30, 10, wait, 0.55)
      lights(seat, 1.35)
    }

    // Folds the arms across the lights, pulls the horns in and lets the
    // trunk down between the needles until it sits on the turf.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let shut = pulse(t, 6, 40, end - 44, end - 14) * w
      let lock = pulse(t, 42, 46, 48, 62) * w
      shift.y -= 0.30 * shut + 0.035 * lock
      angles.x += 0.10 * shut + 0.03 * lock
      for i in 0..<2 {
        foot[i] += V(0.06, 0, 0) * shut
        arm[i].reach(shut, V(0.10, -0.14 + (i == 0 ? 0.12 : -0.12), 1), i == 0 ? 0.5 : -0.4)
        arm[i].claws -= V(repeating: 0.10 * shut)
      }
      horn += SIMD4(repeating: -0.17 * shut + 0.04 * lock)
      lights(shut, 0.40)
      light[1] += (0.45 + 0.5 * lock) * shut
    }

    // The lights go out in turn, the stone stands dead, then it restarts.
    mutating func trance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let hold = pulse(t, 4, 44, end - 52, end - 16) * w
      let sit: Float = b.move == .rest ? 0.37 : 0.10
      shift.y -= sit * hold
      angles.x += 0.05 * hold
      let order: [Float] = [2, 6, 4, 3, 1, 5, 0]
      for i in 0..<7 {
        let off = 14 + 8 * order[i], on = end - 60 + 5 * (6 - order[i])
        light[i] += (pulse(t, off, off + 4, on, on + 3) * -1.0 + 0.45 * pulse(t, on, on + 4, on + 6, on + 16)) * w
      }
      let wake = pulse(t, end - 26, end - 22, end - 20, end - 9) * w
      shift.y += 0.035 * wake
      for i in 0..<2 { arm[i].reach(0.8 * hold, V(0.66, -0.75, 0.06)) }
      horn += SIMD4(repeating: -0.10 * hold + 0.07 * wake)
    }

    // Calls the weather or stares something down: arms high, all lights up.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let gather = pulse(t, 4, 32, 40, 58) * w, open = pulse(t, 44, 72, 146, 188) * w
      let still = b.move == .sheerCold ? smooth(t, 60, 96) * w * (1 - smooth(b.impact, 0, 3)) : 0
      let clap = b.move == .sheerCold ? pulse(b.impact, 0, 4, 14, 30) : 0
      shift.y += -0.09 * gather + 0.045 * open - 0.12 * clap
      angles.x += 0.10 * gather - 0.13 * open + 0.22 * clap
      let wave = open * sin((t - 60) * 0.075) * (1 - still)
      angles.z += 0.045 * wave
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].reach(gather, V(0.45, -0.70, 0.62))
        arm[i].reach(open, V(0.66, 0.62 + 0.20 * s * wave, 0.24), 0.3)
        arm[i].reach(max(still, clap), V(0.30 - 0.22 * clap, 0.30 - 0.30 * clap, 1), 0.2)
      }
      claws(open, 0.10, -0.18)
      fan += open
      horn += SIMD4(repeating: 0.09 * open + 0.06 * clap)
      lights(gather, 0.35)
      lights(open, 1.05)
      for start: Float in [66, 92, 118] { chase(t - start, 8, open, 0.50) }
      lights(still, 0.10)
      lights(clap, 1.5)
    }

    static func late(_ b: BattleBeat) -> Float {
      switch b.move {
      case .focusPunch, .lowKick, .poisonSting, .pursuit, .dig: return 7
      case .rockSmash, .bide, .psychic, .flail: return 8
      case .furyCutter, .armThrust, .spark, .headbutt, .rockSlide: return 6
      case .bite, .peck, .thunderShock, .earthquake: return 4
      case .mudSlap, .magnitude, .scratch, .cut: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      default: return 0
      }
    }
    private func cockWeight(_ b: BattleBeat, _ w: Float) -> Float {
      b.missed ? w : smooth(b.performanceAge, 22, 70)
    }
    private func delay(_ b: BattleBeat) -> Float { min(8, Self.late(b)) }

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Tips away on one needle, lets it go by, rocks back upright.
        let tip = pulse(b.age, 46, 78, 90, 126), back = pulse(b.age, 118, 134, 136, 145)
        angles.z -= 0.34 * tip - 0.05 * back
        shift.x -= 0.13 * tip
        foot[0] += V(0.05, 0.15, 0) * tip
        arm[0].reach(tip, V(0.94, -0.12, 0.2))
        arm[1].reach(0.7 * tip, V(0.6, -0.8, 0.1))
        light[4] += 0.4 * tip
        light[6] -= 0.5 * tip
        return
      }
      let t = (b.impact - Self.late(b)) * max(1, 33 / (37 - Self.late(b)))
      let wait = (1 - smooth(t, 0, 4)) * w
      let brace = smooth(b.age, 20, b.ranged ? 74 : 118) * wait
      let pressure = min(1, b.pressure) * wait
      let above = b.move == .rockTomb || b.move == .rockSlide || b.move == .vitalThrow
      let held = b.move == .psychic || b.move == .confusion ? pulse(b.age, 81, 123, 215, 260) * wait : 0

      // Braced: weight forward, near arm up in front of the lights.
      shift.y -= 0.06 * brace + 0.05 * pressure
      shift.z += 0.05 * brace - 0.10 * pressure
      angles.x += 0.09 * brace - 0.10 * pressure + 0.012 * sin(b.age * 0.9) * pressure
      angles.y += 0.10 * brace
      arm[0].reach(0.62 * brace, V(0.42, -0.10, 0.95), 0.2)
      arm[1].reach(0.35 * brace, V(0.70, -0.35, 0.65))
      foot[1].z -= 0.10 * smooth(b.age, 30, 48) * wait
      travel.y += 0.30 * held
      angles.z += 0.10 * sin((b.age - 86) * 0.115) * held
      lights(brace, 0.78)
      lights(pressure, 0.55)

      // Struck: the trunk rocks back over its heels in one piece, the arms
      // stay behind it, then one needle after the other catches the weight.
      let shock = pulse(t, 0, 2.5, 4, 13)
      let rock = above ? 0 : pulse(t, 0, 7, 9, 20), nod = pulse(t, 17, 23, 24, 34)
      let shove = pulse(t, 0, 9, 18, 34)
      let crush = above ? pulse(t, 0, 3, 8, 22) : 0
      let keep: Float = b.knockout ? 1 - smooth(t, 10, 22) : 1
      travel.z -= 0.34 * shove * (b.knockout ? 0.6 : 1)
      travel.y += 0.05 * arc(t, 1, 12) * (above ? 0 : 1) * keep
      angles.x += (-0.34 * rock + 0.13 * nod + 0.14 * crush) * keep
      angles.y += (-0.19 * shock + 0.05 * nod) * keep
      angles.z += (0.10 * shock - 0.05 * nod) * keep
      shift.y -= (0.24 * crush + 0.07 * nod) * keep
      foot[0] += V(0, 0.12 * arc(t, 4, 17) + 0.05 * arc(t, 20, 30), -0.17 * pulse(t, 4, 16, 20, 30)) * keep
      foot[1] += V(0, 0.09 * arc(t, 12, 24), 0.10 * pulse(t, 0, 6, 12, 24)) * keep
      for i in 0..<2 {
        let far: Float = i == 0 ? 1 : 0.7
        arm[i].reach(far * max(shock, rock) * keep, V(0.68, 0.22, 0.78), i == 0 ? -0.4 : 0.3)
        arm[i].reach(0.6 * nod * keep, V(0.70, -0.60, -0.38))
        arm[i].grip -= 0.35 * shock
      }
      horn += SIMD4(0.10, 0.13, 0.08, 0.11) * pulse(t, 1, 3, 5, 24)
      // The pattern breaks up and comes back in the wrong order.
      for i in 0..<7 {
        let lag = Float((i * 3 + 1) % 7)
        light[i] -= 0.95 * pulse(t, 0, 2, 5 + lag, 9 + lag * 2)
        light[i] += 0.30 * pulse(t, 9 + lag * 2, 12 + lag * 2, 13 + lag * 2, 20 + lag * 2)
      }
      if b.knockout {
        // Teeters, locks, and goes over backwards like a felled pillar.
        // The horns catch it. The lights fail one at a time on the way.
        let lock = smooth(t, 6, 14)
        for i in 0..<2 {
          arm[i].reach(lock, V(0.85, -0.28, 0.32 - 0.34 * smooth(t, 30, 35)))
          arm[i].grip *= 1 - lock
        }
        let u = min(1, max(0, (t - 9) / 23))
        topple = 1.10 * u * u * (0.35 + 0.65 * u) - 0.075 * arc(t, 32, 39) - 0.02 * arc(t, 39, 43)
        let order: [Float] = [4, 6, 3, 2, 0, 5, 1]
        for i in 0..<7 {
          let at = 6 + 4.2 * order[i]
          let gutter = order[i] == 6 ? 0.5 * pulse(t, 33, 35, 36, 40) : 0
          light[i] = max(0, light[i] * (1 - smooth(t, at, at + 3)) + gutter)
        }
      }
    }

    // Arms up in two hard stages, a stamp, and the lights run the cross.
    mutating func triumph(_ t: Float, _ w: Float, turning: Bool) {
      let dip = pulse(t, 0, 10, 13, 22) * w
      let half = pulse(t, 12, 19, 56, 72) * w, full = pulse(t, 25, 30, 54, 70) * w
      let stamp = turning ? pulse(t, 37, 42, 43, 54) * w : pulse(t, 43, 46, 47, 57) * w
      shift.y -= 0.12 * dip + 0.11 * stamp
      angles.x += 0.10 * dip - 0.13 * full + 0.14 * stamp
      if !turning {
        foot[0].y += 0.17 * arc(t, 28, 45) * w
        shift.x -= 0.10 * arc(t, 26, 46) * w
        angles.z -= 0.10 * arc(t, 26, 46) * w
      }
      for i in 0..<2 {
        arm[i].reach(half, V(1, 0.12, 0.18), 0.2)
        arm[i].reach(full, V(0.46, 1, 0.12), 0.5)
        for k in 0..<3 { arm[i].claws[k] += 0.13 * tick(t, 31 + 3 * Float(k)) * full }
      }
      fan += full
      horn += SIMD4(repeating: -0.08 * dip + 0.11 * full + 0.05 * stamp)
      lights(dip, 0.4)
      for start: Float in [26, 42, 56] { chase(t - start, 6, w, 0.55) }
    }

    // Arrives frozen shut. Stabs into the turf, then wakes from the crown.
    mutating func emerge(_ t: Float, _ land: Float) {
      let shut = 1 - smooth(t, land + 14, land + 30)
      let stab = pulse(t, land - 2, land + 2, land + 4, land + 20)
      shift.y -= 0.17 * stab
      angles.x += 0.10 * stab - 0.05 * pulse(t, land + 20, land + 28, land + 30, land + 42)
      for i in 0..<2 {
        arm[i].reach(shut, V(0.42, -0.90, 0.10))
        arm[i].reach(pulse(t, land + 14, land + 24, land + 27, land + 42), V(0.95, -0.18, 0.15))
        arm[i].claws -= V(repeating: 0.10 * shut)
      }
      horn += SIMD4(repeating: -0.16 * shut + 0.09 * pulse(t, land + 15, land + 18, land + 22, land + 36))
      let order: [Float] = [0, 1, 4, 2, 3, 2, 3]
      for i in 0..<7 {
        let on = land + 6 + 4 * order[i]
        light[i] *= smooth(t, on, on + 3)
        light[i] += 0.5 * pulse(t, on, on + 3, on + 5, on + 16)
      }
    }
  }

  private static func solve(_ j: [RescueJoint], _ p: Block, _ near: Float, _ space: M) -> [M] {
    let mirror = V(near, 1, 1)
    let root = j[0].pivot
    let body = turn(p.angles.x, near * p.angles.y, near * p.angles.z)
    let down = V(0, -1, 0)
    let tip = j.surface.tip(2, toward: down, or: j[2].pivot)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)

    // Lie down as one block about the needles, on whatever touches first.
    var world = space
    if p.topple != 0 {
      let fall = Q(angle: -p.topple, axis: V(1, 0, 0))
      let origin = V(0, 0, tip.z)
      let normal = fall.inverse.act(down)
      let low = -max(
        0, j.surface.reach(0...2, from: origin, toward: normal),
        j.surface.reach(7...10, from: origin, toward: normal),
        j.surface.reach(15...16, from: origin, toward: normal))
      let heel = V(p.travel.x * near, 0, tip.z + p.travel.z)
      world = space * place(heel, heel - V(0, low, 0), fall)
    }
    let center = root + (p.shift + p.travel) * mirror
    m[0] = world * place(root, center, body)

    for i in 0..<2 {
      let s = i == 0 ? near : -near
      let k = s > 0 ? 1 : 9
      let side = V(s, 1, 1)
      // The needle stays where it was planted. It runs up through the hip
      // as the trunk sinks and only leaves the turf when it runs out.
      let socket = center + body.act(j[k].pivot - root)
      let foot = j.surface.tip(k + 1, toward: down, or: j[k + 1].pivot)
      let rest = foot - j[k].pivot
      var mark = foot + p.travel * mirror + p.foot[i] * side
      mark.y = max(0, mark.y)
      let long = simd_length(rest) + 0.045
      let delta = mark - socket
      let ray = length_squared(delta) > 1e-8 ? simd_normalize(delta) : down
      if simd_length(delta) > long { mark = socket + ray * long }
      let swing = Q(from: length_squared(rest) > 1e-8 ? simd_normalize(rest) : down, to: ray)
      m[k] = world * place(j[k].pivot, socket, simd_slerp(body, swing, 0.42))
      m[k + 1] = world * place(foot, mark, swing)

      let a = p.arm[i], shoulder = j[k + 2].pivot
      let from = hang * side
      var aim = hang * (1 - a.loose) + a.aim
      if a.loose == 0 || simd_length(aim) < 0.01 { aim = hang }
      let to = simd_normalize(aim) * side
      let hold = Q(angle: s * a.roll, axis: to) * Q(from: from, to: to)
      m[k + 2] = m[0] * place(shoulder, shoulder + to * a.slide, hold)
      for c in 0..<3 {
        let pin = j[k + 3 + c].pivot
        let ray = j.surface.end(k + 3 + c, from: pin) - pin
        let axis = length_squared(ray) > 1e-8 ? normalize(ray) : to
        let across = simd_cross(axis, V(-0.5 * s, -1, 0))
        let curl = length_squared(across) > 1e-8 ? normalize(across) : V(0, 0, 1)
        m[k + 3 + c] = m[k + 2] * place(pin, pin + axis * max(-0.11, min(0.15, a.claws[c])), Q(angle: a.grip, axis: curl))
      }

      for c in 0..<2 {
        let pin = j[k + 6 + c].pivot
        let ray = j.surface.end(k + 6 + c, from: pin) - pin
        let axis = length_squared(ray) > 1e-8 ? normalize(ray) : V(0, 0, -1)
        let out = max(-0.20, min(0.17, p.horn[2 * i + c]))
        let spread = Q(angle: -s * (c == 0 ? 0.13 : 0.10) * p.fan, axis: V(0, c == 0 ? 0 : -1, c == 0 ? 1 : 0))
        m[k + 6 + c] = m[0] * place(pin, pin + axis * out, spread)
      }
    }

    // A light is a bead in a drilled seat. Dark ones shrink into the ice.
    let slots = near > 0 ? [0, 1, 2, 3, 4, 5, 6] : [0, 1, 2, 5, 6, 3, 4]
    for i in 0..<7 {
      let g = min(1.45, max(0, p.light[i]))
      let k = 17 + slots[i], pin = j[k].pivot
      let size = g < 1 ? 0.34 + 0.66 * g : 1 + 0.62 * (g - 1)
      let face = simd_normalize(V(pin.x * 2.6, 0.1, pin.z))
      var bead = M(diagonal: SIMD4(size, size, size, 1))
      bead.columns.3 = SIMD4(pin * (1 - size) - face * (0.012 * max(0, 1 - g)), 1)
      m[k] = m[0] * bead
    }
    return m
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 402, joints.count == 24, joints[0].name == "Trunk", joints[1].name == "LHip",
      joints[8].name == "LSpur", joints[9].name == "RHip", joints[17].name == "Crown"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 62, 80)
    var weight: Float = 1
    if let b = beat {
      b.apply(&stage, actor: side)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if side == b.side || !b.targetsSelf {
        let last: Float = b.knockout ? 89 : 37
        let acting = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 4))
        busy = max(busy, acting * (1 - smooth(b.impact, last - 14, last)))
      }
    }
    // Digging and flying leave the field by the shared route.
    let route = beat.map { $0.side == side && ($0.move == .dig || $0.move == .dive || $0.move == .fly) } ?? false
    var p = Block()
    p.idle(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        p.receive(b, weight)
      } else {
        // The cartridge number tells apart moves that share a performance.
        switch (b.scriptMove, b.move) {
        case (276, _), (_, .doubleEdge), (_, .outrage), (_, .vitalThrow): p.strike(b, weight, .both)
        case (246, _), (_, .rockTomb), (_, .rockThrow), (_, .rockSlide): p.quake(b, weight, leap: false)
        case (_, .earthquake), (_, .magnitude): p.quake(b, weight, leap: true)
        case (_, .amnesia), (_, .rest), (_, .calmMind), (_, .meditate): p.trance(b, weight)
        case (_, .sheerCold): p.call(b, weight)
        case (_, .scratch), (_, .cut), (_, .falseSwipe), (_, .furyCutter), (_, .dragonClaw):
          p.strike(b, weight, .rake)
        case (_, .tackle), (_, .headbutt), (_, .quickAttack), (_, .facade), (_, .rollout), (_, .spark):
          p.strike(b, weight, .ram)
        case (_, .hail), (_, .rainDance), (_, .sunnyDay), (_, .sandstorm), (_, .swordsDance), (_, .focusEnergy),
             (_, .cosmicPower), (_, .bulkUp), (_, .dragonDance), (_, .howl):
          p.call(b, weight)
        default:
          if route { break }
          if b.targetsSelf { p.shelter(b, weight) }
          else if b.status { p.call(b, weight) }
          else if b.ranged { p.beam(b, weight) }
          else { p.strike(b, weight, .hammer) }
        }
        if b.knockout && cheer == 0 && !route { p.triumph(b.impact - 38, 1 - smooth(b.impact, 78, 89), turning: false) }
      }
    } else if event.inBattle && cheer == 0 {
      let t = own ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 72 { p.emerge(t, own ? 27 : 25) }
    }
    if cheer > 0 {
      p.triumph(cheer, 1, turning: true)
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - sin(.pi * smooth(cheer, 13, 39)))
    } else if !own, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 76, 96) } ?? 1
      p.angles.x -= 0.07 * proud
      p.fan += 0.7 * proud
      for i in 0..<2 { p.arm[i].reach(0.6 * proud, V(0.95, -0.15, 0.2)) }
    }

    // Field applies the shared move's pitch, lift, travel and yaw after
    // skinning. Work in level battle space instead, so a planted needle is
    // really planted. Recall, send-out and MoveFinish's jump stay outside.
    if route {
      let level = Q(angle: -0.6 * stage.tilt, axis: V(1, 0, 0))
      return solve(joints, p, -side, M(level))
    }
    let yaw: Float = own ? 2.215 : -0.927
    let dx = simd_dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let dz = simd_dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    var shift = -V(dx, stage.lift, dz)
    if let b = beat, b.knockout && b.side != side {
      // Hand the block back while the shared recall draws it away.
      shift.y *= 1 - smooth(b.impact, 48, 58)
      shift.x *= 1 - smooth(b.impact, 48, 62)
      shift.z *= 1 - smooth(b.impact, 48, 62)
    }
    let undo = turn(-stage.tilt, 0, 0) * turn(0, -stage.yaw, 0)
    var space = M(undo)
    space.columns.3 = SIMD4(undo.act(shift), 1)
    return solve(joints, p, -side, space)
  }
}
