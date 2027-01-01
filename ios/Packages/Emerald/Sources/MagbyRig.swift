import simd

// Regular #240, Emerald 240, on the 54 joint bind from skin240.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near hand always leads.
// Magby is a toddler with a furnace in it. The head is a third of its
// weight and arrives late to everything, the legs are too short to stride so
// it scurries, and any strong feeling comes out of the beak.
enum MagbyRig {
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

  // A knock that rings on: out fast, back past the middle, and dead by `life`.
  private static func ring(_ t: Float, _ life: Float) -> Float {
    guard t > 0, t < life else { return 0 }
    let u = 1 - t / life
    return sin(t * 0.52) * u * u
  }

  // Tiles of the eye sheet, in the order skin240 binds them.
  private enum Look: Int { case awake, heavy, shut, dazed, glare, happy, startled, hurt }

  // Limb directions in the chest frame, +X outward. The palm faces the
  // ground in the bind. Wrist folds toward it and claw closes the nails.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var claw: Float = 0

    // Held out in front like a child in mittens.
    static let ready = Arm(
      upper: V(0.80, -0.50, 0.30), fore: V(0.30, -0.10, 0.90), palm: V(-0.35, -0.90, 0), wrist: 0.12)
    static let flung = Arm(
      upper: V(0.90, 0.10, -0.44), fore: V(0.72, 0.24, -0.58), palm: V(0.10, -0.90, 0.40), wrist: -0.25, claw: -0.3)
    static let wide = Arm(
      upper: V(0.98, 0.18, 0.08), fore: V(0.86, 0.44, 0.22), palm: V(0, -0.5, 0.85), wrist: -0.2, claw: -0.3)
    static let skyward = Arm(
      upper: V(0.76, 0.62, 0.18), fore: V(0.40, 0.90, 0.12), palm: V(-0.2, 0, 1), wrist: -0.1, claw: -0.3)
    static let cocked = Arm(
      upper: V(0.72, 0.22, -0.66), fore: V(0.50, 0.70, 0.14), palm: V(0, -0.4, 1), wrist: 0.1, claw: 0.5)
    static let jab = Arm(
      upper: V(0.32, -0.02, 0.95), fore: V(0.04, 0.02, 1), palm: V(-0.1, -1, 0), wrist: 0, claw: 0.6)
    static let raked = Arm(
      upper: V(0.30, -0.42, 0.84), fore: V(-0.42, -0.62, 0.66), palm: V(-0.5, -0.3, -0.8), wrist: 0.4, claw: 0.3)
    static let guarded = Arm(
      upper: V(0.56, 0.24, 0.80), fore: V(-0.34, 0.66, 0.66), palm: V(-0.1, 0, -1), wrist: 0.25, claw: 0.2)
    static let beak = Arm(
      upper: V(0.50, 0.14, 0.84), fore: V(-0.66, 0.54, 0.52), palm: V(-0.4, 0.2, -0.9), wrist: 0.35, claw: 0.2)
    static let tummy = Arm(
      upper: V(0.80, -0.46, 0.46), fore: V(-0.16, -0.40, 0.92), palm: V(-0.55, -0.2, -0.75), wrist: 0.22)
    static let lap = Arm(
      upper: V(0.78, -0.60, 0.22), fore: V(0.10, -0.70, 0.70), palm: V(-0.3, -0.9, -0.2), wrist: 0.15, claw: 0.1)
    static let slack = Arm(
      upper: V(0.92, 0.10, -0.28), fore: V(0.82, 0.42, -0.30), palm: V(0, 0.2, 1), wrist: 0.1, claw: 0.2)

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
    var toes: [Float] = [0, 0]
    var spin: Float = 0
    var shift = V(0, -0.016, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.02, 0.06, 0)
    var ribs = V(0.05, 0.08, 0)
    var face = V(-0.01, 0.02, 0)
    var arm = [Arm.ready, Arm.ready]
    var tail = V.zero
    // Air in the belly, air in the cheeks, and how far the beak is open.
    var fill: Float = 0
    var puff: Float = 0
    var gape: Float = -0.55
    // The front lumps are its eyebrows. Heat swells the whole crown.
    var brow: Float = 0
    var heat: Float = 0
    var look = [Look.awake, Look.awake]
    var sit: Float = 0
    var flat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 577)
      let cycle = Float(tick % 91) / 91
      let breath = smooth(cycle, 0, 0.42) * (1 - smooth(cycle, 0.50, 0.96))
      let calm = 0.35 + 0.65 * quiet
      fill = 0.34 * breath * calm
      shift.y += 0.006 * breath * calm
      ribs.x -= 0.030 * breath * calm
      face.x += 0.020 * breath * calm
      heat = 0.20 * breath * calm
      for i in 0..<2 {
        arm[i].upper.y += (0.07 + 0.02 * Float(i)) * breath * calm
        arm[i].claw += 0.10 * breath * calm
      }

      // Cannot stand still. Rocks its whole weight from sole to sole.
      let rock = (pulse(t, 8, 30, 44, 66) - pulse(t, 54, 76, 90, 116)
        + 0.8 * pulse(t, 236, 258, 270, 292)) * quiet
      shift.x += 0.040 * rock
      hips.z -= 0.070 * rock
      ribs.z -= 0.020 * rock
      face.z += 0.075 * rock
      tail.y -= 0.22 * rock
      heel[0] = 0.20 * max(0, -rock)
      heel[1] = 0.20 * max(0, rock)

      // A hiccup. It feels it coming, out it pops, and both hands clap over
      // the beak while it checks whether anybody saw.
      let brew = pulse(t, 122, 146, 151, 154) * quiet
      let hic = pulse(t, 151, 154, 156, 164) * quiet
      let hush = pulse(t, 160, 172, 206, 224) * quiet
      let peek = pulse(t, 178, 188, 196, 212) * quiet
      puff += 0.75 * brew + 0.18 * hush
      fill += 0.42 * brew - 0.20 * hic
      brow += 0.55 * brew + 0.70 * hic + 0.40 * hush
      face += V(-0.10, 0, 0) * brew + V(-0.20, 0, 0) * hic + V(0.09, 0.40, 0.08) * peek + V(0.05, 0, 0) * hush
      shift.y += 0.030 * hic - 0.012 * brew
      heel[0] = max(heel[0], 0.40 * hic)
      heel[1] = max(heel[1], 0.40 * hic)
      gape += 1.05 * hic + 0.10 * hush
      heat += 0.35 * brew + 0.8 * hic
      for i in 0..<2 { arm[i].pull(.wide, 0.5 * hic); arm[i].pull(.beak, hush) }
      if t > 150 && t < 214 && quiet > 0.5 { look = [.startled, .startled] }

      // Rubs a warm full belly, round one way and back the other.
      let pat = pulse(t, 302, 322, 372, 392) * quiet
      let stir = sin((t - 322) * 0.21) * pat
      arm[0].pull(.tummy, pat)
      arm[1].pull(.tummy, 0.55 * pat)
      arm[0].fore += V(0.20 * stir, 0.16 * cos((t - 322) * 0.21) * pat, 0)
      fill += 0.30 * pat
      face += V(0.10, 0, 0.10) * pat + V(0, 0, 0.05) * stir
      hips.y += 0.05 * stir
      gape += 0.40 * pat
      if t > 316 && t < 380 && quiet > 0.5 { look = [.happy, .happy] }

      // Two eager stamps at the opponent, with a glare it has practised.
      let dare = pulse(t, 436, 452, 512, 530) * quiet
      let one = phase(t, 458, 472), two = phase(t, 480, 494)
      foot[0].y += 0.070 * arc(one) * quiet
      foot[1].y += 0.070 * arc(two) * quiet
      let thump = pulse(t, 469, 472, 474, 482) + pulse(t, 491, 494, 496, 506)
      shift += V(0.040 * (arc(two) - arc(one)), -0.022 * thump, 0.012 * dare) * quiet
      hips.z += 0.09 * (arc(one) - arc(two)) * quiet
      ribs.x += 0.09 * dare
      face += V(0.03, 0, 0.06 * (arc(two) - arc(one))) * dare
      brow -= 0.55 * dare
      heat += 0.45 * dare
      fill += 0.25 * dare
      for i in 0..<2 { arm[i].upper += V(0.10, 0.18, -0.10) * dare; arm[i].claw += 0.55 * dare }
      if t > 446 && t < 518 && quiet > 0.5 { look = [.glare, .glare] }
      tail.x += 0.16 * thump * quiet

      if look[0] == .awake && quiet > 0.4 {
        for start in [62, 71, 228, 288, 404, 548] as [Float] {
          let b = t - start
          if b >= 0 && b < 7 { look = b < 2 || b >= 5 ? [.heavy, .heavy] : [.shut, .shut] }
        }
      }
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func eyes(_ l: Look, _ on: Bool) { if on { look = [l, l] } }

    mutating func squat(_ w: Float) {
      shift += V(0, -0.055, -0.020) * w
      hips.x += 0.10 * w
      ribs.x += 0.20 * w
      face.x -= 0.08 * w
      tail.x += 0.20 * w
    }

    // Short legs, so many little steps. Every print holds until its own foot
    // comes up, and the hips waddle over whichever one is down.
    mutating func scurry(to end: V, _ u: Float, steps n: Int, bounce: Float = 0.030) {
      guard u > 0 else { return }
      let gap = end - track, count = Float(n), s = u * count
      func place(_ i: Int) -> Float {
        var j = Int(min(count - 1, s))
        if j % 2 != i { j -= 1 }
        if j < 0 { return 0 }
        func stop(_ k: Int) -> Float { k < 0 ? 0 : k >= n - 2 ? 1 : (Float(k) + 1.35) / count }
        let v = smooth(min(1, s - Float(j)), 0.05, 0.92)
        return stop(j - 2) + (stop(j) - stop(j - 2)) * v
      }
      var beat: Float = 0
      for i in 0..<2 {
        foot[i] += gap * place(i)
        let j = Int(min(count - 1, s))
        let v = j % 2 == i ? smooth(s - Float(j), 0, 1) : 0
        foot[i].y += 0.075 * arc(v)
        beat += (i == 0 ? 1 : -1) * arc(v)
      }
      let live = pulse(u, 0, 0.08, 0.90, 1)
      track += gap * (0.55 * u + 0.45 * smooth(u, 0, 1))
      track.y += bounce * abs(beat) * live
      hips.z -= 0.13 * beat * live
      hips.y += 0.10 * beat * live
      ribs.z += 0.06 * beat * live
      face.z += 0.09 * beat * live
      ribs.x += (gap.z >= 0 ? 0.12 : -0.08) * live
      for i in 0..<2 {
        arm[i].pull(.flung, 0.45 * live)
        arm[i].upper.y += (i == 0 ? 0.18 : -0.18) * beat * live
      }
      tail.y += 0.20 * beat * live
    }

    // Both feet at once. It has to throw its arms to get off the ground.
    mutating func leap(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      let fly = arc(u), ahead = end.z >= track.z
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<2 {
        let late: Float = i == 0 ? 0 : 0.07
        let a = phase(u, late, late + 0.90)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.035) * arc(a)
        foot[i].z += (ahead ? 0.05 : -0.04) * arc(a)
        heel[i] = max(heel[i], 0.45 * pulse(u, 0, 0.05, 0.08, 0.2))
      }
      ribs.x += (ahead ? 0.10 : -0.10) * fly
      tail.x += 0.20 * fly
      arms(.wide, 0.35 * fly)
    }

    // MARK: Fire

    // Draws from the soles up: belly, cheeks, crown. Then the neck throws it.
    mutating func inhale(_ w: Float) {
      fill += 1.0 * w
      puff += 0.55 * w
      heat += 0.75 * w
      brow += 0.60 * w
      shift += V(0, 0.010, -0.050) * w
      hips.x -= 0.08 * w
      ribs.x -= 0.26 * w
      face.x -= 0.16 * w
      arms(.flung, 0.80 * w)
      heel[0] = max(heel[0], 0.18 * w)
      heel[1] = max(heel[1], 0.18 * w)
      tail.x -= 0.14 * w
    }

    mutating func exhale(_ w: Float, _ force: Float) {
      fill += 0.45 * w - 0.55 * force
      puff += 0.50 * w * (1 - 0.6 * force)
      gape += (1.00 + 0.65 * force) * w
      heat += 0.55 * w + 0.35 * force
      brow += (-0.45 - 0.15 * force) * w
      shift += V(0, -0.034, 0.030) * w - V(0, 0, 0.030) * force
      hips.x += 0.08 * w
      ribs.x += 0.22 * w + 0.05 * force
      face.x -= 0.10 * w + 0.05 * force
      arms(.flung, 0.72 * w)
      for i in 0..<2 {
        arm[i].upper.y -= 0.40 * w
        arm[i].fore.y -= 0.35 * w - 0.12 * force
        arm[i].claw += 0.8 * w
        toes[i] += 0.30 * w
      }
      tail.x += 0.16 * w + 0.08 * force
    }

    mutating func breathe(_ b: BattleBeat, _ w: Float) {
      let t = b.age + max(0, b.impact)
      let h = b.impact
      switch b.move {
      case .ember, .waterGun, .poisonSting, .mudSlap, .bulletSeed, .sonicBoom:
        // Three coals, spat one by one over a hop. The recoil of each kicks
        // the crown back before the next is on the tongue.
        let gulp = pulse(t, 5, 36, 42, 50) * w
        inhale(gulp)
        let spit = pulse(t, 49, 54, 74, 84) * w
        var shot: Float = 0
        for i in 0..<3 { shot += pulse(t, 52 + 6 * Float(i), 54 + 6 * Float(i), 55 + 6 * Float(i), 58 + 6 * Float(i)) }
        shot *= w
        let hop = phase(t, 47, 77)
        track.y += 0.075 * arc(hop) * w
        for i in 0..<2 { foot[i].y += (0.085 + 0.02 * Float(i)) * arc(phase(t, 47 + 2 * Float(i), 76)) * w }
        exhale(0.75 * spit, shot)
        face.x += 0.18 * spit - 0.17 * shot
        squat(0.7 * pulse(t, 38, 44, 46, 51) * w + 0.8 * pulse(t, 73, 78, 80, 92) * w)
        eyes(.shut, t > 24 && t < 48)
        eyes(.glare, t >= 48 && t < 96)
        // Watches them land, bouncing on its heels.
        let hope = pulse(t, 92, 112, 168, 210) * w * (h < 0 ? 1 : 0)
        brow += 0.35 * hope
        ribs.x += 0.08 * hope
        shift.y += 0.010 * abs(sin(t * 0.16)) * hope
      case .flamethrower, .fireSpin, .dragonBreath, .hydroPump, .iceBeam, .hyperBeam, .solarBeam, .waterPulse,
        .hydroCannon, .weatherBall, .shadowBall, .confusion, .psychic, .gust, .twister:
        let gulp = pulse(t, 8, 42, 45, 53) * w
        let out = smooth(t, 47, 54) * (1 - max(smooth(h, 5, 18), smooth(b.age, 214, 250))) * w
        let first = pulse(t, 51, 64, 66, 88), second = 0.74 * pulse(t, 90, 109, 113, 136)
        let force = (first + second + pulse(t, 143, 158, 164, 187)) * out
        inhale(gulp)
        exhale(out, force)
        // Flames shake a small body. Quick, tight and only while it burns.
        let judder = sin(t * 1.31) * out
        face += V(0.010, 0, 0.012) * judder
        ribs.z += 0.007 * judder
        for i in 0..<2 { arm[i].fore.y += 0.05 * judder }
        if b.move == .fireSpin || b.move == .twister {
          let stir = t * 0.149
          face += V(0.10 * sin(stir), 0.20 * cos(stir), 0) * out
          hips += V(0, 0.10 * cos(stir), 0.05 * sin(stir)) * out
        }
        eyes(.shut, t > 26 && t < 48)
        eyes(.glare, t >= 48 && out > 0.2)
        winded(pulse(h, 16, 22, 27, 36))
      case .fireBlast, .overheat, .waterSpout, .surf, .muddyWater:
        // Too big a breath. It fills until it is on tiptoe, and the blast
        // knocks it two steps backward.
        let end: Float = 58
        let gulp = pulse(t, 6, 50, end, end + 5) * w
        inhale(1.25 * gulp)
        let shake = sin(t * 1.17) * smooth(t, 34, 54) * gulp
        shift.x += 0.007 * shake
        ribs.z += 0.014 * shake
        heel[0] = max(heel[0], 0.50 * gulp)
        heel[1] = max(heel[1], 0.50 * gulp)
        shift.y += 0.022 * gulp
        let out = pulse(t, end, end + 5, end + 34, end + 58) * w
        exhale(1.05 * out, pulse(t, end, end + 5, end + 12, end + 32) * w)
        let back = phase(t, end + 3, end + 33), home = phase(t, end + 74, end + 104)
        let away = V(0, 0, -0.20) * w
        scurry(to: track + away, back, steps: 3, bounce: 0.012)
        scurry(to: track - away, home, steps: 3, bounce: 0.018)
        eyes(.shut, t > 22 && t < end)
        eyes(.glare, t >= end && t < end + 44)
        winded(pulse(t, end + 50, end + 66, end + 92, end + 118) * w)
      default: break
      }
    }

    // Spent. Shoulders drop, tongue out, a last wisp.
    mutating func winded(_ w: Float) {
      shift.y -= 0.020 * w
      ribs.x += 0.16 * w
      face.x += 0.12 * w
      arms(.lap, 0.7 * w)
      gape += 0.75 * w
      fill -= 0.25 * w
      brow += 0.30 * w
      eyes(.heavy, w > 0.4)
    }

    // MARK: Contact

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
      let strike = snap * (1 - smooth(h, delay + 5, delay + 15))
      let home = phase(h, delay + 7, 34)
      let run = phase(t, 92, 164)
      let set = smooth(t, 150, 178) * before
      // Every charge opens the same way: a stamp, a snort, and go.
      let huff = pulse(t, 12, 44, 58, 82) * before
      squat(0.55 * huff + 0.55 * pulse(t, 80, 90, 92, 104) * before)
      puff += 0.55 * huff
      heat += 0.6 * huff + 0.4 * set
      brow -= 0.55 * smooth(t, 30, 60) * before
      let paw = phase(t, 62, 82)
      foot[1].y += 0.055 * arc(paw) * before
      foot[1].z -= 0.050 * arc(paw) * before
      eyes(.glare, t > 40 && h < delay + 10)

      switch b.move {
      case .headbutt, .tackle, .doubleEdge, .outrage, .rollout, .flail, .spark, .flameWheel, .waterfall,
        .facade, .quickAttack, .pursuit:
        // All that head has to be good for something. Tucks the chin, runs
        // with its arms streaming, and dives lumps first.
        let quick = b.move == .quickAttack || b.move == .pursuit
        if quick {
          let a = phase(t, 58, 104), z = phase(t, 106, 152)
          scurry(to: V(-0.36, 0, 0.44), a, steps: 5, bounce: 0.018)
          scurry(to: V(0.06, 0, 0.92), z, steps: 5, bounce: 0.018)
          let lean = pulse(a, 0, 0.3, 0.6, 1) - pulse(z, 0, 0.3, 0.6, 1)
          ribs.z += 0.16 * lean * before
          face.y -= 0.25 * lean * before
        } else {
          scurry(to: V(0, 0, 0.88), run, steps: 7)
        }
        squat(0.9 * set)
        arms(.flung, 0.9 * max(set, 0.6 * pulse(run, 0, 0.15, 0.9, 1)))
        ribs.x += 0.05 * set
        face.x += 0.12 * run * before + 0.10 * set
        leap(to: V(0.02, 0, 1.24), drive, height: 0.08)
        hips.x += 0.42 * strike
        ribs.x += 0.52 * strike
        face.x += 0.66 * strike
        shift += V(0, -0.020, 0.050) * strike
        heel[0] = max(heel[0], 0.70 * strike)
        heel[1] = max(heel[1], 0.70 * strike)
        arms(.flung, strike)
        // Seeing stars for a moment itself.
        let daze = pulse(h, delay + 6, delay + 10, delay + 14, delay + 22)
        face.z += 0.18 * sin(h * 0.55) * daze
        eyes(.shut, strike > 0.3)
      case .lowKick, .doubleKick:
        scurry(to: V(0, 0, 0.98), run, steps: 7)
        squat(0.5 * set)
        ribs.x -= 0.22 * set
        shift.x -= 0.030 * set
        leap(to: V(0.02, 0, 1.36), drive, height: 0.03)
        let whip = snap * (1 - smooth(h, delay + 3, delay + 10))
        foot[0] += V(-0.02, 0.13, 0.12) * whip
        toes[0] -= 0.5 * whip
        shift += V(-0.045, 0, -0.05) * whip
        hips += V(-0.34, -0.40, 0) * whip
        ribs += V(-0.40, 0.18, 0) * whip
        face += V(0.06, 0, 0) * whip
        arms(.wide, max(0.7 * set, whip))
      case .bite, .peck, .astonish:
        scurry(to: V(0, 0, 0.90), run, steps: 7)
        squat(0.7 * set)
        arms(.flung, 0.7 * set)
        gape += 1.5 * set * (b.move == .peck ? 0.1 : 1)
        face.x -= 0.24 * set
        leap(to: V(0, 0, 1.30), drive, height: 0.05)
        let tug = pulse(h, delay + 1, delay + 5, delay + 7, delay + 13)
        gape += -0.2 * strike
        ribs.x += 0.38 * strike
        face += V(0.20, 0, 0) * strike + V(-0.05, 0.42, 0.26) * tug
        arms(.jab, 0.8 * strike)
      case .scratch, .cut, .furyCutter, .falseSwipe, .aerialAce, .dragonClaw, .leafBlade, .wingAttack:
        // Slaps down with one mitten, then the other, eyes screwed shut.
        scurry(to: V(-0.03, 0, 0.98), run, steps: 7)
        let raise = smooth(t, 128, 170) * before
        squat(0.45 * set)
        arm[0].pull(.cocked, raise)
        arm[1].pull(.wide, 0.7 * raise)
        ribs += V(-0.12, 0.42, 0) * raise
        face.y -= 0.22 * raise
        leap(to: V(0.02, 0, 1.36), drive, height: 0.06)
        arm[0].pull(.raked, strike)
        arm[1].pull(.cocked, strike)
        ribs += V(0.30, -0.52, 0) * strike
        hips.y -= 0.24 * strike
        face.y += 0.30 * strike
        let again = pulse(h, delay + 4, delay + 8, delay + 10, delay + 17)
        arm[1].pull(.raked, again)
        arm[0].pull(.flung, again)
        ribs += V(0.10, 0.90, 0) * again
        face.y -= 0.40 * again
        eyes(.shut, strike > 0.3 || again > 0.3)
      default:
        // Winds the whole arm like a pitcher, runs, and throws itself in
        // behind one hot fist.
        let both = b.move == .strength || b.move == .rockSmash || b.move == .vitalThrow
        scurry(to: V(0, 0, 0.92), run, steps: 7)
        let wind = pulse(t, 22, 40, 84, 98) * before
        let whirl = 2 * .pi * 2 * smooth(t, 32, 90)
        let sweep = Arm(
          upper: V(0.72, 0.62 * cos(whirl), 0.62 * sin(whirl)),
          fore: V(0.40, 0.80 * cos(whirl - 0.4), 0.80 * sin(whirl - 0.4)), palm: V(-0.9, 0.1, 0.1), claw: 0.6)
        arm[0].pull(sweep, wind)
        ribs.x += 0.05 * cos(whirl) * wind
        let draw = smooth(t, 96, 150) * before
        arm[0].pull(.cocked, draw)
        arm[1].pull(both ? .cocked : .jab, (both ? 1 : 0.5) * draw)
        ribs.y += (both ? 0 : 0.50) * draw
        ribs.x -= (both ? 0.24 : 0.04) * draw
        face.y -= (both ? 0 : 0.26) * draw
        squat(0.8 * set)
        leap(to: V(0.02, 0, 1.38), drive, height: 0.12)
        if both {
          arms(.raked, strike)
          for i in 0..<2 { arm[i].fore.x += 0.30 * strike }
          ribs.x += 0.46 * strike
        } else {
          arm[0].pull(.jab, strike)
          arm[1].pull(.flung, strike)
          ribs += V(0.20, -0.62, 0) * strike
          hips.y -= 0.36 * strike
          face.y += 0.40 * strike
        }
        hips.x += 0.14 * strike
        shift += V(0, -0.020, 0.040) * strike
        heel[1] = max(heel[1], 0.75 * strike)
        gape += 1.0 * strike
        heat += 0.8 * strike
      }
      // Bounces off and trots back to its place.
      scurry(to: .zero, home, steps: 6, bounce: 0.040)
      face.x -= 0.05 * arc(home)
      squat(0.35 * pulse(h, 31, 34, 34, 38))
      let abort = b.missed ? phase(b.age, 97, 142) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        scurry(to: .zero, abort, steps: 6)
        eyes(.hurt, b.missed && b.age < 136)
        brow += 0.5 * arc(abort)
      }
    }

    // MARK: Status

    // Basks. Sinks, springs up with both arms, and hangs there grinning at
    // the light it has called.
    mutating func sunbathe(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end: Float = b.status ? 178 : 196
      let dip = pulse(a, 10, 36, 44, 54) * w
      let u = phase(a, 48, 78)
      let hang = pulse(a, 50, 68, end - 26, end + 8) * w * (1 - smooth(b.impact, 0, 8))
      squat(1.1 * dip)
      arms(.lap, 0.6 * dip)
      eyes(.shut, a > 20 && a < 50)
      track.y += 0.24 * arc(u) * w
      for i in 0..<2 { foot[i].y += (0.27 - 0.03 * Float(i)) * arc(phase(a, 48 + 2 * Float(i), 78)) * w }
      squat(0.9 * pulse(a, 74, 79, 81, 94) * w)
      arms(.skyward, hang)
      ribs.x -= 0.20 * hang
      face.x -= 0.26 * hang
      gape += 1.15 * hang
      heat += 1.0 * hang
      brow += 0.65 * hang
      fill += 0.45 * hang
      // Sways under it, arms together, like grass.
      let sway = sin((a - 90) * 0.105) * smooth(a, 88, 104) * hang
      hips.z += 0.06 * sway
      ribs.z -= 0.07 * sway
      face.z -= 0.08 * sway
      shift.x -= 0.022 * sway
      for i in 0..<2 { arm[i].upper.x += (i == 0 ? 0.12 : -0.12) * sway }
      tail.y += 0.25 * sway
      eyes(.happy, a > 64 && hang > 0.35)
      let drop = pulse(b.impact, 0, 4, 10, 26)
      arms(.raked, drop)
      ribs.x += 0.34 * drop
    }

    // Holds its breath and hardens: hands over the head, eyes tight.
    mutating func gather(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let hide = b.move == .protect || b.move == .harden || b.move == .defenseCurl || b.move == .reflect
        || b.move == .lightScreen || b.move == .block || b.move == .substitute
      let still = b.move == .calmMind || b.move == .meditate || b.move == .recover || b.move == .amnesia
        || b.move == .cosmicPower
      let lock = pulse(a, 10, 40, end - 78, end - 60) * w
      let burst = pulse(a, end - 72, end - 58, end - 40, end - 8) * w
      if hide {
        squat(1.0 * lock)
        for i in 0..<2 { arm[i].pull(.guarded, lock); arm[i].upper.y += 0.40 * lock; arm[i].fore.y += 0.30 * lock }
        face.x += 0.30 * lock
        brow -= 0.6 * lock
        puff += 0.7 * lock
        eyes(.shut, lock > 0.4)
      } else if still {
        // Sits down where it is and thinks about nothing.
        sit += (1 - sit) * lock
        arms(.lap, lock)
        ribs.x += 0.04 * lock
        face.x += 0.12 * lock
        fill += 0.35 * sin(a * 0.075) * lock
        eyes(b.move == .amnesia ? .heavy : .shut, lock > 0.5)
      } else {
        // Stokes. Every pump of the arms swells it a little further.
        let pump = sin(a * 0.30) * lock * smooth(a, 26, 44)
        inhale(0.75 * lock * smooth(a, 14, end - 80))
        arms(.cocked, 0.8 * lock)
        for i in 0..<2 { arm[i].upper.y += 0.22 * pump; arm[i].fore.y += 0.20 * pump }
        shift.y += 0.014 * pump - 0.012 * lock
        ribs.z += 0.010 * sin(a * 0.91) * lock * smooth(a, 60, 110)
        eyes(.glare, lock > 0.4)
      }
      if !still {
        arms(b.move == .howl ? .flung : .wide, burst)
        ribs.x -= 0.18 * burst
        face.x -= (b.move == .howl ? 0.50 : 0.14) * burst
        gape += 1.5 * burst
        heat += 1.1 * burst
        brow += 0.5 * burst
        shift.y += 0.014 * burst
        eyes(hide ? .awake : .glare, burst > 0.4)
      }
    }

    // Threats and tricks thrown across the lane.
    mutating func taunt(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 42, 58, 84) * w
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), b.status ? 0 : pulse(b.impact, 0, 3, 9, 28))
      switch b.move {
      case .growl, .roar, .screech, .supersonic, .howl:
        inhale(0.8 * load)
        exhale(out, 0.5 + 0.5 * sin(a * 0.24))
        face += V(0.012 * sin(a * 0.83), 0, 0.014 * sin(a * 0.71)) * out
        arms(.wide, 0.6 * out)
        eyes(.shut, load > 0.5)
        eyes(.glare, out > 0.35)
      case .confuseRay, .hypnosis:
        // Rolls its big head round in a slow ring until you follow it.
        let roll = pulse(a, 18, 44, 128, 164) * w
        let turn = a * 0.13
        face += V(0.13 * sin(turn), 0.26 * cos(turn), 0.22 * cos(turn + 0.5)) * roll
        ribs += V(0.05 * sin(turn - 0.5), 0.09 * cos(turn - 0.5), 0) * roll
        shift.x += 0.024 * cos(turn - 0.3) * roll
        arms(.wide, 0.45 * roll)
        for i in 0..<2 {
          arm[i].fore += V(0, 0.42 * sin(turn * 1.5 + 3.1 * Float(i)), 0.42 * cos(turn * 1.5 + 3.1 * Float(i))) * roll
        }
        gape += 0.45 * roll
        heat += 0.6 * roll
        eyes(.startled, roll > 0.4)
      case .yawn:
        let wide = pulse(a, 24, 62, 104, 140) * w
        gape += 2.1 * wide
        face.x -= 0.30 * wide
        ribs.x -= 0.14 * wide
        arm[0].pull(.skyward, 0.8 * wide)
        arm[1].pull(.beak, 0.7 * wide)
        eyes(.heavy, a > 14 && a < 40)
        eyes(.shut, wide > 0.5)
      case .sandAttack:
        // Turns its back foot to it and kicks up the floor.
        squat(0.5 * load)
        let kick = pulse(a, 72, 82, 86, 100) + pulse(a, 100, 110, 114, 130)
        foot[0].z += (0.16 * kick - 0.07 * load) * w
        foot[0].y += 0.06 * kick * w
        shift.x -= 0.035 * smooth(a, 40, 60) * w * (1 - smooth(a, 128, 150))
        hips.y -= 0.24 * kick * w
        ribs.x -= 0.12 * kick * w
        arms(.wide, 0.7 * kick * w)
        eyes(.glare, a > 40 && a < 140)
      default:
        // The scariest face it knows. Up on its toes, brows right down.
        let near = pulse(a, 34, 60, 150, 186) * w
        squat(0.5 * load)
        brow -= 1.0 * near
        ribs.x += 0.16 * near + 0.06 * out
        face += V(0.05, 0, 0.10 * sin(a * 0.05)) * near
        shift += V(0, 0.010, 0.035) * near
        heel[0] = max(heel[0], 0.26 * near)
        heel[1] = max(heel[1], 0.26 * near)
        arms(.cocked, 0.75 * near)
        for i in 0..<2 { arm[i].fore.z += 0.5 * near; arm[i].claw = 0.45 * sin(a * 0.21) * near }
        heat += 0.7 * near
        puff += 0.30 * near
        eyes(.glare, near > 0.25)
      }
    }

    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration, a = b.age
      let down = pulse(a, 24, 46, end - 40, end - 18) * w
      let sleep = pulse(a, 48, 88, end - 58, end - 38) * w
      squat(0.7 * pulse(a, 8, 24, 28, 44) * w)
      gape += 1.3 * pulse(a, 6, 22, 30, 44) * w
      sit += (1 - sit) * down
      arms(.lap, down)
      ribs.x += 0.18 * sleep
      // Nods lower with every breath, catches itself, and nods again.
      let nod = 0.5 + 0.5 * sin(a * 0.085)
      face += V(0.30 + 0.09 * nod, 0.05, 0.16) * sleep
      fill += 0.60 * nod * sleep
      puff += 0.30 * (1 - nod) * sleep
      gape += 0.45 * (1 - nod) * sleep
      heat += 0.3 * nod * sleep
      let startle = pulse(a, end - 52, end - 46, end - 40, end - 28) * w
      face.x -= 0.34 * startle
      brow += 0.8 * startle
      eyes(.heavy, a > 14 && a < 50)
      eyes(.shut, a >= 50 && a < end - 50)
      eyes(.startled, a >= end - 50 && a < end - 24)
    }

    // MARK: Reactions

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Scrambles clear and nearly goes over with the weight of its head.
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let slip = pulse(b.age, 49, 78, 98, 136)
        let s: Float = moved.x < 0 ? -1 : 1
        track = moved
        track.y = 0.07 * (arc(hop) + arc(back))
        let far = V(0.52 * s, 0, 0)
        for i in 0..<2 {
          let late: Float = i == 0 ? 0 : 0.14
          let u = phase(hop, late, late + 0.84), v = phase(back, 0.14 - late, 0.98 - late)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.11 * (arc(u) + arc(v))
        }
        let teeter = sin((b.age - 80) * 0.42) * pulse(b.age, 78, 84, 88, 100)
        hips.z -= 0.10 * s * slip
        ribs += V(-0.10, 0.16, -0.16 * s) * slip + V(0, 0, 0.12 * s) * teeter
        face += V(-0.05, -0.26, 0.16 * s) * slip
        arms(.wide, slip)
        for i in 0..<2 { arm[i].upper.y += (i == 0 ? 0.45 : -0.45) * teeter }
        brow += 0.7 * slip
        gape += 0.9 * slip
        eyes(.startled, b.age > 50 && b.age < 104)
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
      let sore = pulse(t, 13, 19, 23, 33) * ease
      // Peers out over its own mittens.
      squat(0.55 * brace)
      arms(.guarded, 0.85 * max(brace, 0.8 * press))
      face.x += 0.05 * brace
      puff += 0.45 * brace
      brow += 0.25 * brace + 0.6 * press
      eyes(.glare, brace > 0.5 && press < 0.2)
      eyes(.hurt, press > 0.35)
      ribs.x -= 0.12 * press
      shift.z -= 0.030 * press
      // The body goes first. The head catches up and overshoots.
      shift += V(0, -0.030, -0.040) * blow
      hips.x -= 0.14 * blow
      ribs += V(-0.40, 0.30, 0.08) * blow
      face += V(0.20, 0, 0) * pulse(t, 0, 1.5, 2, 5) + V(-0.46, 0.18, 0.16) * toss
      arms(.wide, blow)
      gape += 1.7 * toss
      brow += 0.9 * toss
      fill -= 0.3 * blow
      // Shakes it off from the crown down.
      let shake = sin((t - 13) * 0.95) * sore
      face += V(0.10, 0.30 * shake, 0.05 * shake)
        * V(sore, 1, 1)
      ribs.y += 0.06 * shake
      arms(.lap, 0.45 * sore)
      eyes(.shut, t >= 0 && t < 11)
      eyes(.hurt, t >= 11 && t < 30)
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, hold them, then patter home.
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
          foot[i].y = (0.085 * arc(u) + 0.060 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.045 * arc(out) * hop + air
        for i in 0..<2 { foot[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Lands on its bottom, sits there a beat with crosses for eyes while the
    // head goes round, then tips over backward and the feet follow.
    mutating func faint(_ t: Float) {
      let drop = phase(t, 7, 15)
      let plop = drop * drop
      let reel = pulse(t, 14, 17, 25, 31)
      let tip = phase(t, 25, 35)
      let lie = tip * tip * (2 - tip)
      sit += (1 - sit) * plop
      shift.y -= 0.012 * pulse(t, 14, 15.5, 16, 20)
      ribs += (V(0.06, 0.04, 0) - ribs) * plop
      hips += (V(0, 0.04, 0) - hips) * plop
      face += (V(0.10, 0.02, 0) - face) * plop
      face += V(0.13 * sin(t * 0.58), 0, 0.22 * cos(t * 0.58)) * reel
      ribs += V(0.03 * sin(t * 0.58 - 0.6), 0, 0.07 * cos(t * 0.58 - 0.6)) * reel
      arms(.lap, plop)
      flat = lie
      arms(.slack, lie)
      let bounce = arc(phase(t, 35, 42))
      face.x += 0.10 * bounce
      shift.y += 0.010 * bounce
      brow += (0.3 - brow) * plop
      puff *= 1 - plop
      heat *= 1 - plop
      gape += (0.55 - gape) * plop
      fill = -0.3 * plop
      eyes(.dazed, t >= 9)
    }

    // Beside a beaten opponent it stamps out a little dance. For the trainer
    // it jumps, blows a flame at the sky and winks.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let sink = pulse(t, 0, 9, 11, 16) * w
        let u = phase(t, 13, 37)
        let leap = arc(u) * w
        let land = pulse(t, 34, 38, 40, 48) * w
        squat(1.1 * sink)
        arms(.flung, sink)
        track.y += 0.40 * leap
        foot[0].y += 0.45 * leap
        foot[1].y += 0.42 * leap
        for i in 0..<2 { toes[i] -= 0.4 * leap }
        let cheer = pulse(t, 12, 20, 32, 40) * w
        arms(.skyward, cheer)
        face.x -= 0.16 * cheer
        gape += 1.6 * cheer
        heat += 0.8 * cheer
        squat(1.0 * land)
        eyes(.happy, t > 10 && t < 42)
        // Flame overhead, then a wink straight down the camera.
        let gulp = pulse(t, 39, 45, 46, 50) * w
        let blaze = pulse(t, 47, 51, 60, 68) * w
        inhale(0.7 * gulp)
        gape += 1.7 * blaze
        ribs.x -= 0.24 * blaze
        face.x -= 0.52 * blaze
        heat += 1.2 * blaze
        arms(.flung, blaze)
        eyes(.shut, t >= 42 && t < 62)
        let proud = pulse(t, 63, 73, 200, 201) * w
        arm[0].pull(.skyward, proud)
        arm[1].pull(.tummy, proud)
        ribs += V(-0.06, 0.10, 0.06) * proud
        face += V(-0.04, 0.22, 0.14) * proud
        gape += 1.1 * proud
        brow += 0.4 * proud
        if t >= 64 { look = [.happy, .awake] }
      } else {
        guard t > 0, w > 0 else { return }
        let go = pulse(t, 0, 8, 52, 64) * w
        for i in 0..<4 {
          let u = phase(t, 6 + 11 * Float(i), 18 + 11 * Float(i))
          let k = i % 2, s: Float = k == 0 ? 1 : -1
          foot[k].y += 0.085 * arc(u) * go
          shift.x -= 0.040 * s * arc(u) * go
          hips.z += 0.11 * s * arc(u) * go
          face.z -= 0.15 * s * arc(u) * go
          arm[k].upper.y += 0.55 * arc(u) * go
          track.y += 0.016 * arc(u) * go
        }
        arms(.skyward, 0.6 * go)
        gape += 1.3 * go
        heat += 0.6 * go
        brow += 0.5 * go
        eyes(.happy, go > 0.3)
      }
    }

    // Tumbles out of the ball in a hug, lands with a wobble that starts in
    // the belly and ends in the crown, and squares up.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -14, 1)
      squat(0.9 * tuck)
      arms(.guarded, tuck)
      face.x += 0.26 * tuck
      for i in 0..<2 { foot[i].y += (0.10 - 0.025 * Float(i)) * tuck; toes[i] += 0.3 * tuck }
      let land = pulse(t, -3, 1, 4, settle + 3)
      squat(1.25 * land)
      arms(.wide, land)
      let wobble = ring(t - 1, 42)
      fill += 0.45 * wobble
      face += V(0.12, 0, 0.08) * wobble
      ribs.z -= 0.05 * wobble
      let boast = pulse(t, settle + 6, settle + 16, settle + 30, settle + 48)
      arms(.cocked, 0.6 * boast)
      ribs.x -= 0.10 * boast
      heat += 0.9 * boast
      puff += 0.5 * boast
      brow -= 0.6 * boast
      eyes(.shut, t < 2)
      eyes(.startled, t >= 2 && t < settle + 6)
      eyes(.glare, boast > 0.3)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Lumps,
  // tail and hands are driven by the difference between samples.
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
    var busy = smooth(cheer, 0, 9)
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
      if t < 60 { busy = max(busy, 1 - smooth(t, 40, 60)) }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Two planted feet allow the hips a fraction of a borrowed spin.
    out.yaw = 0.45 * tanh(root.yaw * motion / 0.45)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.cast = true
          switch b.move {
          case .ember, .waterGun, .poisonSting, .mudSlap, .bulletSeed, .sonicBoom, .flamethrower, .fireSpin,
            .dragonBreath, .hydroPump, .iceBeam, .hyperBeam, .solarBeam, .waterPulse, .hydroCannon, .weatherBall,
            .shadowBall, .confusion, .psychic, .gust, .twister, .fireBlast, .overheat, .waterSpout, .surf,
            .muddyWater:
            // The breath is performed on the spot, so the shared hops and
            // skids would only fight it.
            out.yaw *= 0.4
            out.stance.track = moved * V(0.5, 0, 0.5)
            for i in 0..<2 { out.stance.foot[i] = out.stance.track * (i == 0 ? 0.6 : 0) }
            out.stance.breathe(b, weight)
          case .sunnyDay, .rainDance, .hail, .sandstorm, .futureSight, .thunder, .shockWave, .thunderbolt,
            .thunderShock, .blizzard, .sheerCold, .rockSlide, .earthquake, .magnitude, .rockTomb, .rockThrow,
            .swift:
            out.yaw *= 0.3
            out.stance.sunbathe(b, weight)
          case _ where b.targetsSelf:
            out.yaw *= 0.3
            out.stance.gather(b, weight)
          default:
            out.stance.track = moved
            for i in 0..<2 { out.stance.foot[i] = moved * (i == 0 ? 0.8 : 0) }
            out.stance.taunt(b, weight)
          }
        } else {
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 34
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

  // Joint numbers in skin240. The right side follows the left.
  private static let left = 10, span = 12, tails = 34, sheet = 38
  // Spare looks wait this far behind the open eyes.
  private static let wait: Float = 154 / 768

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 54, joints[6].name == "Head", joints[left].name == "LCheek",
      joints[left + span].name == "RCheek", joints[tails].name == "Tail1", joints[sheet].name == "LAwake"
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
    // Tipping over turns every mass about the hips together.
    let fall = turn(V(-1.42 * p.flat, 0, 0))
    let hips = fall * turn(p.hips * angles)
    let ribs = fall * turn(p.ribs * angles)
    let skull = turn(p.face * angles) * turn(V(-1.12 * p.flat, 0.34 * near * p.flat, 0))
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1), _ slide: V = .zero) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, (parent < 0 ? pivot : point(m[parent], pivot)) + slide, size)
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 14))
    let rush = max(-1, min(1, v0.z * 12))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let bounce = max(-0.6, min(0.6, -sink * 11))
    let nod = (late.stance.face - p.face) * angles
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles

    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    // The tummy swells with air and lags the ribs like a full waterskin.
    let fill = max(-0.4, min(1.3, p.fill))
    let slosh = 0.10 * bounce
    attach(2, simd_slerp(hips, ribs, 0.3) * turn(V(0.18 * swing.x + 0.10 * bounce, 0.30 * sway.y, 0.35 * sway.z)),
      V(1 + 0.11 * fill + 0.5 * slosh, 1 + 0.060 * fill - slosh, 1 + 0.17 * fill + 0.5 * slosh))
    attach(3, ribs, V(1 + 0.022 * fill, 1, 1 + 0.030 * fill))
    attach(4, ribs * turn(V(-0.25 * max(0, p.heat) + 0.4 * bounce, 0, 0)))
    attach(5, simd_slerp(ribs, skull, 0.45))
    // The head is late, and tips against the way the body has just gone.
    let head = skull * turn(V(-0.10 * surge, 0, 0.12 * sway.z))
    attach(6, head)

    let gape = max(-0.62, min(2.2, p.gape))
    attach(7, head * turn(V(-0.10 * gape, 0, 0)))
    attach(8, head * turn(V(gape < 0 ? 0.30 * gape : 0.26 * gape, 0, 0)))
    attach(9, head * turn(V(0.05 * gape, 0, 0)), V(1 + 0.10 * max(0, gape), 1 + 0.10 * max(0, gape), 1),
      head.act(V(0, -0.012 * max(0, gape), -0.026 * max(0, gape))))

    let puff = max(0, min(1.2, p.puff))
    let heat = max(-0.3, min(1.6, p.heat))
    let brow = max(-1.2, min(1.3, p.brow))
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? left : left + span
      attach(k, head, V(1 + 0.44 * puff, 1 + 0.30 * puff, 1 + 0.18 * puff),
        head.act(V(s * 0.012 * puff, 0, 0.010 * puff)))
      // Three hot lumps a side. Each is looser than the one in front.
      for n in 0..<3 {
        let loose = 0.75 + 0.25 * Float(n)
        let first: Float = n == 0 ? 1 : 0.15
        let q = turn(V(
          loose * (0.42 * bounce + 0.55 * nod.x + 0.16 * surge - 0.05 * rush) - 0.17 * brow * first,
          loose * 0.45 * nod.y,
          loose * (0.50 * nod.z + 0.20 * sway.z) - s * (0.15 * bounce + (brow < 0 ? -0.10 : 0.05) * brow * first)))
        let swell = 1 + 0.045 * heat + 0.02 * Float(n == 1 ? 1 : 0) * heat
        let squash = 0.10 * bounce
        attach(k + 1 + n, head * q, V(swell + squash * 0.5, swell - squash, swell + squash * 0.5))
      }
      for l in 0..<8 {
        let e = (s > 0 ? sheet : sheet + 8) + l
        let shown = p.look[i].rawValue == l
        attach(e, head, V(1, 1, 1), head.act(V(0, 0, l == 0 ? (shown ? 0 : -wait) : (shown ? wait : 0))))
      }
    }

    // Tail: a rudder. Stays level as the hips pitch, and swings after them.
    var level = simd_slerp(turn(V(p.hips.x * 0.3 + 0.55 * p.sit, p.hips.y * near, 0)), hips, 0.3)
    // Going over backward it has to get out from under, round to the near side.
    if p.flat > 0 {
      level = simd_slerp(level, Q(from: V(0, 0, -1), to: normalize(V(0.94 * near, 0.02, 0.34))), smooth(p.flat, 0, 0.55))
    }
    let wag = (late.stance.tail - p.tail) * angles
    let drag = V(
      p.tail.x * 0.4 + 0.30 * bounce - 0.06 * rush + 0.10 * surge + 0.4 * sway.x,
      near * p.tail.y * 0.45 + 0.55 * sway.y + 0.25 * swing.y, 0)
    var brush = level
    for n in 0..<4 {
      let whip = 0.35 + 0.22 * Float(n)
      brush = brush * turn(drag * 0.5 + V(0.12 * wag.x, 0.40 * wag.y, 0) * whip)
      attach(tails + n, brush)
    }

    // Arms, in the chest frame. The nails trail the wrist by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + 4
      let side = V(s, 1, 1)
      let before = late.stance.arm[i]
      var a = p.arm[i]
      a.pull(before, 0.22)
      let upper = normalize(a.upper * side), fore = normalize(a.fore * side)
      let axis = V(s, 0, 0)
      let twist = grip(fore, a.palm * side, s)
      let plain = Q(from: axis, to: upper)
      // Carry some of the forearm's roll into the upper arm.
      let bend = Q(from: upper, to: fore) * plain
      var roll = bend.inverse * twist
      if roll.real < 0 { roll = Q(vector: -roll.vector) }
      let share = simd_slerp(Q(angle: 0, axis: up), roll, 0.35)
      attach(k, ribs * plain * share)
      attach(k + 1, ribs * simd_slerp(bend * share, twist, 0.55))
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - fore, normalize(a.palm * side)) * 0.7))
      let hand = ribs * twist * Q(angle: -s * (a.wrist - lag), axis: forward)
      attach(k + 2, hand)
      attach(k + 3, hand * Q(angle: -s * (0.55 * a.claw - 0.4 * lag), axis: forward))
    }

    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched shins.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    // Bottom on the floor, or flat on its back with the crown touching.
    center.y += (-0.176 - center.y) * p.sit * (1 - p.flat)
    center.y += (-0.070 - center.y) * p.flat
    center.z -= 0.16 * p.flat
    var feet = [(V, Q)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + 8
      let base = j[k + 2].pivot
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      let print = V(base.x + s * 0.008, 0, base.z + (i == 0 ? 0.022 : -0.026))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, p.foot[i].y)
      let heel = p.heel[i] * (1 - smooth(height, 0, 0.12))
      ankle.y = base.y + height + 0.185 * sin(heel)
      ankle.z += 0.185 * (1 - cos(heel))
      let hang = min(0.55, 2.4 * height)
      var stand = turn(V(heel + hang, 0.10 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0))
      if p.sit > 0 {
        // Legs straight out in front, soles to the opponent.
        let out = V(base.x + s * 0.045, 0.078, base.z + 0.165) + yaw.act(excursion * V(near, 0, 1)) * (1 - p.sit)
        ankle += (out - ankle) * p.sit
        ankle.y += 0.045 * arc(p.sit)
        stand = simd_slerp(stand, turn(V(-1.02, 0.26 * s, 0)), p.sit)
      }
      if p.flat > 0 {
        // Feet go up as the back goes down, then flop apart.
        let up = arc(p.flat)
        let loose = center + point(m[0], base + V(s * 0.030, 0.012, 0.03 + 0.05 * up))
        ankle += (loose - ankle) * p.flat
        // The heels turn under as it rolls, so carry them clear.
        ankle.y += 0.055 * up
        stand = simd_slerp(stand, hips * turn(V(0.25, 0.42 * s, 0)), p.flat)
      }
      let socket = point(m[0], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(base - j[k + 1].pivot) - 0.002
      let gap = (ankle - socket - center) * V(1, 0, 1)
      if length(gap) > total * 0.90 { ankle -= gap * (1 - total * 0.90 / length(gap)) }
      if p.flat == 0 {
        let run = length((ankle - socket - center) * V(1, 0, 1))
        let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      }
      feet.append((ankle, stand))
    }
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + 8
      let (ankle, stand) = feet[i]
      let hip = point(m[0], j[k].pivot)
      let target = ankle - center
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let line = target - hip
      let d = max(0.055, min(thigh + shin - 0.001, length(line)))
      let end = hip + line / max(0.0001, length(line)) * d
      let pole = simd_slerp(Q(angle: 0, axis: up), hips, p.flat).act(V(s * 0.45, 0.8 * p.sit, 1))
      let knee = hinge(hip, end, thigh, shin, pole)
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(stand, j[k + 2].pivot, target)
      attach(k + 3, stand * turn(V(-0.85 * p.heel[i] * (1 - p.sit) + 0.5 * p.toes[i], 0, 0)))
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
