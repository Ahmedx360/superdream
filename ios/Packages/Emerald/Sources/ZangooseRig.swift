import simd

// Regular #335, Emerald actor 380, on the 58 joint bind from skin335.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near claw always leads.
// Zangoose is a brawler that cannot leave its claws alone. Weight low, heels
// loose, hands always up. It goes on four legs to close and two to cut.
enum ZangooseRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: up) * Q(angle: a.x, axis: right) * Q(angle: a.z, axis: forward)
  }

  private static func phase(_ t: Float, _ start: Float, _ end: Float) -> Float {
    min(1, max(0, (t - start) / (end - start)))
  }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Limb directions in the chest frame, +X outward. The palm is the face
  // with the pink pad. Wrist folds toward it, claw closes the two hooks.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var claw: Float = 0

    static let ready = Arm(
      upper: V(0.60, -0.76, 0.14), fore: V(0.24, 0.12, 0.93), palm: V(-0.62, -0.72, 0.1), wrist: 0.16)
    static let hang = Arm(
      upper: V(0.42, -0.90, 0.02), fore: V(0.24, -0.86, 0.38), palm: V(-0.75, -0.1, -0.5), wrist: 0.1)
    static let cocked = Arm(
      upper: V(0.78, 0.46, -0.48), fore: V(0.28, 0.93, -0.20), palm: V(-0.1, 0.18, 1), wrist: -0.38,
      claw: -0.22)
    static let felled = Arm(
      upper: V(0.20, -0.22, 0.95), fore: V(-0.42, -0.46, 0.80), palm: V(-0.70, -0.45, -0.55), wrist: 0.06,
      claw: 0.12)
    static let trailing = Arm(
      upper: V(0.66, -0.62, -0.46), fore: V(0.58, -0.62, -0.52), palm: V(0.1, -0.7, 0.75), wrist: -0.25,
      claw: -0.15)
    static let reaped = Arm(
      upper: V(0.20, 0.28, 0.94), fore: V(-0.12, 0.86, 0.50), palm: V(-0.2, 0.3, -0.95), wrist: 0.32,
      claw: 0.25)
    static let thrust = Arm(
      upper: V(0.20, -0.10, 0.97), fore: V(-0.03, 0.04, 1), palm: V(-0.1, -1, 0), wrist: -0.10, claw: -0.18)
    static let crossed = Arm(
      upper: V(0.34, -0.40, 0.85), fore: V(-0.66, 0.42, 0.52), palm: V(0.1, -0.2, -1), wrist: 0.12)
    static let open = Arm(
      upper: V(0.93, -0.16, -0.32), fore: V(0.80, 0.42, 0.42), palm: V(-0.2, -0.2, 0.96), wrist: -0.25,
      claw: -0.28)
    static let skyward = Arm(
      upper: V(0.52, 0.84, 0.16), fore: V(0.10, 0.99, 0.10), palm: V(-0.15, 0, 1), wrist: -0.15, claw: -0.22)
    static let fold = Arm(
      upper: V(0.58, -0.62, -0.52), fore: V(0.34, 0.10, 0.93), palm: V(-0.7, -0.6, 0), wrist: 0.3, claw: 0.35)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
      claw += (b.claw - claw) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    var heel: [Float] = [0, 0]
    // Whole turns carry the feet along with the body.
    var spin: Float = 0
    var shift = V(0, -0.050, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.05, 0.08, 0)
    var ribs = V(0.15, 0.10, 0)
    var face = V(0.03, 0.02, 0)
    var arm = [Arm.ready, Arm.ready]
    var tail = V.zero
    var fan: Float = 0
    var ears: Float = 0
    var twitch: Float = 0
    var prone: Float = 0
    var limp: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 521)
      let cycle = Float(tick % 97) / 97
      let breath = smooth(cycle, 0, 0.40) * (1 - smooth(cycle, 0.48, 0.97))
      let calm = 0.4 + 0.6 * quiet
      // Guard is uneven. Near claw low and forward, far claw by the chin.
      arm[0].upper.z += 0.10
      arm[0].fore.y -= 0.12
      arm[1].fore.y += 0.30
      shift.y += 0.010 * breath * calm
      ribs.x -= 0.040 * breath * calm
      face.x += 0.025 * breath * calm
      for i in 0..<2 {
        arm[i].fore.y += (0.05 + 0.03 * Float(i)) * breath * calm
        arm[i].claw += (0.10 - 0.16 * breath) * calm
      }

      // Rocks from one foot to the other and never quite settles.
      let lean = (pulse(t, 18, 52, 96, 128) - pulse(t, 236, 268, 300, 330)) * quiet
      shift += V(0.034 * lean, 0, 0)
      hips.z -= 0.045 * lean
      ribs.z += 0.030 * lean
      tail.y -= 0.16 * lean

      // Steel on steel. Two short strokes and one long one.
      let whet = pulse(t, 128, 148, 208, 226) * quiet
      let stroke = (arc(phase(t, 148, 164)) + arc(phase(t, 166, 182)) + 1.35 * arc(phase(t, 185, 208))) * quiet
      let blade = Arm(
        upper: V(0.40, -0.62, 0.68), fore: V(-0.46, 0.24, 0.86), palm: V(-0.25, -0.75, -0.6), wrist: 0.06,
        claw: 0.05)
      let stone = Arm(
        upper: V(0.42, -0.70, 0.58), fore: V(-0.50, 0.04, 0.86), palm: V(-0.3, 0.75, -0.55), wrist: 0.12)
      arm[0].pull(blade, whet)
      arm[1].pull(stone, whet)
      arm[0].fore += V(0.34, 0.16, 0.10) * stroke
      arm[0].upper += V(0.18, 0.05, -0.12) * stroke
      face += V(0.17, 0.06, 0.05) * whet - V(0.03, 0, 0) * stroke
      ribs.y += 0.06 * whet - 0.09 * stroke
      ears += 0.18 * whet
      // Checks the edge, then the opponent.
      let admire = pulse(t, 214, 230, 248, 262) * quiet
      arm[0].fore += V(0.10, 0.42, -0.12) * admire
      face += V(0.02, 0.20, 0.09) * admire
      let glare = pulse(t, 256, 263, 292, 318) * quiet
      face += V(0.08, -0.05, -0.03) * glare
      shift.z += 0.014 * glare
      fan += 0.45 * glare

      // Rolls the neck loose, one side then the other.
      face.z += (0.22 * pulse(t, 336, 350, 354, 366) - 0.25 * pulse(t, 362, 376, 380, 396)) * quiet
      face.x -= 0.07 * pulse(t, 340, 356, 374, 392) * quiet

      // Two quick shuffles on the balls of the feet.
      let hop = (arc(phase(t, 418, 431)) + 0.8 * arc(phase(t, 436, 448))) * quiet
      let load = pulse(t, 408, 417, 418, 424) * quiet + pulse(t, 446, 451, 453, 468) * quiet
      track.y += 0.045 * hop
      foot[0].y += 0.050 * hop
      foot[1].y += 0.042 * hop
      shift.y -= 0.035 * load
      for i in 0..<2 { arm[i].upper.y -= 0.10 * hop }
      tail.x += 0.10 * hop - 0.06 * load
      twitch = (pulse(t, 70, 73, 74, 81) + 0.7 * pulse(t, 84, 87, 88, 96) + pulse(t, 470, 473, 474, 483)) * quiet
      tail.y += 0.20 * (pulse(t, 456, 472, 476, 492) - pulse(t, 484, 500, 504, 520)) * quiet
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func coil(_ w: Float) {
      shift += V(0, -0.105, -0.030) * w
      hips.x += 0.17 * w
      ribs.x += 0.32 * w
      face.x -= 0.10 * w
      tail.x += 0.10 * w
      ears += 0.35 * w
    }

    // One leap. Both feet drive, tuck, and land heel after heel. Prints stay
    // put until their own push-off.
    mutating func bound(to end: V, _ u: Float, height: Float, tuck: Float = 0.10) {
      guard u > 0 else { return }
      let fly = arc(u)
      let blend = smooth(u, 0, 1)
      let ahead = end.z >= track.z
      track += (end - track) * blend
      track.y += height * fly
      for i in 0..<2 {
        let late: Float = (i == 0) == ahead ? 0 : 0.09
        let a = phase(u, late, late + 0.88)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + tuck) * arc(a)
        foot[i].z += (ahead ? 0.10 : -0.08) * arc(a) * (i == 0 ? 1 : 0.4)
        heel[i] = max(heel[i], 0.55 * pulse(u, 0, 0.05, 0.08, 0.2))
      }
      let open = pulse(u, 0, 0.22, 0.42, 0.72)
      ribs.x += (ahead ? 0.13 : -0.10) * open
      tail.x += (ahead ? 0.22 : -0.16) * open
      ears += 0.5 * open
    }

    // Down on all fours, spine long, haunches under it.
    mutating func prowl(_ w: Float, reach: Float) {
      shift += V(0, -0.165, -0.02) * w
      hips.x += (1.00 - hips.x) * w
      ribs.x += (1.22 - ribs.x) * w
      face.x += (0.12 - face.x) * w
      let gather = Arm(
        upper: V(0.40, -0.05 - 0.35 * reach, 0.92 - 0.2 * abs(reach)), fore: V(0.06, 0.30 - 0.9 * reach, 0.95),
        palm: V(-0.1, -0.92, -0.35), wrist: -0.35)
      arms(gather, w)
      tail.x -= 0.28 * w
      ears += 0.8 * w
      fan += 0.3 * w
    }

    // Everything that touches. Claws carry most of them.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      var delay: Float = 4
      switch b.move {
      case .headbutt, .aerialAce, .doubleEdge: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash: delay = 8
      case .falseSwipe, .strength: delay = 5
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      // Fast in, a held extreme, then the claw comes home.
      let strike = snap * (1 - smooth(h, delay + 6, delay + 17))
      let spring = phase(h, delay + 8, 32)
      let land = pulse(h, 28, 32, 33, 38)

      switch b.move {
      case .bite, .astonish:
        // Both hands take hold first, then the teeth.
        let creep = phase(t, 46, 88)
        let hold = smooth(t, 58, 104) * before
        let wrench = pulse(h, delay + 1, delay + 5, delay + 6, delay + 12)
        coil(pulse(t, 6, 30, 42, 58) * before)
        bound(to: V(-0.05, 0, 0.55), creep, height: 0.07)
        bound(to: V(0, 0, 1.08), drive, height: 0.06)
        coil(0.8 * hold)
        arms(.open, 0.85 * hold)
        arms(.thrust, strike)
        for i in 0..<2 { arm[i].fore += V(-0.30, 0.10, 0) * strike; arm[i].claw += 0.4 * strike }
        ribs += V(0.36, -0.06, 0) * strike + V(-0.14, 0.14, 0) * wrench
        shift += V(0, -0.02, 0.07) * strike
        face += V(-0.16, 0, 0) * hold + V(-0.10, -0.12, -0.16) * strike + V(0, 0.46, 0.32) * wrench
        ears += 0.9 * strike
      case .quickAttack, .pursuit:
        // Drops to all fours, breaks wide, and is already behind the claw.
        let quick = b.move == .quickAttack
        let start: Float = quick ? 64 : 34
        let first = phase(t, start, start + 30), second = phase(t, start + 34, start + 66)
        let down = pulse(t, start - 26, start - 6, start + 78, start + 96) * before
        coil(pulse(t, 4, 18, start - 26, start - 10) * before * 0.7)
        bound(to: V(-0.40, 0, 0.40), first, height: 0.09, tuck: 0.05)
        bound(to: V(0.24, 0, 0.78), second, height: 0.10, tuck: 0.05)
        prowl(down, reach: 0.9 * (arc(first) + arc(second)) - 0.25)
        let lean = arc(first) - arc(second)
        hips.z += 0.10 * lean
        ribs += V(0, -0.30, 0.10) * lean
        let set = smooth(t, start + 72, start + 96) * before
        coil(0.85 * set)
        arm[0].pull(.trailing, set)
        arm[1].pull(.fold, 0.6 * set)
        ribs.y += 0.50 * set
        face.y -= 0.12 * set
        bound(to: V(0.04, 0, 1.12), drive, height: 0.05, tuck: 0.04)
        reap(strike)
      case .tackle, .headbutt, .doubleEdge, .outrage, .rollout, .flail, .spark, .flameWheel, .waterfall:
        // Shoulder first with the forearms locked over the chest.
        let run = phase(t, 92, 128), again = phase(t, 130, 168)
        let hold = smooth(t, 100, 170) * before
        let skull = b.move == .headbutt
        coil(pulse(t, 14, 52, 84, 104) * before)
        let scuff = pulse(t, 34, 44, 46, 60) * before
        foot[1] += V(0, 0.05, -0.10) * scuff
        bound(to: V(0, 0, 0.45), run, height: 0.13)
        bound(to: V(0, 0, 0.82), again, height: 0.11)
        bound(to: V(0.02, 0, 1.06), drive, height: 0.07)
        arms(.crossed, max(hold, strike))
        coil(0.55 * hold)
        ribs += V(skull ? -0.28 : 0.05, skull ? 0 : 0.35, 0) * hold
        ribs += V(skull ? 0.52 : 0.28, skull ? 0 : 0.58, skull ? 0 : -0.12) * strike
        hips += V(0.16, skull ? 0 : 0.24, 0) * strike
        face += V(skull ? -0.22 : 0, 0, 0) * hold + V(skull ? 0.62 : 0.30, 0, 0) * strike
        shift += V(0, -0.03, 0.10) * strike
        heel[1] = max(heel[1], 0.6 * strike)
        ears += strike
      case .lowKick, .doubleKick:
        // Plants the far foot and whips the near one through.
        let run = phase(t, 104, 150)
        let set = smooth(t, 128, 172) * before
        coil(pulse(t, 18, 60, 96, 116) * before)
        bound(to: V(0, 0, 0.84), run, height: 0.16)
        coil(0.7 * set)
        arms(.open, 0.7 * set)
        ribs.y += 0.45 * set
        bound(to: V(0.02, 0, 1.02), drive, height: 0.02, tuck: 0)
        let whip = snap * (1 - smooth(h, delay + 3, delay + 9))
        foot[0] += V(-0.04, b.move == .lowKick ? 0.13 : 0.30, 0.26) * whip
        shift += V(-0.05, -0.05, -0.09) * whip
        hips += V(-0.34, -0.55, 0) * whip
        ribs += V(-0.42, 0.10, 0.10) * whip
        face += V(0.12, -0.05, 0) * whip
        arms(.open, whip)
      case .focusPunch, .rockSmash, .strength, .armThrust, .pound, .counter, .bide, .vitalThrow:
        // Two hands over the head, or one straight from the hip.
        let straight = b.move == .focusPunch || b.move == .armThrust || b.move == .counter
        let run = phase(t, 100, 158)
        let draw = smooth(t, 22, 78) * before
        coil((0.65 * smooth(t, 16, 70) * (1 - smooth(t, 100, 116)) + 0.75 * smooth(t, 150, 178)) * before)
        bound(to: V(0, 0, 0.82), run, height: straight ? 0.15 : 0.26)
        bound(to: V(0.02, 0, 1.02), drive, height: 0.05)
        if straight {
          let tremble = sin(t * 0.9) * pulse(t, 40, 80, 96, 104) * before
          arm[0].pull(.fold, draw)
          arm[1].pull(.thrust, 0.55 * draw)
          arm[0].claw += 0.30 * draw + 0.05 * tremble
          ribs += V(0, 0.62, 0) * draw
          arm[0].pull(.thrust, strike)
          arm[0].claw += 0.55 * strike
          arm[1].pull(.fold, strike)
          ribs += V(0.18, -0.72, 0) * strike
          hips.y -= 0.34 * strike
          face.y += 0.26 * strike
        } else {
          arms(.skyward, draw)
          for i in 0..<2 {
            arm[i].upper.z -= 0.55 * draw
            arm[i].fore += V(-0.18, 0, -0.45) * draw
            arm[i].pull(.felled, strike)
            arm[i].fore.x += 0.32 * strike
          }
          ribs.x += -0.42 * draw + 0.62 * strike
          hips.x += 0.18 * strike
          face.x += 0.22 * draw + 0.02 * strike
        }
        shift += V(0, -0.055, 0.09) * strike
        heel[1] = max(heel[1], 0.6 * strike)
        ears += 0.7 * strike
      default:
        // The slash. Claw drawn high behind the ear, one long leap with the
        // body wound against it, then ribs, arm and wrist unwind in turn.
        let rising = b.move == .cut || b.move == .furyCutter || b.move == .leafBlade
        let cross = b.move == .aerialAce || b.move == .dragonClaw || b.move == .wingAttack
        let spare = b.move == .falseSwipe
        let start: Float = cross ? 88 : 100
        let run = phase(t, start, 166)
        let draw = smooth(t, 16, 58) * before
        let hold = smooth(t, start + 6, 172) * before
        coil((0.50 * smooth(t, 16, 60) * (1 - smooth(t, start, start + 20))
          + 0.60 * pulse(t, start - 18, start - 3, start, start + 16) + 0.80 * smooth(t, 150, 176)) * before)
        bound(to: V(-0.07, 0, 0.84), run, height: cross ? 0.52 : 0.27, tuck: 0.13)
        bound(to: V(0.05, 0, 1.10), drive, height: 0.05, tuck: 0.04)
        ribs += V(rising ? 0.10 : -0.16, 0.46, 0) * draw
        hips.y += 0.16 * draw
        face += V(rising ? -0.06 : 0.12, -0.20, 0) * draw
        arm[0].pull(rising ? .trailing : .cocked, draw)
        if cross {
          arm[1].pull(.cocked, draw)
          ribs.y -= 0.42 * draw
        } else {
          // Far claw measures the distance down the lane.
          arm[1].pull(.thrust, 0.62 * hold)
        }
        fan += 0.4 * draw + 0.7 * strike
        if rising {
          reap(strike)
        } else {
          fell(strike, both: cross)
          // A second claw answers from the other side while it is close.
          if !cross {
            let answer = pulse(h, delay + 3, delay + 8, delay + 10, delay + 18) * (spare ? 0.55 : 1)
            let ready = pulse(h, 0, delay, delay + 2, delay + 6)
            arm[1].pull(.cocked, 0.8 * ready)
            arm[1].pull(.felled, answer)
            ribs.y += 1.05 * answer
            hips.y += 0.40 * answer
            face.y -= 0.45 * answer
          }
        }
      }
      bound(to: .zero, spring, height: 0.23)
      coil(0.75 * land)
      let settle = pulse(h, 25, 31, 32, 38)
      fan += 0.4 * settle
      // No hit, no hold. Hop the approach back before the clock runs out.
      let abort = b.missed ? phase(b.age, 97, 142) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.14)
        face.y += 0.20 * arc(abort)
      }
    }

    mutating func fell(_ w: Float, both: Bool) {
      arm[0].pull(.felled, w)
      if both { arm[1].pull(.felled, w) } else { arm[1].pull(.trailing, 0.8 * w) }
      ribs += V(0.36, both ? 0 : -0.66, both ? 0 : -0.10) * w
      hips += V(0.12, both ? 0 : -0.30, 0) * w
      face += V(-0.06, both ? 0 : 0.34, 0) * w
      shift += V(0, -0.065, 0.09) * w
      heel[1] = max(heel[1], 0.65 * w)
      ears += 0.8 * w
      tail += V(0.10, both ? 0 : 0.45, 0) * w
    }

    mutating func reap(_ w: Float) {
      arm[0].pull(.reaped, w)
      arm[1].pull(.trailing, 0.8 * w)
      ribs += V(-0.24, -0.62, 0.10) * w
      hips += V(-0.08, -0.32, 0) * w
      face += V(0.10, 0.34, 0) * w
      shift += V(0, 0.035, 0.09) * w
      heel[1] = max(heel[1], 0.75 * w)
      ears += 0.6 * w
      tail += V(-0.12, 0.40, 0) * w
      fan += 0.5 * w
    }

    // Draws its own blades while the swords ring it. Bow, one full turn on
    // two steps, a leap for the clash, and lands with both claws open.
    mutating func danceSwords(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let bow = pulse(t, 5, 27, 34, 54) * w
      let whirl = smooth(t, 50, 118)
      let one = arc(phase(t, 52, 84)), two = arc(phase(t, 86, 118))
      let sink = pulse(t, 104, 117, 119, 127) * w
      let u = phase(t, 119, 145)
      let leap = arc(u) * w
      let land = pulse(t, 142, 147, 149, 162) * w
      let proud = pulse(t, 146, 160, 178, 206) * w
      let round = pulse(t, 44, 62, 104, 120) * w
      arms(.crossed, bow)
      ribs.x += 0.34 * bow
      face.x += 0.16 * bow
      spin = 2 * .pi * whirl
      track.y += 0.05 * (one + two) * w + 0.34 * leap
      foot[0].y += (0.12 * one + 0.03 * two) * w + 0.44 * leap
      foot[1].y += (0.03 * one + 0.12 * two) * w + 0.40 * leap
      arm[0].pull(.open, round)
      arm[1].pull(.reaped, round)
      ribs.z += 0.10 * round
      coil(0.95 * sink)
      let clash = pulse(t, 116, 130, 134, 146) * w
      arms(.skyward, clash)
      for i in 0..<2 { arm[i].fore.x -= 0.50 * pulse(t, 126, 131, 134, 140) * w }
      ribs.x -= 0.24 * clash
      face.x -= 0.34 * clash
      coil(0.9 * land)
      arms(.open, proud)
      ribs.x -= 0.18 * proud
      face.x += 0.10 * proud
      fan += 1.1 * proud + 0.5 * clash
      ears += 0.4 * round
    }

    // Weather and storms. One claw drags a line down out of the sky.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 158 : 194
      let load = pulse(a, 8, 40, 54, 78) * w
      let raise = pulse(a, 46, 82, end - 16, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      coil(0.7 * load)
      arm[0].pull(.trailing, load)
      arm[0].pull(.skyward, raise)
      arm[1].pull(.trailing, 0.8 * raise)
      shift += V(-0.02, 0.028, 0) * raise
      heel[0] = max(heel[0], 0.35 * raise)
      ribs += V(-0.32, -0.22, -0.14) * raise + V(0.34, -0.50, 0) * drop
      face += V(-0.42, 0.06, 0) * raise + V(-0.06, 0.24, 0) * drop
      arm[0].pull(.felled, drop)
      arm[1].pull(.open, 0.6 * drop)
      shift += V(0, -0.070, 0.05) * drop
      fan += 0.9 * raise + 0.6 * drop
      ears += 0.5 * drop
    }

    // Guard, brace and pump itself up. Arms lock, the coat rises, and it
    // throws the guard open.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      let still = b.move == .calmMind || b.move == .meditate || b.move == .recover || b.move == .amnesia
      let lock = pulse(a, 10, 42, end - 96, end - 74) * w
      let burst = pulse(a, end - 88, end - 72, end - 44, end - 8) * w
      coil(0.60 * lock)
      arms(.crossed, lock)
      face += V(still ? 0.32 : 0.10, 0, 0) * lock
      if !still { arms(.open, burst); ribs.x -= 0.26 * burst }
      let shiver = sin(a * 0.83) * lock * smooth(a, 48, 92) * (still ? 0 : 1)
      ribs.z += 0.010 * shiver
      shift.y += 0.018 * burst
      face.x -= 0.12 * burst
      fan += 0.7 * lock + 1.0 * burst
      ears += 0.5 * lock
    }

    // Beams, bolts and threats. Drawn to the hip, driven out from the palms.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = b.move == .growl || b.move == .roar || b.move == .screech || b.move == .supersonic
      let stare = b.move == .leer || voice || b.move == .yawn
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      coil(0.75 * load)
      if stare {
        // Leans in over the guard and shows the claws one at a time.
        arm[0].pull(.cocked, load)
        ribs += V(0, 0.24, 0) * load
        ribs += V(0.26, -0.14, 0) * out
        arm[0].pull(.open, out)
        arm[1].pull(voice ? .open : .fold, out)
        face += V(voice ? -0.30 : -0.16, 0.05, voice ? 0 : -0.09) * out
        shift += V(0, -0.055, 0.075) * out
        if voice {
          let rasp = sin(a * 0.71) * out
          ribs.x += 0.012 * rasp
          face += V(0.020, 0, 0.010) * rasp
        } else {
          arm[0].claw += 0.34 * sin(a * 0.16) * out
        }
      } else {
        arms(.fold, load)
        ribs.y += 0.34 * load
        arms(.thrust, out)
        for i in 0..<2 { arm[i].wrist -= 0.55 * out; arm[i].claw -= 0.12 * out }
        ribs += V(0.10, -0.06, 0) * out
        shift += V(0, -0.065, 0.055) * out
        face.x -= 0.08 * out
      }
      fan += 1.0 * out
      ears += 0.55 * out
      tail.x += 0.10 * out
    }

    // Asleep where it fell over, nose on its wrists.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let kneel = pulse(b.age, 10, 40, end - 40, end - 10) * w
      let lie = pulse(b.age, 28, 72, end - 62, end - 22) * w
      let sleep = pulse(b.age, 62, 96, end - 80, end - 50) * w
      collapse(kneel, lie, sleep)
      let snore = sin(b.age * 0.072) * sleep
      shift.y += 0.008 * snore
      ribs.x -= 0.025 * snore
    }

    // Knees, chest, then head. Also the last frame of a faint.
    mutating func collapse(_ kneel: Float, _ lie: Float, _ sleep: Float) {
      shift += (V(0, -0.22, -0.02) - shift) * kneel
      hips += (V(0.22, 0.04, 0) - hips) * kneel
      ribs += (V(0.46, 0.04, 0) - ribs) * kneel
      let post = Arm(
        upper: V(0.42, -0.55, 0.72), fore: V(0.10, -0.62, 0.78), palm: V(-0.2, -0.75, -0.62), wrist: -0.2)
      arms(post, kneel)
      shift += (V(0, -0.375, -0.16) - shift) * lie
      hips += (V(1.40, 0.06, 0) - hips) * lie
      ribs += (V(1.47, 0.03, 0) - ribs) * lie
      face += (V(0.42, 0.02, 0) - face) * lie
      face += (V(0.30, 0.82, 0.10) - face) * sleep
      let pillow = Arm(
        upper: V(0.72, 0.62, 0.22), fore: V(-0.30, 0.94, 0.12), palm: V(0, -0.1, 1), wrist: -0.05)
      let flung = Arm(
        upper: V(0.86, 0.40, 0.20), fore: V(0.60, 0.80, 0.16), palm: V(0, 0, 1), wrist: -0.05, claw: 0.1)
      arm[0].pull(pillow, lie)
      arm[1].pull(flung, lie)
      tail += (V(-1.45, 0.42, 0.34) - tail) * lie
      ears += (0.85 - ears) * lie
      fan += (-0.35 - fan) * lie
      twitch *= 1 - lie
      prone = max(prone, lie)
      limp = max(limp, lie)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Slips the line on the outside foot and lets the claw hang back.
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let slip = pulse(b.age, 49, 80, 98, 138)
        track = moved
        track.y = 0.10 * (arc(hop) + arc(back))
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<2 {
          let late: Float = i == 0 ? 0 : 0.14
          let u = phase(hop, late, late + 0.84), v = phase(back, 0.14 - late, 0.98 - late)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.14 * (arc(u) + arc(v))
        }
        let s: Float = moved.x < 0 ? 1 : -1
        ribs += V(-0.10, 0.30, 0.16 * s) * slip
        hips.z += 0.08 * (arc(hop) - arc(back)) * s
        face += V(0.05, -0.36, -0.10 * s) * slip
        arm[0].pull(.trailing, 0.8 * slip)
        arm[1].pull(.open, 0.6 * slip)
        shift.y -= 0.035 * slip
        ears += 0.5 * slip
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow, .aerialAce: delay = 6
      case .bite, .thunderShock, .peck, .leafBlade: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .falseSwipe, .dragonClaw: delay = 5
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 2.5, 6, 16) * ease
      let toss = pulse(t, 1, 6, 9, 20) * ease
      let snarl = pulse(t, 12, 19, 22, 32) * ease
      // Claws crossed in front of the scar, chin down, glaring over them.
      coil(0.45 * brace)
      arms(.crossed, 0.9 * max(brace, 0.85 * press))
      face.x += 0.06 * brace
      ears += 0.6 * max(brace, press)
      fan += 0.5 * brace
      ribs.x -= 0.10 * press
      shift += V(0, -0.045, -0.035) * press
      // The guard is broken open and the head goes last.
      shift += V(-0.02, -0.045, -0.055) * blow
      hips += V(-0.10, 0.18, 0) * blow
      ribs += V(-0.50, 0.42, 0.14) * blow
      face += V(-0.38, 0.28, 0.22) * toss
      arm[0].pull(.open, blow)
      arm[1].pull(.trailing, blow)
      ears += 0.7 * toss
      tail += V(-0.10, -0.40, 0) * toss
      coil(0.75 * snarl)
      arms(.open, 0.55 * snarl)
      face += V(-0.08, -0.05, -0.12) * snarl
      fan += 0.9 * snarl
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, hold them, then walk home one foot at a time.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.12 : 0, i == 0 ? 1 : 0.86)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.085 * arc(u) + 0.075 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.035 * arc(out) * hop + air
        for i in 0..<2 { foot[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Too stubborn to fall. It catches itself on a knee with a claw in the
    // turf, tries to look up, and then the arm gives way.
    mutating func faint(_ t: Float) {
      let kneel = smooth(t, 8, 17)
      let lie = phase(t, 22, 36)
      collapse(kneel, lie * lie * (2 - lie), smooth(t, 30, 41))
      let look = pulse(t, 14, 19, 21, 26)
      face += V(-0.42, 0.06, 0.10) * look
      let bounce = arc(phase(t, 36, 44))
      ribs.x -= 0.035 * bounce
      shift.y += 0.012 * bounce
    }

    // Beside a beaten opponent it flicks the claws clean and folds its arms.
    // For the trainer it leaps, lands wide and shows both of them.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let sink = pulse(t, 0, 9, 11, 17) * w
        let u = phase(t, 13, 37)
        let leap = arc(u) * w
        let land = pulse(t, 34, 40, 42, 53) * w
        let show = pulse(t, 40, 52, 64, 80) * w
        coil(sink)
        arms(.trailing, sink)
        track.y += 0.42 * leap
        foot[0].y += 0.56 * leap
        foot[1].y += 0.48 * leap
        foot[0].z += 0.06 * leap
        let fists = pulse(t, 10, 23, 30, 44) * w
        arms(.skyward, fists)
        // Swing out around the shoulders on the way up.
        let sweep = pulse(t, 9, 15, 16, 23) * w
        for i in 0..<2 {
          arm[i].upper += V(0.55, 0.05, 0.10) * sweep
          arm[i].fore += V(0.60, 0.05, 0.10) * sweep
        }
        ribs.x -= 0.30 * fists
        face.x -= 0.24 * fists
        coil(0.95 * land)
        arm[0].pull(.reaped, show)
        // Held across the scar, below the chin.
        arm[0].upper.y -= 0.42 * show
        arm[0].fore.y -= 0.62 * show
        arm[1].pull(.open, show)
        ribs += V(-0.14, -0.26, 0) * show
        face += V(-0.10, 0.24, 0.10) * show
        fan += fists + 1.0 * show
        tail.y += 0.30 * show
      } else {
        let flick = pulse(t, 4, 11, 13, 17) * w
        let whip = pulse(t, 13, 17, 24, 34) * w
        let proud = pulse(t, 26, 40, 58, 76) * w
        arm[0].pull(.reaped, flick)
        arm[0].pull(.trailing, whip)
        arm[0].fore += V(0.10, -0.25, 0) * whip
        ribs += V(0, 0.18, 0) * flick - V(0, 0.14, 0) * whip
        arms(.crossed, proud)
        for i in 0..<2 { arm[i].fore.y -= 0.42 * proud; arm[i].upper.y -= 0.22 * proud }
        shift.y += 0.022 * proud
        ribs.x -= 0.24 * proud
        face += V(-0.14, 0.16, 0.08) * proud
        fan += 0.8 * proud
      }
    }

    // Out of the ball in a tuck, down on two feet and one hand.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -17, 0)
      coil(1.1 * tuck)
      arms(.crossed, tuck)
      face.x += 0.3 * tuck
      for i in 0..<2 { foot[i].y += (0.17 - 0.03 * Float(i)) * tuck }
      let land = pulse(t, -4, 1, 4, settle + 2)
      coil(1.25 * land)
      ribs.x += 0.30 * land
      let post = Arm(
        upper: V(0.40, -0.62, 0.66), fore: V(0.08, -0.80, 0.60), palm: V(-0.2, -0.7, -0.7), wrist: -0.2)
      arm[0].pull(post, land)
      arm[1].pull(.trailing, pulse(t, -6, 1, 3, settle + 1))
      let flare = pulse(t, settle + 1, settle + 13, settle + 18, settle + 36)
      arms(.open, flare)
      ribs.x -= 0.20 * flare
      face.x += 0.05 * flare
      fan += 1.1 * flare
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Ears,
  // hands and tail are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
    var cast = false
  }

  private static func sample(_ event: Encounter, hero: Bool, lag: Float) -> Sample {
    let actor: Float = hero ? 1 : -1
    var shot = event.inBattle ? event.shot : nil
    if let b = shot, lag > 0 {
      if let c = b.contact, c >= lag {
        shot?.contact = c - lag
      } else {
        shot?.contact = nil
        shot?.age = max(0, b.age - (lag - (b.contact ?? 0)))
      }
    }
    let finish = hero ? event.finish?.cheer ?? 0 : 0
    let cheer = finish > 0 ? max(0.001, finish - lag) : 0
    var root = Pose(position: .zero, yaw: 0)
    var weight: Float = 1
    var motion: Float = 1
    var busy = pulse(cheer, 0, 9, 62, 80)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        fadeLift = smooth(b.impact, 31, 44)
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Two planted feet allow the hips a
    // quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.45 * tanh(root.yaw * motion / 0.45)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .swordsDance {
          out.yaw = 0
          out.stance.danceSwords(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.stance.track = moved
          for i in 0..<2 { out.stance.foot[i] = moved * (i == 0 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .blizzard, .fireBlast, .sheerCold, .rockSlide, .earthquake, .magnitude:
            out.stance.portend(b, weight)
          case _ where b.targetsSelf:
            out.stance.gatherSelf(b, weight)
          default:
            out.stance.project(b, weight)
          }
        } else {
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 30
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 10 : 14) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot also turns and hops the root. Match it to undo it.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 58, joints[13].name == "Tail3", joints[26].name == "Spine1",
      joints[26].parent == 0, joints[41].name == "Head", joints[57].name == "RFeelerA"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 8)
    if now.cast {
      // A shove carries the leading foot. Step it along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      let v = (now.stance.foot[0] - before.stance.foot[0]) * V(1, 0, 1)
      now.stance.foot[0].y += 0.06 * smooth(length(v), 0.002, 0.016)
    }
    let frame: M
    if now.submerged {
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      // Whole turns go about the body, which stands ahead of the origin.
      let spin = Q(angle: near * now.stance.spin, axis: up)
      let heart = V(0, 0, 0.64)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up) * spin
      let sway = Q(angle: now.yaw - root.yaw, axis: up).act(heart - spin.act(heart))
      frame = transform(
        level, .zero, unpitch.act(offset + sway - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Circle of intersection of the two reach spheres, on the pole's side.
  private static func hinge(_ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    let along = (u * u - v * v + d * d) / (2 * d)
    let radius = sqrt(max(0, u * u - along * along))
    return a + line * along + radial / max(0.0001, length(radial)) * radius
  }

  // Limb frame from its direction and the way the palm faces. In the bind
  // an arm points out along X with the palm to the ground.
  private static func grip(_ dir: V, _ palm: V, _ s: Float) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(-x.y, x.x, 0) }
    let y = -normalize(n)
    let a = x * s
    return Q(simd_float3x3(columns: (a, y, cross(a, y))))
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    attach(0, hips)
    attach(26, simd_slerp(hips, ribs, 0.45))
    attach(27, ribs)
    // Lying down, the chin follows the chest instead of the horizon.
    let gaze = simd_slerp(head, turn(V(p.ribs.x * 0.80, 0, 0)) * head, p.prone)
    attach(40, simd_slerp(ribs, gaze, 0.5))
    attach(41, gaze)

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let rush = max(-1, min(1, v0.z * 12))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let bounce = max(-0.5, min(0.5, -sink * 9))
    let nod = (late.stance.face - p.face) * angles
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles
    let spun = max(-0.6, min(0.6, (late.stance.spin - p.spin) * near))

    // Ears pin with temper. The near one twitches on its own.
    let pin = max(-0.2, min(1.1, p.ears + 0.5 * max(0, rush)))
    for (k, s) in [(42, Float(1)), (44, Float(-1))] {
      let flick = s == near ? p.twitch : 0
      let ear = gaze * turn(V(
        -0.20 * pin + 0.10 * bounce + 0.35 * nod.x, s * -0.14 * pin + 0.35 * nod.y,
        -s * (0.22 * pin + 0.24 * flick) + 0.3 * nod.z))
      attach(k, ear)
      attach(k + 1, ear * turn(V(
        -0.16 * pin + 0.16 * bounce + 0.55 * nod.x, 0.5 * nod.y, -s * (0.05 * pin + 0.16 * flick) + 0.4 * nod.z)))
    }

    // The brush rides level behind the hips and drags through turns. Its
    // three thorns open like a hand when the hackles go up.
    let level = simd_slerp(turn(V(p.hips.x * 0.35, p.hips.y * near, 0)), hips, 0.25)
    let drag = V(
      p.tail.x * 0.5 + 0.26 * bounce - 0.07 * rush + 0.10 * surge + 0.5 * sway.x,
      near * p.tail.y * 0.5 + 0.7 * sway.y + 0.25 * swing.y + 0.5 * spun, near * p.tail.z * 0.5)
    var brush = level * turn(drag * 0.6)
    attach(11, brush)
    brush = brush * turn(drag * 0.7)
    attach(12, brush)
    brush = brush * turn(drag * 0.6)
    attach(13, brush)
    let wag = (late.stance.tail - p.tail) * angles
    let fan = max(-0.5, min(1.4, p.fan))
    for (k, lift, phase) in [(14, Float(0.03), Float(0.9)), (18, 0.20, 0.7), (22, -0.17, 1.1)] {
      var q = brush
      for n in 0..<4 {
        let whip = 0.5 + 0.35 * Float(n)
        q = q * turn(V(
          (n < 2 ? lift * fan : 0) + phase * whip * (0.13 * bounce + 0.06 * surge + 0.16 * wag.x),
          phase * whip * (0.16 * wag.y + 0.22 * sway.y + 0.10 * swing.y + 0.14 * spun),
          0))
        attach(k + n, q)
      }
    }

    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched shins.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    var feet = [(V, Q)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 6
      attach(k, simd_slerp(hips, turn(V(0, p.hips.y * near, 0)), 0.35 * (1 - p.prone)))
      let base = j[k + 3].pivot
      // The exported sole is tipped up and out. Set it flat.
      let sole = Q(from: normalize(V(0.249 * s, -0.929, 0.273)), to: V(0, -1, 0))
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      let print = V(base.x + s * 0.015, 0, base.z + (i == 0 ? 0.055 : -0.075))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, p.foot[i].y)
      let heel = p.heel[i] * (1 - smooth(height, 0, 0.12))
      ankle.y = 0.088 + height + 0.19 * sin(heel)
      ankle.z += 0.19 * (1 - cos(heel))
      let hang = min(0.75, 2.2 * height)
      var stand = turn(V(heel + hang, 0.10 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0)) * sole
      // On its belly the legs trail, tops of the feet on the turf.
      if p.prone > 0 {
        let spill = V(base.x + s * 0.05, 0.115, base.z - 0.66 + (i == 0 ? 0.03 : -0.02))
        let slack = smooth(p.prone, 0.1, 0.95)
        ankle += (spill - ankle) * slack
        ankle.y += 0.10 * arc(slack)
        stand = simd_slerp(stand, turn(V(1.35, 0.1 * s, 0)), smooth(p.prone, 0, 0.5))
        stand = simd_slerp(stand, turn(V(2.62, 0.16 * s, 0)), smooth(p.prone, 0.4, 1))
        // Roll over the toes, never through the turf.
        for q in [
          V(0.415, 0.118, 0.970), V(0.303, 0.080, 0.952), V(0.500, 0.090, 0.900),
          V(0.355, 0, 0.660), V(0.380, 0.040, 0.566),
        ] {
          ankle.y = max(ankle.y, 0.004 - stand.act(q * V(s, 1, 1) - base).y)
        }
      }
      let socket = point(m[k], j[k + 1].pivot)
      let total = length(j[k + 2].pivot - j[k + 1].pivot) + length(base - j[k + 2].pivot) - 0.003
      let flat = (ankle - socket - center) * V(1, 0, 1)
      if length(flat) > total * 0.93 {
        ankle -= flat * (1 - total * 0.93 / length(flat))
      }
      let run = length((ankle - socket - center) * V(1, 0, 1))
      let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, stand))
    }
    // Arms, in the chest frame. The claws trail the wrist by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 28 : 46
      let side = V(s, 1, 1)
      var a = p.arm[i]
      a.pull(late.stance.arm[i], 0.22)
      let before = late.stance.arm[i]
      let upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      let axis = V(s, 0, 0)
      // The shoulder blade gives before the socket does.
      let reach = simd_slerp(Q(angle: 0, axis: up), Q(from: axis, to: upper), 0.26)
      let blade = ribs * reach
      attach(k, blade)
      let ruff = k == 28 ? 39 : 57
      attach(ruff, simd_slerp(blade, ribs, 0.55) * turn(V(
        0.18 * bounce - 0.12 * rush, 0, s * (0.16 * max(0, fan) + 0.10 * bounce))))
      let palm = a.palm * side
      let plain = Q(from: axis, to: upper)
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - fore, normalize(palm)) * 0.7))
      var fold = a.wrist - lag
      var hand = ribs
      // Claws rest on the ground and never pass through it. Give at the
      // wrist first, then open the elbow.
      for pass in 0..<6 {
        let twist = grip(fore, palm, s)
        // Carry some of the forearm's roll into the upper arm.
        let bend = Q(from: upper, to: fore) * plain
        var roll = bend.inverse * twist
        if roll.real < 0 { roll = Q(vector: -roll.vector) }
        let share = simd_slerp(Q(angle: 0, axis: up), roll, 0.45)
        attach(k + 1, ribs * plain * share)
        attach(k + 2, ribs * simd_slerp(bend * share, twist, 0.55))
        hand = ribs * twist * Q(angle: -s * fold, axis: forward)
        attach(k + 3, hand)
        let wrist = j[k + 3].pivot.x
        let low = min(
          point(m[k + 3], V(wrist + s * 0.50, 1.15, 0.72)).y, point(m[k + 3], V(wrist + s * 0.50, 1.15, 0.51)).y,
          point(m[k + 3], V(wrist + s * 0.14, 1.09, 0.77)).y, point(m[k + 3], V(wrist + s * 0.18, 1.13, 0.55)).y)
        let deep = 0.045 - low - center.y
        if deep <= 0 || pass == 5 { break }
        let world = ribs.act(fore) + up * (deep * 1.3)
        fore = normalize(ribs.inverse.act(world))
        fold -= deep * 0.9
      }
      attach(k + 4, hand * Q(angle: -s * 0.3 * lag, axis: forward))
      // Thumb, then the two hooks. Closing brings them round to the pad.
      let close = a.claw - 0.5 * lag
      attach(k + 5, hand * turn(V(0, s * 0.35 * close, -s * 0.45 * close)))
      attach(k + 6, hand * turn(V(0, s * 0.50 * close, -s * 0.75 * close)))
      for (n, spread) in [(7, Float(-1)), (9, Float(1))] {
        let root = hand * turn(V(0, s * spread * -0.22 * close, -s * 0.55 * close))
        attach(k + n, root)
        attach(k + n + 1, root * Q(angle: -s * 0.35 * close, axis: forward))
      }
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 6
      let (ankle, stand) = feet[i]
      let hip = point(m[k], j[k + 1].pivot)
      let target = ankle - center
      let thigh = length(j[k + 2].pivot - j[k + 1].pivot)
      let shin = length(j[k + 3].pivot - j[k + 2].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.012, min(thigh + shin - 0.001, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let pole = V(s * 0.55, 0, 1) * (1 - p.prone) + V(s * 0.9, -0.5, 0.1) * p.prone
      let knee = hinge(hip, end, thigh, shin, pole)
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k + 1, k + 2, hip, knee)
      aim(k + 2, k + 3, knee, end)
      m[k + 3] = transform(stand, j[k + 3].pivot, target)
      attach(k + 4, stand * turn(V(-0.85 * p.heel[i] * (1 - p.prone), 0, 0)))
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
