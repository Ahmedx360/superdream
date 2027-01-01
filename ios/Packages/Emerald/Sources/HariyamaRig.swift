import simd

// National #297 (cartridge species 336, pack actor 336) on the 41 joint bind
// from skin297. Written in attack-lane coordinates (+X camera side, +Z
// opponent) and mirrored between the two sides, so the near palm leads.
// Hariyama is a wrestler. It stays low, it slides its feet, it thinks with
// its hands, and when a foot comes down everybody knows about it. The barrel
// has no knees to bend: each half squashes onto its own leg.
enum HariyamaRig {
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

  // Limb directions in the chest frame, +X outward. `hand` is where the
  // slabs point and `palm` the way the palm faces. The arms are mostly hand,
  // so `push` lets the sleeve of hide slide out behind a blow.
  private struct Arm {
    var upper, fore, hand, palm: V
    var curl: Float = 0
    var push: Float = 0

    // Low guard: both paving stones up and open, elbows off the sash.
    static let guarded = Arm(
      upper: V(0.90, -0.30, 0.38), fore: V(0.70, -0.16, 0.70), hand: V(0.62, 0.62, 0.48), palm: V(-0.26, -0.34, 0.90),
      curl: 0.22)
    static let thrust = Arm(
      upper: V(0.05, 0.02, 1), fore: V(-0.16, 0.08, 0.98), hand: V(0.06, 0.95, 0.30), palm: V(0.05, -0.22, 0.97),
      curl: -0.10, push: 0.30)
    static let chamber = Arm(
      upper: V(0.94, -0.10, -0.32), fore: V(0.72, 0.05, 0.69), hand: V(0.52, 0.72, 0.46), palm: V(-0.35, -0.2, 0.92),
      curl: 0.30)
    static let wound = Arm(
      upper: V(0.90, 0.16, -0.40), fore: V(0.86, 0.36, -0.36), hand: V(0.72, 0.62, -0.30), palm: V(0.25, 0.1, 0.96),
      curl: -0.12, push: 0.08)
    static let slapped = Arm(
      upper: V(0.10, 0.00, 1), fore: V(-0.62, 0.05, 0.78), hand: V(-0.62, 0.26, 0.74), palm: V(-0.80, -0.05, -0.60),
      curl: 0.12, push: 0.26)
    static let raised = Arm(
      upper: V(0.62, 0.78, 0.02), fore: V(0.30, 0.95, 0.10), hand: V(0.22, 0.97, 0.02), palm: V(-0.15, 0.05, 0.98),
      curl: -0.10, push: 0.06)
    static let hammered = Arm(
      upper: V(0.20, -0.18, 0.96), fore: V(-0.05, -0.30, 0.95), hand: V(-0.05, -0.12, 0.99), palm: V(-0.1, -1, -0.1),
      curl: 0.10, push: 0.22)
    static let wide = Arm(
      upper: V(0.98, 0.16, 0.12), fore: V(0.94, 0.26, 0.20), hand: V(0.86, 0.46, 0.22), palm: V(-0.10, -0.1, 0.99),
      curl: -0.18, push: 0.08)
    static let clasp = Arm(
      upper: V(0.24, 0.05, 0.97), fore: V(-0.50, 0.08, 0.86), hand: V(-0.36, 0.42, 0.84), palm: V(-0.93, 0.05, -0.36),
      curl: 0.04, push: 0.27)
    static let grab = Arm(
      upper: V(0.34, -0.16, 0.93), fore: V(-0.12, -0.10, 0.99), hand: V(-0.34, 0.02, 0.94), palm: V(-0.93, -0.1, -0.33),
      curl: 0.55, push: 0.24)
    static let belly = Arm(
      upper: V(0.62, 0.02, 0.78), fore: V(0.16, -0.10, 0.98), hand: V(-0.70, -0.16, 0.66), palm: V(-0.60, -0.20, -0.76),
      curl: 0.18, push: 0.30)
    static let down = Arm(
      upper: V(0.50, -0.30, 0.82), fore: V(0.24, -0.62, 0.76), hand: V(0.06, -0.90, 0.42), palm: V(-0.25, -0.35, -0.90),
      curl: 0.30, push: 0.27)
    static let shell = Arm(
      upper: V(0.40, -0.04, 0.92), fore: V(-0.34, 0.24, 0.91), hand: V(-0.26, 0.96, 0.10), palm: V(0.04, -0.1, 0.99),
      curl: 0.06, push: 0.26)
    static let trailing = Arm(
      upper: V(0.92, 0.02, -0.38), fore: V(0.88, 0.02, -0.46), hand: V(0.84, 0.10, -0.52), palm: V(-0.3, -0.9, -0.2),
      curl: 0.20)
    static let knees = Arm(
      upper: V(0.84, -0.02, 0.54), fore: V(0.66, -0.26, 0.72), hand: V(0.26, -0.50, 0.82), palm: V(-0.40, -0.76, -0.46),
      curl: 0.30, push: 0.20)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      // Hands turn over; they do not fold through themselves.
      if w > 0 {
        let mine = HariyamaRig.grip(hand, palm), theirs = HariyamaRig.grip(b.hand, b.palm)
        let mixed = simd_slerp(mine, theirs, min(1, w))
        hand = mixed.act(V(1, 0, 0))
        palm = mixed.act(V(0, -1, 0))
      }
      curl += (b.curl - curl) * w
      push += (b.push - push) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    var heel: [Float] = [0, 0]
    // The leg it is idly holding up. Footwork is written over `foot`.
    var poise = [V.zero, V.zero]
    var shift = V(0, -0.035, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.03, 0.04, 0)
    var ribs = V(0.10, 0.05, 0)
    var face = V(0.04, 0.02, 0)
    var arm = [Arm.guarded, Arm.guarded]
    var ears: Float = 0
    var tail = V.zero
    // Sash off the body, belly blown out.
    var puff: Float = 0
    var gut: Float = 0
    var ripple: Float = 0
    // Off its feet: sat down, then flat on its back.
    var seat: Float = 0
    var flat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 731)
      let cycle = Float(tick % 134) / 134
      // Belly breathing. It fills slowly and lets go in one push.
      let breath = smooth(cycle, 0, 0.46) * (1 - smooth(cycle, 0.56, 0.88))
      let calm = 0.35 + 0.65 * quiet
      // Hands never quite level.
      arm[1].upper += V(0.02, 0.05, -0.12)
      arm[1].hand += V(0.06, -0.10, 0.08)
      shift.y += 0.012 * breath * calm
      ribs.x -= 0.045 * breath * calm
      face.x += 0.028 * breath * calm
      gut += 0.9 * breath * calm
      puff += 0.10 * breath * calm
      for i in 0..<2 {
        arm[i].upper.y += 0.07 * breath * calm
        arm[i].hand += V(0.06, 0, -0.04) * breath * calm
        arm[i].curl -= 0.10 * breath * calm
      }

      // Tries the air with its palms: near, far, near.
      for (k, at) in [Float(92), 116, 140].enumerated() {
        let i = k % 2
        let out = pulse(t, at, at + 9, at + 12, at + 27) * quiet
        let load = pulse(t, at - 14, at - 3, at, at + 5) * quiet
        arm[i].pull(.chamber, 0.8 * load)
        arm[i].pull(.thrust, 0.80 * out)
        let side: Float = i == 0 ? 1 : -1
        ribs.y += side * (0.10 * load - 0.17 * out)
        face.y -= side * (0.06 * load - 0.10 * out)
        shift += V(0, -0.012, 0.035) * out
        gut -= 0.35 * out
      }

