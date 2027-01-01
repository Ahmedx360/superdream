import simd

// National #315, Emerald 363, on the 42 joint bind from skin315.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near rose always leads.
// Roselia is a dancer who fences. She stands on two points and never on a
// sole, so she travels in clean leaps, turns on one toe and hates a scuffle.
// The roses are most of her weight: they arrive last and settle slowly.
enum RoseliaRig {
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

  // Directions in the chest frame, +X outward. The rose has its own, which is
  // where the flower looks. Open spreads the corolla, negative furls it.
  private struct Arm {
    var upper, fore, rose: V
    var open: Float = 0

    static let offer = Arm(upper: V(0.66, -0.62, 0.42), fore: V(0.42, -0.02, 0.90), rose: V(0.30, 0.45, 0.84))
    static let trail = Arm(upper: V(0.86, -0.42, -0.30), fore: V(0.92, 0.10, -0.36), rose: V(0.70, 0.66, -0.26))
    static let wide = Arm(upper: V(0.98, 0.10, 0.10), fore: V(0.92, 0.34, 0.18), rose: V(0.80, 0.56, 0.20), open: 0.3)
    static let crown = Arm(upper: V(0.80, 0.36, 0.48), fore: V(0.40, 0.84, 0.36), rose: V(0.02, 0.96, 0.28), open: 0.6)
    static let lunge = Arm(upper: V(0.34, 0.02, 0.94), fore: V(0.08, 0.06, 1), rose: V(-0.02, 0.02, 1), open: -0.4)
    static let cast = Arm(upper: V(0.60, 0.02, 0.80), fore: V(0.36, 0.10, 0.93), rose: V(0.10, 0.16, 0.98), open: 1)
    static let wound = Arm(upper: V(0.76, 0.02, -0.65), fore: V(0.62, 0.34, -0.70), rose: V(0.30, 0.78, -0.55))
    static let across = Arm(upper: V(0.56, 0.02, 0.83), fore: V(-0.70, 0.24, 0.67), rose: V(-0.82, 0.44, 0.36), open: -0.3)
    static let sniff = Arm(upper: V(0.70, -0.44, 0.56), fore: V(0.02, 0.10, 0.99), rose: V(-0.30, 0.86, 0.30), open: 0.4)
    // Keep the bowl below the eyes, with its opening turned back to her.
    static let cup = Arm(upper: V(0.52, -0.66, 0.54), fore: V(-0.12, -0.36, 0.93), rose: V(-0.32, 0.74, 0.58), open: -0.24)
    static let heart = Arm(upper: V(0.66, -0.72, 0.24), fore: V(-0.34, -0.12, 0.93), rose: V(-0.34, 0.62, 0.70), open: 0.1)
    static let high = Arm(upper: V(0.62, 0.16, 0.77), fore: V(-0.10, 0.62, 0.78), rose: V(-0.20, 0.86, 0.46), open: -0.5)
    static let low = Arm(upper: V(0.62, -0.46, 0.64), fore: V(-0.36, -0.02, 0.93), rose: V(-0.62, 0.20, 0.76), open: -0.5)
    static let limp = Arm(upper: V(0.72, -0.68, 0.10), fore: V(0.40, -0.88, 0.24), rose: V(0.24, -0.88, 0.40), open: -0.7)
    static let strewn = Arm(upper: V(0.92, 0.20, 0.10), fore: V(0.90, 0.42, 0.10), rose: V(0.92, 0.36, 0.16), open: -0.6)
    static let shower = Arm(upper: V(0.62, 0.34, 0.70), fore: V(0.28, 0.42, 0.86), rose: V(0.08, -0.62, 0.78), open: 1)
    static let brow = Arm(upper: V(0.74, 0.40, 0.54), fore: V(-0.26, 0.80, 0.54), rose: V(-0.82, 0.52, 0.22), open: -0.4)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      rose += (b.rose - rose) * w
      open += (b.open - open) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    // Free leg, carried in the turning body. A pointed toe leads the shin.
    var toe = [V.zero, V.zero]
    var spin: Float = 0
    var shift = V(0, -0.010, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0, 0.12, 0)
    var ribs = V(-0.03, 0.16, 0)
    var face = V(0.01, -0.06, 0)
    var arm = [Arm.offer, Arm.trail]
    var hem: Float = 0
    var crest: Float = 0
    var kneel: Float = 0
    var flat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 643)
      let cycle = Float(tick % 107) / 107
      let breath = smooth(cycle, 0, 0.44) * (1 - smooth(cycle, 0.52, 0.97))
      let calm = 0.3 + 0.7 * quiet
      ribs.x -= 0.035 * breath * calm
      face.x += 0.022 * breath * calm
      shift.y += 0.005 * breath * calm
      crest += 0.22 * breath * calm
      hem += 0.05 * breath * calm
      arm[0].upper.y += 0.10 * breath * calm
      arm[0].open += 0.30 * breath * calm
      arm[1].upper.y += 0.14 * breath * calm
      arm[1].open += 0.24 * breath * calm

      // Load the forward point first. The stem stops under her chin before
      // the flower opens. Let it stay open as she looks back up.
      let lean = pulse(t, 84, 118, 160, 202) * quiet
      let lift = pulse(t, 96, 132, 174, 218) * quiet
      let scent = pulse(t, 126, 152, 158, 182) * quiet
      let bloom = pulse(t, 132, 160, 178, 212) * quiet
      shift += V(0.012, -0.006, 0.013) * lean
      hips.z -= 0.035 * lean
      ribs += V(0.055, -0.08, -0.05) * lean - V(0.08, 0, 0) * scent
      face += V(0.13, 0.26, 0.08) * lift - V(0.12, 0.08, 0) * scent
      arm[0].pull(.cup, lift)
      arm[0].open += 1.10 * bloom
      arm[1].pull(.wide, 0.22 * lean)
      crest += 0.32 * scent
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func guarded(_ w: Float) {
      arm[0].pull(.high, w)
      arm[1].pull(.low, w)
    }

    // Demi-plié. There is not much leg, so the ribs help.
    mutating func sink(_ w: Float) {
      shift += V(0, -0.052, -0.004) * w
      ribs.x += 0.10 * w
      face.x -= 0.05 * w
      hem += 0.20 * w
    }

    // Near point under the body, far toe drawn up to the knee.
    mutating func balance(_ w: Float) {
      toe[0] += V(-0.034, 0, -0.045) * w
      toe[1] += V(-0.006, 0.072, 0.052) * w
      shift += V(-0.002, 0.008, 0) * w
    }

