import simd

// National 377, BPEE 401, packed by skin377.mjs. Fifteen loose stones and
// something unseen that holds them in order. No stone ever bends. Arms are a
// clay boulder, three beads and a fist hanging in line, so they telescope,
// clack shut and lag. It walks on its knuckles, and when it faints the hold
// lets go and it is only rocks again.
enum RegirockRig {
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
  // Stone on stone: arrives at full speed, hops once, lies still.
  private static func clack(_ t: Float, _ at: Float) -> Float {
    let u = min(1, max(0, (t - at) / 6))
    return u * u - 0.22 * arc(t, at + 6, at + 13)
  }
  private static func turn(_ x: Float, _ y: Float, _ z: Float) -> Q {
    Q(angle: y, axis: V(0, 1, 0)) * Q(angle: x, axis: V(1, 0, 0)) * Q(angle: z, axis: V(0, 0, 1))
  }
  private static func place(_ pivot: V, _ at: V, _ q: Q) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(at - q.act(pivot), 1)
    return m
  }

  // Swing lifts the arm forward and up, open tips it away from the head,
  // cross turns it in over the chest. Bend is spread along the beads.
  private struct Arm {
    var swing: Float = 0
    var open: Float = 0
    var cross: Float = 0
    var bend: Float = 0
    var stretch: Float = 0
    var twist: Float = 0
    var plant: Float = 0
    var spot = V(0.80, 0, 0.42)          // outward, up, forward on the turf
    var gap = SIMD4<Float>.zero          // bead A, B, C and fist, down the arm
    mutating func aim(_ w: Float, _ s: Float, _ b: Float, open o: Float = 0, cross c: Float = 0,
                      reach r: Float = 0, twist t: Float = 0) {
      let w = min(1, max(0, w))
      swing += (s - swing) * w
      bend += (b - bend) * w
      open += (o - open) * w
      cross += (c - cross) * w
      stretch += (r - stretch) * w
      twist += (t - twist) * w
      plant *= 1 - w
    }
    mutating func ground(_ w: Float, _ at: V) {
      let w = min(1, max(0, w))
      if w > 0 { spot = plant > 0.02 ? spot + (at - spot) * w : at }
      plant += (1 - plant) * w
    }
  }

  private struct Body {
    var shift = V.zero, angles = V.zero, travel = V.zero
    var arm = [Arm(), Arm()]             // the first is the one near the camera
    var foot = [V.zero, V.zero]
    var toe: [Float] = [0, 0]
    var crumble: Float = -1

    // The force slackens and snaps tight: a shock runs from shoulder to fist.
    mutating func rattle(_ i: Int, _ t: Float, _ size: Float) {
      for k in 0..<4 {
        let lag = Float(k) * 2.5
        arm[i].gap[k] += size * (pulse(t, lag, lag + 3, lag + 4, lag + 9) - 0.35 * pulse(t, lag + 8, lag + 11, lag + 12, lag + 17))
      }
    }

    // Long rests between heavy, finished actions.
    mutating func idle(_ now: Int, _ w: Float) {
      guard w > 0 else { return }
      let t = Float(now % 760)

      // The whole trunk swings round to look. Hanging fists follow late.
      let look = pulse(t, 24, 58, 104, 140), back = pulse(t, 128, 160, 182, 212)
      let late = pulse(t, 34, 72, 110, 152), lateBack = pulse(t, 140, 174, 188, 224)
      angles.y += w * (0.23 * look - 0.15 * back)
      angles.x += w * 0.035 * pulse(t, 56, 61, 64, 80)
      angles.z += w * (0.030 * late - 0.02 * lateBack)
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].swing += w * s * (0.20 * (look - late) * 1.6 + 0.10 * late - 0.09 * lateBack)
        arm[i].bend += w * 0.10 * abs(look - late)
      }

      // Bead by bead the near arm is drawn up short, then all of it drops.
      let drop = smooth(t, 296, 301)
      for k in 0..<4 {
        let lift = clack(t, 244 + 11 * Float(k)) * (1 - drop)
        arm[0].gap[k] -= w * (0.026 + 0.022 * Float(k)) * lift
        shift.y -= w * 0.005 * pulse(t, 250 + 11 * Float(k), 252 + 11 * Float(k), 253 + 11 * Float(k), 260 + 11 * Float(k))
      }
      rattle(0, t - 298, 0.030 * w)
      shift.y -= 0.020 * w * pulse(t, 299, 303, 305, 322)
      angles.z += 0.024 * w * pulse(t, 299, 304, 306, 326)

      // Weight goes over one haunch, the other foot steps out and stamps.
      let lean = pulse(t, 356, 390, 408, 430), home = pulse(t, 448, 470, 484, 506)
      let out = smooth(t, 394, 412) * (1 - smooth(t, 466, 484))
      shift.x += w * (0.10 * lean - 0.08 * home)
      angles.z += w * (0.065 * lean - 0.05 * home)
      foot[1] += w * V(0.09 * out, 0.15 * arc(t, 390, 414) + 0.09 * arc(t, 464, 486), 0.13 * out)
      toe[1] -= w * 0.22 * arc(t, 390, 412)
      let stamp = pulse(t, 412, 415, 417, 434) + 0.6 * pulse(t, 484, 487, 489, 505)
      shift.y -= w * 0.036 * stamp
      angles.x += w * 0.028 * stamp
      for i in 0..<2 { rattle(i, t - 413 - 2 * Float(i), 0.022 * w) }

      // Hauls a fist up in front of the eyes, rolls it over, considers it,
      // then plants the knuckles and leans there.
      let raise = pulse(t, 540, 578, 634, 650) * w
      let inspect = pulse(t, 582, 600, 608, 622)
      arm[0].aim(raise, 0.82, 1.35, open: 0.06, cross: 0.30, reach: -0.10, twist: 1.1 * inspect)
      angles.y -= 0.11 * raise
      angles.x += 0.05 * raise
      let set = pulse(t, 640, 651, 704, 730) * w
      arm[0].ground(set, V(0.86, 0, 0.56))
      let thud = pulse(t, 650, 653, 655, 676) * w
      shift += V(0.03 * set, -0.030 * set - 0.026 * thud, 0.05 * set)
      angles.x += 0.055 * set + 0.03 * thud
      angles.z -= 0.035 * set
      rattle(1, t - 652, 0.034 * w)
    }

    // Knuckle walk. Both fists reach out and take the ground, the trunk is
    // hauled up between them, then one foot after the other catches up.
    mutating func haul(_ t: Float, _ a: Float, _ far: Float, _ w: Float) {
      let set = smooth(t, a, a + 17), go = smooth(t, a + 15, a + 42), free = smooth(t, a + 40, a + 50)
      travel.z += far * go * w
      shift.y += (0.045 * arc(t, a + 15, a + 42) - 0.05 * pulse(t, a + 6, a + 16, a + 18, a + 28)) * w
      angles.x += (0.15 * pulse(t, a, a + 15, a + 24, a + 44) - 0.05 * arc(t, a + 30, a + 48)) * w
      let near = far * smooth(t, a + 18, a + 32), other = far * smooth(t, a + 29, a + 43)
      foot[0] += V(0, 0.11 * arc(t, a + 18, a + 32), near - far * go) * w
      foot[1] += V(0, 0.11 * arc(t, a + 29, a + 43), other - far * go) * w
      toe[0] -= 0.25 * arc(t, a + 18, a + 32) * w
      toe[1] -= 0.25 * arc(t, a + 29, a + 43) * w
      for i in 0..<2 {
        arm[i].aim(0.6 * arc(t, a - 10, a + 12) * w, 0.75, 0.25, open: 0.12)
        arm[i].ground(set * (1 - free) * w, V(0.80, 0, 0.60 + 0.06 * Float(i)))
      }
      let thud = pulse(t, a + 15, a + 17, a + 18, a + 27) + 0.8 * pulse(t, a + 42, a + 44, a + 45, a + 56)
      shift.y -= 0.03 * thud * w
      for i in 0..<2 { rattle(i, t - a - 43, 0.024 * w) }
    }

    // Everything that connects. It hauls itself in, loads one enormous limb
    // and holds it there, beads grinding, until the cartridge commits.
    enum Blow { case piston, hammer, sweep, both, ram }
    mutating func strike(_ b: BattleBeat, _ w: Float, _ blow: Blow) {
      let t = b.performanceAge * (b.move == .quickAttack ? 1.35 : 1)
      let h = b.impact - min(8, RegirockRig.late(b))
      let miss = b.missed ? pulse(b.age, 76, 95, 102, 134) : 0
      let hit = b.missed ? miss : b.contact == nil ? 0 : smooth(h, 0, blow == .hammer || blow == .both ? 7 : 5)
      let wait = w * (1 - hit)
      let press = hit * (b.missed ? 1 : 1 - smooth(h, 11, 29))
      let jar = b.missed ? 0 : pulse(h, 3, 5, 7, 17)
      let recoil = b.missed ? 0 : arc(h, 12, 32), land = b.missed ? 0 : pulse(h, 28, 32, 33, 38)
      let gather = pulse(t, 3, 24, 30, 46) * wait
      let cock = smooth(t, 78, 104) * wait
      let strain = smooth(t, 128, 180) * wait
      let grind = sin(t * 0.9) * 0.010 * strain

      haul(t, 34, 0.46, wait)
      shift.y -= 0.07 * gather + 0.045 * cock + 0.03 * strain
      shift.z -= 0.06 * gather + 0.09 * cock + 0.04 * strain
      angles.x += 0.10 * gather
      let close: Float = blow == .hammer || blow == .both ? 0.62 : blow == .ram ? 0.88 : 0.76
      travel += V(0.20 * miss, 0.10 * recoil, close * press)
      foot[0] += V(0.03, 0.02 * recoil, 0.12) * press
      foot[1] += V(0.03, 0.05 * press * (1 - jar), -0.24) * press
      toe[1] += 0.30 * press
      // Thrown, not dragged: both feet leave the turf for the lunge.
      let lunge = 4 * hit * (1 - hit) * w
      for i in 0..<2 { foot[i].y += 0.05 * recoil * (i == 0 ? 1 : 0.4) + (i == 0 ? 0.15 : 0.11) * lunge }
      shift.y -= 0.07 * jar + 0.085 * land
      angles.x += 0.07 * land - 0.11 * recoil

      switch blow {
      case .piston:
        // Beads packed solid behind the ribs, then the whole string fires.
        let fire = smooth(h, 1, 5) * (1 - smooth(h, 10, 24))
        angles.y += 0.44 * cock - 0.46 * press + 0.12 * recoil
        angles.x += -0.04 * cock + 0.16 * press
        arm[0].aim(cock, -0.62 - 0.10 * strain, 1.75 + grind * 6, open: 0.10, reach: -0.17 - 0.05 * strain)
        arm[0].aim(press, 1.42, 0.10, cross: 0.24, reach: 0.10 + 0.34 * (b.missed ? press : fire), twist: 1.5 * press)
        arm[1].aim(0.9 * cock, 1.05, 0.70, open: 0.05, cross: 0.20)
        arm[1].aim(press, -0.55, 0.95, open: 0.20, reach: -0.08)
      case .hammer:
        angles.y += 0.26 * cock - 0.30 * press + 0.10 * recoil
        angles.x += -0.16 * cock - 0.05 * strain + 0.34 * press
        shift.y += 0.05 * cock
        arm[0].aim(cock, 1.85 + 0.08 * strain, 1.05 + grind * 5, open: 0.16, cross: 0.06, reach: 0.05)
        arm[0].aim(press, 1.22 - 0.34 * smooth(h, 4, 11), 0.05, cross: 0.22, reach: 0.17)
        arm[1].aim(0.7 * cock, 0.70, 0.55, open: 0.16)
        arm[1].aim(0.9 * press, -0.70, 0.35, open: 0.22)
      case .sweep:
        let through = smooth(h, 1, 11)
        angles.y += 0.62 * cock - (0.20 + 0.45 * through) * press + 0.12 * recoil
        angles.x += 0.10 * press
        arm[0].aim(cock, 1.18, 0.55 + grind * 4, open: 0.22, cross: -0.95, reach: 0.04)
        arm[0].aim(press, 1.36, 0.15, open: 0.08, cross: -0.10 + 0.95 * through, reach: 0.20)
        arm[1].aim(0.6 * cock, 0.55, 0.60, open: 0.12, cross: 0.35)
        arm[1].aim(press, -0.45, 0.40, open: 0.30)
      case .both:
        angles.x += -0.22 * cock - 0.05 * strain + 0.46 * press
        shift.y += 0.07 * cock
        for i in 0..<2 {
          arm[i].aim(cock, 1.90 + 0.06 * strain, 0.95 + grind * 5, open: 0.12, cross: 0.12, reach: 0.06)
          arm[i].aim(press, 1.14 - 0.30 * smooth(h, 4, 11), 0.05, cross: 0.42, reach: 0.12)
        }
      case .ram:
        // Fists flung back, the crown goes in first with everything behind it.
        angles.x += -0.12 * cock + 0.52 * press - 0.10 * recoil
        shift.y -= 0.05 * press
        shift.z += 0.12 * press
        angles.y += 0.12 * cock - 0.12 * press
        for i in 0..<2 {
          arm[i].aim(cock, 0.45, 0.75, open: 0.16, reach: -0.10)
          arm[i].aim(press, -0.95, 0.12, open: 0.24, reach: 0.12)
        }
      }
      for i in 0..<2 {
        // The beads are still arriving when the blow has already stopped.
        rattle(i, h - 4, b.missed ? 0 : 0.045 * w)
        rattle(i, h - 31, b.missed ? 0 : 0.035 * w)
        arm[i].aim(0.6 * recoil, 0.35, 0.30, open: 0.14)
      }
      if b.missed {
        // The limb carries on and takes the rest of the rock with it.
        angles.y -= 0.34 * miss
        angles.z -= 0.13 * miss
        angles.x += 0.10 * miss
        foot[1] += V(0, 0.10, 0.16) * miss
        arm[1].ground(0.9 * pulse(b.age, 86, 98, 112, 130) * w, V(0.76, 0, 1.30))
      }
    }

    // Fists take the ground like outriggers. The beam comes out of the face
    // and shoves the trunk back while the knuckles stay where they are.
    mutating func beam(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.contact == nil ? 0 : b.impact
      let draw = pulse(t, 4, 30, 38, 58) * w * (1 - smooth(h, 0, 5))
      let hold = smooth(t, 14, 34) * (1 - smooth(h, 25, 36)) * w
      let pour = smooth(t, 46, 66) * w * (1 - smooth(h, 13, 25))
      let burst = pulse(h, 0, 4, 11, 24) * w, spent = pulse(h, 18, 26, 28, 37) * w
      let hum = sin((t + h) * 1.21) * (0.35 * pour + 0.9 * burst)
      foot[0] += V(0.07, 0.05 * arc(t, 5, 18), 0.02) * smooth(t, 5, 18) * hold
      foot[1] += V(0.07, 0.05 * arc(t, 14, 28), -0.12) * smooth(t, 14, 28) * hold
      shift += V(0, -0.05 * draw - 0.075 * pour - 0.03 * burst, 0.02 * draw + 0.10 * pour - 0.17 * burst)
      angles.x += -0.10 * draw + 0.17 * pour - 0.07 * burst + 0.13 * spent + 0.005 * hum
      for i in 0..<2 {
        let s = Float(i)
        arm[i].aim(0.8 * arc(t, 8 + 4 * s, 34 + 4 * s) * w, 0.80, 0.30, open: 0.14)
        arm[i].ground(smooth(t, 18 + 4 * s, 32 + 4 * s) * hold, V(0.90, 0, 0.62 - 0.10 * s))
        rattle(i, t - 34 - 4 * s, 0.030 * w)
        arm[i].gap += SIMD4(1, 0.5, 0.8, 0) * (0.006 * hum)
      }
    }

    // Rears up with both fists overhead and puts them through the floor.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.contact == nil ? 0 : b.impact
      let slam = b.contact == nil ? 0 : smooth(h, 0, 6)
      let wait = w * (1 - slam)
      let crouch = pulse(t, 2, 18, 24, 40) * wait, up = smooth(t, 24, 60) * wait
      let strain = smooth(t, 74, 150) * wait
      let seat = slam * (1 - smooth(h, 20, 36)) * w, dent = pulse(h, 4, 7, 9, 20) * w
      shift.y += -0.12 * crouch + 0.05 * up - 0.13 * seat - 0.05 * dent
      shift.z += -0.07 * up + 0.10 * seat
      angles.x += 0.16 * crouch - 0.24 * up - 0.04 * strain + 0.36 * seat + 0.05 * dent
      foot[1] += V(0.02, 0.18 * smooth(t, 30, 58) * wait, 0.06 * up)
      shift.x += 0.08 * up
      angles.z += 0.07 * up
      toe[1] -= 0.25 * up
      for i in 0..<2 {
        let s = Float(i)
        arm[i].aim(crouch, 0.35, 0.40, open: 0.14)
        arm[i].aim(up, 1.95 + 0.07 * strain, 0.95 + 0.012 * sin(t * 0.9) * strain, open: 0.16, cross: 0.05, reach: 0.08)
        arm[i].aim(seat, 0.85, 0.05, open: 0.06, reach: 0.05)
        arm[i].ground(smooth(h, 2, 6) * seat, V(0.66, 0, 0.92 - 0.05 * s))
        rattle(i, h - 6 - s, 0.050 * w)
        foot[i] += V(0.05, 0, -0.04) * seat
      }
    }

    // Digs both fists under a rock, hoists it over the head and pitches it.
    mutating func hurl(_ b: BattleBeat, _ w: Float) {
      let t = b.move == .rockSlide || b.scriptMove == 246 ? b.age : b.performanceAge
      let at: Float = b.move == .rockTomb ? 126 : b.move == .rockThrow ? 92 : 84
      let dig = pulse(t, 6, 22, 32, 44) * w, heave = smooth(t, 34, 58) * (1 - smooth(t, at, at + 7)) * w
      let toss = pulse(t, at, at + 7, at + 16, at + 44) * w
      let settle = pulse(t, at + 8, at + 14, at + 20, at + 40) * w
      shift.y -= 0.12 * dig - 0.03 * heave + 0.06 * settle
      shift.z += 0.09 * dig - 0.08 * heave + 0.16 * toss
      angles.x += 0.32 * dig - 0.20 * heave + 0.28 * toss
      foot[0] += V(0, 0.10 * arc(t, at - 3, at + 7), 0.20 * smooth(t, at - 3, at + 7) * (1 - smooth(t, at + 34, at + 50))) * w
      foot[0].y += 0.07 * arc(t, at + 34, at + 50) * w
      for i in 0..<2 {
        let s = Float(i)
        arm[i].aim(0.8 * arc(t, 4, 26) * w, 0.95, 0.10, open: 0.08)
        arm[i].ground(smooth(t, 13, 23) * dig, V(0.52, 0, 0.84))
        arm[i].aim(heave, 1.98, 0.85 + 0.03 * sin(t * 0.8) * smooth(t, 60, 80), open: 0.10, cross: 0.22, reach: 0.04)
        arm[i].aim(toss, 1.05, 0.0, open: 0.02, cross: 0.18, reach: 0.16)
        rattle(i, t - at - 8 - s, 0.045 * w)
      }
      // Rides out the shake when the rock comes down over there.
      let shake = pulse(b.contact == nil ? 0 : b.impact, 1, 4, 5, 18) * w
      shift.y -= 0.03 * shake
      angles.x += 0.03 * shake
    }

    // Shuts like a gate: one forearm over the other, boulders to the front.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let shut = pulse(t, 6, 34, end - 40, end - 12) * w
      let lock = pulse(t, 40, 44, 46, 62) * w
      shift.y -= 0.14 * shut + 0.035 * lock
      angles.x += 0.13 * shut + 0.03 * lock
      for i in 0..<2 {
        let s = Float(i), own = pulse(t, 6 + 7 * s, 32 + 7 * s, end - 44 + 7 * s, end - 18 + 7 * s) * w
        foot[i] += V(0.05, 0, 0) * shut
        arm[i].aim(own, 0.92 + 0.38 * s, 0.55, open: 0.04, cross: 0.92, reach: 0.02)
        rattle(i, t - 41, -0.022 * w)
      }
    }

    // Sits down, lets the arms go slack to the turf and stops being alive.
    mutating func trance(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let deep: Float = b.move == .rest ? 1 : 0.55
      let sit = pulse(t, 6, 40, end - 48, end - 14) * w
      let drop = pulse(t, 38, 41, 43, 58) * w, wake = pulse(t, end - 34, end - 27, end - 24, end - 10) * w
      shift.y -= deep * (0.21 * sit + 0.02 * drop)
      angles.x += deep * 0.17 * smooth(t, 44, 78) * sit - 0.10 * wake
      for i in 0..<2 {
        let s = Float(i)
        foot[i] += V(0.10, 0, 0.10) * sit * deep
        arm[i].aim(sit, 0.16, 0.10, open: 0.14, reach: -0.10 * deep)
        arm[i].ground(smooth(t, 30 + 6 * s, 42 + 6 * s) * sit, V(0.86, 0, 0.34 + 0.08 * s))
        // Each bead settles on the one below, with a long wait between.
        for k in 0..<3 {
          arm[i].gap[k] += 0.022 * clack(t, 58 + 13 * Float(2 - k) + 5 * s) * sit
        }
        rattle(i, t - end + 30, 0.040 * w)
      }
    }

    // Stamps, throws the arms wide and calls to whatever is above.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let gather = pulse(t, 4, 26, 34, 50) * w, open = pulse(t, 40, 66, 144, 186) * w
      foot[1].y += 0.16 * arc(t, 24, 44) * w
      toe[1] -= 0.2 * arc(t, 24, 42) * w
      shift.x += 0.07 * arc(t, 20, 46) * w
      let stamp = pulse(t, 43, 46, 47, 60) * w, beat = pulse(t, 104, 107, 108, 122) * w
      shift.y -= 0.08 * gather + 0.05 * stamp + 0.025 * beat - 0.02 * open
      angles.x += 0.14 * gather + 0.05 * stamp - 0.15 * open
      let roll = open * (smooth(t, 72, 104) - smooth(t, 108, 142))
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].aim(gather, 0.70, 0.95, cross: 0.45, reach: -0.08)
        arm[i].aim(open, 1.30 + 0.14 * roll * s, 0.62, open: 0.20, cross: -0.88, reach: 0.08, twist: 0.8 * roll)
        rattle(i, t - 45, 0.035 * w)
        rattle(i, t - 106, 0.028 * w)
      }
      angles.z += 0.05 * roll
    }

    // Knocks its fists together, draws the beads in tight and shows both arms.
    mutating func flex(_ b: BattleBeat, _ w: Float) {
      let t = b.age, end = b.statusDuration
      let meet = pulse(t, 4, 28, 58, 76) * w
      let knock = pulse(t, 30, 34, 35, 42) + pulse(t, 47, 51, 52, 60)
      let show = pulse(t, 64, 92, end - 46, end - 16) * w
      let squeeze = pulse(t, 92, 104, 112, 132) + pulse(t, 130, 142, end - 52, end - 36)
      shift.y -= 0.06 * meet + 0.03 * knock * w + 0.06 * show * squeeze
      angles.x += 0.08 * meet - 0.09 * show + 0.06 * show * squeeze
      for i in 0..<2 {
        arm[i].aim(meet, 1.05, 0.72, cross: 0.60 + 0.16 * knock)
        arm[i].aim(show, 1.12, 1.35 + 0.25 * squeeze, open: 0.16, cross: -0.95, reach: -0.05 - 0.10 * squeeze)
        rattle(i, t - 33, -0.030 * w)
        rattle(i, t - 50, -0.030 * w)
        foot[i] += V(0.06, 0, 0) * show
      }
    }

    mutating func receive(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Too heavy to hop. Drops to a fist and heels right over, gate-wise,
        // and pushes itself upright off the knuckles.
        let tip = pulse(b.age, 46, 76, 92, 128), up = pulse(b.age, 124, 136, 137, 145)
        shift.x -= 0.24 * tip
        shift.y -= 0.09 * tip + 0.03 * up
        angles.z += 0.36 * tip - 0.04 * up
        angles.y += 0.16 * tip
        foot[0] += V(-0.10, 0.10 * arc(b.age, 48, 74) + 0.07 * arc(b.age, 100, 126), 0) * tip
        toe[0] -= 0.15 * tip
        arm[1].ground(pulse(b.age, 52, 70, 100, 126), V(1.18, 0, 0.30))
        arm[0].aim(tip, 0.55, 0.65, open: 0.32)
        rattle(1, b.age - 71, 0.035)
        return
      }
      let late = RegirockRig.late(b)
      let t = b.contact == nil ? -1 : (b.impact - late) * max(1, 33 / (37 - late))
      let wait = (1 - smooth(t, 0, 4)) * w
      let brace = smooth(b.age, 20, b.ranged ? 74 : 118) * wait
      let pressure = min(1, b.pressure) * wait
      let above = b.move == .rockTomb || b.move == .rockSlide || b.move == .vitalThrow
      let held = b.move == .psychic || b.move == .confusion ? pulse(b.age, 81, 123, 215, 260) * wait : 0

      // Sets its weight, far fist to the ground, near forearm across.
      shift.y -= 0.055 * brace + 0.04 * pressure
      shift.z += 0.04 * brace - 0.09 * pressure
      angles.x += 0.10 * brace - 0.08 * pressure
      angles.y += 0.13 * brace
      foot[1] += V(0.03, 0, -0.11) * smooth(b.age, 26, 44) * wait
      foot[1].y += 0.06 * arc(b.age, 26, 44) * wait
      arm[0].aim(0.85 * brace, 1.02, 0.62, cross: 0.72)
      arm[1].ground(brace * (1 - held), V(0.84, 0, 0.44))
      arm[0].gap += SIMD4(0.6, -0.4, 0.5, -0.3) * (0.012 * sin(b.age * 1.1) * pressure)
      // Mind moves do not lift it. They pull it apart.
      for i in 0..<2 {
        arm[i].aim(held, 0.55, 0.45, open: 0.26, reach: 0.42)
        arm[i].twist += 0.9 * held * sin((b.age - 90) * 0.07 + Float(i))
      }
      travel.y += 0.10 * held

      // Struck: the trunk goes, the arms stay behind on nothing, and every
      // bead has to catch up and close with a crack.
      let keep: Float = b.knockout ? 1 - smooth(t, 9, 20) : 1
      let shock = pulse(t, 0, 2.5, 4, 14)
      let rock = above ? 0 : pulse(t, 0, 6, 8, 20), nod = pulse(t, 17, 23, 25, 35)
      let shove = pulse(t, 0, 9, 18, 34), crush = above ? pulse(t, 0, 3, 8, 23) : 0
      travel.z -= 0.30 * shove * (b.knockout ? 0.5 : 1)
      angles.x += (-0.31 * rock + 0.13 * nod + 0.16 * crush) * keep
      angles.y += (-0.24 * shock + 0.06 * nod) * keep
      angles.z += (0.09 * shock - 0.04 * nod) * keep
      shift.y -= (0.21 * crush + 0.06 * nod) * keep
      foot[0] += V(0, 0.12 * arc(t, 3, 17) + 0.05 * arc(t, 20, 31), -0.16 * pulse(t, 3, 16, 20, 31)) * keep
      foot[1] += V(0, 0.09 * arc(t, 11, 24), 0.10 * pulse(t, 0, 6, 11, 24)) * keep
      for i in 0..<2 {
        let far: Float = i == 0 ? 1 : 0.75
        if above {
          // Rocks from overhead: both forearms go up and the load drives them down.
          arm[i].aim(pulse(t, 0, 3, 10, 27) * keep, 1.25 - 0.35 * crush, 0.80, cross: 0.42, reach: -0.12 * crush)
        } else {
          arm[i].aim(far * max(shock, rock) * keep, 0.95, 0.12, open: 0.10, reach: 0.26)
        }
        arm[i].aim(0.6 * nod * keep, -0.32, 0.15, open: 0.10)
        rattle(i, t - 18 - 2 * Float(i), 0.050 * keep)
      }
      if b.knockout { crumble = max(0, t) }
    }

    // Beats its breast twice, near fist then far, and stamps with both arms up.
    mutating func triumph(_ t: Float, _ w: Float) {
      let near = pulse(t, 0, 9, 11, 19) * w, far = pulse(t, 13, 22, 24, 32) * w
      let up = pulse(t, 28, 40, 60, 76) * w, stamp = pulse(t, 48, 51, 52, 63) * w
      arm[0].aim(max(near, 0.7 * far), 0.88 - 0.2 * far, 1.35, cross: 0.55 + 0.35 * pulse(t, 6, 10, 11, 15))
      arm[1].aim(max(far, 0.7 * near), 0.88 - 0.2 * near, 1.35, cross: 0.55 + 0.35 * pulse(t, 19, 23, 24, 28))
      angles.y += 0.12 * (near - far)
      shift.y -= 0.03 * (pulse(t, 9, 11, 12, 18) + pulse(t, 22, 24, 25, 31)) * w + 0.06 * stamp
      for i in 0..<2 {
        arm[i].aim(up, 1.92, 0.70 - 0.25 * stamp, open: 0.18, cross: -0.18, reach: 0.12)
        rattle(i, t - 50, 0.045 * w)
      }
      angles.x += -0.14 * up + 0.13 * stamp
      foot[1].y += 0.17 * arc(t, 34, 50) * w
      toe[1] -= 0.25 * arc(t, 34, 49) * w
      shift.x += 0.08 * arc(t, 32, 52) * w
      angles.z += 0.07 * arc(t, 32, 52) * w
    }

    // Lands as a packed heap. The hold comes on from the shoulders down.
    mutating func emerge(_ t: Float, _ land: Float) {
      let packed = 1 - smooth(t, land + 12, land + 34)
      let dent = pulse(t, land - 1, land + 2, land + 5, land + 22)
      shift.y -= 0.13 * packed + 0.08 * dent
      angles.x += 0.16 * packed + 0.05 * dent - 0.08 * pulse(t, land + 24, land + 34, land + 36, land + 44)
      for i in 0..<2 {
        let s = Float(i)
        arm[i].aim(packed, 0.42, 0.55, cross: 0.30, reach: -0.16)
        for k in 0..<4 {
          let snap = land + 14 + 5 * Float(k) + 3 * s
          arm[i].gap[k] -= 0.022 * Float(k + 1) * (1 - clack(t, snap))
        }
        rattle(i, t - land - 34 - 3 * s, 0.030)
      }
    }
  }

  private static func late(_ b: BattleBeat) -> Float {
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

  // Outermost corners of each stone on the +X side, enough to rest it on.
  private static let corners: [[V]] = [
    [V(50, 873, 462), V(-10, 616, -471), V(-57, 1469, 172), V(-34, 296, 280), V(-348, 1086, 372), V(335, 1037, 398),
     V(80, 1222, -402), V(22, 228, -218), V(-456, 955, 146), V(279, 446, 252), V(-198, 381, 317), V(420, 1072, 130),
     V(42, 1013, 471), V(46, 1456, 220), V(-46, 1222, -402), V(-286, 371, 170), V(-434, 1127, 153), V(290, 415, 39),
     V(-391, 883, 349), V(158, 333, 269), V(408, 927, -29), V(341, 886, 387), V(55, 1473, 172), V(15, 1459, 237),
     V(-296, 470, -26), V(-118, 822, 437)],
    [V(482, 1602, 218), V(534, 891, 244), V(614, 1071, -56), V(716, 1165, 363), V(379, 956, 271), V(417, 1472, 44),
     V(720, 955, 152), V(490, 954, 381), V(747, 1156, 22), V(359, 1495, 210), V(412, 1009, 39), V(526, 1523, 43)],
    [V(661, 958, 122), V(492, 772, 243), V(441, 845, 59), V(718, 867, 216), V(490, 929, 250), V(630, 794, 59),
     V(658, 832, 288), V(465, 941, 81), V(570, 909, 25), V(408, 847, 142)],
    [V(606, 797, 81), V(583, 650, 288), V(469, 641, 66), V(701, 655, 158), V(449, 729, 204), V(575, 662, 4),
     V(676, 723, 256), V(474, 777, 108), V(586, 586, 102), V(510, 731, 274)],
    [V(625, 641, 108), V(469, 488, 162), V(669, 462, 62), V(556, 540, 282), V(544, 566, -9), V(689, 542, 210),
     V(487, 621, 120), V(547, 606, 255), V(617, 458, 22), V(681, 591, 67)],
    [V(701, 481, 51), V(398, 89, 203), V(758, 95, 177), V(442, 477, 183), V(484, 171, -54), V(696, 483, 247),
     V(514, 190, 357), V(570, 466, -34), V(659, 104, -16), V(761, 182, 287), V(438, 465, 46), V(526, 92, 321)],
    [V(380, 475, 162), V(236, 137, 304), V(372, 137, 50), V(392, 233, 384), V(263, 447, 313), V(228, 365, 69),
     V(495, 270, 256), V(408, 483, 257), V(420, 325, 42), V(209, 307, 360)],
    [V(388, 186, 117), V(242, 7, 320), V(446, 8, 74), V(210, 59, 65), V(455, 66, 327), V(283, 185, 274),
     V(468, 64, 67), V(219, 61, 326)],
  ].map { $0.map { $0 / 768 } }
  private static let hearts: [V] = corners.map { $0.reduce(V.zero, +) / Float($0.count) }

  private static func lowest(_ kind: Int, _ side: V, _ q: Q, _ about: V) -> Float {
    var low: Float = 9
    for c in corners[kind] { low = min(low, q.act(c * side - about).y) }
    return low
  }

  // When the hold goes, each stone falls from wherever it was, knocks once
  // against the turf and lies where a stone of that shape would lie.
  private static func fall(_ m: M, _ kind: Int, _ s: Float, _ t: Float, _ at: Float, _ away: V, _ axis: V, _ angle: Float) -> M {
    guard t > at else { return m }
    let side = V(s, 1, 1), heart = hearts[kind] * side
    let from = Q(m), c4 = m * SIMD4(heart, 1), start = V(c4.x, c4.y, c4.z)
    let to = Q(angle: angle, axis: simd_normalize(axis)) * from
    let rest = -lowest(kind, side, to, heart)
    let height = max(0.02, start.y - rest)
    let span = max(7, 13.5 * height.squareRoot() + 3)
    let u = min(1, (t - at) / span)
    let hop = 0.10 * min(0.8, height) + 0.012
    let q = simd_slerp(from, to, min(1, u * u * 0.86 + 0.14 * smooth(t, at + span, at + span + 10)))
    var y = rest + height * (1 - u * u) + hop * arc(t, at + span, at + span + 9) + 0.2 * hop * arc(t, at + span + 9, at + span + 14)
    y = max(y, -lowest(kind, side, q, heart))
    let slide = 0.72 * u + 0.28 * smooth(t, at + span, at + span + 13)
    return place(heart, V(start.x + away.x * slide, y, start.z + away.z * slide), q)
  }

  private static func solve(_ j: [RescueJoint], _ p: Body, _ near: Float, _ space: M) -> [M] {
    let mirror = V(near, 1, 1)
    let root = j[0].pivot
    let body = turn(p.angles.x, near * p.angles.y, near * p.angles.z)
    let center = root + (p.shift + p.travel) * mirror
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    m[0] = place(root, center, body)

    for i in 0..<2 {
      let s = i == 0 ? near : -near
      let k = s > 0 ? 1 : 8
      let side = V(s, 1, 1)
      let a = p.arm[i]
      let shoulder = center + body.act(j[k].pivot - root)

      // Down the string: every stone turns a little further than the last.
      let hold = body * Q(angle: -s * a.cross, axis: V(0, 1, 0)) * Q(angle: s * a.open, axis: V(0, 0, 1))
        * Q(angle: -a.swing, axis: V(1, 0, 0))
      var turns = [hold], spots = [shoulder]
      for n in 1...4 {
        let f = Float(n) / 4
        let q = hold * Q(angle: -a.bend * f, axis: V(1, 0, 0)) * Q(angle: s * a.twist * f, axis: V(0, 1, 0))
        let link = j[k + n].pivot - j[k + n - 1].pivot
        let carry = simd_slerp(turns[n - 1], q, 0.5)
        let slack = n == 1 ? V(0, -0.10 * a.stretch, 0) : link * a.stretch
        turns.append(q)
        spots.append(spots[n - 1] + carry.act(link + slack))
      }
      // Loose stones slip along the string without moving their neighbours.
      for n in 1...4 { spots[n] -= turns[n].act(V(0, a.gap[n - 1], 0)) }

      // A planted fist stays put. The beads share out what is left over.
      let sole = j[k + 4].pivot
      if a.plant > 0 {
        let flat = Q(angle: near * p.angles.y * 0.4 - s * 0.10, axis: V(0, 1, 0))
        for n in 1...4 { turns[n] = simd_slerp(turns[n], flat, a.plant * Float(n) / 4) }
        var goal = a.spot * side
        goal.y = -lowest(5, side, turns[4], sole)
        let miss = (goal - spots[4]) * a.plant
        for n in 1...4 { spots[n] += miss * (Float(n) / 4) }
      }
      let dig = spots[4].y + lowest(5, side, turns[4], sole)
      if dig < 0 { for n in 1...4 { spots[n].y -= dig * Float(n) / 4 } }
      for n in 0...4 { m[k + n] = place(j[k + n].pivot, spots[n], turns[n]) }

      // Feet belong to the ground, haunches hang between foot and trunk.
      let ankle = j[k + 6].pivot, hip = j[k + 5].pivot
      let step = Q(angle: p.toe[i], axis: V(1, 0, 0))
      var tread = ankle + p.travel * mirror + p.foot[i] * side
      tread.y = max(tread.y, -lowest(7, side, step, ankle))
      m[k + 6] = place(ankle, tread, step)
      let above = center + body.act(hip - root), below = tread + step.act(hip - ankle)
      let q = simd_slerp(body, step, 0.45)
      var seat = above * 0.5 + below * 0.5
      seat.y = max(seat.y, tread.y - 0.03 - lowest(6, side, q, hip))
      m[k + 5] = place(hip, seat, q)
    }

    if p.crumble >= 0 {
      let t = p.crumble
      // Fists first, then the string unloads upward, then the boulders.
      for i in 0..<2 {
        let s = i == 0 ? near : -near
        let k = s > 0 ? 1 : 8, lag = Float(i) * 2
        m[k + 4] = fall(m[k + 4], 5, s, t, 6 + lag, V(0.17 * s, 0, 0.16), V(1, 0, 0.5 * s), 0.26)
        m[k + 3] = fall(m[k + 3], 4, s, t, 8 + lag, V(0.16 * s, 0, 0.72), V(1, 0.3, -0.7 * s), 1.9)
        m[k + 2] = fall(m[k + 2], 3, s, t, 9.5 + lag, V(0.66 * s, 0, 0.22), V(-0.4, 0.2, -s), 2.2)
        m[k + 1] = fall(m[k + 1], 2, s, t, 11 + lag, V(0.52 * s, 0, 0.64 - 0.10 * Float(i)), V(1, 0.4, -0.8 * s), 1.7)
        m[k] = fall(m[k], 1, s, t, 12 + 2 * lag, V(0.38 * s, 0, -0.46), V(-0.25, 0, -s), 1.42)
        m[k + 5] = fall(m[k + 5], 6, s, t, 10 + lag, V(0.06 * s, 0, -0.34), V(-1, 0, -0.5 * s), 0.8)
        m[k + 6] = fall(m[k + 6], 7, s, t, 9 + lag, V(0.05 * s, 0, 0.02), V(1, 0, 0), 0.02)
      }
      // The monolith drops onto its base, stands there a moment as if that
      // were an end to it, then goes over on its face with the spurs up.
      let start = V(m[0].columns.3.x, m[0].columns.3.y, m[0].columns.3.z) + Q(m[0]).act(root)
      let u = min(1, max(0, (t - 9) / 9)), v = min(1, max(0, (t - 17) / 19))
      let lean = 1.40 * v * v * (0.25 + 0.75 * v) - 0.07 * arc(t, 36, 43)
      let level = simd_slerp(Q(m[0]), Q(angle: near * 0.10, axis: V(0, 1, 0)), u)
      let q = level * turn(lean, 0, near * 0.05 * v)
      let edge = V(0, 330, 290) / 768 - root
      let floor = -lowest(0, V(1, 1, 1), q, root), stand = max(0, start.y + lowest(0, V(1, 1, 1), level, root))
      let slide = level.act(edge) - q.act(edge)
      m[0] = place(root, V(start.x + slide.x, floor + stand * (1 - u * u), start.z - 0.16 * u + slide.z), q)
    }
    return m.map { space * $0 }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 401, joints.count == 15, joints[0].name == "Trunk", joints[1].name == "LBoulder",
      joints[7].name == "LFoot", joints[8].name == "RBoulder", joints[14].name == "RFoot"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 8, 66, 80)
    var weight: Float = 1
    if let b = beat {
      b.apply(&stage, actor: side)
      let thrown = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : thrown ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if side == b.side || !b.targetsSelf {
        let last: Float = b.knockout ? 89 : 37
        let acting = max(smooth(b.age, 0, 22) * weight, smooth(b.impact, 0, 4))
        busy = max(busy, acting * (1 - smooth(b.impact, last - 14, last)))
      }
    }
    // Digging and flying leave the field by the shared route.
    let route = beat.map { $0.side == side && ($0.move == .dig || $0.move == .dive || $0.move == .fly) } ?? false
    var p = Body()
    p.idle(event.tick, 1 - busy)
    if let b = beat {
      if b.side != side {
        p.receive(b, weight)
      } else if !route {
        // The cartridge number tells apart moves that share a performance.
        switch (b.scriptMove, b.move) {
        case (276, _), (_, .doubleEdge), (_, .outrage), (_, .vitalThrow), (_, .bodySlam): p.strike(b, weight, .both)
        case (246, _), (_, .rockTomb), (_, .rockThrow), (_, .rockSlide): p.hurl(b, weight)
        case (_, .earthquake), (_, .magnitude): p.quake(b, weight)
        case (_, .amnesia), (_, .rest), (_, .calmMind), (_, .meditate), (_, .recover): p.trance(b, weight)
        case (_, .bulkUp), (_, .swordsDance), (_, .focusEnergy), (_, .howl), (_, .dragonDance), (_, .curse), (_, .taunt):
          p.flex(b, weight)
        case (_, .scratch), (_, .cut), (_, .falseSwipe), (_, .furyCutter), (_, .dragonClaw), (_, .knockOff), (_, .steelWing):
          p.strike(b, weight, .sweep)
        case (_, .tackle), (_, .headbutt), (_, .quickAttack), (_, .facade), (_, .rollout), (_, .spark):
          p.strike(b, weight, .ram)
        case (_, .strength), (_, .rockSmash), (_, .brickBreak), (_, .karateChop), (_, .stomp), (_, .flail), (_, .pound):
          p.strike(b, weight, .hammer)
        case (_, .hail), (_, .rainDance), (_, .sunnyDay), (_, .sandstorm), (_, .cosmicPower), (_, .sheerCold):
          p.call(b, weight)
        default:
          if b.targetsSelf { p.shelter(b, weight) }
          else if b.status { p.call(b, weight) }
          else if b.ranged { p.beam(b, weight) }
          else { p.strike(b, weight, .piston) }
        }
        if b.knockout && cheer == 0 { p.triumph(b.impact - 38, 1 - smooth(b.impact, 78, 89)) }
      }
    } else if event.inBattle && cheer == 0 {
      let t = own ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if t >= 0 && t < 72 { p.emerge(t, own ? 27 : 25) }
    }
    if cheer > 0 {
      p.triumph(cheer, 1)
    } else if !own, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 76, 96) } ?? 1
      p.angles.x -= 0.06 * proud
      for i in 0..<2 { p.arm[i].aim(0.8 * proud, 1.05, 0.72, cross: 0.62) }
    }

    // Field applies the shared move's pitch, lift, travel and yaw after
    // skinning. Work in level battle space instead, so a planted fist is
    // really planted. Recall, send-out and MoveFinish's jump stay outside.
    if route {
      return solve(joints, p, -side, M(Q(angle: -0.6 * stage.tilt, axis: V(1, 0, 0))))
    }
    let yaw: Float = own ? 2.215 : -0.927
    let dx = simd_dot(stage.position, SIMD2(cos(yaw), -sin(yaw)))
    let dz = simd_dot(stage.position, SIMD2(sin(yaw), cos(yaw)))
    var shift = -V(dx, stage.lift, dz)
    if let b = beat, b.knockout && b.side != side {
      // Hand the heap back while the shared recall draws it away.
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