      // A look down the lane from under the brow, and a snort.
      let look = pulse(t, 214, 236, 286, 312) * quiet
      let snort = pulse(t, 262, 266, 269, 282) * quiet
      face += V(0.17, -0.08, 0.05) * look - V(0.09, 0, 0) * snort
      ribs.x += 0.07 * look
      shift += V(0.02, -0.018, 0.02) * look
      gut -= 0.7 * snort
      ears += 0.8 * snort

      // Shiko.
      shiko(0, pulse(t, 356, 400, 424, 437) * quiet, pulse(t, 432, 439, 443, 470) * quiet, phase(t, 437, 480), wobble: t)
      poise = foot
      foot = [.zero, .zero]

      // Claps for attention, then shows both hands empty.
      let gather = pulse(t, 548, 568, 570, 577) * quiet
      let meet = pulse(t, 566, 577, 586, 604) * quiet
      let open = pulse(t, 588, 612, 634, 664) * quiet
      arms(.wide, 0.75 * gather)
      arms(.clasp, meet)
      arms(.wide, 0.92 * open)
      face += V(0.13, 0, 0) * meet - V(0.09, -0.08, 0) * open
      ribs.x += 0.07 * meet - 0.09 * open
      gut += 0.7 * open - 0.4 * pulse(t, 574, 576, 578, 588) * quiet
      ears += 0.7 * pulse(t, 574, 576, 578, 590) * quiet

      // Settles onto the other foot now and then.
      let lean = (pulse(t, 20, 58, 78, 96) - pulse(t, 492, 520, 538, 556)) * quiet
      shift.x += 0.045 * lean
      hips.z -= 0.045 * lean
      ribs.z += 0.03 * lean
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    // One leg out to the side, as high as it goes, and straight down again.
    mutating func shiko(_ i: Int, _ raise: Float, _ slam: Float, _ after: Float, wobble t: Float, power: Float = 1) {
      let side: Float = i == 0 ? 1 : -1
      foot[i] += V(0.52 * side, 0.78, 0.04) * raise
      let sway = sin(t * 0.21) * raise
      shift += V(side * (-0.19 + 0.010 * sway), 0.035, 0) * raise
      hips.z += side * (0.46 + 0.02 * sway) * raise
      ribs.z += side * (0.22 + 0.03 * sway) * raise
      ribs.x += 0.06 * raise
      face.z += side * 0.05 * raise
      // The hand on that side goes to the knee, the other balances.
      arm[i].pull(.knees, 0.75 * raise)
      arm[1 - i].pull(.wide, 0.85 * raise)
      let w = slam * power
      hunker(0.95 * w)
      shift.x += side * 0.05 * w
      arms(.knees, 0.7 * w)
      face.x += 0.05 * w
      puff += 1.0 * pulse(after, 0, 0.06, 0.10, 0.62) * power
      ripple += sin(after * 21) * (1 - after) * (after > 0 && after < 1 ? 1 : 0) * power
      ears += 0.8 * w
    }

    // Sinks between its feet.
    mutating func hunker(_ w: Float) {
      shift += V(0, -0.130, -0.030) * w
      hips.x += 0.08 * w
      ribs.x += 0.19 * w
      face.x -= 0.07 * w
      gut += 0.4 * w
    }

    // Suriashi: soles stay next to the clay and the barrel rolls over them.
    mutating func shuffle(to end: V, _ u: Float, lift: Float = 0.055, first: Int = 1) {
      guard u > 0 else { return }
      let start = track
      let going = end - start
      let count = max(2, min(5, Int((length(going) / 0.27).rounded(.up))))
      let n = Float(count)
      track += going * (smooth(u, 0.02, 0.98) * 0.35 + u * 0.65)
      let from = foot
      var roll: Float = 0
      for i in 0..<2 {
        for k in 0..<count where (k % 2 == 0) == (i == first) {
          let a = phase(u, Float(k) / n, (Float(k) + 1.12) / n)
          guard a > 0 else { continue }
          let mark = start + going * min(1, Float(k + 1) / max(1, n - 1))
          let last = k < 2 ? from[i] : start + going * min(1, Float(k - 1) / max(1, n - 1))
          foot[i] = last + (mark - last) * smooth(a, 0, 1)
          foot[i].y += lift * arc(a)
          roll += (i == 0 ? 1 : -1) * arc(a)
        }
      }
      shift += V(-0.060 * roll, 0.012 * abs(roll), 0)
      hips.z += 0.085 * roll
      ribs += V(0, -0.11 * roll, -0.045 * roll)
      face.z -= 0.03 * roll
      puff += 0.14 * abs(roll)
    }