    // One leap between two prints. The legs split and close again, and the
    // body keeps an even speed in the air.
    mutating func leap(to end: V, _ u: Float, height: Float, split: Float = 1) {
      guard u > 0 else { return }
      let fly = arc(u), gap = end - track
      let way: Float = gap.z >= 0 ? 1 : -1
      let run = u + 0.12 * sin(2 * .pi * u) / 2
      track += gap * run
      track.y += height * fly
      for i in 0..<2 {
        foot[i] += gap * run
        foot[i].y += (height + (i == 0 ? 0.012 : 0.022)) * fly
      }
      let open = pulse(u, 0, 0.36, 0.62, 1) * split
      toe[0] += V(0, 0.050, 0.120 * way) * open
      toe[1] += V(0, 0.045, -0.140 * way) * open
      ribs.x += 0.08 * way * fly * split
      hem += 0.35 * open
      crest -= 0.35 * fly
    }

    // MARK: Contact

    // Rose to the lips, then the point is shown. Every duel starts like this.
    mutating func salute(_ t: Float, _ w: Float) {
      let kiss = pulse(t, 8, 32, 42, 60) * w
      let show = pulse(t, 46, 62, 74, 92) * w
      arm[0].pull(.sniff, kiss)
      arm[1].pull(.trail, max(kiss, show))
      face += V(0.12, 0.26, 0.05) * kiss
      ribs.x -= 0.04 * kiss
      arm[0].pull(.lunge, show)
      ribs.y -= 0.22 * show
      hips.y -= 0.10 * show
      sink(0.35 * show)
    }

