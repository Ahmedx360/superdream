import simd

// National 379, BPEE 403, packed by skin379.mjs. A hollow iron bell on two
// drums. The plates never bend, but the metal of the arms draws out like
// warm wire and snaps back. The trunk turns on its waist like a lathe, the
// legs telescope into the hips, and anything that hits it makes it ring.
enum RegisteelRig {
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
  // Ratchet: the turn arrives in hard clicks, each a little past its notch.
  private static func notch(_ t: Float, _ a: Float, _ step: Float, _ count: Int) -> Float {
    var x: Float = 0
    for i in 0..<count {
      let at = a + step * Float(i)
      x += smooth(t, at, at + step * 0.42) + 0.16 * pulse(t, at + step * 0.2, at + step * 0.42, at + step * 0.46, at + step * 0.8)
    }
    return x / Float(count)
  }
  // Struck metal: starts at once at full size and dies away by itself.
  private static func ringing(_ t: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    let fade = 1 - t / life
    return sin(t * 1.35) * fade * fade
  }
  // Hanging weight after a stop.
  private static func swing(_ t: Float, _ life: Float, _ rate: Float = 0.21) -> Float {
    guard t > 0, t < life else { return 0 }
    let fade = 1 - t / life
    return sin(t * rate) * fade * fade
  }
  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: V(0, 1, 0)) * Q(angle: a.x, axis: V(1, 0, 0)) * Q(angle: a.z, axis: V(0, 0, 1))
  }
  private static func place(_ pivot: V, _ at: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(at - q.act(pivot), 1)
    return m
  }
  private static func point(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }

  // Arm directions are outward, up and forward from the chest.
  private struct Arm {
    var upper = V.zero, lower = V.zero
    var free: Float = 0
    var draw: Float = 0     // how far the metal is drawn out, or packed in
    var grip: Float = 0
    var each = V.zero       // thumb, index and outer finger on their own
    var stones = V(repeating: 1)
    mutating func reach(_ w: Float, _ up: V, _ low: V, _ long: Float = 0, _ fist: Float = 0) {
      let w = min(1, max(0, w))
      upper += (simd_normalize(up) - upper) * w
      lower += (simd_normalize(low) - lower) * w
      free += (1 - free) * w
      draw += (long - draw) * w
      grip += (fist - grip) * w
    }
  }

  // The first limb of each pair is the one near the camera.
  private struct Frame {
    var travel = V.zero
    var shift = V.zero
    var hips = V.zero       // pitch, yaw, roll of everything above the legs
    var spin: Float = 0     // turntable, feet stay where they are
    var chest = V.zero
    var arm = [Arm(), Arm()]
    var foot = [V.zero, V.zero]
    var toe: [Float] = [0, 0]
    var bell: Float = 0
    var swell: Float = 0
    // Middle, then around: low near, low far, far, high far, high near, near.
    var lamp = [Float](repeating: 1, count: 7)
    var topple: Float = 0

    mutating func lamps(_ w: Float, _ level: Float) {
      for i in 0..<7 { lamp[i] += (level - lamp[i]) * w }
    }
    mutating func stones(_ w: Float, _ level: Float) {
      for i in 0..<2 { arm[i].stones += (V(repeating: level) - arm[i].stones) * w }
    }
    // One lamp hands its light to the next around the ring.
    mutating func wheel(_ t: Float, _ step: Float, _ w: Float, _ gain: Float) {
      for i in 0..<6 {
        let k = Float(i) * step
        lamp[i + 1] += gain * w * pulse(t - k, 0, step * 0.5, step * 0.8, step * 2.2)
      }
      lamp[0] += gain * w * pulse(t - 6 * step, 0, step * 0.5, step, step * 3)
    }
    // Power runs down the arms, shoulder stone to little finger, or back up.
    mutating func feed(_ t: Float, _ step: Float, _ w: Float, _ gain: Float, up: Bool = false) {
      for i in 0..<2 {
        for k in 0..<3 {
          let at = Float(up ? 2 - k : k) * step
          arm[i].stones[k] += gain * w * pulse(t - at, 0, step * 0.5, step * 0.8, step * 2.4)
        }
      }
    }
    mutating func dangle(_ x: Float, _ z: Float) {
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].reach(min(1, abs(x) + abs(z)), V(0.46 + 0.5 * s * x, -0.80, 0.40 + 0.5 * z), V(0.42 + 0.9 * s * x, -0.72, 0.52 + 0.9 * z))
      }
    }

    // Fifteen seconds. It stands, considers, and does one thing at a time.
    mutating func idle(_ now: Int, _ w: Float) {
      guard w > 0 else { return }
      let t = Float(now % 900)
      for start: Float in [10, 330, 690] { wheel(t - start, 7, w, 0.38) }

      // Lamps on one side brighten. The trunk clicks round after them.
      let look = notch(t, 74, 15, 3) - notch(t, 176, 13, 5) * 1.62 + notch(t, 300, 14, 2) * 0.62
      let near = pulse(t, 56, 64, 150, 170), far = pulse(t, 166, 174, 280, 298)
      for i in [1, 5, 6] { lamp[i] += w * (0.34 * near - 0.30 * far) }
      for i in [2, 3, 4] { lamp[i] += w * (0.34 * far - 0.30 * near) }
      chest.y += w * 0.34 * look
      let stop = swing(t - 112, 70) - 1.3 * swing(t - 234, 80) + 0.6 * swing(t - 322, 60)
      dangle(0, 0.32 * w * stop)
      chest.x += w * 0.05 * pulse(t, 118, 124, 146, 156)

      // Draws one arm out until the metal is thin, and lets it go.
      let lift = pulse(t, 352, 392, 474, 500), pull = smooth(t, 420, 468) * (1 - smooth(t, 474, 478))
      let after = swing(t - 477, 66, 0.42)
      arm[0].reach(w * lift, V(0.72, -0.34, 0.66), V(0.32, -0.02, 0.92), 0.30 * pull - 0.10 * after * lift, -0.15)
      for k in 0..<3 {
        let at = 392 + 9 * Float(k)
        arm[0].each[k] += w * (0.85 * pulse(t, at, at + 6, at + 9, at + 17) + 0.5 * pull)
        arm[0].stones[k] += w * 0.45 * pulse(t, at, at + 4, at + 8, at + 26)
      }
      chest.y -= w * 0.12 * lift
      chest.z += w * (0.03 * lift - 0.03 * after)
      bell += w * 0.007 * ringing(t - 477, 44)

      // Shifts its weight, lifts a drum clear of the turf and sets it down.
      let over = pulse(t, 540, 568, 584, 612)
      shift.x -= w * 0.10 * over
      hips.z -= w * 0.075 * over
      foot[0] += w * V(0.02, 0.13 * pulse(t, 560, 576, 582, 590), 0.09 * smooth(t, 564, 584) * (1 - smooth(t, 640, 662)))
      foot[0].y += w * 0.07 * arc(t, 640, 662)
      toe[0] -= w * 0.16 * pulse(t, 560, 574, 580, 589)
      for (at, size) in [(590, 1), (662, 0.6)] as [(Float, Float)] {
        let thud = pulse(t, at - 1, at + 2, at + 3, at + 15) * size * w
        shift.y -= 0.045 * thud
        chest.x += 0.045 * thud
        bell += w * size * 0.008 * ringing(t - at, 46)
        dangle(0, 0.20 * w * size * swing(t - at, 54, 0.3))
      }

      // Legs run in under the load, then jack it up again in two strokes.
      let sink = smooth(t, 726, 790) * (1 - 0.55 * smooth(t, 806, 814) - 0.45 * smooth(t, 828, 836))
      shift.y -= w * 0.085 * sink
      hips.x += w * 0.03 * sink
      lamps(w * 0.45 * sink, 0.45)
      bell += w * 0.005 * (ringing(t - 812, 26) + ringing(t - 834, 34))
    }

    // Short legs, so many short steps. A drum is flat on the turf or off it.
    mutating func march(_ t: Float, _ a: Float, _ span: Float, _ far: Float, _ w: Float) {
      let n = 4, step = span / Float(n)
      let gone = far * smooth(t, a, a + span)
      var at: [Float] = [0, 0]
      for k in 0..<n {
        let from = a + step * Float(k), i = (k + 1) % 2
        let goal = far * min(1, (Float(k) + 1.5) / Float(n))
        let u = smooth(t, from + step * 0.08, from + step * 0.92)
        at[i] += (goal - at[i]) * u
        let up = arc(t, from + step * 0.08, from + step * 0.92)
        foot[i].y += 0.085 * up * w
        toe[i] -= 0.10 * up * w
        let s: Float = i == 0 ? -1 : 1
        shift.x += 0.055 * s * up * w
        hips.z += 0.065 * s * up * w
        chest.y += 0.07 * s * up * w
        let thud = pulse(t, from + step * 0.9, from + step, from + step * 1.04, from + step * 1.6) * w
        shift.y -= 0.032 * thud
        chest.x += 0.03 * thud
        dangle(0, 0.10 * s * up * w)
      }
      travel.z += gone * w
      for i in 0..<2 { foot[i].z += (at[i] - gone) * w }
    }

    enum Blow { case piston, claw, press, lathe, ram }
    mutating func strike(_ b: BattleBeat, _ w: Float, _ blow: Blow) {
      let t = b.performanceAge * (b.move == .quickAttack ? 1.4 : 1)
      let late = min(8, Frame.late(b)), h = b.impact - late
      let miss = b.missed ? pulse(b.age, 76, 96, 101, 136) : 0
      let hit = b.missed ? miss : smooth(b.contact ?? 0, 0, late + 7)
      let wait = w * (1 - hit)
      let press = hit * (b.missed ? 1 : 1 - smooth(h, 9, 27))
      let crush = pulse(h, 1, 4, 6, 15), back = pulse(h, 9, 18, 21, 36)
      let load = smooth(t, 26, 78) * wait
      let strain = smooth(t, 126, 178) * wait
      let shiver = sin(t * 0.9) * strain
      let dip = pulse(t, 2, 26, 34, 56) * wait

      march(t, 54, 76, 0.34, wait)
      shift.y -= 0.06 * dip + 0.05 * strain + 0.07 * crush
      shift.z -= 0.05 * strain
      travel.y += 0.10 * 4 * w * (1 - w) * (1 - hit)
      foot[0] += V(0.03, 0, blow == .lathe ? 0 : 0.13) * press
      foot[1] += V(0.03, 0.02 * press, -0.15) * press
      lamps(load, 0.7)
      lamp[0] += 0.7 * load + 0.2 * strain
      lamps(press, 1.3)
      feed(t - 84, 9, wait, 0.55)
      stones(press, 1.4)
      if !b.missed { bell += 0.016 * ringing(h - 1, 40) }

      switch blow {
      case .piston:
        // The arm packs itself in like a spring, then leaves the shoulder.
        travel += V(0.12, 0, 0.62) * press
        chest.y += 0.52 * load - 0.46 * press
        chest.x += -0.06 * load + 0.15 * press - 0.09 * back
        arm[0].reach(load, V(0.86, -0.42, -0.34), V(0.60, -0.30, 0.50 + 0.03 * shiver), -0.13 * strain - 0.03 * load, 1.05)
        arm[1].reach(0.8 * load, V(0.60, -0.48, 0.62), V(0.10, -0.12, 0.95), 0, 0.5)
        let long = 0.40 * (1 - smooth(h, 6, 15)) - 0.12 * pulse(h, 9, 15, 17, 27)
        arm[0].reach(press, V(0.10, -0.24, 1), V(-0.08, -0.26, 1), long, 1.1)
        arm[1].reach(0.9 * press, V(0.84, -0.52, -0.30), V(0.62, -0.64, 0.10), 0, 0.7)
      case .claw:
        travel += V(0.14, 0, 0.70) * press
        chest.y += 0.58 * load - 0.52 * press
        chest.x += 0.17 * press
        chest.z += 0.10 * load - 0.10 * press
        let through = smooth(h, 1, 9)
        arm[0].reach(load, V(0.90, 0.42, -0.10), V(0.55, 0.62, 0.45), 0.04, -0.30 + 0.05 * shiver)
        arm[0].reach(press, V(0.42 - 0.55 * through, 0.10 - 0.50 * through, 1),
          V(0.20 - 0.75 * through, -0.05 - 0.62 * through, 1), 0.26 * (1 - 0.6 * through), 0.30)
        arm[1].reach(0.7 * load + 0.3 * press, V(0.86, -0.46, 0.18), V(0.60, -0.50, 0.55), 0, 0.2)
      case .press:
        // Both arms up over the crown and down like a forge hammer.
        travel.z += 0.60 * press
        chest.x += -0.17 * load - 0.03 * shiver + 0.40 * press - 0.12 * back
        shift.y += 0.05 * load
        for i in 0..<2 {
          arm[i].reach(load, V(0.62, 0.82, 0.02), V(0.05, 0.92, 0.36), 0.10 * strain, 1)
          let fall = smooth(h, 1, 8)
          arm[i].reach(press, V(0.20, 0.10 - 0.45 * fall, 1), V(-0.22, -0.12 - 0.62 * fall, 1), 0.28, 1.1)
          arm[i].reach(0.9 * hit * (1 - hit) * 4 * (b.missed ? 0 : 1), V(0.42, 0.62, 0.72), V(-0.05, 0.58, 0.85), 0.24, 1)
        }
      case .lathe:
        // Winds the trunk back on its waist and lets the arms fly out.
        travel += V(0.05, 0, 0.66) * press
        spin += 1.05 * load + 0.03 * shiver
        spin -= press * (0.45 + 0.60 * smooth(h, 4, 14))
        hips.x += 0.05 * press
        for i in 0..<2 {
          arm[i].reach(load, V(0.92, -0.40, 0.22), V(0.72, -0.40, 0.56), -0.04, 0.8)
          arm[i].reach(press, V(1, -0.12, i == 0 ? 0.32 : -0.10), V(1, -0.10, i == 0 ? 0.42 : -0.10), 0.30, 0.9)
        }
      case .ram:
        travel.z += 1.02 * press
        hips.x += 0.05 * load + 0.20 * press - 0.16 * back
        chest.x += 0.10 * load + 0.17 * press
        chest.y += 0.24 * load - 0.24 * press
        for i in 0..<2 {
          arm[i].reach(load, V(0.70, -0.62, -0.34), V(0.52, -0.80, 0.06), 0, 0.9)
          arm[i].reach(press, V(0.72, -0.42, -0.62), V(0.60, -0.40, -0.66), 0.10, 0.9)
        }
      }
      // The arms keep swinging once the trunk has stopped.
      let loose = swing(h - 20, 40, 0.3) * (b.missed ? 0 : 1)
      dangle(0, 0.34 * loose)
      if b.missed {
        // The weight carries it round. One drum comes up and slaps down.
        spin -= 0.55 * pulse(b.age, 88, 106, 112, 140)
        hips.z += 0.16 * miss
        foot[1].y += 0.12 * pulse(b.age, 88, 102, 108, 120)
        shift.y -= 0.05 * pulse(b.age, 118, 122, 124, 136)
        lamps(pulse(b.age, 98, 103, 120, 132) * w, 0.35)
      }
    }

    // The chest is the barrel. Hands close round it, the lamps wind up one
    // by one, and the shot drives both drums back through the turf.
    mutating func cannon(_ b: BattleBeat, _ w: Float, wide: Bool) {
      let t = b.age, h = b.impact
      let wait = w * (1 - smooth(h, 0, 5))
      let gather = pulse(t, 3, 36, 48, 64) * wait, pour = smooth(t, 50, 70) * wait
      let shot = pulse(h, 0, 3, 11, 25), vent = pulse(h, 20, 28, 33, 44)
      let on = max(pour, shot), hum = sin((t + max(0, h)) * 1.21) * (0.35 * pour + shot)
      foot[0] += V(0.06, 0.04 * arc(t, 6, 20) * w, 0.07) * smooth(t, 6, 20) * w
      foot[1] += V(0.06, 0.04 * arc(t, 18, 32) * w, -0.09) * smooth(t, 18, 32) * w
      shift.y -= 0.07 * gather + 0.12 * pour + 0.10 * shot
      shift.z += -0.05 * gather + 0.05 * pour - 0.11 * shot
      hips.x += 0.05 * pour - 0.05 * shot
      chest.x += -0.10 * gather + 0.14 * pour + 0.02 * shot + 0.12 * vent
      let sweep = wide ? sin((t - 56) * 0.055) * pour : 0
      chest.y += 0.26 * sweep
      for i in 0..<2 {
        arm[i].reach(gather, V(0.90, -0.45, -0.20), V(0.72, -0.52, 0.42), -0.05, -0.25)
        if wide { arm[i].reach(on, V(0.92, -0.05, 0.34), V(0.72, 0.10, 0.70), 0.10, -0.30) }
        else { arm[i].reach(on, V(0.72, -0.50, 0.62), V(-0.02, 0.05, 1), 0.02 + 0.02 * hum, 0.20) }
        arm[i].reach(0.8 * vent, V(0.55, -0.80, 0.24), V(0.44, -0.80, 0.36), 0.06, -0.1)
      }
      lamps(gather, 0.25)
      feed(t - 20, 9, wait, 0.9, up: true)
      wheel(t - 26, 6, wait, 1.0)
      lamps(on, 1.25 + 0.06 * hum)
      stones(on, 1.25)
      lamps(vent, 0.4)
      stones(vent, 0.5)
      bell += 0.006 * hum + 0.012 * ringing(h, 46)
    }

    // Lock-On. Everything stops. The lamps close on one point.
    mutating func sight(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let aim = pulse(t, 14, 50, 150, 186) * w
      chest.y -= 0.20 * aim
      chest.x += 0.05 * aim
      shift.y -= 0.04 * aim
      arm[0].reach(aim, V(0.30, -0.20, 1), V(0.02, 0.02, 1), 0.10 * smooth(t, 70, 96), 0)
      arm[0].each += V(0.9, -0.15, 0.9) * aim
      arm[1].reach(0.5 * aim, V(0.70, -0.70, 0.10), V(0.50, -0.80, 0.25))
      for k in 0..<4 { lamps(pulse(t, 60 + 14 * Float(k), 63 + 14 * Float(k), 66 + 14 * Float(k), 72 + 14 * Float(k)) * w, 0.2) }
      lamps(aim * smooth(t, 116, 122), 0.12)
      lamp[0] += 1.35 * aim * smooth(t, 116, 122)
    }

    // Legs fold away, both drums leave the turf and the bell comes down.
    mutating func quake(_ b: BattleBeat, _ w: Float, leap: Bool) {
      let t = b.age, h = b.impact
      let slam = b.contact == nil ? 0 : smooth(h, 0, 8)
      let wait = w * (1 - slam)
      let crouch = pulse(t, 2, 24, 30, 42) * wait, up = smooth(t, 28, 62) * wait
      // Drums first. The arms arrive after the weight does.
      let seat = pulse(h, 1, 5, 14, 34), hands = pulse(h, 1, 9, 15, 34)
      travel.y += leap ? 0.36 * up : 0
      shift.y -= 0.20 * crouch + (leap ? 0.05 : 0) * up + (leap ? 0.30 : 0.13) * seat
      hips.x += 0.05 * crouch + 0.05 * seat
      chest.x += 0.08 * crouch - 0.10 * up + 0.16 * seat
      for i in 0..<2 {
        foot[i] += V(0.05 * seat, 0, 0)
        toe[i] += leap ? 0.14 * up : 0
        arm[i].reach(crouch, V(0.62, -0.76, 0.10), V(0.44, -0.80, 0.34), -0.06, 0.6)
        arm[i].reach(up, V(0.80, 0.56, 0.06), V(0.42, 0.88, 0.26), 0.05 + 0.10 * smooth(t, 60, 120) * wait, 1)
        arm[i].reach(hands, V(0.60, -0.62, 0.56), V(0.34, -0.72, 0.60), 0.16, 1)
      }
      lamps(up, 0.7)
      wheel(t - 34, 8, wait, 0.6)
      lamps(seat, 1.35)
      stones(seat, 1.4)
      bell += 0.022 * ringing(h - 1, 60)
      dangle(0, 0.30 * swing(h - 22, 46, 0.3))
    }

    // Sits down on its own hips, wraps both arms round the window and shuts.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let shut = pulse(t, 6, 42, end - 46, end - 14) * w
      let lock = pulse(t, 42, 45, 47, 60) * w
      shift.y -= 0.40 * shut + 0.02 * lock
      chest.x += 0.05 * shut
      for i in 0..<2 {
        arm[i].reach(shut, V(0.52, -0.40, 0.85), V(-0.62, i == 0 ? 0.10 : -0.12, 0.62), -0.04, 0.35)
      }
      lamps(shut, 0.35)
      stones(shut, 0.55)
      for at: Float in [45, 84, 118] {
        // A sheen passes over the shut plates, and the metal answers.
        let gleam = pulse(t, at, at + 3, at + 6, at + 20) * shut
        stones(gleam, 1.45)
        lamp[0] += 0.6 * gleam
        bell += 0.011 * ringing(t - at, 34) * shut
      }
    }

    // Lamps out, one after another. Nothing at home, then a cold start.
    mutating func trance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let hold = pulse(t, 4, 46, end - 54, end - 16) * w
      shift.y -= (b.move == .rest ? 0.40 : 0.10) * hold
      chest.x += (b.move == .rest ? 0.16 : 0.09) * hold
      for i in 0..<7 {
        let k = Float(i), off = 12 + 7 * (6 - k), on = end - 62 + 5 * k
        lamp[i] += (0.45 * pulse(t, on, on + 3, on + 5, on + 16) - pulse(t, off, off + 4, on, on + 3)) * w
      }
      stones(hold, 0.25)
      for i in 0..<2 { arm[i].reach(0.9 * hold, V(0.40, -0.90, 0.14), V(0.36, -0.88, 0.24), 0.10 * hold, 0.15) }
      let wake = pulse(t, end - 26, end - 22, end - 20, end - 8) * w
      shift.y += 0.05 * wake
      bell += 0.008 * ringing(t - end + 24, 24) * w
    }

    // Curse and the rest: it leans in, slow, and lets the lamps smoulder.
    mutating func loom(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let rise = pulse(t, 6, 52, 140, 184) * w
      shift.y += 0.05 * rise
      chest.x += 0.17 * rise
      hips.x += 0.05 * rise
      chest.y += 0.10 * rise * sin((t - 52) * 0.045)
      for i in 0..<2 {
        arm[i].reach(rise, V(0.90, 0.02, 0.36), V(0.50, 0.16, 0.86), 0.22 * smooth(t, 40, 120) * rise, 0.35)
      }
      lamps(rise, 0.35 + 0.85 * pow(0.5 + 0.5 * sin((t - 60) * 0.12), 2))
      feed(t - 60, 12, rise, 0.7)
      feed(t - 110, 12, rise, 0.7)
    }

    // Arms out and up, drawn as long as they go. The bell hums for weather.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let gather = pulse(t, 4, 32, 40, 58) * w, open = pulse(t, 44, 74, 146, 186) * w
      let clap = b.move == .sheerCold ? pulse(b.impact, 0, 3, 14, 30) : 0
      shift.y += -0.10 * gather + 0.05 * open - 0.10 * clap
      chest.x += 0.10 * gather - 0.10 * open + 0.18 * clap
      for i in 0..<2 {
        arm[i].reach(gather, V(0.60, -0.55, 0.62), V(-0.18, -0.12, 0.95), -0.05, 0.9)
        arm[i].reach(open, V(0.86, 0.46, 0.12), V(0.66, 0.78, 0.18), 0.24 * smooth(t, 60, 130), -0.30)
        arm[i].reach(clap, V(0.40, -0.05, 1), V(-0.40, 0.02, 0.9), 0.05, 0.1)
      }
      lamps(gather, 0.35)
      lamps(open, 1.05)
      for start: Float in [66, 98, 130] { wheel(t - start, 5, open, 0.5) }
      feed(t - 58, 8, open, 0.7, up: true)
      bell += 0.006 * open * sin(t * 1.35) + 0.012 * ringing(b.impact - 2, 40) * (clap > 0 ? 1 : 0)
    }

    // Explosion. Packs itself tight, strobes, swells at the seams, goes.
    mutating func burst(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let gone = b.contact == nil ? 0 : smooth(h, 0, 8)
      let pack = smooth(t, 10, 70) * w * (1 - gone)
      let heat = smooth(t, 60, 180) * w * (1 - gone)
      let open = pulse(h, 0, 8, 15, 34)
      shift.y += -0.26 * pack - 0.10 * open
      swell += 0.055 * heat + 0.05 * open
      for i in 0..<2 {
        arm[i].reach(pack, V(0.55, -0.42, 0.80), V(-0.62, i == 0 ? 0.06 : -0.14, 0.60), -0.08, 0.9)
        arm[i].reach(open, V(1, 0.24, 0.10), V(1, 0.30, 0.05), 0.42, -0.35)
      }
      let beat = 0.5 + 0.5 * sin(t * (0.16 + 0.0022 * t))
      lamps(pack, 0.3 + 1.1 * beat * beat)
      stones(pack, 0.3 + 1.1 * beat * beat)
      lamps(open, 1.5)
      stones(open, 1.5)
      lamps(pulse(h, 14, 26, 40, 60), 0.05)
      bell += 0.014 * sin(t * 1.35) * heat * beat + 0.03 * ringing(h, 64)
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

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Swivels side on. The blow slides past the curve of the shell.
        let slip = pulse(b.age, 44, 76, 92, 128)
        spin += 0.85 * slip
        hips.z -= 0.13 * slip
        shift.x -= 0.10 * slip
        shift.y -= 0.05 * slip
        foot[1] += V(0.10, 0, 0) * slip
        arm[0].reach(slip, V(0.62, -0.72, -0.20), V(0.40, -0.86, 0.10), 0, 0.4)
        arm[1].reach(slip, V(0.90, -0.35, 0.30), V(0.70, -0.40, 0.60), 0.06, 0)
        dangle(0, 0.3 * swing(b.age - 126, 44, 0.3))
        for i in [1, 5, 6] { lamp[i] += 0.4 * slip }
        return
      }
      let late = Frame.late(b)
      let t = (b.impact - late) * max(1, 33 / (37 - late))
      let wait = (1 - smooth(t, 0, 3)) * w
      let brace = smooth(b.age, 20, b.ranged ? 74 : 118) * wait
      let pressure = min(1, b.pressure) * wait
      let above = b.move == .rockTomb || b.move == .rockSlide || b.move == .vitalThrow
      let held = b.move == .psychic || b.move == .confusion ? pulse(b.age, 81, 123, 215, 260) * wait : 0

      // Settles between its drums and puts a forearm across the window.
      shift.y -= 0.09 * brace + 0.05 * pressure
      shift.z -= 0.06 * pressure
      chest.x += 0.06 * brace - 0.05 * pressure
      chest.y += 0.20 * brace
      foot[1].z -= 0.09 * smooth(b.age, 30, 48) * wait
      foot[1].y += 0.05 * arc(b.age, 30, 48) * wait
      arm[0].reach(0.85 * brace, V(0.62, -0.38, 0.85), V(-0.42, 0.05, 0.80), -0.03, 0.8)
      arm[1].reach(0.5 * brace, V(0.80, -0.60, 0.15), V(0.62, -0.62, 0.40), 0, 0.5)
      travel.y += 0.28 * held
      spin += 0.30 * sin((b.age - 86) * 0.05) * held
      bell += 0.004 * sin(b.age * 1.35) * pressure
      lamps(brace, 0.8)
      lamps(pressure, 0.55)

      // Struck. The trunk jolts on its waist, the mass follows late, the
      // arms later still. It rocks once on its heels and it rings.
      let keep: Float = b.knockout ? 1 - smooth(t, 9, 18) : 1
      let shock = pulse(t, 0, 2, 3, 12), rock = above ? 0 : pulse(t, 1, 8, 10, 21), nod = pulse(t, 18, 24, 25, 36)
      let slide = pulse(t, 0, 8, 19, 36), squash = above ? pulse(t, 0, 3, 7, 22) : 0
      travel.z -= 0.24 * slide * (b.knockout ? 0.7 : 1)
      hips.x += (-0.17 * rock + 0.07 * nod + 0.05 * squash) * keep
      chest.y += (-0.34 * shock + 0.10 * nod) * keep
      chest.x += (-0.10 * shock - 0.05 * rock + 0.09 * nod + 0.10 * squash) * keep
      shift.y -= (0.05 * nod + 0.28 * squash) * keep
      foot[0] += V(0, 0.05 * arc(t, 3, 14), 0.10 * pulse(t, 0, 6, 12, 26)) * keep
      foot[1] += V(0, 0.045 * arc(t, 14, 27), 0.07 * pulse(t, 0, 7, 14, 28)) * keep
      toe[0] -= 0.17 * rock * keep
      toe[1] -= 0.12 * rock * keep
      let trail = pulse(t, 1, 6, 9, 20)
      for i in 0..<2 {
        arm[i].reach(trail * keep, V(0.66, -0.36, 0.86), V(0.40, -0.10, 0.92), 0.17, -0.2)
      }
      dangle(0, -0.36 * swing(t - 17, 46, 0.27) * keep)
      bell += 0.028 * ringing(t, 58) * w
      for i in 0..<7 {
        let k = Float((i * 5 + 2) % 7)
        lamp[i] -= 0.9 * pulse(t, 0, 2, 4 + k, 8 + 2 * k) * keep
        lamp[i] += 0.35 * pulse(t, 8 + 2 * k, 11 + 2 * k, 12 + 2 * k, 22 + 2 * k) * keep
      }
      stones(shock * keep, 0.2)

      if b.knockout {
        // The lamps go. The legs give and it sits, too hard; then the great
        // round weight tips off its seat, rolls on the shell and lies still.
        let fall = smooth(t, 8, 17), slump = smooth(t, 14, 30)
        let drop = min(1, max(0, (t - 9) / 9))
        shift.y -= 0.40 * drop * drop - 0.03 * arc(t, 18, 25)
        chest.x += 0.12 * fall * (1 - slump)
        spin += 0.38 * slump
        bell += 0.024 * ringing(t - 18, 40) + 0.02 * ringing(t - 41, 40)
        for i in 0..<2 {
          arm[i].reach(fall, V(0.52, -0.62, 0.55), V(0.46, -0.50, 0.66), 0.05, 0.1)
        }
        // The far arm folds ahead of the shell as it comes down on that side.
        arm[1].reach(slump, V(0.30, -0.42, 0.95), V(0.15, 0.10, 0.95), 0.05, 0.4)
        arm[0].reach(smooth(t, 26, 42), V(0.20, -0.80, 0.62), V(-0.10, -0.86, 0.56), 0.12, 0.15)
        let u = min(1, max(0, (t - 20) / 21))
        topple = 1.02 * u * u * (0.4 + 0.6 * u) + 0.10 * swing(t - 41, 34, 0.26)
        for i in 0..<7 {
          let k = Float((i * 3 + 4) % 7)
          let last = k == 6 ? 0.55 * pulse(t, 42, 44, 45, 50) : 0
          lamp[i] = max(0, lamp[i] * (1 - smooth(t, 3 + 3.6 * k, 6 + 3.6 * k)) + last)
        }
        for i in 0..<2 {
          for k in 0..<3 { arm[i].stones[k] *= 1 - smooth(t, 12 + 7 * Float(k), 16 + 7 * Float(k)) }
        }
      }
    }

    // Beats its own chest like a gong, twice, and lets it sound.
    mutating func gong(_ t: Float, _ w: Float) {
      let ready = pulse(t, 0, 12, 40, 58) * w
      let first = pulse(t, 14, 19, 20, 27) * w, second = pulse(t, 29, 34, 35, 44) * w
      shift.y -= 0.05 * ready
      chest.x += -0.07 * ready + 0.05 * (first + second)
      chest.y += 0.16 * ready
      arm[0].reach(ready, V(0.92, -0.20, 0.42), V(0.50, 0.16, 0.86), 0.02, 1.1)
      arm[0].reach(max(first, second), V(0.70, -0.34, 0.72), V(-0.70, 0.16, 0.56), -0.02, 1.1)
      arm[1].reach(ready, V(0.92, -0.48, -0.12), V(0.76, -0.62, 0.22), 0.05, 0.9)
      for at: Float in [19, 34] {
        bell += 0.026 * ringing(t - at, 42) * w
        lamps(pulse(t, at, at + 2, at + 5, at + 22) * w, 1.45)
        stones(pulse(t, at, at + 2, at + 5, at + 22) * w, 1.45)
      }
    }

    // One full turn on the waist, arms drawn out by their own weight, and a
    // dead stop facing front.
    mutating func carousel(_ t: Float, _ w: Float) {
      let wind = pulse(t, 0, 9, 12, 20) * w
      let u = min(1, max(0, (t - 12) / 34)), v = u * u * (3 - 2 * u)
      let speed = 4 * u * (1 - u) * w
      let stop = pulse(t, 44, 47, 49, 62) * w, high = pulse(t, 46, 53, 62, 76) * w
      spin += -0.34 * wind + 2 * .pi * v * (w > 0 ? 1 : 0) + 0.10 * swing(t - 46, 22, 0.42)
      shift.y -= 0.09 * wind + 0.07 * stop
      for i in 0..<2 {
        arm[i].reach(max(wind, 0.0), V(0.86, -0.50, 0.20), V(0.60, -0.55, 0.52), -0.05, 0.8)
        arm[i].reach(min(1, 1.5 * speed), V(1, -0.30 + 0.34 * speed, -0.10), V(1, -0.20 + 0.36 * speed, -0.16), 0.34 * speed, 0.3)
        arm[i].reach(high, V(0.84, 0.50, 0.14), V(0.42, 0.90, 0.20), 0.06, 1.1)
      }
      chest.x -= 0.09 * high
      bell += 0.022 * ringing(t - 46, 34) * w
      lamps(high, 1.3)
      stones(high, 1.4)
      wheel(t - 12, 5, w, 0.6)
    }

    // Lands shut: arms round the window, legs in, no light. A bell dropped
    // on turf. Then the lamps come on and it stands up out of itself.
    mutating func arrive(_ t: Float, _ land: Float) {
      let shut = 1 - smooth(t, land + 14, land + 34)
      let dent = pulse(t, land - 1, land + 2, land + 4, land + 16)
      shift.y -= 0.37 * (1 - smooth(t, land + 12, land + 30)) - 0.05 * pulse(t, land + 26, land + 31, land + 33, land + 44)
      hips.x += 0.05 * dent
      for i in 0..<2 {
        arm[i].reach(shut, V(0.52, -0.42, 0.85), V(-0.60, i == 0 ? 0.10 : -0.12, 0.62), -0.04, 0.6)
        arm[i].reach(pulse(t, land + 16, land + 27, land + 30, land + 44), V(0.96, -0.42, 0.18), V(0.80, -0.46, 0.44), 0.14, -0.25)
      }
      dangle(0, 0.25 * swing(t - land - 40, 30, 0.3))
      bell += 0.026 * ringing(t - land, 46)
      for i in 0..<7 {
        let on = land + 5 + 3.4 * Float(i)
        lamp[i] *= smooth(t, on, on + 3)
        lamp[i] += 0.5 * pulse(t, on, on + 3, on + 5, on + 15)
      }
      for i in 0..<2 {
        for k in 0..<3 {
          let on = land + 22 + 4 * Float(k)
          arm[i].stones[k] *= smooth(t, on, on + 3)
          arm[i].stones[k] += 0.45 * pulse(t, on, on + 3, on + 5, on + 14)
        }
      }
    }
  }

  // What can touch the turf when it goes over. Centre and radius, bind space.
  private static let bulk: [(V, Float)] = [
    (V(13, 1199, -169) / 768, 0.682), (V(517, 1190, -149) / 768, 0.310), (V(-505, 1190, -167) / 768, 0.310),
  ]

  private static func glow(_ pin: V, _ face: V, _ level: Float) -> M {
    // A dead lamp shrinks back into its seat. A bright one stands proud.
    let g = min(1.5, max(0, level))
    let size = g < 1 ? 0.52 + 0.48 * g : 1 + 0.40 * (g - 1)
    var bead = M(diagonal: SIMD4(size, size, size, 1))
    bead.columns.3 = SIMD4(pin * (1 - size) - face * (0.018 * max(0, 1 - g)), 1)
    return bead
  }

  private static func solve(_ j: [RescueJoint], _ p: Frame, _ near: Float, _ space: M) -> [M] {
    let mirror = V(near, 1, 1), flip = V(1, near, near)
    let root = j[0].pivot
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let body = turn(p.hips * flip)
    let center = root + (p.shift + p.travel) * mirror
    m[0] = place(root, center, body * Q(angle: near * p.spin, axis: V(0, 1, 0)))

    // The bell mode: wide one way while it is narrow the other.
    let e = p.bell, g = 1 + p.swell, heart = V(13, 1190, -165) / 768
    var skin = M(diagonal: SIMD4(g + e, g - 0.35 * e, g - e, 1))
    skin.columns.3 = SIMD4(heart - V(g + e, g - 0.35 * e, g - e) * heart, 1)
    let waist = j[1].pivot
    m[1] = m[0] * place(waist, waist, turn(p.chest * flip)) * skin

    // The pack counts round from the low lamp on its right hand.
    let ring = near > 0 ? [0, 2, 1, 6, 5, 4, 3] : [0, 1, 2, 3, 4, 5, 6]
    for i in 0..<7 {
      let k = 2 + ring[i], pin = j[k].pivot
      m[k] = m[1] * glow(pin, simd_normalize(V(pin.x * 1.6, 0.05, 0.6)), p.lamp[i])
    }

    for i in 0..<2 {
      let s = i == 0 ? near : -near
      let k = s > 0 ? 9 : 23
      let side = V(s, 1, 1)

      // Drums stand flat wherever they were put. The ball above slides in
      // its seat to meet them and the drum runs up inside the hips.
      let socket = center + body.act(j[k].pivot - root)
      let rest = V(j[k + 1].pivot.x, 0, j[k + 1].pivot.z)
      let sole = s > 0 ? V.zero : V(0, 12.0 / 768, 0)
      var mark = rest + (p.travel * mirror) + p.foot[i] * side
      mark.y = max(0, mark.y)
      let hang = V(socket.x + rest.x - j[k].pivot.x, socket.y - j[k].pivot.y, socket.z + rest.z - j[k].pivot.z)
      var gap = V(mark.x - hang.x, 0, mark.z - hang.z)
      let far = simd_length(gap)
      if far > 0.30 { gap *= 0.30 / far; mark.x = hang.x + gap.x; mark.z = hang.z + gap.z }
      if hang.y - mark.y > 0.13 { mark.y = hang.y - 0.13 }
      let pitch = Q(angle: p.toe[i], axis: V(1, 0, 0))
      // Rock on the rim rather than through the turf.
      let rim = 0.225 * abs(sin(p.toe[i]))
      // Deep in a squat the drum runs out of room under the collar and packs down.
      let up = mark.y - hang.y, tight = max(0, up - 0.09)
      let pack = M(diagonal: SIMD4(1, max(0.35, 1 - tight / 0.40), 1, 1))
      m[k + 1] = place(.zero, mark + V(0, mark.y > 0.02 ? 0 : rim, 0), pitch) * pack * place(rest + sole, .zero, Q(angle: 0, axis: V(0, 1, 0)))
      m[k] = place(j[k].pivot, socket + 0.55 * gap + V(0, 0.4 * min(up, 0.09), 0), body)
    }

    var ground = matrix_identity_float4x4
    if p.topple != 0 {
      // Goes over sideways, away from the camera, rolling on its curves.
      let roll = Q(angle: near * p.topple, axis: V(0, 0, 1)) * Q(angle: 0.30 * p.topple, axis: V(1, 0, 0))
      let seat = V(center.x, 0, center.z)
      let lean = place(seat, seat, roll)
      var low: Float = .greatestFiniteMagnitude
      for (c, r) in bulk { low = min(low, point(lean * m[1], c).y - r) }
      for a in stride(from: Float(0), to: 6.28, by: 0.52) {
        low = min(low, point(lean * m[0], root + V(0.57 * cos(a), -0.073, 0.44 * sin(a))).y)
      }
      for k in [10, 24] {
        for a in stride(from: Float(0), to: 6.28, by: 0.78) {
          let c = j[k].pivot
          low = min(low, point(lean * m[k], V(c.x + 0.23 * cos(a), k == 10 ? 0 : 0.016, c.z + 0.23 * sin(a))).y)
        }
      }
      var drop = matrix_identity_float4x4
      let slip = V(-near * 0.34 * p.topple, -low, 0)
      drop.columns.3 = SIMD4(slip, 1)
      ground = drop * lean
    }
    for i in 0..<2 {
      let s = i == 0 ? near : -near
      let k = s > 0 ? 9 : 23
      let side = V(s, 1, 1)
      let a = p.arm[i], ball = j[k + 2].pivot, elbow = j[k + 4].pivot
      let palm = (j[k + 5].pivot + j[k + 9].pivot) * 0.5
      let hung = simd_normalize(elbow - ball), low = simd_normalize(palm - elbow)
      func aimed(_ rest: V, _ to: V) -> V {
        let d = rest * (1 - a.free) + to * side
        return simd_length(d) < 0.02 ? rest : simd_normalize(d)
      }
      var up = aimed(hung, a.upper), down = aimed(low, a.lower)
      // Hands rest on the turf, never in it. Find the least lift that clears.
      let chest = ground * m[1], sky = simd_normalize(V(chest.columns.0.y, chest.columns.1.y, chest.columns.2.y))
      let clear = simd_normalize(sky + V(0.7 * s, 0, 0.35)), up0 = up, down0 = down
      func raise(_ t: Float) -> Float {
        up = simd_normalize(up0 * (1 - 0.6 * t) + clear * 0.6 * t)
        down = simd_normalize(down0 * (1 - t) + clear * t)
        let bent = ball + up * (simd_length(elbow - ball) + a.draw), q = Q(from: low, to: down)
        var least = point(chest, bent).y - 0.06
        for f in 0..<3 {
          let tip = j[k + 6 + 2 * f].pivot
          let end = tip + 1.15 * (tip - j[k + 5 + 2 * f].pivot)
          least = min(least, point(chest, bent + q.act(end - elbow)).y - 0.08,
            point(chest, bent + q.act(j[k + 11 + f].pivot - elbow)).y - 0.075)
        }
        return least
      }
      if raise(0) < 0 {
        var lo: Float = 0, hi: Float = 1
        for _ in 0..<12 {
          let t = (lo + hi) / 2
          if raise(t) < 0 { lo = t } else { hi = t }
        }
        _ = raise(hi)
      }
      let lift = Q(from: hung, to: up), bend = Q(from: low, to: down)
      let half = simd_slerp(Q(angle: 0, axis: V(0, 1, 0)), lift, 0.35)
      m[k + 2] = m[1] * place(ball, ball, half)
      m[k + 3] = m[1] * place(ball, ball + up * (0.25 * a.draw), lift)
      let bent = ball + lift.act(elbow - ball) + up * a.draw
      m[k + 4] = m[1] * place(elbow, bent, bend)
      let across = simd_normalize(V(0, 0.7, 0.7))
      for f in 0..<3 {
        let base = j[k + 5 + 2 * f].pivot, tip = j[k + 6 + 2 * f].pivot
        let curl = min(1.25, max(-0.38, a.grip + a.each[f]))
        m[k + 5 + 2 * f] = m[k + 4] * place(base, base, Q(angle: -s * 0.75 * curl, axis: across))
        m[k + 6 + 2 * f] = m[k + 5 + 2 * f] * place(tip, tip, Q(angle: -s * 0.95 * curl, axis: across))
        let pin = j[k + 11 + f].pivot
        m[k + 11 + f] = m[k + 4] * glow(pin, simd_normalize(V(s, 0.15, 0.1)), a.stones[f])
      }
    }
    let world = space * ground
    for i in m.indices { m[i] = world * m[i] }
    return m
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 403, joints.count == 37, joints[1].name == "Chest", joints[2].name == "Lamp",
      joints[9].name == "LHip", joints[13].name == "LFore", joints[23].name == "RHip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 64, 80)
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
    var p = Frame()
    p.idle(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        p.receive(b, weight)
      } else {
        // Its own moves share performances, so ask for the cartridge number.
        switch (b.scriptMove, b.move) {
        case (153, _), (120, _): p.burst(b, weight)
        case (199, _): p.sight(b, weight)
        case (334, _): p.shelter(b, weight)
        case (276, _), (_, .strength), (_, .doubleEdge), (_, .outrage), (_, .vitalThrow), (_, .rockSmash),
             (_, .brickBreak), (_, .bodySlam):
          p.strike(b, weight, .press)
        case (246, _), (_, .rockTomb), (_, .rockThrow), (_, .rockSlide): p.quake(b, weight, leap: false)
        case (_, .earthquake), (_, .magnitude), (_, .stomp): p.quake(b, weight, leap: true)
        case (232, _), (_, .scratch), (_, .cut), (_, .falseSwipe), (_, .furyCutter), (_, .dragonClaw), (_, .leafBlade):
          p.strike(b, weight, .claw)
        case (_, .steelWing), (_, .rapidSpin), (_, .knockOff), (_, .rollout), (_, .karateChop), (_, .counter), (_, .flail):
          p.strike(b, weight, .lathe)
        case (_, .tackle), (_, .headbutt), (_, .quickAttack), (_, .facade), (_, .spark):
          p.strike(b, weight, .ram)
        case (_, .amnesia), (_, .rest), (_, .calmMind), (_, .meditate): p.trance(b, weight)
        case (_, .curse), (_, .leer), (_, .growl), (_, .roar), (_, .taunt), (_, .hypnosis), (_, .confuseRay), (_, .block):
          p.loom(b, weight)
        case (_, .hail), (_, .rainDance), (_, .sunnyDay), (_, .sandstorm), (_, .swordsDance), (_, .focusEnergy),
             (_, .cosmicPower), (_, .bulkUp), (_, .dragonDance), (_, .howl), (_, .sheerCold):
          p.call(b, weight)
        default:
          if route { break }
          if b.targetsSelf { p.shelter(b, weight) }
          else if b.status { p.call(b, weight) }
          else if b.ranged {
            let wide = b.move == .blizzard || b.move == .surf || b.move == .muddyWater || b.scriptMove == 196
            p.cannon(b, weight, wide: wide)
          } else { p.strike(b, weight, .piston) }
        }
        if b.knockout && cheer == 0 && !route { p.gong(b.impact - 34, 1 - smooth(b.impact, 80, 89)) }
      }
    } else if event.inBattle && cheer == 0 {
      let t = own ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 78 { p.arrive(t, own ? 27 : 25) }
    }
    if cheer > 0 {
      p.carousel(cheer, 1)
    } else if !own, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 76, 96) } ?? 1
      p.chest.x -= 0.05 * proud
      for i in 0..<2 { p.arm[i].reach(0.8 * proud, V(0.90, -0.46, -0.06), V(0.66, -0.66, 0.30), 0, 0.9) }
    }

    // Field applies the shared pitch, lift, travel and yaw after skinning.
    // Solve in level battle space instead so a planted drum stays planted.
    if route {
      let level = Q(angle: -0.6 * stage.tilt, axis: V(1, 0, 0))
      return solve(joints, p, -side, M(level))
    }
    let yaw: Float = own ? 2.215 : -0.927
    let dx = simd_dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let dz = simd_dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    var shift = -V(dx, stage.lift, dz)
    if let b = beat, b.knockout && b.side != side {
      // Hand the body back while the shared recall draws it away.
      shift.y *= 1 - smooth(b.impact, 48, 58)
      shift.x *= 1 - smooth(b.impact, 48, 62)
      shift.z *= 1 - smooth(b.impact, 48, 62)
    }
    let undo = turn(V(-stage.tilt, 0, 0)) * turn(V(0, -stage.yaw, 0))
    var space = M(undo)
    space.columns.3 = SIMD4(undo.act(shift), 1)
    return solve(joints, p, -side, space)
  }
}
