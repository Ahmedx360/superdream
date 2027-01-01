import simd

// National #275, Emerald actor 300, on the 59 joint bind from skin275.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near fan always leads.
// An old tengu of the forest: a barrel on one-toothed clogs under a cloak of
// white hair. It never hurries. It hides behind a fan, looks pleased with
// itself, and is suddenly much closer than it was.
enum ShiftryRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)
  // The bind floats: the hem of the mane is at zero and the clogs are here.
  private static let sole: Float = 0.430
  private static let size: Float = 1.12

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

  // Limb directions in the body frame, +X outward. The palm is the dull side
  // of the leaves. `fold` bends the fan toward it, `spread` opens the blades.
  private struct Arm {
    var upper, fore, palm: V
    var fold: Float = 0
    var spread: Float = 0

    static let ready = Arm(
      upper: V(0.86, -0.22, 0.46), fore: V(0.66, 0.30, 0.68), palm: V(-0.55, -0.45, 0.72), fold: 0.10)
    static let hang = Arm(
      upper: V(0.78, -0.52, 0.18), fore: V(0.52, -0.80, 0.22), palm: V(-0.85, -0.45, 0.1), fold: 0.1, spread: -0.35)
    // Held flat before the mouth, so that only the eyes show.
    static let veil = Arm(
      upper: V(0.44, -0.12, 0.90), fore: V(-0.80, 0.20, 0.56), palm: V(-0.35, 0.05, -0.93), fold: 0.12, spread: 0.10)
    static let behind = Arm(
      upper: V(0.70, -0.50, -0.50), fore: V(0.12, -0.62, -0.78), palm: V(-0.4, -0.7, 0.6), fold: 0.15, spread: -0.4)
    static let cocked = Arm(
      upper: V(0.72, 0.52, -0.42), fore: V(0.30, 0.88, -0.38), palm: V(-0.1, 0.3, 1), fold: -0.30, spread: 0.18)
    static let felled = Arm(
      upper: V(0.34, -0.34, 0.90), fore: V(-0.40, -0.52, 0.76), palm: V(-0.72, -0.40, -0.55), fold: 0.22, spread: -0.12)
    static let trailing = Arm(
      upper: V(0.78, -0.42, -0.46), fore: V(0.66, -0.40, -0.64), palm: V(0.2, -0.7, 0.7), fold: -0.28, spread: -0.20)
    static let reaped = Arm(
      upper: V(0.34, 0.40, 0.85), fore: V(-0.20, 0.82, 0.54), palm: V(-0.2, 0.4, -0.9), fold: 0.26, spread: 0.10)
    static let thrust = Arm(
      upper: V(0.42, -0.06, 0.90), fore: V(0.06, 0.12, 0.99), palm: V(-0.1, -1, 0.1), fold: -0.20, spread: 0.2)
    // The edge of the leaves, straight down like a hatchet.
    static let hatchet = Arm(
      upper: V(0.42, -0.10, 0.90), fore: V(0.02, -0.30, 0.95), palm: V(-1, 0, 0), spread: -0.45)
    static let crossed = Arm(
      upper: V(0.46, -0.18, 0.87), fore: V(-0.52, 0.52, 0.68), palm: V(-0.2, -0.3, -0.93), fold: 0.15, spread: 0.15)
    static let open = Arm(
      upper: V(0.96, 0.04, 0.10), fore: V(0.88, 0.38, 0.28), palm: V(-0.25, 0, 0.97), fold: -0.18, spread: 0.32)
    static let skyward = Arm(
      upper: V(0.70, 0.68, 0.12), fore: V(0.30, 0.94, 0.12), palm: V(-0.1, 0, 1), fold: -0.10, spread: 0.30)
    static let wing = Arm(
      upper: V(0.97, 0.16, -0.10), fore: V(0.98, 0.14, -0.06), palm: V(0, -1, 0.1), spread: 0.12)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      fold += (b.fold - fold) * w
      spread += (b.spread - spread) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    // Rocking on the one tooth of each clog. Positive tips on to the toe.
    var rock: [Float] = [0, 0]
    var toe: [Float] = [0, 0]
    var spin: Float = 0
    var shift = V(0, -0.052, 0)
    // World pitch, turn and bank. The face is the front of the body.
    var hips = V(0.03, 0.10, 0)
    var ribs = V(0.07, 0.12, 0)
    var arm = [Arm.ready, Arm.ready]
    var jaw: Float = -0.10
    var ears: Float = 0
    var twitch: Float = 0
    // Mane: hem swung back, turned, and its flanks thrown wide.
    var mane = V.zero
    var billow: Float = 0
    var sat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 613)
      let cycle = Float(tick % 109) / 109
      let breath = smooth(cycle, 0, 0.42) * (1 - smooth(cycle, 0.50, 0.98))
      let calm = 0.4 + 0.6 * quiet
      // Guard is uneven: near fan upright at the shoulder, far one reaching.
      arm[1].fore.y += 0.18
      arm[0].upper += V(0.04, 0.06, -0.12)
      arm[0].fore = V(0.70, 0.66, 0.26)
      arm[0].palm = V(-0.40, 0, 0.90)
      shift.y += 0.012 * breath * calm
      ribs.x -= 0.028 * breath * calm
      jaw += 0.030 * breath * calm
      billow += 0.05 * breath * calm
      for i in 0..<2 {
        arm[i].fore.y += (0.05 + 0.03 * Float(i)) * breath * calm
        arm[i].spread += 0.07 * breath * calm
      }

      // A breath of wind finds the hem now and again. The body leans into it.
      let gust = (pulse(t, 60, 92, 104, 176) + 0.7 * pulse(t, 470, 500, 512, 580)) * calm
      mane.x += 0.16 * gust * (1 + 0.35 * sin(t * 0.17))
      mane.y += 0.13 * gust * sin(t * 0.11 + 0.8)
      billow += 0.30 * gust
      ribs.z -= 0.018 * gust

      // Weight goes over one clog, and the free one clacks the ground: two
      // short, one long. It is waiting, and wants that to be known.
      let lean = pulse(t, 14, 44, 118, 150) * quiet
      shift += V(-0.050, 0.008, 0) * lean
      hips.z += 0.045 * lean
      ribs.z -= 0.038 * lean
      let taps = (arc(phase(t, 58, 68)) + arc(phase(t, 70, 80)) + 1.5 * arc(phase(t, 84, 100))) * quiet
      rock[0] -= 0.20 * taps
      jaw -= 0.03 * taps

      // The far fan comes up over the mouth. It peers across the top, left,
      // then right, and shakes with a laugh that it keeps to itself.
      let hide = pulse(t, 186, 216, 330, 356) * quiet
      arm[1].pull(.veil, hide)
      arm[0].pull(.behind, 0.85 * hide)
      ribs += V(0.13, -0.05, 0) * hide
      shift += V(0, -0.028, 0.012) * hide
      let look = (pulse(t, 226, 238, 256, 268) - pulse(t, 262, 276, 292, 306)) * quiet
      ribs.y += 0.20 * look
      ribs.z += 0.055 * look
      let snicker = pulse(t, 292, 300, 318, 330) * quiet
      let shake = snicker * sin((t - 292) * 0.72)
      shift.y += 0.0075 * shake
      ribs.x += 0.012 * shake
      jaw += 0.07 * snicker + 0.04 * shake
      ears += 0.45 * snicker

      // Cools itself. The near fan drives and the beard answers.
      let cool = pulse(t, 372, 396, 446, 466) * quiet
      var paddle = Arm.reaped
      paddle.upper = V(0.62, 0.02, 0.76)
      paddle.fore = V(0.02, 0.62, 0.78)
      paddle.palm = V(-0.45, 0.35, -0.8)
      paddle.fold = 0.20 + 0.42 * sin((t - 380) * 0.31)
      paddle.spread = 0.22
      arm[0].pull(paddle, cool)
      ribs += V(-0.10, -0.08, 0.03) * cool
      mane.x += 0.05 * cool * sin((t - 380) * 0.31 - 1.2)

      // Hitches the cloak back over its shoulders with one roll.
      let roll = pulse(t, 516, 532, 536, 556) * quiet
      let settle = pulse(t, 534, 546, 550, 574) * quiet
      ribs += V(-0.07, -0.20, 0.05) * roll + V(0.05, 0.10, 0) * settle
      arm[0].pull(.open, 0.55 * roll)
      arm[1].pull(.open, 0.40 * roll)
      billow += 0.55 * roll
      mane.x += 0.20 * roll - 0.04 * settle
      shift.y -= 0.022 * settle

      twitch = (pulse(t, 34, 37, 38, 45) + 0.7 * pulse(t, 47, 50, 51, 59) + pulse(t, 404, 407, 408, 418)
        + pulse(t, 590, 593, 594, 602)) * quiet
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    // Sinks between its knees. The hem spreads over the ground.
    mutating func coil(_ w: Float) {
      shift += V(0, -0.120, -0.030) * w
      hips.x += 0.15 * w
      ribs.x += 0.24 * w
      ears += 0.35 * w
      billow += 0.25 * w
    }

    // One leap off both teeth. Prints stay put until their own push-off.
    mutating func bound(to end: V, _ u: Float, height: Float, tuck: Float = 0.07) {
      guard u > 0 else { return }
      let fly = arc(u)
      let ahead = end.z >= track.z
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<2 {
        let late: Float = (i == 0) == ahead ? 0 : 0.09
        let a = phase(u, late, late + 0.88)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + tuck) * arc(a)
        foot[i].z += (ahead ? 0.09 : -0.07) * arc(a) * (i == 0 ? 1 : 0.4)
        rock[i] = max(rock[i], 0.50 * pulse(u, 0, 0.05, 0.08, 0.2))
        toe[i] += 0.55 * arc(a) * min(1, 5 * height)
      }
      let open = pulse(u, 0, 0.22, 0.42, 0.75)
      ribs.x += (ahead ? 0.12 : -0.08) * open
      ears += 0.5 * open
    }

    // Slides rather than steps: low, upright, clogs barely lifting in turn.
    mutating func glide(to end: V, _ u: Float) {
      guard u > 0 else { return }
      track += (end - track) * smooth(u, 0, 1)
      for i in 0..<2 {
        let a = i == 0 ? phase(u, 0, 0.62) : phase(u, 0.38, 1)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += 0.045 * arc(a)
        toe[i] += 0.14 * arc(a)
      }
      let on = arc(u)
      ribs.x += 0.16 * on
      hips.x += 0.08 * on
      shift.y -= 0.030 * on
      billow -= 0.10 * on
    }

    // Everything that touches. A fan has two edges, and there are the clogs.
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
      let strike = snap * (1 - smooth(h, delay + 6, delay + 17))
      let spring = phase(h, delay + 8, 32)
      let land = pulse(h, 28, 32, 33, 38)

      switch b.move {
      case .fakeOut:
        // Strolls up behind its fan and claps both of them in your face.
        let walk = phase(t, 44, 96), more = phase(t, 92, 150)
        let hide = pulse(t, 8, 34, 120, 156) * before
        let spreadOut = smooth(t, 138, 172) * before
        arm[1].pull(.veil, hide)
        arm[0].pull(.behind, hide)
        glide(to: V(-0.04, 0, 0.44), walk)
        glide(to: V(0, 0, 0.86), more)
        arms(.open, spreadOut)
        ribs.x -= 0.10 * spreadOut
        coil(0.4 * spreadOut)
        bound(to: V(0, 0, 1.00), drive, height: 0.02, tuck: 0.02)
        var clap = Arm.thrust
        clap.fore = V(-0.34, 0.16, 0.93)
        clap.palm = V(-1, 0, -0.2)
        clap.spread = 0.35
        arms(clap, strike)
        ribs.x += 0.20 * strike
        shift += V(0, -0.02, 0.09) * strike
        jaw += 0.24 * strike
        ears -= 0.2 * strike
      case .faintAttack, .quickAttack, .pursuit, .astonish, .knockOff:
        // Wraps itself in the cloak, drifts one way, and is on the other.
        let quick = b.move == .quickAttack
        let start: Float = quick ? 62 : 40
        let first = phase(t, start, start + 34), second = phase(t, start + 36, start + 72)
        let wrap = pulse(t, 6, start - 8, start + 66, start + 92) * before
        arm[0].pull(.behind, wrap)
        arm[1].pull(.veil, wrap)
        coil(0.38 * wrap)
        billow -= 0.55 * wrap
        glide(to: V(-0.42, 0, 0.36), first)
        glide(to: V(0.30, 0, 0.74), second)
        ribs.y += 0.42 * arc(first) - 0.62 * arc(second)
        ribs.z += 0.10 * (arc(second) - arc(first))
        mane.y += 0.55 * (arc(second) - arc(first))
        let set = smooth(t, start + 74, start + 100) * before
        coil(0.6 * set)
        arm[0].pull(.trailing, set)
        arm[1].pull(.behind, 0.7 * set)
        ribs.y += 0.50 * set
        hips.y += 0.18 * set
        bound(to: V(0.05, 0, 1.04), drive, height: 0.04, tuck: 0.03)
        reap(strike)
      case .tackle, .headbutt, .doubleEdge, .outrage, .rollout, .flail, .spark, .flameWheel, .waterfall, .bite,
        .peck, .skyAttack, .facade:
        // Nose first, elbows back, the whole barrel behind it.
        let peck = b.move == .peck || b.move == .bite
        let run = phase(t, 88, 126), again = phase(t, 128, 168)
        let hold = smooth(t, 96, 170) * before
        coil((pulse(t, 14, 52, 80, 100) + 0.55 * pulse(t, 146, 160, 164, 176)) * before)
        // Rakes the tooth of one clog through the grass, twice.
        let scuff = (pulse(t, 28, 38, 40, 52) + pulse(t, 52, 62, 64, 76)) * before
        foot[1] += V(0, 0.030, -0.12) * scuff
        toe[1] += 0.35 * scuff
        bound(to: V(0, 0, 0.42), run, height: 0.14)
        bound(to: V(0, 0, 0.78), again, height: 0.15)
        bound(to: V(0.02, 0, 0.98), drive, height: 0.06)
        arms(.trailing, max(hold, strike))
        ribs.x -= 0.20 * hold
        ribs += V(peck ? 0.42 : 0.50, 0, 0) * strike
        hips.x += 0.22 * strike
        if b.move == .bite { jaw += 0.42 * hold - 0.44 * strike }
        shift += V(0, -0.03, 0.10) * strike
        rock[1] = max(rock[1], 0.55 * strike)
        ears += strike
        billow += 0.4 * strike
      case .lowKick, .doubleKick, .stomp, .bodySlam:
        // The clog is the weapon. High on one tooth, then all of it at once.
        let heavy = b.move == .bodySlam || b.move == .stomp
        let run = phase(t, 100, 152)
        let raise = smooth(t, 146, 176) * before
        coil((pulse(t, 18, 60, 92, 112) + 0.3 * raise) * before)
        bound(to: V(0, 0, 0.80), run, height: heavy ? 0.42 : 0.20)
        arms(.wing, max(pulse(t, 96, 120, 140, 160) * before, raise))
        if heavy {
          bound(to: V(0, 0, 0.98), drive, height: 0.34, tuck: 0.12)
          let crush = pulse(h, delay - 1, delay + 1, delay + 5, delay + 14)
          coil(1.05 * crush)
          arms(.wing, strike)
          for i in 0..<2 { arm[i].upper.y += 0.55 * strike * (1 - crush) }
          billow += 0.9 * crush
        } else {
          foot[0] += V(-0.02, 0.17, -0.10) * raise
          toe[0] += 0.5 * raise
          ribs += V(-0.05, 0.20, 0.08) * raise
          bound(to: V(0.02, 0, 0.98), drive, height: 0.02, tuck: 0)
          let whip = snap * (1 - smooth(h, delay + 3, delay + 10))
          foot[0] += V(-0.03, b.move == .lowKick ? 0.10 : 0.24, 0.27) * whip
          toe[0] -= 0.75 * whip
          shift += V(-0.05, -0.03, -0.07) * whip
          hips += V(-0.24, -0.35, 0) * whip
          ribs += V(-0.32, 0.12, 0.08) * whip
          arms(.open, whip)
        }
      case .rockSmash, .strength, .focusPunch, .armThrust, .pound, .counter, .bide, .vitalThrow, .brickBreak,
        .karateChop, .skyUppercut:
        // Both fans shut to a hatchet and brought down through the guard.
        let rise = b.move == .skyUppercut || b.move == .counter
        let run = phase(t, 98, 156)
        let draw = smooth(t, 22, 78) * before
        coil((0.65 * smooth(t, 16, 70) * (1 - smooth(t, 98, 114)) + 0.70 * smooth(t, 150, 178)) * before)
        bound(to: V(0, 0, 0.80), run, height: rise ? 0.12 : 0.30)
        bound(to: V(0.02, 0, 0.98), drive, height: rise ? 0.16 : 0.05)
        if rise {
          arm[0].pull(.trailing, draw)
          arm[1].pull(.veil, 0.8 * draw)
          ribs += V(0.06, 0.52, 0) * draw
          reap(strike)
        } else {
          for i in 0..<2 {
            arm[i].pull(.skyward, draw)
            arm[i].fore += V(-0.20, 0, -0.62) * draw
            arm[i].palm += (V(-1, 0, 0) - arm[i].palm) * draw
            arm[i].spread -= 0.65 * draw
            arm[i].pull(.hatchet, strike)
          }
          ribs.x += -0.30 * draw + 0.52 * strike
          hips.x += 0.18 * strike
          shift += V(0, -0.075, 0.09) * strike
          rock[1] = max(rock[1], 0.5 * strike)
        }
        billow += 0.5 * strike
        ears += 0.7 * strike
      default:
        // The fan. Drawn up behind the ear, one long floating leap with the
        // cloak out behind, and the body unwinds through it.
        let rising = b.move == .cut || b.move == .furyCutter || b.move == .leafBlade
        let cross = b.move == .aerialAce || b.move == .dragonClaw || b.move == .wingAttack || b.move == .steelWing
        let spare = b.move == .falseSwipe
        let start: Float = cross ? 86 : 98
        let run = phase(t, start, 168)
        let draw = smooth(t, 16, 60) * before
        let hold = smooth(t, start + 6, 172) * before
        coil((0.45 * smooth(t, 16, 60) * (1 - smooth(t, start, start + 20))
          + 0.65 * pulse(t, start - 20, start - 4, start, start + 16) + 0.75 * smooth(t, 154, 178)) * before)
        bound(to: V(-0.06, 0, 0.80), run, height: cross ? 0.56 : 0.34, tuck: 0.10)
        bound(to: V(0.04, 0, 1.04), drive, height: 0.05, tuck: 0.03)
        ribs += V(rising ? 0.08 : -0.10, 0.44, 0) * draw
        hips.y += 0.18 * draw
        arm[0].pull(rising ? .trailing : .cocked, draw)
        if cross {
          arm[1].pull(.cocked, draw)
          ribs.y -= 0.40 * draw
        } else {
          arm[1].pull(.veil, 0.75 * draw * (1 - 0.6 * hold))
        }
        if rising {
          reap(strike)
        } else {
          fell(strike, both: cross)
          // The other fan comes back the other way while it is close.
          if !cross {
            let answer = pulse(h, delay + 3, delay + 8, delay + 10, delay + 18) * (spare ? 0.5 : 1)
            let ready = pulse(h, 0, delay, delay + 2, delay + 6)
            arm[1].pull(.cocked, 0.8 * ready)
            arm[1].pull(.felled, answer)
            ribs.y += 0.95 * answer
            hips.y += 0.36 * answer
            mane.y -= 0.5 * answer
          }
        }
      }
      bound(to: .zero, spring, height: 0.24)
      coil(0.70 * land)
      // No hit, no hold. Hop the approach back before the clock runs out.
      let abort = b.missed ? phase(b.age, 97, 142) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.15)
        ribs.y += 0.16 * arc(abort)
      }
    }

    mutating func fell(_ w: Float, both: Bool) {
      arm[0].pull(.felled, w)
      if both { arm[1].pull(.felled, w) } else { arm[1].pull(.trailing, 0.8 * w) }
      ribs += V(0.30, both ? 0 : -0.66, both ? 0 : -0.09) * w
      hips += V(0.12, both ? 0 : -0.30, 0) * w
      shift += V(0, -0.060, 0.09) * w
      rock[1] = max(rock[1], 0.55 * w)
      ears += 0.8 * w
      mane += V(0.12, both ? 0 : 0.40, 0) * w
      billow += 0.55 * w
      jaw += 0.12 * w
    }

    mutating func reap(_ w: Float) {
      arm[0].pull(.reaped, w)
      arm[1].pull(.trailing, 0.8 * w)
      ribs += V(-0.20, -0.62, 0.09) * w
      hips += V(-0.06, -0.32, 0) * w
      shift += V(0, 0.030, 0.09) * w
      rock[1] = max(rock[1], 0.6 * w)
      ears += 0.6 * w
      mane += V(0.10, 0.42, 0) * w
      billow += 0.55 * w
      jaw += 0.12 * w
    }

    // The forest dance. One clog, one tooth, two turns with the fans level,
    // and the cloak stands out like the skirt of a bell.
    mutating func whirl(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let bow = pulse(t, 5, 26, 32, 52) * w
      let wind = pulse(t, 34, 50, 54, 66) * w
      let round = smooth(t, 54, 134)
      let level = pulse(t, 52, 68, 116, 138) * w
      arms(.crossed, bow)
      ribs.x += 0.30 * bow
      ribs.y += 0.34 * wind
      coil(0.45 * wind)
      spin = 4 * .pi * round
      // Stands on the far clog while the near one is drawn up.
      foot[0] += V(-0.10, 0.20, -0.02) * level
      toe[0] += 0.65 * level
      rock[1] = max(rock[1], 0.12 * level)
      shift += V(-0.10, 0.030, 0) * level
      arms(.wing, level)
      arm[0].fore.y += 0.30 * level
      arm[1].fore.y -= 0.20 * level
      ribs.z += 0.07 * level
      billow += 1.25 * level
      mane.x += 0.34 * level
      let clack = pulse(t, 132, 139, 141, 152) * w
      let proud = pulse(t, 138, 154, 178, 206) * w
      coil(0.85 * clack)
      arm[0].pull(.skyward, proud)
      arm[1].pull(.open, proud)
      ribs += V(-0.13, -0.10, 0.05) * proud
      jaw += 0.18 * proud
    }

    // Weather, stone and storm. Asks the sky with one fan, then lets it fall.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 158 : 194
      let load = pulse(a, 8, 40, 54, 78) * w
      let raise = pulse(a, 46, 82, end - 16, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      coil(0.65 * load)
      arm[0].pull(.trailing, load)
      arm[1].pull(.behind, 0.7 * load)
      arm[0].pull(.skyward, raise)
      arm[1].pull(b.move == .sunnyDay ? .skyward : .veil, raise)
      // Stirs it, twice round.
      let stir = (a - 60) * 0.115
      arm[0].fore += V(0.30 * cos(stir), 0, 0.30 * sin(stir)) * raise
      shift += V(-0.02, 0.030, 0) * raise
      rock[0] = max(rock[0], 0.30 * raise)
      ribs += V(-0.30, -0.14, -0.10) * raise + V(0.34, -0.34, 0) * drop
      mane.x += 0.18 * raise
      billow += 0.45 * raise + 0.7 * drop
      arm[0].pull(.felled, drop)
      arm[1].pull(.open, 0.7 * drop)
      if b.move == .earthquake || b.move == .magnitude {
        // The clog drives it into the ground.
        foot[0].y += 0.20 * raise * (1 - drop)
        toe[0] += 0.4 * raise
      }
      shift += V(0, -0.080, 0.05) * drop
      jaw += 0.20 * drop
      ears += 0.5 * drop
    }

    // Pulls the cloak round itself and shuts both fans across the front. A
    // moment later it is all thrown open, unless the move is a quiet one.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.statusDuration
      let still = b.move == .calmMind || b.move == .meditate || b.move == .recover || b.move == .amnesia
      let lock = pulse(a, 10, 44, end - 96, end - 74) * w
      let burst = pulse(a, end - 88, end - 72, end - 44, end - 8) * w
      coil(0.60 * lock)
      arm[0].pull(.crossed, lock)
      arm[1].pull(still ? .crossed : .veil, lock)
      billow -= 0.75 * lock
      ribs.x += (still ? 0.24 : 0.10) * lock
      let shiver = sin(a * 0.83) * lock * smooth(a, 48, 92) * (still ? 0 : 1)
      ribs.z += 0.009 * shiver
      if still {
        shift.y += 0.010 * lock * sin(a * 0.052)
      } else {
        arms(.open, burst)
        ribs.x -= 0.24 * burst
        billow += 1.1 * burst
        mane.x += 0.22 * burst
        jaw += 0.22 * burst
      }
      shift.y += 0.022 * burst
      ears += 0.5 * lock
    }

    // Wind, leaves, shadow and bad manners.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let load = pulse(a, 8, 44, 60, 88) * w
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      switch b.move {
      case .leer, .taunt, .attract, .yawn, .confuseRay, .hypnosis, .thunderWave, .curse, .toxic, .flash:
        // Only the eyes over the leaves. Then the fan snaps down on a grin.
        let hide = pulse(a, 6, 34, 62, 92) * w
        arm[1].pull(.veil, hide)
        arm[0].pull(.behind, max(hide, 0.6 * out))
        coil(0.35 * hide)
        ribs += V(0.12, 0.10, 0) * hide
        arm[1].pull(.open, out)
        ribs += V(0.17, -0.12, -0.09) * out
        shift += V(0, -0.045, 0.080) * out
        jaw += 0.30 * out
        ears += 0.3 * hide
        arm[1].fold += 0.30 * sin(a * 0.30) * out * (b.move == .taunt || b.move == .attract ? 1 : 0.25)
        billow += 0.35 * out
      case .growl, .roar, .screech, .supersonic, .howl, .healBell:
        coil(0.7 * load)
        arms(.trailing, load)
        ribs += V(-0.16, 0, 0) * out
        arms(.open, out)
        shift += V(0, -0.045, 0.06) * out
        jaw += 0.55 * out
        ears += 0.7 * out
        let rasp = sin(a * 0.71) * out
        ribs += V(0.013, 0, 0.008) * rasp
        billow += 0.8 * out
      case .gust, .airCutter, .twister, .sandstorm, .sandAttack, .mudSlap, .sonicBoom, .blizzard:
        // Two great sweeps, out and back, with the feet nailed down.
        let one = smooth(a, 58, 84), two = smooth(a, 100, 124)
        let held = max(smooth(a, 20, 48) * w * (1 - smooth(a, 176, 210)) * (b.impact < 0 ? 1 : 0), shot)
        let side = 1 - 2 * one + 2 * two * (b.impact < 0 ? 1 : 0)
        coil(0.55 * held)
        ribs.y += 0.62 * side * held
        hips.y += 0.20 * side * held
        ribs.z += 0.06 * side * held
        let back = 0.5 + 0.5 * side
        arm[0].pull(.trailing, held * back)
        arm[0].pull(.felled, held * (1 - back))
        arm[1].pull(.felled, held * back)
        arm[1].pull(.trailing, held * (1 - back))
        for i in 0..<2 { arm[i].fore.y += 0.45 * held; arm[i].palm = simd_mix(arm[i].palm, V(0, -0.2, 1), V(repeating: 0.4 * held)); arm[i].spread += 0.35 * held }
        mane.y -= 0.55 * side * held
        billow += 0.6 * held
      case .solarBeam, .hyperBeam, .megaDrain, .gigaDrain, .absorb:
        // Leaves turned up to the light, then both cupped at the enemy.
        let drink = smooth(a, 14, 60) * w * (1 - out)
        arms(.skyward, drink)
        for i in 0..<2 { arm[i].palm += (V(0, -0.5, -0.9) - arm[i].palm) * 0.8 * drink; arm[i].fore.x += 0.35 * drink }
        ribs.x -= 0.24 * drink
        shift.y += 0.022 * drink
        arms(.thrust, out)
        for i in 0..<2 { arm[i].fold -= 0.40 * out }
        ribs.x += 0.12 * out
        coil(0.55 * out)
        billow += 0.3 * drink + 0.8 * out
        mane.x += 0.20 * out
      default:
        // Kept at the hip in shut leaves, then thrown off the open fan.
        coil(0.70 * load)
        arm[0].pull(.trailing, load)
        arm[1].pull(.veil, load)
        ribs.y += 0.42 * load
        arm[0].pull(.thrust, out)
        arm[1].pull(.trailing, 0.8 * out)
        arm[0].fold -= 0.35 * out
        ribs += V(0.10, -0.40, 0) * out
        hips.y -= 0.14 * out
        shift += V(0, -0.060, 0.060) * out
        billow += 0.7 * out
        mane += V(0.12, 0.20, 0) * out
        jaw += 0.14 * out
        ears += 0.5 * out
      }
    }

    // Sits down where it stands, clogs out in front, and nods off over
    // its own nose with the hair pooled round it.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let kneel = pulse(b.age, 8, 38, end - 38, end - 8) * w
      let lie = pulse(b.age, 26, 68, end - 62, end - 22) * w
      sit(kneel, lie)
      let sleep = pulse(b.age, 60, 96, end - 82, end - 52) * w
      let snore = sin(b.age * 0.072) * sleep
      ribs += V(0.16, -0.05, 0.06) * sleep
      ribs.x -= 0.022 * snore
      jaw += 0.05 + 0.04 * snore
    }

    // Knees go, then the seat of it hits the ground.
    mutating func sit(_ kneel: Float, _ down: Float) {
      shift.y += (-0.17 - shift.y) * kneel
      hips.x += (0.10 - hips.x) * kneel
      ribs.x += (0.18 - ribs.x) * kneel
      shift.y += (-0.322 - shift.y) * down
      shift.z += (-0.10 - shift.z) * down
      hips += (V(-0.16, 0.05, 0) - hips) * down
      ribs += (V(0.06, 0.06, 0) - ribs) * down
      let slack = Arm(
        upper: V(0.80, -0.50, 0.34), fore: V(0.72, -0.30, 0.62), palm: V(-0.1, -0.95, -0.3), fold: -0.10, spread: 0.1)
      arms(slack, max(0.6 * kneel, down))
      billow += (0.85 - billow) * down
      ears += (0.85 - ears) * down
      twitch *= 1 - down
      sat = max(sat, down)
      for i in 0..<2 { rock[i] *= 1 - down }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Not there. A turn of the cloak, and a laugh behind the fan.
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
          toe[i] += 0.4 * (arc(u) + arc(v))
        }
        let s: Float = moved.x < 0 ? 1 : -1
        ribs += V(0.02, 0.34 * s, 0.13 * s) * slip
        mane.y -= 0.60 * s * (arc(hop) - arc(back))
        billow += 0.7 * (arc(hop) + arc(back))
        arm[1].pull(.veil, slip)
        arm[0].pull(.behind, 0.8 * slip)
        shift.y -= 0.030 * slip
        jaw += 0.06 * slip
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
      let shrug = b.knockout ? 0 : pulse(t, 13, 20, 23, 33) * ease
      // Both fans in front like a door, eyes narrow above it.
      coil(0.42 * brace)
      arms(.crossed, 0.9 * max(brace, 0.85 * press))
      ribs.x += 0.05 * brace - 0.10 * press
      ears += 0.6 * max(brace, press)
      billow -= 0.35 * brace
      shift += V(0, -0.040, -0.035) * press
      mane.x += 0.20 * press
      // The door is broken in. Body first, hair a long way after.
      shift += V(-0.02, -0.050, -0.055) * blow
      hips += V(-0.12, 0.14, 0) * blow
      ribs += V(-0.40, 0.34, 0.15) * blow + V(-0.06, 0.10, 0.10) * toss
      arm[0].pull(.open, blow)
      arm[1].pull(.trailing, blow)
      rock[0] -= 0.28 * blow
      jaw += 0.34 * toss
      ears += 0.7 * toss
      mane += V(-0.10, -0.35, 0) * toss
      billow += 0.8 * toss
      // Straightens its cloak as though nothing had happened.
      coil(0.45 * shrug)
      arms(.open, 0.5 * shrug)
      ribs += V(0.10, -0.06, -0.07) * shrug
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, hold them, then walk home one clog at a time.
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
          foot[i].y = (0.080 * arc(u) + 0.070 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.035 * arc(out) * hop + air
        for i in 0..<2 { foot[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Teeters on the clogs, puts up one last fan, and the strings are cut.
    mutating func faint(_ t: Float) {
      let teeter = pulse(t, 7, 12, 15, 22)
      let last = pulse(t, 9, 16, 20, 27)
      rock[0] += 0.22 * teeter
      rock[1] -= 0.20 * teeter
      ribs.z -= 0.13 * teeter
      arm[0].pull(.skyward, 0.8 * last)
      ribs.x -= 0.12 * last
      let drop = phase(t, 21, 33)
      sit(smooth(t, 14, 25), drop * drop * (3 - 2 * drop))
      let thud = arc(phase(t, 32, 41))
      shift.y += 0.022 * thud
      billow += 0.35 * thud
      // Then only the head goes on falling.
      let bow = smooth(t, 34, 47)
      ribs += V(0.34, -0.08, 0.16) * bow
      jaw += 0.10 * bow
      for i in 0..<2 { arm[i].spread -= 0.35 * bow; arm[i].fore.y -= 0.25 * bow }
    }

    // Over a beaten opponent it fans itself. For the trainer it goes straight
    // up in the air, turns once inside the cloak and lands with a clack.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let sink = pulse(t, 0, 9, 11, 17) * w
        let u = phase(t, 13, 38)
        let leap = arc(u) * w
        let land = pulse(t, 35, 41, 43, 54) * w
        let show = pulse(t, 41, 53, 64, 80) * w
        coil(sink)
        arms(.trailing, sink)
        spin = 2 * .pi * smooth(t, 13, 38) * (w > 0 ? 1 : 0)
        track.y += 0.44 * leap
        foot[0].y += 0.54 * leap
        foot[1].y += 0.50 * leap
        toe[0] += 0.7 * leap
        toe[1] += 0.5 * leap
        let out = pulse(t, 11, 20, 30, 42) * w
        arms(.wing, out)
        billow += 1.0 * out
        coil(0.90 * land)
        arm[0].pull(.skyward, show)
        arm[1].pull(.open, show)
        ribs += V(-0.17, -0.12, 0.07) * show
        rock[0] -= 0.25 * pulse(t, 52, 56, 57, 62) * w
        jaw += 0.36 * show
        ears -= 0.15 * show
        billow += 0.4 * show
      } else {
        let proud = pulse(t, 6, 22, 60, 78) * w
        var paddle = Arm.reaped
        paddle.upper = V(0.62, 0.02, 0.76)
        paddle.fore = V(0.02, 0.62, 0.78)
        paddle.palm = V(-0.45, 0.35, -0.8)
        paddle.spread = 0.25
        paddle.fold = 0.18 + 0.42 * sin(t * 0.33)
        arm[0].pull(paddle, proud)
        arm[1].pull(.behind, proud)
        shift.y += 0.022 * proud
        ribs += V(-0.17, 0.10, 0.05) * proud
        let laugh = proud * sin(t * 0.62) * smooth(t, 26, 34)
        ribs.x += 0.014 * laugh
        shift.y += 0.006 * laugh
        jaw += (0.22 + 0.08 * sin(t * 0.62)) * proud
      }
    }

    // Out of the ball as a bundle of hair, down on both teeth, then open.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -17, 0)
      coil(1.0 * tuck)
      arms(.crossed, tuck)
      billow -= 0.8 * tuck
      for i in 0..<2 { foot[i].y += (0.15 - 0.03 * Float(i)) * tuck; toe[i] += 0.5 * tuck }
      let land = pulse(t, -4, 1, 4, settle + 2)
      coil(1.10 * land)
      ribs.x += 0.14 * land
      arm[0].pull(.trailing, land)
      arm[1].pull(.veil, land)
      let flare = pulse(t, settle + 1, settle + 13, settle + 18, settle + 36)
      arms(.open, flare)
      ribs.x -= 0.16 * flare
      billow += 1.0 * flare
      mane.x += 0.18 * flare
      jaw += 0.22 * flare
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Ears,
  // leaves and mane are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
    var cast = false
    var tick = 0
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
    out.tick = event.tick
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Two planted feet allow the hips a
    // quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.45 * tanh(root.yaw * motion / 0.45)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly || (b.move == .faintAttack && !b.missed) {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .swordsDance || b.move == .dragonDance || b.move == .rapidSpin {
          out.yaw = 0
          out.stance.whirl(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.stance.track = moved
          for i in 0..<2 { out.stance.foot[i] = moved * (i == 0 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .fireBlast, .sheerCold, .rockSlide, .earthquake, .magnitude:
            out.stance.portend(b, weight)
          case _ where b.targetsSelf && b.move != .howl && b.move != .healBell:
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
    guard joints.count == 59, joints[0].name.hasSuffix("Head"), joints[5].name.hasSuffix("Feeler5"),
      joints[48].name.hasSuffix("Hips"), joints[55].name == "LMane1", joints[58].name == "RMane2"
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
      let spin = Q(angle: near * now.stance.spin, axis: up)
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up) * spin
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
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

  // The lowest point of a clog standing at a given angle: the four corners of
  // its tooth, then the toe and heel of the plank. Bind space, left foot.
  private static let clog: [V] = [
    V(0.193, 0.430, 0.057), V(0.397, 0.430, 0.057), V(0.193, 0.430, -0.052), V(0.397, 0.430, -0.052),
    V(0.200, 0.553, 0.228), V(0.390, 0.553, 0.228), V(0.200, 0.553, -0.140), V(0.390, 0.553, -0.140),
  ]

  // Points of the mane that would meet the ground first, link by link. The
  // cloak is a thick pillow of hair, so its lining leads.
  private static let hem: [[V]] = [
    [],
    [V(0, 0.80, -0.02), V(0, 0.70, -0.06), V(0.36, 0.74, -0.24)],
    [V(0, 0.60, -0.09), V(0, 0.50, -0.11), V(0.36, 0.55, -0.26)],
    [V(0, 0.40, -0.17), V(0, 0.28, -0.30), V(0.35, 0.32, -0.30)],
    [V(0, 0.15, -0.40), V(0, 0.00, -0.49), V(0.17, 0.07, -0.41), V(0.32, 0.16, -0.34)],
  ]

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ parent: Int? = nil) {
      let pivot = j[i].pivot
      let host = parent ?? j[i].parent
      m[i] = transform(q, pivot, host < 0 ? pivot : point(m[host], pivot))
    }
    attach(48, hips)
    attach(0, ribs)

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let rush = max(-1, min(1, v0.z * 12))
    let slide = max(-1, min(1, v0.x * 12))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let bounce = max(-0.5, min(0.6, -sink * 9))
    let swing = (late.stance.ribs - p.ribs) * angles
    let sweep = (later.stance.ribs - p.ribs) * angles
    let spun = max(-0.7, min(0.7, (late.stance.spin - p.spin) * near * 0.6))

    // The jaw is hung well back, so the whole chin drops with it.
    attach(45, ribs)
    let gape = max(-0.16, min(0.60, p.jaw))
    attach(46, ribs * turn(V(0.42 * gape, 0, 0)))
    attach(47, ribs * turn(V(-0.10 * max(0, gape), 0, 0)))

    // Ears pin with temper. The near one twitches on its own.
    let pin = max(-0.3, min(1.1, p.ears + 0.4 * max(0, rush)))
    for (k, s) in [(11, Float(1)), (28, Float(-1))] {
      let flick = s == near ? p.twitch : 0
      let ear = ribs * turn(V(
        -0.26 * pin + 0.10 * bounce + 0.35 * swing.x, s * -0.20 * pin + 0.35 * swing.y,
        -s * (0.16 * pin + 0.26 * flick) + 0.3 * swing.z))
      attach(k, ear)
      attach(k + 1, ear * turn(V(
        -0.14 * pin + 0.14 * bounce + 0.5 * swing.x, 0.45 * swing.y, -s * (0.05 * pin + 0.18 * flick) + 0.4 * swing.z)))
    }
    // Crest and beard. Small, stiff, and late.
    let bristle = max(0, min(1.2, p.billow)) * 0.10
    for (k, soft) in [(6, Float(0.35)), (7, 0.45), (8, 0.55), (9, 0.6)] {
      attach(k, ribs * turn(V(
        soft * (0.7 * swing.x + 0.16 * bounce) - bristle, soft * 0.6 * swing.y, soft * 0.5 * swing.z)))
    }
    attach(10, ribs * turn(V(0.6 * swing.x + 0.16 * bounce - 1.4 * bristle, 0.5 * swing.y, 0.4 * swing.z)))
    for (a, b, s) in [(13, 14, Float(1)), (30, 31, Float(-1))] {
      attach(a, ribs * turn(V(0.4 * swing.x + 0.10 * bounce, 0.4 * swing.y, s * (0.8 * bristle + 0.10 * bounce) + 0.3 * swing.z)))
      attach(b, ribs * turn(V(0.5 * swing.x - 0.05 * rush, 0.3 * swing.y, s * 0.05 * bounce + 0.4 * swing.z)))
    }

    // Legs first: they decide how low the body may ride.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = V(p.shift.x * near, p.shift.y - sole + p.track.y / size, p.shift.z)
    var feet = [(V, Q)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 49 : 52
      let base = j[k + 2].pivot
      let excursion = (p.foot[i] - p.track) * V(1, 0, 1) / size
      let print = V(base.x + s * 0.020, 0, base.z + (i == 0 ? 0.050 : -0.055))
      let height = max(0, p.foot[i].y) / size
      let planted = 1 - smooth(height, 0, 0.1)
      let tip = p.rock[i] * planted + p.toe[i] * (1 - planted)
      let stand = turn(V(tip - 1.30 * p.sat, 0.12 * s * (1 + 1.4 * p.sat) - now.yaw * planted, 0))
      // Turn over the front or back edge of the tooth, which stays put.
      var low: Float = 0
      for q in clog { low = min(low, stand.act(q * V(s, 1, 1) - base).y) }
      let edge = V(0, sole - base.y, tip > 0 ? 0.054 : -0.049)
      let swivel = Q(angle: 0.12 * s, axis: up)
      let creep = (swivel.act(edge) - stand.act(edge)) * V(1, 0, 1) * (1 - p.sat)
      var ankle = yaw.act(print + excursion * V(near, 0, 1)) + creep * planted
      ankle.y = height - low
      // Sat down, the legs go out in front.
      ankle += V(s * 0.045, 0, 0.20 + (i == 0 ? 0.03 : -0.02)) * p.sat
      let socket = point(m[48], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(base - j[k + 1].pivot) - 0.003
      let flat = (ankle - socket - center) * V(1, 0, 1)
      if length(flat) > total * 0.90 { ankle -= flat * (1 - total * 0.90 / length(flat)) }
      let run = length((ankle - socket - center) * V(1, 0, 1))
      let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, stand))
    }
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 49 : 52
      let (ankle, stand) = feet[i]
      let hip = point(m[48], j[k].pivot)
      let target = ankle - center
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.012, min(thigh + shin - 0.001, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let knee = hinge(hip, end, thigh, shin, V(s * 0.75, 0.35 * p.sat, 1))
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(stand, j[k + 2].pivot, target)
    }

    // Arms, in the body frame. The leaves trail the wrist by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 15 : 32
      let side = V(s, 1, 1)
      var a = p.arm[i]
      a.pull(late.stance.arm[i], 0.22)
      let before = late.stance.arm[i]
      let upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      let axis = V(s, 0, 0)
      attach(k, ribs)
      let plain = Q(from: axis, to: upper)
      let drag = normalize(before.fore * side) - fore
      let palm = a.palm * side
      let lag = max(-0.6, min(0.6, dot(drag, normalize(palm)) * 0.8))
      var fold = a.fold - lag
      var hand = ribs
      // Leaves may brush the grass but never go through it.
      for pass in 0..<6 {
        let twist = grip(fore, palm, s)
        let bend = Q(from: upper, to: fore) * plain
        var roll = bend.inverse * twist
        if roll.real < 0 { roll = Q(vector: -roll.vector) }
        let share = simd_slerp(Q(angle: 0, axis: up), roll, 0.40)
        attach(k + 1, ribs * plain * share)
        attach(k + 2, ribs * simd_slerp(bend * share, twist, 0.5))
        hand = ribs * twist * Q(angle: -s * fold, axis: forward)
        attach(k + 3, hand)
        let low = min(
          point(m[k + 3], V(s * 1.268, 1.306, 0.086)).y, point(m[k + 3], V(s * 1.02, 1.30, 0.443)).y,
          point(m[k + 3], V(s * 1.02, 1.30, -0.271)).y)
        let deep = 0.030 - low - center.y
        if deep <= 0 || pass == 5 { break }
        fore = normalize(ribs.inverse.act(ribs.act(fore) + up * (deep * 1.7)))
        fold *= 0.6
      }
      // Three blades. Spread turns the outer two in the plane of the fan,
      // and every blade bends back along its length when the hand is quick.
      let spread = max(-0.62, min(0.45, a.spread))
      let whip = max(-0.40, min(0.40, 0.55 * lag))
      for (n, turnIn) in [(4, Float(0)), (7, Float(-1)), (10, Float(1))] {
        var q = hand * Q(angle: s * turnIn * spread, axis: up)
        // Shut blades lie one over another.
        q = q * Q(angle: s * -turnIn * 0.10 * max(0, -spread), axis: forward)
        for link in 0..<3 {
          let along = n == 4 ? axis : normalize(j[k + n + 1].pivot - j[k + n].pivot)
          let across = normalize(cross(along, up)) * s
          q = q * Q(angle: whip * (0.35 + 0.25 * Float(link)) * s, axis: across * s)
          attach(k + n + link, q)
        }
      }
    }

    // The mane. Each link hangs a little freer than the one above, is blown
    // back by the run, turns late, and then lies along the ground as far as
    // it has to. Only the needed tilt is added, so contact is exact.
    let flying = max(-0.25, min(1.15, 0.62 * max(0, rush) - 0.12 * max(0, -rush) + 0.55 * max(0, bounce) + p.mane.x))
    var pitch: Float = 0
    for n in 0..<5 {
      let i = n + 1, f = Float(n)
      let free = [Float(0.12), 0.45, 0.72, 0.9, 1][n]
      let hang: Float = [0, 0.02, 0.05, 0.10, 0.16][n]
      let wave = 0.035 * (p.billow + 0.3) * sin(6.2 * (Float(now.tick % 6000) / 60) * 0.32 - 0.9 * f)
      var tilt = p.ribs.x * (1 - free) + hang + flying * (0.30 + 0.17 * f) + wave * free
        + (0.25 + 0.25 * f) * 0.5 * sweep.x + 0.10 * surge * free
      // It rests on the back of the legs, never between them.
      tilt = max(tilt, min(p.ribs.x, -0.06))
      let turnBy = p.ribs.y * near + (0.12 + 0.13 * f) * sweep.y + near * p.mane.y * (0.25 + 0.25 * f) + spun * (0.3 + 0.2 * f)
      let bank = p.ribs.z * near * (1 - free) + (0.10 + 0.10 * f) * (sweep.z - near * slide)
      if n == 0 {
        pitch = tilt
        attach(1, turn(V(tilt, turnBy, bank)), 0)
        continue
      }
      let start = point(m[i - 1], j[i].pivot)
      let room = [Float(0), 0.235, 0.185, 0.100, 0][n]
      func clear(_ a: Float) -> Bool {
        let q = turn(V(a, turnBy, bank))
        if n < 4 && (start + q.act(j[i + 1].pivot - j[i].pivot)).y + center.y < room { return false }
        for g in hem[n] where (start + q.act(g - j[i].pivot)).y + center.y < (n == 4 ? 0.036 : 0.014) { return false }
        return true
      }
      // Neighbouring links never fold sharper than hair can.
      tilt = max(tilt, pitch - 0.75)
      if !clear(tilt) {
        var a = tilt, b = max(tilt, 1.95)
        for _ in 0..<9 {
          let c = (a + b) / 2
          if clear(c) { b = c } else { a = c }
        }
        tilt = b
      }
      pitch = tilt
      attach(i, turn(V(tilt, turnBy, bank)))
    }
    let billow = max(-0.9, min(1.5, p.billow + 0.45 * max(0, bounce) + 0.25 * abs(spun)))
    for (k, s) in [(55, Float(1)), (57, Float(-1))] {
      let drawn = 0.34 * billow + (billow > 0 ? 0 : 0.10 * billow)
      let lift = 0.10 * max(0, billow)
      let two = Q(m[2]), four = Q(m[4])
      attach(k, two * turn(V(lift, s * 0.16 * billow + 0.10 * sweep.y, s * drawn + 0.12 * sweep.z)), 2)
      attach(k + 1, four * turn(V(lift * 0.6, s * 0.12 * billow + 0.16 * sweep.y, s * drawn * 1.25 + 0.16 * sweep.z)), 4)
    }

    var base = frame
    base.columns.0 *= size
    base.columns.1 *= size
    base.columns.2 *= size
    base.columns.3 += base * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