    mutating func duel(_ b: BattleBeat, _ wait: Float) {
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
      let strike = snap * (1 - smooth(h, delay + 5, delay + 14))
      let set = smooth(t, 152, 178) * before
      let quick = b.move == .quickAttack || b.move == .pursuit || b.move == .fakeOut || b.move == .faintAttack
      if quick {
        // No salute. Three flat cross-lane bounds, and she is already there.
        leap(to: V(-0.30, 0, 0.34), phase(t, 62, 88) * wait, height: 0.05)
        leap(to: V(0.26, 0, 0.66), phase(t, 92, 118) * wait, height: 0.05)
        leap(to: V(0, 0, 0.98), phase(t, 122, 148) * wait, height: 0.05)
        let bank = pulse(t, 62, 74, 78, 92) - pulse(t, 92, 104, 108, 122)
        ribs.z += 0.22 * bank * before
        arms(.trail, 0.8 * pulse(t, 40, 62, 140, 160) * before)
        sink(0.7 * pulse(t, 30, 54, 58, 66) * before)
      } else {
        salute(t, before)
        let one = phase(t, 92, 121), two = phase(t, 128, 158)
        sink(0.85 * pulse(t, 80, 89, 91, 97) * before + 0.75 * pulse(t, 118, 123, 125, 132) * before)
        leap(to: V(0.02, 0, 0.48), one * wait, height: 0.13)
        leap(to: V(0, 0, 0.98), two * wait, height: 0.17)
        let air = arc(one) + arc(two)
        arm[0].pull(.cast, 0.55 * air * before)
        arm[1].pull(.wide, 0.80 * air * before)
        face.x -= 0.06 * air * before
      }
      sink(0.7 * set)

      switch b.move {
      case .tackle, .headbutt, .doubleEdge, .facade, .quickAttack, .pursuit, .outrage, .flail, .bodySlam,
        .rollout, .spark, .flameWheel, .waterfall, .rapidSpin, .astonish, .fakeOut, .faintAttack:
        // A pirouette that does not stop for whoever is in the way. The arms
        // are drawn in to wind it and let out to hit.
        guarded(0.7 * set)
        spin -= 0.55 * set
        leap(to: V(0.02, 0, 1.30), drive * (h >= 0 ? 1 : 0), height: 0.07, split: 0.2)
        let left = 1 - phase(h, 0, delay + 13)
        let whirl = 1 - left * left
        spin += (2 * .pi * 2) * whirl * (h >= 0 ? 1 : 0) - 0.55 * snap * (1 - whirl)
        let flung = pulse(h, 0, delay - 1, delay + 5, delay + 14)
        arms(.wide, flung)
        balance(pulse(h, 0, delay - 1, delay + 6, delay + 12))
        hem += 0.8 * flung
        crest -= 0.8 * flung
        ribs.x += 0.10 * flung
      case .cut, .scratch, .furyCutter, .falseSwipe, .aerialAce, .dragonClaw, .leafBlade, .wingAttack, .steelWing,
        .karateChop, .brickBreak, .knockOff:
        // Backhand from the far hip, then the other rose follows it through.
        arm[0].pull(.across, set)
        arm[1].pull(.trail, set)
        ribs.y -= 0.60 * set
        hips.y -= 0.24 * set
        face.y += 0.34 * set
        leap(to: V(0.02, 0, 1.20), drive, height: 0.05, split: 0.5)
        let first = pulse(h, 0, delay, delay + 2, delay + 9)
        let second = pulse(h, delay + 1, delay + 6, delay + 9, delay + 17)
        arm[0].pull(.wide, first)
        arm[0].upper.z += 0.35 * first
        arm[0].fore.z += 0.30 * first
        arm[1].pull(.across, second)
        arm[0].pull(.wound, second)
        ribs += V(0.12, 0.62, 0.05) * first + V(0.16, -0.62, -0.06) * second
        hips.y += 0.24 * first - 0.22 * second
        face.y += -0.30 * first + 0.24 * second
        hem += 0.3 * (first + second)
      case .lowKick, .doubleKick, .stomp:
        // The leg unfolds from the knee. Arms stay exactly where they were.
        arms(.wide, 0.8 * set)
        balance(0.7 * set)
        leap(to: V(0.02, 0, 1.32), drive, height: 0.04, split: 0.2)
        let kick = snap * (1 - smooth(h, delay + 4, delay + 13))
        toe[1] += V(-0.02, 0.150, 0.165) * kick
        shift += V(0, 0, -0.030) * kick
        hips += V(-0.42, -0.20, 0) * kick
        ribs += V(-0.40, 0, 0) * kick
        face.x += 0.10 * kick
        arms(.wide, kick)
        hem += 1.1 * kick
      default:
        // The lunge. Far rose thrown high behind, near rose at the end of one
        // straight line that starts in the back toe.
        let flurry = b.move == .armThrust
        let both = b.move == .strength || b.move == .rockSmash || b.move == .skyUppercut
        arm[0].pull(.wound, set)
        arm[1].pull(both ? .wound : .cast, (both ? 1 : 0.5) * set)
        arm[1].open -= 1.2 * set
        ribs += V(-0.05, both ? 0 : 0.52, 0) * set
        face.y -= (both ? 0 : 0.30) * set
        leap(to: V(0.02, 0, 1.16), drive, height: 0.03, split: 0.3)
        toe[0] += V(0, 0, 0.045) * strike
        toe[1] += V(0, 0, -0.095) * strike
        shift += V(0, -0.030, 0.050) * strike
        hips += V(0.10, -0.30, 0) * strike
        ribs += V(0.24, both ? 0 : -0.62, 0) * strike
        face += V(-0.04, both ? 0 : 0.40, 0) * strike
        arm[0].pull(.lunge, strike)
        arm[1].pull(both ? .lunge : .wound, strike)
        if flurry {
          let again = pulse(h, delay + 3, delay + 6, delay + 7, delay + 11)
          arm[0].pull(.wound, 0.7 * again)
          arm[1].pull(.lunge, again)
          ribs.y += 0.9 * again
        }
        // The rose bursts open on the touch.
        let burst = pulse(h, delay - 1, delay + 1, delay + 4, delay + 14)
        arm[0].open += 2.1 * burst
        if both { arm[1].open += 2.1 * burst }
        hem += 0.4 * strike
        crest -= 0.5 * strike
      }

      // Home in one high turning leap, and a small curtsey on the mark.
      let home = phase(h, delay + 8, 32)
      sink(0.7 * pulse(h, delay + 4, delay + 7, delay + 8, delay + 11))
      leap(to: .zero, home, height: 0.30, split: 0.5)
      let twist = smooth(home, 0.08, 0.92)
      spin -= 2 * .pi * twist * (h >= 0 && home < 1 ? 1 : 0)
      arms(.crown, 0.75 * pulse(home, 0, 0.25, 0.60, 1))
      sink(0.55 * pulse(h, 31, 34, 34, 38))
      let abort = b.missed ? phase(b.age, 97, 142) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        leap(to: .zero, abort, height: 0.20)
        arms(.wide, 0.6 * arc(abort))
        if b.missed {
          // Overbalances on one point first, arms wheeling.
          let teeter = pulse(b.age, 60, 74, 88, 98)
          ribs.x += 0.20 * teeter
          ribs.z += 0.10 * sin(b.age * 0.45) * teeter
          arms(.wide, teeter)
        }
      }
    }

    // MARK: Across the lane

    // Thorns and seeds, flicked from alternate roses.
    mutating func volley(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = max(0, b.impact)
      let draw = pulse(t, 5, 26, 30, 42) * w
      arm[0].pull(.wound, draw)
      arm[1].pull(.across, 0.8 * draw)
      ribs += V(-0.10, 0.36, 0) * draw
      face.y -= 0.22 * draw
      sink(0.6 * draw)
      let hold = smooth(t, 32, 44) * w * (1 - max(smooth(b.impact, 4, 22), smooth(t, 214, 250)))
      arms(.cast, hold)
      arms(.cast, 0)
      shift += V(0, -0.018, 0.012) * hold
      ribs.x += 0.10 * hold
      for i in 0..<2 {
        let beat = (t + h + (i == 0 ? 0 : 7)).truncatingRemainder(dividingBy: 14)
        let kick = pulse(beat, 0, 2, 3, 12) * hold
        arm[i].open += (0.5 * kick - 0.9) * hold
        arm[i].upper.z -= 0.34 * kick
        arm[i].fore.y += 0.26 * kick
        arm[i].rose.y += 0.40 * kick
        ribs.y += (i == 0 ? 0.13 : -0.13) * kick
        crest += 0.25 * kick
      }
      let blow = pulse(b.impact, 14, 22, 26, 36)
      arm[0].pull(.sniff, blow)
      face += V(0.06, 0.24, 0) * blow
    }

    // Both roses open like mouths and the far light runs down the stems.
    mutating func drink(_ b: BattleBeat, _ w: Float) {
      let long = b.move == .absorb, giga = b.move == .gigaDrain
      let t = b.age, h = b.impact
      let take: Float = long ? 54 : giga ? 19 : 16
      let hold = w * (1 - smooth(h, 0, long ? 24 : 10))
      let curl = pulse(t, 4, long ? 44 : 24, long ? 51 : 27, long ? 88 : 46) * hold
      let reach = smooth(t, long ? 48 : 26, long ? 102 : 62) * hold
      guarded(curl)
      sink(0.8 * curl)
      face.x += 0.20 * curl
      arms(.cast, reach)
      ribs.x += (giga ? 0.20 : 0.13) * reach
      shift.z += (giga ? 0.040 : 0.022) * reach
      toe[1].z -= (giga ? 0.075 : 0.045) * reach
      // A swallow travels up one arm and then the other.
      let sip = (t + max(0, h)) * (giga ? 0.10 : 0.14)
      for i in 0..<2 {
        let gulp = 0.5 + 0.5 * sin(sip + (i == 0 ? 0 : .pi))
        arm[i].open += (0.5 * gulp + 0.15) * reach
        arm[i].fore.y += 0.10 * gulp * reach
      }
      crest += 0.5 * sin(sip) * reach
      let pull = pulse(h, 0, long ? 13 : 6, long ? 23 : 8, take)
      arms(.wound, 0.45 * pull)
      ribs.x -= 0.26 * pull
      shift.z -= 0.035 * pull
      // Gathered to the chest, held, and then the whole plant feels it.
      let keep = pulse(h, take - (long ? 17 : 5), take, take + (long ? 8 : 2), long ? 82 : 27)
      arm[0].pull(.heart, keep)
      arm[1].pull(.low, keep)
      arms(.heart, 0)
      face += V(0.20, 0, 0.06) * keep
      sink(0.4 * keep)
      let bloom = pulse(h, take + (long ? 12 : 3), long ? 84 : 27, long ? 96 : 29, long ? 126 : 37)
      arms(.wide, 0.8 * bloom)
      arm[0].open += bloom
      arm[1].open += bloom
      ribs.x -= 0.14 * bloom
      face.x -= 0.24 * bloom
      crest += bloom
      hem += 0.35 * bloom
    }

    // The leaves are called up out of a curtsey, wound round her in one turn
    // and held overhead. Timed to the shared ring of Magical Leaf.
    mutating func storm(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let leaf = b.move == .magicalLeaf
      let hold = w * (1 - smooth(h, 0, leaf ? 9 : 5))
      let kneel = pulse(t, 3, 24, 38, 58) * hold
      sink(1.1 * kneel)
      arms(.low, 0.0)
      arm[0].pull(.trail, kneel)
      arm[1].pull(.trail, kneel)
      face.x += 0.26 * kneel
      let whirl = smooth(t, 48, 104)
      let settled: Float = whirl < 0.4 ? 0 : 1
      spin += 2 * .pi * (whirl + (settled - whirl) * smooth(h, 0, 13))
      let round = pulse(t, 48, 60, 90, 106) * hold
      balance(round)
      arms(.wide, round)
      hem += 0.7 * round
      crest -= 0.6 * round
      let raise = smooth(t, 88, 118) * (1 - smooth(t, 236, 254)) * hold
      arms(.crown, raise)
      ribs.x -= 0.08 * raise
      face.x -= 0.18 * raise
      let sway = sin(t * 0.072) * raise
      ribs.z += 0.07 * sway
      hips.z -= 0.04 * sway
      face.z += 0.05 * sway
      for i in 0..<2 { arm[i].fore.x += (i == 0 ? 0.20 : -0.20) * sway }
      if leaf {
        let point = pulse(h, 0, 4, 9, 15)
        let coil = pulse(h, 8, 14, 15, 20)
        let whip = pulse(h, 15, 20, 28, 48)
        arm[0].pull(.lunge, point)
        arm[1].pull(.trail, point)
        ribs.y -= 0.24 * point
        arms(.wound, coil)
        sink(0.6 * coil)
        ribs.x -= 0.16 * coil
        arms(.cast, whip)
        ribs.x += 0.30 * whip
        shift.z += 0.030 * whip
        toe[1] += V(0, 0.030, -0.110) * whip
        for i in 0..<2 { arm[i].open += 0.8 * whip }
        // Watches the last one land from behind the near rose.
        let after = pulse(h, 40, 50, 62, 76)
        arm[0].pull(.heart, after)
        face += V(0, 0.10, 0.12) * after
      } else {
        let fling = pulse(h, 0, 4, 12, 28)
        arms(.cast, fling)
        ribs.x += 0.28 * fling
        shift.z += 0.025 * fling
      }
    }

    // Drinks the sun with everything open, then folds it into one shaft.
    mutating func beam(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = w * (1 - smooth(h, 0, 6))
      let dip = pulse(t, 4, 24, 30, 48) * hold
      sink(0.9 * dip)
      arms(.trail, dip)
      let gather = smooth(t, 38, 80) * hold
      arms(.crown, gather)
      ribs.x -= 0.14 * gather
      face.x -= 0.26 * gather
      crest += 0.9 * gather
      hem += 0.3 * gather
      // Each swallow of light opens the corollas a little further.
      let gulp = pulse(t, 91, 115, 119, 139) + pulse(t, 151, 166, 171, 188)
      for i in 0..<2 { arm[i].open += (0.4 + 0.5 * gulp) * gather }
      shift.y += 0.005 * gulp * gather
      let quake = sin(t * 1.4) * smooth(t, 150, 210) * gather
      ribs.z += 0.008 * quake
      let pour = pulse(h, 0, 3, 14, 26)
      arms(.cast, pour)
      for i in 0..<2 { arm[i].upper.x -= 0.18 * pour; arm[i].open += (0.9 + 0.16 * sin(h * 1.7)) * pour }
      ribs.x += 0.26 * pour
      face.x -= 0.02 * pour
      shift += V(0, -0.016, 0.020) * pour
      toe[1].z -= 0.110 * pour
      toe[1].y += 0.028 * (arc(phase(h, 0, 3)) + arc(phase(h, 14, 26)))
      toe[0].y += 0.012 * (arc(phase(h, 0, 3)) + arc(phase(h, 14, 26)))
      toe[0].z += 0.030 * pour
      hem += 0.5 * pour
      crest -= 0.9 * pour
      let spent = pulse(h, 22, 27, 30, 37)
      arms(.limp, 0.5 * spent)
      face.x += 0.14 * spent
    }

    // Anything else she can throw: gathered low, turned over, and presented.
    mutating func present(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 6, 34, 42, 58) * w
      arm[0].pull(.across, load)
      arm[1].pull(.wound, 0.7 * load)
      ribs += V(-0.04, -0.34, 0) * load
      face.y += 0.18 * load
      sink(0.6 * load)
      let out = smooth(t, 44, 58) * w * (1 - max(smooth(h, 8, 24), smooth(t, 214, 250)))
      arm[0].pull(.cast, out)
      arm[1].pull(.trail, out)
      arm[1].fore.y += 0.35 * out
      let strain = sin(t * 0.13) * out
      arm[0].open += (0.5 + 0.35 * strain) * out
      ribs += V(0.10, 0.10, 0.02 * strain) * out
      shift.z += 0.020 * out
      toe[1].z -= 0.060 * out
      crest += 0.3 * strain
      let shove = pulse(h, 0, 3, 8, 22)
      arm[0].open += 0.9 * shove
      ribs.x += 0.10 * shove
      hem += 0.35 * shove
    }

    // MARK: Status

    // Weather and swords: a full blossoming, up on one point.
    mutating func blossom(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.status ? b.statusDuration : 214
      let dip = pulse(a, 8, 34, 42, 56) * w
      sink(1.0 * dip)
      guarded(dip)
      face.x += 0.22 * dip
      let rise = pulse(a, 46, 72, end - 52, end - 16) * w * (1 - smooth(b.impact, 4, 18))
      let hop = phase(a, 48, 72)
      track.y += 0.16 * arc(hop) * w
      for i in 0..<2 { foot[i].y += 0.17 * arc(hop) * w }
      toe[1] += V(0, 0.02, -0.07) * arc(hop) * w
      sink(0.5 * pulse(a, 69, 74, 76, 88) * w)
      arms(.crown, rise)
      for i in 0..<2 { arm[i].open += 0.8 * rise }
      ribs.x -= 0.12 * rise
      face.x -= 0.24 * rise
      crest += 0.8 * rise
      let sway = sin((a - 80) * 0.082) * smooth(a, 78, 96) * rise
      hips.z += 0.06 * sway
      ribs.z -= 0.09 * sway
      face.z -= 0.07 * sway
      shift.x -= 0.012 * sway
      for i in 0..<2 { arm[i].upper.x += (i == 0 ? 0.24 : -0.24) * sway }
      if b.move == .swordsDance || b.move == .dragonDance {
        // Two full turns with the points crossing and parting.
        let go = smooth(a, 78, end - 62)
        spin += 4 * .pi * go
        balance(pulse(a, 76, 88, end - 74, end - 60) * w)
        let blade = (0.5 + 0.5 * cos(go * 8 * .pi)) * rise
        guarded(0.8 * blade)
        hem += 0.4 * rise
      }
    }

    // Folds everything in behind the two roses.
    mutating func gather(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let still = b.move == .calmMind || b.move == .meditate || b.move == .recover || b.move == .amnesia
        || b.move == .cosmicPower || b.move == .healBell || b.move == .refresh
      let lock = pulse(a, 10, 36, end - 74, end - 56) * w
      let burst = pulse(a, end - 68, end - 52, end - 38, end - 8) * w
      if still {
        // Kneels, breathes the red rose, and lets the green run back up.
        kneel += (1 - kneel) * lock
        arm[0].pull(.sniff, lock)
        arm[1].pull(.heart, lock)
        let breath = 0.5 - 0.5 * cos(a * 0.09)
        face += V(0.16 - 0.16 * breath, 0.24, 0.06) * lock
        ribs.x += (0.08 - 0.12 * breath) * lock
        crest += (0.9 * breath - 0.3) * lock
        arm[0].open += 0.7 * breath * lock
      } else {
        sink(0.9 * lock)
        guarded(lock)
        ribs.x += 0.10 * lock
        face.x += 0.16 * lock
        hem -= 0.1 * lock
        crest -= 0.6 * lock
        shift.x += 0.0015 * sin(a * 1.1) * lock * smooth(a, 40, 90)
      }
      arms(.wide, burst)
      for i in 0..<2 { arm[i].open += 1.0 * burst }
      ribs.x -= 0.14 * burst
      face.x -= 0.16 * burst
      shift.y += 0.008 * burst
      crest += burst
      hem += 0.4 * burst
    }

    // Charm, spores and slights.
    mutating func beguile(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 40, 56, 80) * w
      let out = min(1, max(0, b.force)) * w * (1 - 0.7 * load)
      switch b.move {
      case .toxic, .sandAttack, .stringShot:
        // Turns the roses over and shakes the pollen out, hand after hand.
        let pour = pulse(a, 38, 62, 140, 176) * w
        arms(.wound, load * (1 - pour))
        arms(.shower, pour)
        ribs.x += 0.08 * pour
        shift.z += 0.012 * pour
        for i in 0..<2 {
          let shake = sin(a * 0.42 + (i == 0 ? 0 : .pi)) * pour
          arm[i].fore.y += 0.22 * shake
          arm[i].rose.y += 0.24 * shake
          arm[i].open += 0.3 * shake
          ribs.y += (i == 0 ? 0.03 : -0.03) * shake
        }
        face += V(0.08, 0, 0.05 * sin(a * 0.21)) * pour
      case .confuseRay, .hypnosis, .supersonic, .yawn, .flash:
        // Two slow wheels, one against the other.
        let wheel = pulse(a, 16, 46, 138, 172) * w
        arms(.cast, wheel)
        let turn = a * 0.115
        for i in 0..<2 {
          let s: Float = i == 0 ? 1 : -1
          arm[i].fore += V(0.42 * cos(turn), 0.46 * sin(turn * s), 0) * wheel
          arm[i].rose += V(0.30 * cos(turn - 0.6), 0.36 * sin(turn * s - 0.6), 0) * wheel
        }
        ribs += V(0.03, 0.07 * sin(turn), 0.05 * cos(turn)) * wheel
        face += V(0, 0.08 * sin(turn - 0.5), 0.10 * cos(turn - 0.5)) * wheel
      case .growl, .roar, .screech, .howl:
        arms(.trail, load)
        ribs.x -= 0.16 * load
        face.x -= 0.16 * load
        arms(.wide, out)
        ribs.x += 0.24 * out
        face += V(-0.10, 0, 0.02 * sin(a * 0.9)) * out
        shift.z += 0.024 * out
        crest -= out
        hem += 0.5 * out
      default:
        // Offers the near rose, draws it back when it is wanted, and laughs
        // behind the far one.
        arm[0].pull(.sniff, load)
        face += V(0.12, 0.26, 0.06) * load
        let give = pulse(a, 62, 84, 112, 132) * w
        let tease = pulse(a, 116, 138, 160, 190) * w
        arm[0].pull(.cast, give)
        arm[1].pull(.trail, give)
        ribs += V(0.16, 0.06, 0) * give
        shift.z += 0.024 * give
        toe[1].z -= 0.080 * give
        arm[0].pull(.wound, 0.8 * tease)
        arm[1].pull(.sniff, tease)
        ribs += V(-0.06, 0.30, -0.06) * tease
        face += V(0.02, -0.26, 0.16 + 0.03 * sin(a * 0.5)) * tease
      }
    }

    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let down = pulse(a, 14, 44, end - 42, end - 16) * w
      let sleep = pulse(a, 44, 84, end - 58, end - 34) * w
      kneel += (1 - kneel) * down
      arm[0].pull(.heart, down)
      arm[1].pull(.low, down)
      for i in 0..<2 { arm[i].open -= 0.9 * sleep }
      let breath = 0.5 - 0.5 * cos(a * 0.075)
      ribs += V(0.16 + 0.05 * breath, 0, 0.05) * sleep
      face += V(0.30 + 0.06 * breath, 0.10, 0.18) * sleep
      crest -= (0.9 - 0.4 * breath) * sleep
      let wake = pulse(a, end - 44, end - 30, end - 22, end - 6) * w
      arms(.crown, 0.7 * wake)
      ribs.x -= 0.12 * wake
      crest += wake
    }

    // MARK: Reactions

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // A matador's sidestep: out on a turn, cape swinging, back on another.
        let out = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let away = pulse(b.age, 49, 78, 98, 136)
        let s: Float = moved.x < 0 ? -1 : 1
        let far = V(0.52 * s, 0, 0)
        track = moved
        track.y = 0.10 * (arc(out) + arc(back))
        for i in 0..<2 {
          foot[i] = moved
          foot[i].y = 0.115 * (arc(out) + arc(back))
          toe[i] += V((i == 0 ? 0.05 : -0.05) * s, 0.01, 0) * (arc(out) + arc(back))
        }
        if out >= 1 && back <= 0 { track = far; foot = [far, far] }
        spin += s * 2 * .pi * (smooth(out, 0.05, 0.95) - smooth(back, 0.05, 0.95))
        ribs += V(-0.10, 0, -0.10 * s) * away
        face += V(-0.06, -0.24 * s, 0.10) * away
        arm[0].pull(.trail, away)
        arm[1].pull(.crown, away)
        hem += 0.8 * (arc(out) + arc(back))
        crest -= 0.5 * (arc(out) + arc(back))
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
      let ease = 1 - smooth(h, 30, 37)
      let blow = pulse(t, 0, 2.5, 7, 17) * ease
      let toss = pulse(t, 1, 5, 9, 20) * ease
      let sore = pulse(t, 13, 19, 24, 34) * ease
      guarded(0.75 * max(brace, 0.9 * press))
      sink(0.45 * brace)
      ribs.x -= 0.12 * press
      face += V(0.04, -0.20, 0.04) * press
      shift.z -= 0.020 * press
      crest -= 0.6 * press
      // Struck like a stem: the middle goes and both ends stay behind.
      shift += V(0, -0.016, -0.045) * blow
      hips.x -= 0.22 * blow
      ribs += V(0.34, 0.24, 0.06) * pulse(t, 0, 2, 4, 9) * ease - V(0.44, 0.10, 0) * toss
      face += V(0.30, 0, 0) * pulse(t, 0, 2, 3, 8) * ease - V(0.46, -0.16, -0.14) * toss
      arms(.lunge, 0.7 * pulse(t, 0, 2, 4, 9) * ease)
      arms(.wide, toss)
      for i in 0..<2 { arm[i].open -= 0.9 * blow }
      hem += 0.9 * blow
      crest += 1.4 * pulse(t, 0, 2, 4, 9) * ease - 1.2 * toss
      // Offended rather than hurt. Checks the petals, then looks up.
      if b.knockout || b.status {
        arm[0].pull(.sniff, 0.8 * sore)
      } else {
        // Check the folded rose. The petals release just after the glance.
        arm[0].pull(.cup, 0.8 * sore)
        arm[0].open += 0.74 * pulse(t, 20, 26, 27, 35) * ease
      }
      arm[1].pull(.trail, sore)
      face += V(0.18, 0.24, 0.05) * sore
      track = moved
      if !b.status && h >= 0 {
        // Carry the prints to where the move's own shove touches down, hold
        // there, then one light step home.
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
          let v = phase(home, i == 0 ? 0 : 0.18, i == 0 ? 0.82 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.085 * arc(u) + 0.060 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        // Short legs: the body may lean off its prints but not leave them.
        let middle = (foot[0] + foot[1]) * V(0.5, 0, 0.5)
        let stray = (track - middle) * V(1, 0, 1), far = length(stray)
        track = middle + stray * (far > 0.0001 ? 0.075 * tanh(far / 0.075) / far : 1)
        track.y = 0.045 * arc(out) * hop + air
        for i in 0..<2 { foot[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { swoon(t) }
    }

    // Up on her points one last time, back of the rose to the brow, knees,
    // and down. The flowers shut last.
    mutating func swoon(_ t: Float) {
      let reel = pulse(t, 6, 12, 15, 20)
      let drop = phase(t, 14, 22)
      let knees = drop * drop
      let tip = phase(t, 24, 35)
      let lie = tip * tip * (2 - tip)
      let own = smooth(t, 5, 11)
      ribs += (V(-0.10, 0.10, 0) - ribs) * own
      hips += (V(0, 0.05, 0) - hips) * own
      face += (V(-0.18, 0.14, 0.12) - face) * own
      arm[0].pull(.brow, own)
      arm[1].pull(.wide, own)
      ribs.z += 0.12 * sin(t * 0.62) * reel
      kneel += (1 - kneel) * knees
      ribs.x -= 0.10 * knees * (1 - lie)
      arm[1].pull(.limp, 0.6 * knees)
      flat = lie
      ribs += (V(0.05, 0.04, 0.06) - ribs) * lie
      hips += (V(0, 0.04, 0) - hips) * lie
      face += (V(0.10, 0.26, 0.10) - face) * lie
      arms(.strewn, lie)
      arm[1].upper.y += 0.25 * lie
      let settle = arc(phase(t, 35, 42))
      face.x += 0.08 * settle
      arm[0].fore.y += 0.22 * settle
      arm[1].fore.y += 0.30 * arc(phase(t, 36, 44))
      let shut = smooth(t, 32, 52)
      for i in 0..<2 { arm[i].open += (-1 - arm[i].open) * shut }
      crest += (-0.7 - crest) * lie
      hem += (0.1 - hem) * lie
    }

    // For a beaten opponent a small cold bow. For the trainer, everything:
    // leap, turn, and the red rose held out.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let dip = pulse(t, 0, 9, 11, 16) * w
        let u = phase(t, 13, 38)
        let air = arc(u) * w
        sink(1.0 * dip)
        guarded(dip)
        track.y += 0.42 * air
        for i in 0..<2 { foot[i].y += (0.43 + 0.02 * Float(i)) * air }
        spin += 2 * .pi * smooth(u, 0.05, 0.95)
        toe[1] += V(0, 0.050, 0.045) * pulse(u, 0, 0.3, 0.6, 1) * w
        let bloom = pulse(t, 12, 22, 32, 44) * w
        arms(.crown, bloom)
        for i in 0..<2 { arm[i].open += 0.7 * bloom }
        ribs.x -= 0.10 * bloom
        face.x -= 0.18 * bloom
        hem += 0.9 * bloom
        crest += 0.7 * bloom
        sink(0.8 * pulse(t, 35, 39, 41, 48) * w)
        // Révérence, then up with the rose offered and the head on one side.
        let bow = pulse(t, 42, 52, 56, 68) * w
        toe[1].z -= 0.080 * smooth(t, 42, 52) * w
        arm[0].pull(.heart, bow)
        arm[1].pull(.trail, smooth(t, 42, 52) * w)
        ribs.x += 0.46 * bow
        face.x += 0.44 * bow
        sink(0.6 * bow)
        let proud = smooth(t, 58, 72) * w
        arm[0].pull(.cast, proud)
        arm[0].upper += V(0.10, -0.24, 0) * proud
        arm[0].rose += V(0.1, 0.46, 0) * proud
        arm[0].open += (0.3 + 0.14 * sin(t * 0.09)) * proud
        ribs += V(-0.04, 0.10, 0.05) * proud
        face += V(-0.02, 0.10, 0.17) * proud
      } else {
        guard t > 0, w > 0 else { return }
        let bow = pulse(t, 2, 14, 26, 40) * w
        arm[0].pull(.heart, bow)
        arm[1].pull(.wound, bow)
        ribs.x += 0.32 * bow
        face.x += 0.20 * bow
        toe[1].z -= 0.070 * bow
        sink(0.4 * bow)
        let scent = pulse(t, 30, 42, 48, 60) * w
        arm[0].pull(.sniff, scent)
        face += V(-0.02, 0.24, 0.08) * scent
        crest += 0.7 * scent
      }
    }

    // Comes out of the ball as a bud, turning, and opens on landing.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let bud = 1 - smooth(t, -13, 2)
      guarded(bud)
      for i in 0..<2 { arm[i].open -= 0.6 * bud }
      face.x += 0.24 * bud
      spin -= 2 * .pi * (1 - smooth(t, -16, 1))
      toe[1] += V(0, 0.05, 0.03) * bud
      sink(0.95 * pulse(t, -2, 2, 4, settle + 2))
      let bloom = pulse(t, 3, settle + 4, settle + 14, settle + 38)
      arms(.wide, bloom)
      for i in 0..<2 { arm[i].open += 1.1 * bloom }
      ribs.x -= 0.10 * bloom
      face.x -= 0.14 * bloom
      crest += bloom
      hem += 0.5 * pulse(t, -4, 2, 6, settle + 12)
      let guardUp = pulse(t, settle + 26, settle + 38, settle + 46, settle + 64)
      arm[0].pull(.lunge, 0.7 * guardUp)
      arm[1].pull(.trail, guardUp)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Roses,
  // thorns and leaves are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
    var cast = false
  }

  private static func tail(_ b: BattleBeat) -> Float {
    switch b.move {
    case .absorb: return 134
    case .rockTomb: return 55
    case .rockThrow: return 43
    case .magicalLeaf: return BattleBeat.shineSpan - 1
    case .blastBurn: return b.hellfireSpan - 1
    case .frenzyPlant: return b.ancientSpan - 1
    default: return 37
    }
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
    var busy = smooth(cheer, 0, 9)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last = tail(b)
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout {
        let down = b.side == actor ? pulse(b.impact, 20, 30, 80, 89) : smooth(b.impact, 0, 6)
        busy = max(busy, down)
        if b.side != actor {
          motion += (1 - motion) * down
          fadeLift = smooth(b.impact, 31, 44)
        }
      }
    }
    if event.inBattle && shot == nil && cheer == 0 {
      let t = hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57
      if t < 70 { busy = max(busy, 1 - smooth(t, 50, 70)) }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Two planted points allow the hips a fraction of a borrowed turn.
    out.yaw = 0.35 * tanh(root.yaw * motion / 0.35)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
        } else if b.move == .rest {
          out.yaw = 0
          out.stance.rest(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.cast = true
          // All of these are danced on the spot. The shared hops belong to
          // another body, and she has her own turns.
          out.yaw = 0
          switch b.move {
          case .poisonSting, .bulletSeed, .mudSlap, .ember, .swift, .thunderShock, .sludgeBomb, .rockThrow,
            .waterGun, .sonicBoom:
            out.stance.volley(b, weight)
          case .absorb, .megaDrain, .gigaDrain:
            out.stance.drink(b, weight)
          case .magicalLeaf, .gust, .twister, .airCutter, .blizzard, .frenzyPlant, .rockSlide, .rockTomb:
            out.stance.storm(b, weight)
          case .solarBeam, .hyperBeam, .hydroPump, .iceBeam, .flamethrower, .fireBlast, .blastBurn, .hydroCannon,
            .overheat, .waterSpout, .sheerCold:
            out.stance.beam(b, weight)
          case .sunnyDay, .rainDance, .hail, .sandstorm, .futureSight, .thunder, .shockWave, .swordsDance,
            .dragonDance, .earthquake, .magnitude, .focusEnergy, .bulkUp, .howl:
            out.stance.blossom(b, weight)
          case _ where b.targetsSelf:
            out.stance.gather(b, weight)
          case _ where b.status:
            out.stance.beguile(b, weight)
          default:
            out.stance.present(b, weight)
          }
        } else {
          out.yaw = 0
          out.stance.duel(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 78 : 34
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        if b.missed { out.yaw = 0 }
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 10 : 14) }
      if !hero, event.finish?.won == false {
        out.stance.arm[0].pull(.heart, 0.8)
        out.stance.face += V(0.04, 0, 0.10)
      }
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

  // Joint numbers in skin315. The right side follows the left.
  private static let left = 12, span = 15
  private enum Part { static let thorn = 0, leaf = 2, arm = 4, corolla = 7, petals = 8, heart = 12, leg = 13 }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 42, joints[4].name == "Head", joints[7].name == "Cape1",
      joints[left].name == "LThorn1", joints[left + span].name == "RThorn1", joints[41].name == "RShin"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 8)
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
      let level = unpitch * Q(angle: now.yaw - root.yaw + near * now.stance.spin, axis: up)
      frame = transform(level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V, _ size: V = V(1, 1, 1)) -> M {
    var m = M(q)
    m.columns.0 *= size.x
    m.columns.1 *= size.y
    m.columns.2 *= size.z
    m.columns.3 = SIMD4(to - q.act(from * size), 1)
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

  // How far a ball at c has to move to clear another at o.
  private static func clear(_ c: V, _ o: V, _ gap: Float) -> V {
    let d = c - o, n = max(0.001, length(d))
    return n < gap ? d / n * (gap - n) : .zero
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    // Tipping over turns every mass about the hips together.
    let fall = turn(V(-1.30 * p.flat, 0, 0))
    let hips = fall * turn(p.hips * angles)
    let ribs = fall * turn(p.ribs * angles)
    let skull = turn(p.face * angles) * turn(V(-1.22 * p.flat, 0, 0))
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot), size)
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let whirl = near * (p.spin - late.stance.spin) / 3
    let turning = abs(whirl) < 0.6 ? whirl : 0
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let bounce = max(-0.7, min(0.7, -sink * 12))
    let nod = (late.stance.face - p.face) * angles
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles

    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.45))
    attach(2, ribs)
    attach(3, simd_slerp(ribs, skull, 0.5))
    let head = skull * turn(V(-0.08 * surge, 0, 0.10 * sway.z))
    attach(4, head)

    // Thorns: springy horn. The tips go further than the roots.
    let life = max(-1.4, min(1.4, p.crest))
    for n in 0..<2 {
      let loose: Float = n == 0 ? 0.55 : 1.25
      let whip = V(0.34 * bounce + 0.42 * nod.x + 0.12 * surge, 0.40 * nod.y - 0.5 * turning, 0.40 * nod.z) * loose
      attach(5 + n, head * turn(whip + V(0.10 * life * loose, 0, 0)))
      for i in 0...1 {
        let s: Float = i == 0 ? 1 : -1
        let k = left + i * span + Part.thorn + n
        attach(k, head * turn(whip + V(0, 0, s * (0.12 * life - 0.24 * bounce) * loose)))
      }
    }

    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched shins.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    center.y += (-0.098 - center.y) * p.kneel * (1 - p.flat)
    center.y += (-0.172 - center.y) * p.flat
    center.z -= 0.10 * p.flat
    let tip = V(0.0478, 0, 0.013)
    var feet = [V]()
    var knees: Float = 0
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + Part.leg
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      // Fourth position, near point leading and the two almost in line.
      let print = V(0.002 + s * (tip.x - 0.010), 0, tip.z + (i == 0 ? 0.040 : -0.034))
      var foot = yaw.act(print + V(excursion.x * near, 0, excursion.z)) + V(s * p.toe[i].x, 0, p.toe[i].z)
      foot.y = max(0, p.foot[i].y) + max(0, p.toe[i].y)
      if p.kneel > 0 {
        let under = V(0.002 + s * 0.056, 0.052 + foot.y * (1 - p.kneel), -0.092 + (i == 0 ? 0.016 : -0.012))
          + V(center.x, 0, center.z)
        foot += (under - foot) * p.kneel
      }
      if p.flat > 0 {
        // Knees draw up as the back goes down, then one slides out straight.
        let out = center + point(m[0], V(tip.x * s + 0.002, i == 0 ? 0.002 : 0.052, i == 0 ? 0.014 : 0.050))
        foot += (out - foot) * smooth(p.flat, 0.15, 1)
        foot.y = max(foot.y, 0.030) + 0.05 * arc(p.flat)
      }
      let socket = point(m[0], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(V(s * tip.x + 0.002, 0, tip.z) - j[k + 1].pivot) - 0.001
      let gap = (foot - socket - center) * V(1, 0, 1)
      if length(gap) > total * 0.92 { foot -= gap * (1 - total * 0.92 / length(gap)) }
      if p.flat == 0 {
        let run = length((foot - socket - center) * V(1, 0, 1))
        let cap = foot.y - socket.y + sqrt(max(0, total * total - run * run))
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      }
      feet.append(foot)
    }
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + Part.leg
      let hip = point(m[0], j[k].pivot)
      let toe = V(s * tip.x + 0.002, 0, tip.z)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(toe - j[k + 1].pivot)
      let line = feet[i] - center - hip
      let d = max(0.045, min(thigh + shin - 0.0005, length(line)))
      let end = hip + line / max(0.0001, length(line)) * d
      // A lifted knee turns out, as it was taught to.
      let pole = simd_slerp(Q(angle: 0, axis: up), hips, p.flat).act(V(s * (0.30 + 9 * p.toe[i].y), 0, 1))
      let knee = hinge(hip, end, thigh, shin, pole)
      knees = max(knees, knee.z)
      func aim(_ link: Int, _ from: V, _ start: V, _ stop: V) {
        m[link] = transform(Q(from: normalize(from), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, j[k + 1].pivot - j[k].pivot, hip, knee)
      aim(k + 1, toe - j[k + 1].pivot, knee, end)
    }

    // The leaf down her front can lift off the body but never go into it.
    let drag = max(-0.05, 0.55 * p.hem + 0.45 * abs(turning) * 6 * 0.4 - 0.9 * v0.z * 3 + 0.25 * max(0, -bounce)
      + 0.5 * max(0, swing.x) + 6.0 * max(0, knees - 0.028))
    var cloth = simd_slerp(ribs, hips, 0.15)
    for n in 0..<5 {
      let share = Float(n) / 4
      let hang = simd_slerp(ribs, hips, 0.15 + 0.80 * share)
      cloth = hang * turn(V(-min(0.95, max(0, drag)) * (0.18 + 0.82 * share) * (1 - 0.6 * p.flat),
        0.35 * sway.y * share, (0.45 * sway.z + 0.9 * near * v0.x * 3) * share))
      attach(7 + n, cloth)
    }

    // Arms. Directions first, then the roses are eased clear of the face, the
    // body, the floor and each other, and the stem follows the flower.
    let ball: Float = 0.128
    var other: (at: V, size: Float)?
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let base = s > 0 ? left : left + span
      let k = base + Part.arm
      let side = V(s, 1, 1)
      let before = late.stance.arm[i]
      var a = p.arm[i]
      a.pull(before, 0.25)
      let dip = V(0, 0.55 * bounce, -0.30 * surge) + V(-s * 1.4 * turning * s, 0, 0)
      var u = ribs.act(normalize(a.upper * side))
      var f = ribs.act(normalize(a.fore * side + 0.6 * dip))
      var r = ribs.act(normalize(a.rose * side + dip + 0.45 * (before.rose - p.arm[i].rose) * side))
      let long = length(j[k + 1].pivot - j[k].pivot), short = length(j[k + 2].pivot - j[k + 1].pivot)
      let shoulder = center + point(m[2], j[k].pivot)
      let face = center + point(m[4], V(0.002, 0.642, 0.010))
      let high = center + point(m[2], V(0.002, 0.40, 0.020)), low = center + point(m[0], V(0.002, 0.17, 0.020))
      // A flower in full bloom is a good deal wider than a furled one.
      let size = ball * (1 + 0.24 * max(-0.4, min(1.9, a.open)))
      var bud = shoulder
      for _ in 0..<7 {
        bud = shoulder + u * long + f * short + r * 0.135
        var push = clear(bud, face, 0.166 + size)
        let h = max(0, min(1, dot(bud - high, low - high) / length_squared(low - high)))
        push += clear(bud, high + (low - high) * h, 0.092 + size)
        if let o = other { push += clear(bud, o.at, max(2 * ball - 0.008, 1.9 * (size + o.size) - 1.8 * ball - 0.004)) }
        push.y += max(0, size + 0.012 - bud.y)
        if length_squared(push) < 0.0000005 { break }
        u = normalize(u * long + push * 0.55)
        f = normalize(f * short + push * 0.60)
        r = normalize(r * 0.135 + push * 0.18)
      }
      other = (bud, size)
      let axis = V(s, 0, 0)
      // Start from the chest so a raised arm keeps the roll of its shoulder.
      let q0 = Q(from: ribs.act(axis), to: u) * ribs
      let q1 = Q(from: u, to: f) * q0
      let q2 = Q(from: f, to: r) * q1
      attach(k, q0)
      attach(k + 1, q1)
      attach(k + 2, q2)

      // Corolla, four free lips, and the heart that breathes inside them.
      let open = max(-1.2, min(1.9, a.open))
      let spread = 1 + (open > 0 ? 0.085 : 0.115) * open
      attach(base + Part.corolla, q2, V(1 - 0.045 * min(0, open), spread, spread))
      let rush = q2.inverse.act(V(near * v0.x, v0.y, v0.z)) * 1.6
      for n in 0..<4 {
        // Above, front, below, behind. Out is away from the stem's axis.
        let away = [V(0, 1, 0), V(0, 0, 1), V(0, -1, 0), V(0, 0, -1)][n]
        let hinge = cross(axis, away)
        let flutter = -dot(rush, away) - 0.10 * bounce * (n == 0 ? 1 : n == 2 ? -1 : 0)
        let curl = -(open > 0 ? 0.25 : 0.05) * open + max(-0.3, min(0.3, flutter))
        attach(base + Part.petals + n, q2 * Q(angle: curl, axis: -hinge), V(1, spread, spread))
      }
      let swell = 1 + (open > 0 ? 0.05 : 0.15) * open
      attach(base + Part.heart, q2, V(1 + 0.10 * max(0, open), swell, swell))

      // The little shoulder leaves ride up on the arm that lifts them.
      let rise = dot(ribs.inverse.act(u), up)
      let swept = dot(ribs.inverse.act(u), forward)
      let perk = max(0, rise + 0.05) * 0.95 + max(0, 0.10 + 0.3 * swept) * 0.3 + 0.35 * max(0, -bounce)
      for n in 0..<2 {
        let part: Float = n == 0 ? 0.62 : 1
        attach(base + Part.leaf + n, ribs * turn(V(0.2 * swing.x, -s * 0.30 * swept * part, s * perk * part)))
      }
    }

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