    // Both feet off the ground, for as long as that lasts.
    mutating func heave(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * arc(u)
      for i in 0..<2 {
        let late: Float = i == 0 ? 0 : 0.10
        let a = phase(u, late, late + 0.90)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.03) * arc(a)
      }
    }

    // Everything that touches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      var delay: Float = 4
      switch b.move {
      case .headbutt, .aerialAce, .doubleEdge, .bodySlam, .stomp: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash, .brickBreak: delay = 8
      case .falseSwipe, .strength: delay = 5
      case .scratch, .cut, .fakeOut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 6, delay + 18))
      let home = phase(h, delay + 8, 35)
      let settle = pulse(h, 30, 34, 35, 38)

      switch b.move {
      case .tackle, .quickAttack, .pursuit, .doubleEdge, .outrage, .rollout, .flail, .spark, .flameWheel,
        .waterfall, .facade, .rapidSpin, .faintAttack, .skyAttack, .steelWing, .headbutt, .astonish, .bite:
        // Tachiai. Down on its knuckles, a held breath, and gone.
        let quick = b.move == .quickAttack || b.move == .pursuit || b.move == .faintAttack
        let head = b.move == .headbutt || b.move == .bite || b.move == .astonish
        let go: Float = quick ? 74 : 118
        let set = pulse(t, 14, 48, go - 20, go + 12) * before
        hunker(0.95 * set)
        hips.x += 0.30 * set
        ribs.x += 0.52 * set
        face.x -= 0.36 * set
        shift += V(0, -0.02, 0.02) * set
        arms(.hammered, set)
        // The near fist goes down last. That is the signal.
        arm[0].pull(.guarded, 0.8 * pulse(t, 20, 40, go - 34, go - 20) * before)
        gut += 0.9 * pulse(t, go - 30, go - 14, go - 8, go) * before
        let rush = phase(t, go, go + (quick ? 26 : 40))
        let run = pulse(t, go - 2, go + 6, go + 200, go + 201) * before
        shuffle(to: V(0, 0, 0.62), rush, lift: 0.075)
        hunker(0.45 * run)
        ribs.x += 0.18 * run
        face.x -= 0.10 * run
        arms(.chamber, 0.9 * run)
        let coil = smooth(t, go + 46, go + 66) * before
        hunker(0.35 * coil)
        shift.z -= 0.05 * coil
        shuffle(to: V(0, 0, 1.0), drive, lift: 0.05, first: 0)
        if head {
          arms(.trailing, 0.9 * strike)
          ribs.x += 0.42 * strike
          face.x += 0.34 * strike
        } else {
          // Chest to chest, both palms under the ribs.
          arms(.grab, strike)
          arms(.thrust, 0.55 * strike)
          ribs.x += 0.16 * strike
          face.x -= 0.10 * strike
        }
        hips.x += 0.10 * strike
        shift += V(0, -0.045, 0.10) * strike
        gut += 1.3 * pulse(h, delay - 1, delay + 1, delay + 3, delay + 12)
        ripple += Self.shudder(h - delay)
        puff += 0.9 * strike
        ears += strike
      case .lowKick, .doubleKick, .stomp:
        // Shiko with somebody under it.
        let walk = phase(t, 92, 150)
        // With nothing there to stamp on, the foot comes down first.
        let lower = b.missed ? smooth(b.age, 90, 101) : smooth(b.age, 200, 213)
        let draw = smooth(t, 148, 180) * before * (1 - lower * (h < 0 ? 1 : 0))
        hunker(0.7 * pulse(t, 14, 44, 80, 100) * before)
        arms(.knees, 0.7 * pulse(t, 14, 44, 80, 100) * before)
        shuffle(to: V(0, 0, 0.86), walk)
        foot[0] += V(0.24, 0.48, -0.02) * draw
        shift += V(-0.17, 0.03, -0.02) * draw
        hips += V(-0.10, 0, 0.30) * draw
        ribs.z += 0.16 * draw
        arms(.wide, 0.9 * draw)
        track.z += 0.16 * drive * (1 - home)
        let stamp = snap * (1 - smooth(h, delay + 5, delay + 13))
        let low = b.move == .lowKick
        foot[0] += V(-0.04, low ? 0.05 : 0.15, 0.42) * stamp
        shift += V(-0.10, -0.075, 0.05) * stamp
        hips += V(low ? -0.10 : -0.20, -0.22, 0.05) * stamp
        ribs += V(0.18, 0.10, 0.03) * stamp
        arm[0].pull(.knees, 0.8 * stamp)
        arm[1].pull(.wide, 0.8 * stamp)
        puff += 0.9 * stamp
        ripple += Self.shudder(h - delay)
      case .strength, .vitalThrow, .bide, .counter:
        // Gets both hands on, straightens its back, and turns out from under.
        let walk = phase(t, 92, 158)
        let draw = smooth(t, 56, 132) * before
        hunker(0.7 * pulse(t, 10, 40, 80, 104) * before)
        shuffle(to: V(0, 0, 0.88), walk)
        arms(.wide, 0.9 * draw)
        hunker(0.4 * smooth(t, 150, 176) * before)
        face.x += 0.08 * draw
        shuffle(to: V(0, 0, 1.02), drive, lift: 0.05, first: 0)
        let hold = snap * (1 - smooth(h, delay + 11, delay + 19))
        let lift = pulse(h, delay + 1, delay + 6, delay + 8, delay + 13)
        let fling = pulse(h, delay + 6, delay + 11, delay + 14, delay + 23)
        arms(.grab, hold)
        hunker(0.5 * snap * (1 - smooth(h, delay, delay + 5)))
        hips.x -= 0.16 * lift
        ribs += V(-0.30, 0, 0) * lift
        shift += V(0, 0.045, -0.03) * lift
        for i in 0..<2 { arm[i].fore.y += 0.5 * lift; arm[i].hand.y += 0.4 * lift }
        hips.y -= 0.46 * fling
        ribs += V(0.12, -0.62, -0.14) * fling
        face += V(0.05, 0.24, 0) * fling
        arm[0].pull(.slapped, fling)
        arm[1].pull(.trailing, 0.8 * fling)
        gut -= 0.9 * lift
        puff += 0.8 * fling
      case .bodySlam:
        // Off the ground, all of it.
        let walk = phase(t, 92, 146)
        let coil = smooth(t, 152, 180) * before
        hunker(0.8 * pulse(t, 12, 44, 80, 100) * before)
        shuffle(to: V(0, 0, 0.40), walk)
        hunker(1.05 * coil)
        arms(.trailing, 0.9 * coil)
        heave(to: V(0, 0, 0.98), drive, height: 0.34)
        arms(.wide, strike)
        hips.x += 0.26 * strike
        ribs.x += 0.12 * strike
        face.x -= 0.20 * strike
        shift += V(0, -0.02, 0.06) * strike
        gut += 1.6 * pulse(h, delay - 1, delay + 1, delay + 4, delay + 13)
        ripple += Self.shudder(h - delay)
        puff += 1.2 * strike
      case .focusPunch, .rockSmash, .brickBreak, .karateChop, .skyUppercut:
        // One hand, once, with the back foot behind it.
        let rising = b.move == .skyUppercut
        let over = b.move == .rockSmash || b.move == .brickBreak || b.move == .karateChop
        let walk = phase(t, 92, 154)
        let draw = smooth(t, 20, 76) * before
        hunker((0.8 * pulse(t, 16, 58, 88, 108) + 0.9 * smooth(t, 152, 180)) * before)
        shuffle(to: V(0, 0, 0.86), walk)
        arm[0].pull(over ? .raised : .wound, draw)
        if rising { arm[0].pull(.down, 0.55 * smooth(t, 150, 180) * before) }
        arm[1].pull(.thrust, 0.55 * draw)
        ribs += V(over ? -0.10 : 0.02, 0.42, 0) * draw
        hips.y += 0.16 * draw
        face.y -= 0.28 * draw
        if b.move == .focusPunch {
          // Holds still by force.
          let tremble = sin(t * 0.93) * pulse(t, 40, 80, 170, 190) * before
          arm[0].curl += 0.65 * draw + 0.04 * tremble
          ribs.z += 0.007 * tremble
          gut += 0.5 * draw
          puff += 0.25 * draw
        }
        shuffle(to: V(0.02, 0, 1.0), drive, lift: 0.05, first: 0)
        arm[0].pull(over ? .hammered : .thrust, strike)
        if b.move == .focusPunch { arm[0].pull(.hammered, strike); arm[0].fore.y += 0.35 * strike; arm[0].curl += 1.35 * strike }
        if b.move == .karateChop || b.move == .brickBreak { arm[0].palm = arm[0].palm + (V(-1, 0, 0) - arm[0].palm) * strike }
        if rising {
          arm[0].pull(.raised, 0.9 * strike)
          arm[0].upper.z += 0.55 * strike
          shift.y += 0.11 * strike
          ribs.x -= 0.34 * strike
          face.x -= 0.18 * strike
        }
        arm[1].pull(.trailing, strike)
        hips.y -= 0.30 * strike
        ribs += V(over ? 0.30 : 0.12, -0.52, 0) * strike
        face += V(0, 0.32, 0) * strike
        shift += V(0, over ? -0.08 : -0.03, 0.09) * strike
        gut -= 0.8 * strike
        puff += 0.7 * strike
        ripple += Self.shudder(h - delay)
      case .armThrust, .fakeOut, .pound, .furyCutter:
        // Tsuppari. Palm over palm over palm, feet sliding in under them.
        let walk = phase(t, 92, 164)
        hunker(0.8 * pulse(t, 8, 34, 76, 104) * before)
        shuffle(to: V(0, 0, 0.84), walk)
        let ready = smooth(t, 30, 70) * before
        hunker(0.45 * ready)
        for k in 0..<6 {
          let at = 104 + Float(k) * 12
          let out = pulse(t, at, at + 5, at + 7, at + 14) * before
          let i = k % 2
          let side: Float = i == 0 ? 1 : -1
          arm[i].pull(.thrust, 0.66 * out)
          ribs.y -= side * 0.13 * out
          gut -= 0.2 * out
        }
        arm[0].pull(.chamber, smooth(t, 176, 190) * before)
        ribs.y += 0.30 * smooth(t, 176, 190) * before
        shuffle(to: V(0, 0, 1.0), drive, lift: 0.05, first: 0)
        let fake = b.move == .fakeOut
        let last = fake ? 1 : 4
        for k in 0..<last {
          let i = k % 2
          let side: Float = i == 0 ? 1 : -1
          let at = delay + Float(k) * 5.5 - 4
          let end = k == last - 1 ? at + 13 : at + 5
          let out = pulse(h, at, at + 4, end, end + 6)
          arm[i].pull(.thrust, out)
          arm[1 - i].pull(.chamber, 0.8 * out)
          hips.y -= side * 0.10 * out
          ribs += V(0.06, -side * 0.34, 0) * out
          face.y += side * 0.20 * out
          shift += V(0, -0.02, 0.05) * out
          gut -= 0.5 * out
          puff += 0.35 * out
        }
        if fake { arms(.clasp, strike) }
        hunker(0.4 * strike)
      default:
        // Harite: the whole barrel turns and the open hand arrives last.
        // The other one is already on its way back.
        let both = b.move == .aerialAce || b.move == .dragonClaw || b.move == .wingAttack
        let spare = b.move == .falseSwipe
        let walk = phase(t, 92, 160)
        let hold = smooth(t, 20, 64) * before
        hunker(0.8 * pulse(t, 4, 24, 70, 100) * before)
        shuffle(to: V(0, 0, 0.84), walk)
        hunker(0.35 * smooth(t, 150, 178) * before)
        arm[0].pull(.wound, hold)
        arm[1].pull(both ? .wound : .thrust, (both ? 1 : 0.6) * hold)
        hips.y += (both ? 0 : 0.20) * hold
        ribs += V(-0.06, both ? 0 : 0.50, 0.04) * hold
        face.y -= (both ? 0 : 0.34) * hold
        shuffle(to: V(0.02, 0, 1.0), drive, lift: 0.05, first: 0)
        arm[0].pull(.slapped, strike)
        arm[1].pull(both ? .slapped : .trailing, strike)
        hips.y -= (both ? 0 : 0.34) * strike
        ribs += V(0.16, both ? 0 : -0.62, both ? 0 : -0.08) * strike
        face.y += (both ? 0 : 0.40) * strike
        shift += V(0, -0.05, 0.09) * strike
        gut -= 0.6 * strike
        puff += 0.9 * strike
        ripple += Self.shudder(h - delay)
        if !both {
          let cock = pulse(h, 1, delay + 1, delay + 3, delay + 7)
          let answer = pulse(h, delay + 3, delay + 8, delay + 11, delay + 19) * (spare ? 0.5 : 1)
          arm[1].pull(.wound, 0.85 * cock)
          arm[1].pull(.slapped, answer)
          arm[0].pull(.chamber, 0.7 * answer)
          hips.y += 0.42 * answer
          ribs.y += 0.92 * answer
          face.y -= 0.46 * answer
        }
      }
      shuffle(to: .zero, home, lift: 0.060, first: 0)
      hunker(0.6 * settle)
      puff += 0.4 * settle
      // Nothing to hit. It straightens, looks, and slides back to its mark.
      let abort = b.missed ? phase(b.age, 99, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        shuffle(to: .zero, abort, first: 0)
        face += V(0.06, 0.20, 0.04) * arc(abort)
      }
    }

    // What half a ton does for a moment after it stops.
    static func shudder(_ t: Float) -> Float {
      guard t > 0, t < 22 else { return 0 }
      return sin(t * 0.92) * (1 - t / 22) * smooth(t, 0, 1.5)
    }

    // Moves the ground. Earthquake is one stamp from as high as the leg
    // goes. Magnitude is left, right, left, and then both hands as well.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, 4))
      if b.move == .earthquake {
        hunker(0.8 * pulse(t, 2, 14, 18, 30) * w)
        shiko(0, pulse(t, 16, 40, 47, 54) * ready * w, pulse(t, 51, 55, 190, 240) * ready * w, phase(t, 54, 98), wobble: t, power: 1.1)
        // Leans on the shaking until it is told to stop.
        ribs.z += 0.018 * sin((t - 54) * 0.31) * pulse(t, 54, 60, 190, 240) * ready * w
        shiko(1, pulse(h, -1, 0, 1, 4) * w * 0.7, pulse(h, 3, 6, 13, 31) * w, phase(h, 5, 34), wobble: h, power: 1.1)
      } else {
        for (i, at) in [Float(28), 56, 84].enumerated() {
          let k = i == 1 ? 1 : 0
          let power = 0.55 + 0.2 * Float(i)
          shiko(k, 0.8 * power * pulse(t, at - 20, at - 7, at - 5, at + 1) * ready * w, power * pulse(t, at - 2, at + 1, at + 5, at + 18) * ready * w,
            phase(t, at, at + 26), wobble: t, power: power)
        }
        let hold = smooth(t, 92, 114) * ready * w
        arms(.raised, hold)
        shift.y += 0.03 * hold
        ribs.x -= 0.12 * hold
        let drop = pulse(h, 0, 5, 13, 31) * w
        hunker(1.1 * drop)
        ribs.x += 0.46 * drop
        face.x -= 0.22 * drop
        // Down the front of the belly, not through the thighs.
        arms(.hammered, drop)
        puff += 1.1 * drop
        ripple += Self.shudder(h - 4) * w
      }
    }

    // Weather, water and falling rock. Both arms call it down, and a hand
    // brings it.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 158 : 194
      let load = pulse(a, 6, 30, 38, 58) * w
      let raise = pulse(a, 38, 78, end - 14, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      hunker(0.9 * load)
      arms(.knees, 0.8 * load)
      let roll = sin(a * 0.105) * raise
      arms(.raised, raise)
      arm[0].hand += V(0.18 * roll, 0, 0.16 * roll)
      arm[1].hand += V(-0.18 * roll, 0, -0.16 * roll)
      ribs += V(-0.16, 0.05 * roll, 0.05 * roll)  * raise + V(0.26, 0, 0) * drop
      face += V(-0.30, 0, 0) * raise + V(0.02, 0, 0) * drop
      arms(.hammered, drop)
      hunker(0.75 * drop)
      shift += V(0.02 * roll, 0.035 * raise, 0)
      gut += 0.8 * raise - 0.5 * drop
      puff += 0.25 * raise + 0.9 * drop
    }

    // Holds itself. The guard is a wall of two hands. Strength is slapped
    // into the belly and then shown to the back row.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute:
        let lock = pulse(a, 10, 34, end - 54, end - 22) * w
        let slam = pulse(a, 28, 33, 36, 50) * w
        hunker(0.9 * lock)
        arms(.shell, lock)
        face.x += 0.12 * lock
        ears += 0.5 * lock
        gut += 0.5 * lock
        puff += 0.7 * slam
        ripple += Self.shudder(a - 33) * 0.6 * w
        shift.y += 0.004 * sin(a * 0.16) * lock
      case .bulkUp, .swordsDance, .focusEnergy, .howl, .dragonDance, .mudSport:
        let set = pulse(a, 8, 32, end - 100, end - 84) * w
        let show = pulse(a, end - 96, end - 74, end - 44, end - 10) * w
        hunker(0.55 * set)
        arms(.belly, set)
        ribs.x -= 0.10 * set
        for k in 0..<6 {
          let at = 42 + Float(k) * (end - 144) / 5
          let i = k % 2
          let side: Float = i == 0 ? 1 : -1
          let away = pulse(a, at - 13, at - 5, at - 3, at + 1) * w
          let hit = pulse(a, at - 1, at + 1, at + 2, at + 9) * w
          arm[i].pull(.wide, 0.62 * away)
          gut -= 1.0 * hit
          ripple += Self.shudder(a - at) * 0.5 * w
          ribs.y += side * (0.07 * away - 0.05 * hit)
          puff += 0.25 * hit
        }
        // Both hands up, and the belly with them.
        arms(.wide, show)
        for i in 0..<2 { arm[i].upper.y += 0.35 * show; arm[i].fore.y += 0.6 * show; arm[i].hand += V(-0.25, 0.4, 0) * show }
        let strain = sin(a * 0.8) * show
        ribs += V(-0.17 * show, 0, 0.006 * strain)
        face.x -= 0.12 * show
        shift.y += 0.03 * show
        gut += 1.3 * show
        puff += 0.5 * show
      default:
        // Sits on its breath, one palm over the other in front of the knot.
        let still = pulse(a, 12, 52, end - 60, end - 14) * w
        let slow = sin((a - 12) * 0.075) * still
        hunker(0.6 * still)
        arms(.clasp, still)
        for i in 0..<2 { arm[i].hand.y += 0.25 * still }
        face += V(0.22 - 0.05 * slow, 0, 0) * still
        ribs.x -= 0.10 * still + 0.04 * slow
        gut += 0.9 * slow
        shift.y += 0.008 * slow
      }
    }

    // Stares, shoves of air, and anything thrown down the lane.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      let held = b.status ? min(1, max(0, b.force)) : pulse(a, 66, 94, 196, 250) * (b.impact < 0 ? 1 : 0)
      let out = max(held * w * (1 - 0.7 * load), shot)
      hunker(0.7 * load)
      gut += 0.9 * load
      switch b.move {
      case .growl, .roar, .screech, .supersonic, .howl:
        // Leans back, fills the barrel, empties it.
        ribs.x -= 0.24 * load
        face.x -= 0.10 * load
        arms(.wide, 0.85 * load)
        arms(.trailing, 0.7 * out)
        ribs.x += 0.12 * out
        face.x -= 0.20 * out
        shift += V(0, -0.05, 0.07) * out
        let rasp = sin(a * 0.71) * out
        face += V(0.014, 0, 0.010) * rasp
        gut += (0.10 * rasp - 1.0) * out
        puff += (0.8 + 0.1 * rasp) * out
      case .leer, .taunt, .yawn, .block, .confuseRay, .hypnosis, .attract:
        // Lowers the brow until it is all brow, and beckons.
        ribs.x += 0.18 * out
        face += V(0.12, 0.05, -0.10) * out
        shift += V(0, -0.06, 0.07) * out
        arm[1].pull(.knees, 0.8 * out)
        arm[0].pull(.thrust, 0.6 * out)
        arm[0].curl += (0.30 + 0.35 * sin(a * 0.19)) * out
      case .mudSlap, .sandAttack:
        // Scoops clay with the near hand and slings it.
        let dig = pulse(a, 34, 56, 62, 74) * w
        hunker(0.35 * dig)
        ribs += V(0.44, 0.20, 0) * dig + V(0, -0.40, 0) * out
        face.x -= 0.16 * dig
        arm[0].pull(.hammered, dig)
        arm[0].curl += 0.4 * dig
        arm[0].pull(.slapped, out)
        arm[0].fore.y += 0.35 * out
        arm[1].pull(.trailing, 0.7 * out)
      default:
        // Two palms and everything behind them.
        arms(.chamber, load)
        arms(.thrust, out)
        ribs.x += 0.12 * out - 0.08 * load
        shift += V(0, -0.055, 0.080) * out
        let kick = sin(a * 0.9) * out
        ribs.x += 0.006 * kick
        gut += (0.08 * kick - 0.6) * out
        puff += 0.7 * out
      }
      ears += 0.5 * out
    }

    // Lands on its seat, chin on its chest, gone.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let drop = pulse(b.age, 14, 38, end - 42, end - 8) * w
      let sleep = pulse(b.age, 44, 84, end - 74, end - 46) * w
      let slow = sin(b.age * 0.070)
      sit(drop)
      ripple += Self.shudder(b.age - 34) * w
      face += V(0.30, 0.06, 0.13) * sleep
      ribs += V(0.12 - 0.05 * slow, 0, 0.05) * sleep
      gut += 1.2 * slow * sleep
      puff += 0.12 * slow * sleep
      // Nods, catches itself, nods again.
      let start = pulse(b.age, end - 92, end - 88, end - 84, end - 72) * w
      face += V(-0.34, -0.04, -0.10) * start
      ears += 0.8 * start
    }

    mutating func sit(_ w: Float) {
      seat = max(seat, w)
      shift += (V(0, -0.17, -0.16) - shift) * w
      hips += (V(-0.30, 0.04, 0) - hips) * w
      ribs += (V(0.06, 0.04, 0) - ribs) * w
      face += (V(0.08, 0.02, 0) - face) * w
      arms(.knees, w)
      let fall = arc(w)
      for i in 0..<2 { arm[i].upper += V(0.2, 0.5, 0) * fall }
      puff += 0.5 * fall
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Henka: one slide out of the line, both hands ready to help them by.
        let out = phase(b.age, 47, 84), back = phase(b.age, 97, 140)
        let slip = pulse(b.age, 47, 80, 100, 138)
        track = moved
        track.y = 0
        let s: Float = moved.x < 0 ? -1 : 1
        let far = V(0.52 * s, 0, 0)
        for i in 0..<2 {
          // The outside foot opens the step and the inside foot closes it.
          let lead = (i == 0) == (s > 0)
          let u = lead ? phase(out, 0, 0.60) : phase(out, 0.36, 1)
          let v = lead ? phase(back, 0.36, 1) : phase(back, 0, 0.60)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.085 * (arc(u) + arc(v))
        }
        hips.z -= 0.13 * s * (arc(out) - arc(back))
        ribs += V(0.02, -0.34 * s, 0.10 * s) * slip
        face += V(0.05, 0.10 * s, -0.08 * s) * slip
        hunker(0.6 * slip)
        arms(.wide, 0.4 * slip)
        arm[s > 0 ? 1 : 0].pull(.thrust, 0.7 * slip)
        puff += 0.5 * arc(out)
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow, .aerialAce, .bodySlam, .stomp: delay = 6
      case .bite, .thunderShock, .peck, .leafBlade: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide, .brickBreak: delay = 8
      case .falseSwipe, .dragonClaw: delay = 5
      case .scratch, .cut, .fakeOut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 2.5, 6, 17) * ease
      let toss = pulse(t, 1, 6, 9, 21) * ease
      let shrug = b.knockout ? 0 : pulse(t, 13, 20, 23, 33) * ease
      // Low, wide, and glad to be hit there.
      hunker(0.85 * brace)
      arms(.shell, 0.45 * max(brace, press))
      face.x += 0.10 * brace
      gut += 0.6 * brace
      ribs.x -= 0.08 * press
      shift += V(0, -0.035, -0.040) * press
      // The belly takes it, hands it to the chest, and the hands fly last.
      gut -= 1.7 * blow
      ripple += Self.shudder(t) * 1.2 * ease
      shift += V(-0.01, -0.035, -0.070) * blow
      hips += V(-0.10, 0.10, 0) * blow
      ribs += V(-0.05 + 0.02 * blow, 0.24, 0.09) * blow + V(-0.13, 0, 0) * toss
      face += V(0.20, 0.10, 0) * blow + V(-0.34, 0.14, 0.12) * toss
      arms(.wide, 0.85 * toss)
      puff += 1.0 * blow
      ears += toss
      // Rolls its shoulders and slaps the spot.
      hunker(0.5 * shrug)
      arm[0].pull(.belly, 0.9 * shrug)
      face += V(0.10, -0.05, -0.05) * shrug
      gut -= 0.5 * pulse(t, 19, 21, 22, 27) * ease * (b.knockout ? 0 : 1)
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Slide back to those
        // prints, stand on them, then come home one foot at a time.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side) * 0.75
        let step = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        track = mark * (smooth(out, 0, 1) - smooth(home, 0, 1))
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.30 : 0, i == 0 ? 1 : 0.66)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.055 * arc(u) + 0.055 * arc(v)) * step
        }
        // Only a real throw takes it off the ground.
        let air = max(0, lift - 0.24) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = air
        for i in 0..<2 { foot[i].y += air }
      }
      if b.knockout { faint(t) }
    }

    // It rocks on its feet, arms going round for something to hold. Then
    // the seat, then the shoulders, and the barrel rolls to a stop.
    mutating func faint(_ t: Float) {
      let totter = pulse(t, 5, 10, 13, 18)
      ribs += V(0.12, -0.10, -0.16) * totter
      hips.z += 0.12 * totter
      foot[0].y += 0.10 * arc(phase(t, 6, 13))
      arm[0].pull(.raised, 0.7 * totter)
      arm[1].pull(.wide, 0.8 * totter)
      let drop = phase(t, 13, 20)
      sit(drop * drop * (3 - 2 * drop))
      let plop = pulse(t, 18, 20, 21, 29)
      gut += 1.0 * plop
      puff += 0.6 * plop
      ripple += Self.shudder(t - 19) * 1.3
      face.x += 0.20 * plop
      let u = phase(t, 23, 34)
      let lie = u * u * (1.6 - 0.6 * u)
      topple(lie)
      // Rolls past, rolls back.
      let rock = arc(phase(t, 34, 43)) - 0.45 * arc(phase(t, 43, 52))
      hips.x -= 0.13 * rock
      ribs.x -= 0.10 * rock
      puff += 0.5 * pulse(t, 32, 35, 36, 46)
      gut += 0.9 * pulse(t, 33, 36, 37, 46)
      ripple += Self.shudder(t - 34) * 1.2
      for i in 0..<2 { foot[i].y += 0.12 * arc(phase(t, 27 + 3 * Float(i), 43 + 3 * Float(i))) }
      face.y += 0.30 * smooth(t, 37, 48)
    }

    mutating func topple(_ w: Float) {
      flat = max(flat, w)
      shift += (V(0, 0, -0.62) - shift) * w
      hips += (V(-1.32, 0.05, 0) - hips) * w
      ribs += (V(-1.46, 0.03, 0) - ribs) * w
      face += (V(-1.26, 0.04, 0.05) - face) * w
      let near = Arm(
        upper: V(0.86, 0.10, -0.50), fore: V(0.84, 0.24, -0.50), hand: V(0.90, 0.38, -0.22), palm: V(0, 0.05, 1), curl: 0.28)
      let far = Arm(
        upper: V(0.90, 0.02, -0.46), fore: V(0.88, 0.12, -0.48), hand: V(0.94, 0.20, -0.24), palm: V(0, 0.05, 1), curl: 0.34)
      arm[0].pull(near, w)
      arm[1].pull(far, w)
      ears *= 1 - w
      tail *= 1 - w
    }

    // Beside a beaten opponent it chops one hand through the air, as you do
    // when you take the prize. For the trainer it gives them the whole ring:
    // clap, arms open, and one leg as high as it goes.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        hunker(0.7 * pulse(t, 0, 5, 6, 12) * w)
        arms(.wide, 0.7 * pulse(t, 0, 5, 6, 10) * w)
        arms(.clasp, pulse(t, 5, 10, 14, 20) * w)
        ripple += Self.shudder(t - 10) * 0.5 * w
        let raise = pulse(t, 17, 30, 37, 43) * w
        let slam = pulse(t, 41, 45, 48, 62) * w
        shiko(0, raise, slam, phase(t, 44, 74), wobble: t, power: 1.1)
        arms(.wide, 0.9 * raise)
        let roar = pulse(t, 46, 54, 68, 82) * w
        arms(.wide, roar)
        for i in 0..<2 { arm[i].upper.y += 0.40 * roar; arm[i].fore.y += 0.55 * roar; arm[i].hand += V(-0.2, 0.4, 0) * roar }
        ribs.x -= 0.20 * roar
        face.x -= 0.24 * roar
        gut += 1.3 * roar
      } else {
        let cuts: [(Float, Float)] = [(10, 0.28), (22, -0.30), (34, 0)]
        let up = pulse(t, 0, 9, 42, 56) * w
        arm[0].pull(.hammered, 0.9 * up)
        arm[0].palm = arm[0].palm + (V(-1, 0, 0) - arm[0].palm) * up
        arm[0].push = max(0.05, arm[0].push - 0.12 * up)
        for (at, x) in cuts {
          let lift = pulse(t, at - 8, at - 2, at, at + 4) * w
          arm[0].fore += V(x, 0.55, -0.2) * lift
          arm[0].hand += V(x, 0.75, -0.2) * lift
          face.x += 0.05 * pulse(t, at, at + 4, at + 5, at + 10) * w
        }
        arm[1].pull(.knees, 0.8 * up)
        hunker(0.4 * up)
        let proud = pulse(t, 44, 56, 66, 80) * w
        ribs.x -= 0.12 * proud
        face += V(-0.10, 0.12, 0) * proud
        gut += 1.0 * proud
      }
    }

    // Comes out of the ball round, lands square, and puts its hands up.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -14, 0)
      hunker(0.8 * tuck)
      arms(.shell, 0.8 * tuck)
      face.x += 0.20 * tuck
      for i in 0..<2 { foot[i].y += (0.09 - 0.02 * Float(i)) * tuck }
      let land = pulse(t, -4, 1, 5, settle + 8)
      hunker(1.25 * land)
      arms(.knees, 0.9 * land)
      puff += 1.2 * pulse(t, -5, 1, 3, 18)
      ripple += Self.shudder(t) * 1.3
      let near = pulse(t, settle + 6, settle + 13, settle + 17, settle + 26)
      let far = pulse(t, settle + 16, settle + 23, settle + 28, settle + 42)
      arm[0].pull(.thrust, 0.9 * near)
      arm[1].pull(.thrust, 0.9 * far)
      ribs += V(0.05, -0.22, 0) * near + V(0.05, 0.22, 0) * far
      face += V(0.06, 0.12, 0) * near + V(0.06, -0.12, 0) * far
      gut -= 0.5 * (near + far)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Belly,
  // sash and hair are driven by the difference between samples.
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
        if b.move == .dig || b.move == .dive || b.move == .fly || (b.move == .faintAttack && !b.missed) {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .earthquake || b.move == .magnitude {
          out.yaw = 0
          out.stance.quake(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.stance.track = moved
          for i in 0..<2 { out.stance.foot[i] = moved * (i == 0 ? 0.7 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .blizzard, .sheerCold, .rockSlide, .twister, .surf, .muddyWater, .waterSpout, .blastBurn,
            .frenzyPlant:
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
    guard joints.count == 41, joints[2].name == "Paunch", joints[16].name == "LArm",
      joints[30].name == "RArm", joints[40].name == "RToes"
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
      now.stance.foot[0].y += 0.05 * smooth(length(v), 0.002, 0.016)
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
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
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

  // Frame of a limb from its direction and the way the palm faces.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(x.y, -x.x, 0.01) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (x, y, cross(x, y))))
  }

  // Lowest parts of a hand at rest: slab ends and the thumb.
  private static let pads: [V] = [
    V(1.94, 1.388, 0.602), V(1.94, 1.388, 0.276), V(1.90, 1.388, -0.115), V(1.90, 1.388, 0.198), V(1.24, 1.388, 0.997),
    V(1.94, 1.480, 0.574), V(1.90, 1.480, -0.100),
  ]
  // The shell it sits and rolls on, as rest places on hips or chest.
  private static let shell: [(Int, V)] = [
    (0, V(0.46, 0.075, 0.25)), (0, V(-0.46, 0.075, 0.25)), (0, V(0.50, 0.26, -0.25)), (0, V(-0.50, 0.26, -0.25)),
    (0, V(0.53, 0.457, -0.40)), (0, V(-0.53, 0.457, -0.40)), (0, V(0.54, 0.671, -0.48)), (0, V(-0.54, 0.671, -0.48)),
    (1, V(0.59, 0.927, -0.456)), (1, V(-0.59, 0.927, -0.456)), (3, V(0, 0.974, -0.563)), (3, V(0, 1.191, -0.561)),
    (3, V(0.54, 1.358, -0.276)), (3, V(-0.54, 1.358, -0.276)), (3, V(0, 1.579, -0.435)), (5, V(0, 1.85, -0.38)),
    (5, V(0, 2.08, -0.18)), (5, V(0, 2.376, 0.05)),
  ]

  // Underside of one half of the barrel at rest.
  private static let haunch: [V] = [
    V(0.461, 0.072, 0.247), V(0.784, 0.26, 0.592), V(0.503, 0.26, -0.249), V(0.964, 0.26, 0.247), V(0.784, 0.26, -0.096),
    V(0.461, 0.26, 0.745),
  ]

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    var pelvis = p.hips
    pelvis.z = max(-0.60, min(0.60, pelvis.z))
    let hips = turn(pelvis * angles)
    let ribs = turn(p.ribs * angles)
    let head = turn(p.face * angles)
    let none = Q(angle: 0, axis: up)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let rush = max(-1, min(1, v0.z * 12))
    let sink0 = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let sink1 = v1.y + (late.stance.shift.y - later.stance.shift.y) / 5
    let bounce = max(-0.6, min(0.8, -sink0 * 9))
    let jolt = max(-1, min(1, (sink0 - sink1) * 16 + 0.55 * p.ripple))
    let nod = (late.stance.face - p.face) * angles
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles
    let off = max(p.seat, p.flat)

    attach(0, hips)
    let waist = simd_slerp(hips, ribs, 0.45)
    attach(1, waist)
    // The belly hangs off the spine: it swells, drops late, swings late.
    let gut = max(-1.8, min(1.8, p.gut + 0.35 * (later.stance.gut - p.gut)))
    let paunch = waist * turn(V(0.08 * jolt + 0.20 * swing.x, 0.5 * (swing.y + sway.y), 0.5 * swing.z))
    attach(2, paunch)
    m[2].columns.3 += SIMD4(paunch.act(V(0, -0.050 * jolt, 0.055 * gut - 0.030 * surge)), 0)
    attach(3, ribs)
    // Breath and blows change the girth of the chest as well.
    attach(4, simd_slerp(ribs, head, 0.42))
    attach(5, head)

    // Ears are two balls on short stalks.
    for (i, s) in [(6, Float(1)), (7, Float(-1))] {
      attach(i, head * turn(V(0.5 * nod.x + 0.10 * p.ears, 0.7 * nod.y - s * 0.28 * p.ears, 0.8 * nod.z - s * (0.22 * bounce + 0.10 * p.ears) + 0.05 * jolt)))
    }

    // Hair follows the skull a beat behind, and lies along the ground past
    // its head when the head is down there.
    let loose = 1 - p.flat
    let trail = V(
      (0.42 * nod.x - 0.45 * bounce - 0.16 * rush + 0.16 * surge + 0.10 * p.ribs.x - 0.05 * jolt) * loose + p.tail.x,
      (0.55 * nod.y + 0.25 * swing.y) * loose, 0.4 * nod.z * loose)
    let lie = head.inverse * Q(angle: -2.36, axis: right)
    let laid = simd_slerp(turn(trail), lie, p.flat)
    attach(8, head * laid)
    for (i, s) in [(9, Float(1)), (10, Float(-1))] {
      let fan = 0.10 * bounce + 0.16 * abs(nod.y) + 0.08 * max(0, rush)
      attach(i, head * laid * turn(V(trail.x * 0.8, trail.y * 0.9 + s * fan * loose, s * 0.12 * bounce * loose)))
    }

    // Lower the whole barrel to what each leg can do before solving either.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    if off == 0 {
      // Moves stack their crouches. The hide only squashes so far.
      let floor = p.track.y - 0.175
      let room = center.y - floor
      center.y = floor + 0.5 * (room + sqrt(room * room + 0.0004))
    }
    var ankles = [(V, Q, Float)]()
    let toe = j[26].pivot - j[25].pivot
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 24 : 38
      let base = j[k + 1].pivot
      let planted = p.foot[i] + p.poise[i]
      let excursion = planted - p.track * V(1, 0, 1)
      // Wide, and a little staggered so the near side leads.
      let print = V(base.x + s * 0.055, 0, base.z + (i == 0 ? 0.045 : -0.045))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, planted.y)
      let heel = p.heel[i] * (1 - smooth(height, 0, 0.12)) * (1 - off)
      ankle.y = base.y + height + toe.z * sin(heel) + (base.y - 0.02) * (cos(heel) - 1)
      ankle.z += toe.z * (1 - cos(heel)) + (base.y - 0.02) * sin(heel)
      let hang = min(0.45, 0.9 * height)
      let grounded = 1 - smooth(height, 0, 0.1)
      let out = max(0, planted.x * (i == 0 ? 1 : -1) - p.track.x * (i == 0 ? 1 : -1))
      let stand = turn(V(heel + hang, s * 0.22 - now.yaw * grounded, s * min(0.55, 1.1 * out * smooth(height, 0.05, 0.4))))
      if off == 0 {
        let socket = point(m[0], j[k].pivot)
        let total = length(base - j[k].pivot) * 1.12
        let flat = (ankle - socket - center) * V(1, 0, 1)
        let run = min(length(flat), total * 0.92)
        let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      }
      ankles.append((ankle, stand, height))
    }
    if off > 0 {
      // Sitting and rolling, the shell finds the ground by itself.
      var low: Float = 1
      for (i, v) in Self.shell { low = min(low, point(m[i], v).y) }
      let rest = -low + 0.035 * p.seat * (1 - p.flat) + 0.10 * p.flat
      center.y += (rest - center.y + p.track.y) * smooth(off, 0, 0.8)
    }

    // Arms, in the chest frame. The hands trail the shoulder by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 16 : 30
      let side = V(s, 1, 1)
      var a = p.arm[i]
      a.pull(late.stance.arm[i], 0.22)
      let before = late.stance.arm[i]
      let restUpper = normalize(j[k + 1].pivot - j[k].pivot)
      let restFore = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restDir = V(s, 0, 0), restPalm = V(0, -1, 0)
      let upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      var dir = normalize(a.hand * side)
      let palm = a.palm * side
      let blade = Q(from: restUpper, to: upper)
      let blunt = ribs * blade
      let push = max(0, a.push)
      m[k] = transform(blunt, j[k].pivot, point(m[3], j[k].pivot) + ribs.act(upper) * (push * 0.18))
      let lag = max(-0.45, min(0.45, dot(normalize(before.hand * side) - normalize(a.hand * side), normalize(palm)) * 0.7))
      var hand = ribs
      for pass in 0..<7 {
        let bend = Q(from: normalize(blade.act(restFore)), to: fore) * blade
        let wrist = grip(dir, palm) * grip(restDir, restPalm).inverse
        // The forearm carries part of the turn so the cuff never wrings.
        var share = bend.inverse * wrist
        if share.real < 0 { share = Q(vector: -share.vector) }
        m[k + 1] = transform(ribs * bend * simd_slerp(none, share, 0.36), j[k + 1].pivot, point(m[k], j[k + 1].pivot) + ribs.act(upper) * (push * 0.32))
        hand = ribs * wrist
        m[k + 2] = transform(hand, j[k + 2].pivot, point(m[k + 1], j[k + 2].pivot) + ribs.act(fore) * (push * 0.50))
        let low = Self.pads.map { point(m[k + 2], $0 * side).y }.min() ?? 0
        let deep = 0.075 - low - center.y
        if deep <= 0 || pass == 6 { break }
        let give = ribs.inverse.act(up)
        dir = normalize(dir + give * (deep * 1.15))
        fore = normalize(fore + give * (deep * 0.6))
      }
      let close = a.curl - lag
      let splay = max(0, 0.10 - a.curl * 0.35)
      for (n, bias) in [(3, Float(1)), (5, Float(-1))] {
        let knuckle = hand * turn(V(0, -s * bias * splay, -s * 0.85 * close * (bias > 0 ? 1 : 1.12)))
        attach(k + n, knuckle)
        attach(k + n + 1, knuckle * Q(angle: -s * 0.95 * max(-0.1, close), axis: forward))
      }
      attach(k + 7, hand * turn(V(0.75 * close, -s * (0.35 * close - 0.6 * splay), 0)))
    }

    // Each half of the barrel is pinned to the hip above and the ankle
    // below, and squashes along the line between them.
    var knee: [Float] = [0, 0]
    // A twisted crouch can push hide under the clay, so look and stand up.
    for pass in 0..<3 {
      for i in 0...1 {
        let s: Float = i == 0 ? near : -near
        let k = s > 0 ? 24 : 38
        let pivot = j[k].pivot, base = j[k + 1].pivot
        let hip = point(m[0], pivot)
        var (ankle, stand, height) = ankles[i]
        ankle -= center
        if off > 0 {
          // Off its feet the legs belong to the barrel, soles forward.
          let own = point(m[0], base + V(s * 0.05, 0.12 + 0.05 * p.flat, 0.20 - 0.10 * p.flat)) + up * (0.4 * height * p.flat)
          ankle += (own - ankle) * smooth(off, 0, 1)
          stand = simd_slerp(stand, hips * turn(V(-0.55, s * 0.30, 0)), smooth(off, 0, 1))
        }
        let bone = base - pivot
        let span = ankle - hip
        let long = length(span), rest = length(bone)
        let ratio = min(1.30, max(0.50, long / rest))
        // Keep the lobe facing with the hips, then lean it down its own leg.
        let axis = normalize(bone)
        let aim = Q(from: hips.act(axis), to: normalize(span)) * hips
        let squash = 1 / ratio.squareRoot() * (1 + 0.03 * jolt * (i == 0 ? 1 : 0.8))
        // Stretch along the bone, bulge across it.
        var shape = matrix_identity_float4x4
        for c in 0..<3 {
          var e = V.zero
          e[c] = 1
          let along = axis * axis[c]
          shape[c] = SIMD4(along * ratio + (e - along) * min(1.22, squash), 0)
        }
        m[k] = transform(aim, .zero, hip) * shape * transform(none, pivot, .zero)
        // A raised foot is drawn up into the hide, not left hanging off it.
        let tuck = 0.13 * smooth(height - p.track.y, 0.06, 0.45) * (1 - off)
        m[k + 1] = transform(stand, base, ankle - normalize(span) * tuck)
        attach(k + 2, stand * turn(V(-p.heel[i] * (1 - off) * (1 - smooth(height, 0, 0.12)), 0, 0)))
        knee[i] = max(0, height - p.track.y) * (1 - off) + 0.35 * max(0, 1 - ratio)
      }
      if pass == 2 || off > 0 { break }
      var low: Float = 1
      for v in Self.haunch {
        low = min(low, point(m[24], v).y, point(m[38], v * V(-1, 1, 1)).y)
      }
      let under = 0.012 - low - center.y
      if under <= 0 { break }
      center.y += under
    }

    // The sash. Every flap swings on its tucked edge, away from the body.
    let slope = max(0, p.ribs.x)
    let puff = max(-0.1, min(1.5, p.puff + 0.5 * (later.stance.puff - p.puff)))
    let whip = max(-0.5, min(1, 0.9 * bounce + 0.10 * jolt))
    func flare(_ d: V, _ angle: Float) -> Q {
      let axis = normalize(cross(V(0, -1, 0), d))
      return Q(angle: max(-0.04 - 0.22 * p.flat, min(1.15, angle)), axis: axis)
    }
    let spun = V(0, 0.8 * swing.y, 0)
    // Shoulders turned across the hips drag the cloth over the thighs.
    let wring = max(0, abs(p.ribs.y - p.hips.y) - 0.08)
    let apron = 0.62 * slope + 0.30 * puff + 0.45 * whip - 0.34 * surge + 0.10 * max(0, gut) + 0.35 * max(knee[0], knee[1]) + 0.55 * max(0, p.ribs.x - p.hips.x)
    // Crouched over its hands, the hem trails forward along the clay.
    var trailing: Float = 0
    for _ in 0..<5 {
      attach(11, ribs * turn(spun * 0.6 + V(0, 0, 0.5 * swing.z)) * flare(forward, (apron + 0.4 * trailing) * loose))
      attach(12, ribs * turn(spun * 1.1 + V(0, 0, 0.9 * swing.z)) * flare(forward, (apron + trailing + 0.28 * puff + 0.35 * whip - 0.25 * surge) * loose))
      let low = min(point(m[12], V(0.387, 0.583, 1.143)).y, point(m[12], V(0, 0.583, 1.234)).y, point(m[12], V(-0.387, 0.583, 1.143)).y) + center.y
      if low > 0.02 { break }
      trailing += (0.022 - low) * 2.2
    }
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 13 : 27
      let lift = 0.42 * puff + 0.55 * whip + 0.75 * knee[i] + 0.55 * wring
      let toward = s * spun.y
      // A hand laid on the thigh holds that flap down.
      let smother = smooth(-normalize(p.arm[i].hand).y, 0.05, 0.40) * (1 - smooth(p.ribs.x, 0.35, 0.6))
      attach(k, ribs * turn(spun * 0.7) * flare(normalize(V(s * 0.62, 0, 0.78)), (0.72 * slope + 0.45 * max(0, p.ribs.x - p.hips.x) + (1 - 0.8 * smother) * lift - 0.22 * surge - 0.25 * toward) * loose))
      attach(k + 1, ribs * turn(spun * 0.7) * flare(V(s, 0, 0), (lift + 0.6 * s * swing.z) * loose))
      attach(k + 2, ribs * turn(spun * 0.7) * flare(normalize(V(s * 0.5, 0, -0.86)), (0.9 * lift + 0.22 * surge + 0.25 * toward - 0.3 * slope) * loose - 0.26 * p.flat))
    }

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
