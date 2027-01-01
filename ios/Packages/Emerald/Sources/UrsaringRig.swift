import simd

// Regular #217 (cartridge species 217, pack actor 256) on the 47 joint bind
// from skin217. Written in attack-lane coordinates (+X camera side, +Z
// opponent) and mirrored between the two sides, so the near paw leads.
// Ursaring is weight first and temper second. Short legs, a slack paunch and
// paws that hang until they are needed. It takes a step before it does
// anything, and everything loose arrives after it does.
enum UrsaringRig {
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

  // Limb directions in the chest frame, +X outward. The palm is the face the
  // claws curl toward. Wrist folds that way, claw closes or splays the five.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var claw: Float = 0

    static let slack = Arm(
      upper: V(0.60, -0.78, 0.20), fore: V(0.06, -0.52, 0.85), palm: V(-0.35, -0.86, -0.5), wrist: 0.42, claw: 0.12)
    static let raised = Arm(
      upper: V(0.62, 0.72, -0.12), fore: V(0.10, 0.97, 0.05), palm: V(-0.05, 0.1, 1), wrist: -0.32, claw: -0.35)
    static let mauled = Arm(
      upper: V(0.10, -0.16, 0.98), fore: V(-0.42, -0.34, 0.84), palm: V(-0.65, -0.60, -0.3), wrist: 0.12, claw: 0.10)
    static let drawn = Arm(
      upper: V(0.86, -0.12, -0.50), fore: V(0.46, 0.42, 0.50), palm: V(-0.4, 0.2, 0.9), wrist: -0.3, claw: -0.3)
    static let behind = Arm(
      upper: V(0.78, -0.50, -0.38), fore: V(0.62, -0.66, -0.12), palm: V(-0.2, -0.6, 0.7), wrist: -0.1, claw: -0.15)
    static let wide = Arm(
      upper: V(0.92, 0.06, 0.30), fore: V(0.72, 0.42, 0.55), palm: V(-0.45, -0.1, 0.9), wrist: -0.2, claw: -0.35)
    static let hug = Arm(
      upper: V(0.34, -0.10, 0.94), fore: V(-0.74, 0.02, 0.66), palm: V(-0.62, 0, -0.78), wrist: 0.3, claw: 0.2)
    static let guarded = Arm(
      upper: V(0.42, -0.30, 0.86), fore: V(-0.52, 0.62, 0.55), palm: V(-0.3, -0.3, -0.9), wrist: 0.15, claw: 0.25)
    static let fist = Arm(
      upper: V(0.72, -0.40, -0.56), fore: V(0.20, 0.06, 0.97), palm: V(-0.8, -0.6, 0), wrist: 0.1, claw: 0.75)
    static let punched = Arm(
      upper: V(0.10, 0.02, 0.99), fore: V(-0.10, 0.05, 0.99), palm: V(-0.5, -0.85, 0), wrist: 0, claw: 0.75)
    static let flexed = Arm(
      upper: V(0.95, 0.28, 0.10), fore: V(-0.10, 0.95, 0.24), palm: V(-0.95, 0, 0.1), wrist: 0.3, claw: 0.7)
    static let drum = Arm(
      upper: V(0.72, -0.62, 0.32), fore: V(-0.66, -0.28, 0.70), palm: V(-0.7, -0.1, -0.7), wrist: 0.05, claw: 0.4)
    static let shove = Arm(
      upper: V(0.24, -0.08, 0.96), fore: V(0.02, 0.16, 0.98), palm: V(-0.1, -0.7, 0.7), wrist: -0.7, claw: -0.3)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
      claw += (b.claw - claw) * w
    }
  }

  // A paw put down on the field: lane position of the wrist and how much of
  // the arm answers to it.
  private struct Print {
    var at = V.zero
    var hold: Float = 0
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    var heel: [Float] = [0, 0]
    var shift = V(0, -0.020, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.02, 0.06, 0)
    var ribs = V(0.13, 0.09, 0)
    var face = V(0.05, 0.03, 0)
    var arm = [Arm.slack, Arm.slack]
    var paw = [Print(), Print()]
    var jaw: Float = 0
    var ears: Float = 0
    var twitch: Float = 0
    var tail = V.zero
    // Shoulder shags lift, paunch swells.
    var ruff: Float = 0
    var gut: Float = 0
    // Off its feet: seated, then flat on its back.
    var seat: Float = 0
    var flat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 643)
      let cycle = Float(tick % 118) / 118
      // In through the nose, a beat full, then let go all at once.
      let breath = smooth(cycle, 0, 0.44) * (1 - smooth(cycle, 0.55, 0.90))
      let calm = 0.35 + 0.65 * quiet
      arm[0].fore += V(0.02, 0.10, 0.02)
      arm[1].upper += V(0.02, 0, -0.10)
      shift.y += 0.009 * breath * calm
      ribs.x -= 0.050 * breath * calm
      face.x += 0.030 * breath * calm
      gut += 0.9 * breath * calm
      for i in 0..<2 {
        arm[i].upper += V(0.05, 0.05, 0) * breath * calm
        arm[i].claw += 0.10 * breath * calm
      }
      ruff += 0.25 * breath * calm
      let huff = pulse(cycle, 0.55, 0.60, 0.64, 0.76) * quiet
      jaw += 0.10 * huff

      // Shifts its weight from one foot onto the other, and stays there.
      let lean = (pulse(t, 14, 60, 118, 166) - pulse(t, 300, 344, 388, 430)) * quiet
      shift += V(0.050 * lean, -0.008 * abs(lean), 0)
      hips.z -= 0.060 * lean
      ribs.z += 0.055 * lean
      face.z -= 0.030 * lean

      // Claws across the belly, right on the ring. Three pulls, one eye shut.
      let itch = pulse(t, 70, 96, 156, 178) * quiet
      let rake = (arc(phase(t, 96, 113)) + arc(phase(t, 114, 131)) + 1.2 * arc(phase(t, 132, 153))) * quiet
      arm[0].pull(.drum, itch)
      arm[0].upper += V(0.05, 0.14, 0.04) * rake
      arm[0].fore += V(0.04, 0.42, 0.06) * rake
      arm[0].claw += 0.28 * rake
      ribs += V(-0.10, 0.06, 0.05) * itch
      face += V(0.20, 0.10, 0.08) * itch - V(0.05, 0, 0) * rake
      gut += 0.5 * rake
      jaw += 0.05 * rake

      // Something on the wind. Head up, two sniffs, a look down the lane.
      let scent = pulse(t, 206, 228, 262, 282) * quiet
      let sniff = (arc(phase(t, 230, 240)) + arc(phase(t, 243, 254))) * quiet
      face += V(-0.30, 0.34, 0.06) * scent - V(0.05, 0, 0) * sniff
      ribs.x -= 0.07 * scent
      gut += 0.5 * sniff
      ears += 0.35 * scent
      let glare = pulse(t, 276, 286, 318, 344) * quiet
      face += V(0.12, -0.05, -0.05) * glare
      ribs.x += 0.05 * glare
      shift.z += 0.018 * glare
      jaw += 0.13 * pulse(t, 290, 296, 306, 316) * quiet

      // One stamp of the near foot. It is not going to say it twice.
      let raise = arc(phase(t, 446, 470)) * quiet
      let slam = pulse(t, 467, 471, 473, 488) * quiet
      foot[0].y += 0.110 * raise
      shift += V(-0.055 * pulse(t, 436, 452, 462, 474), -0.030 * slam, 0) * V(quiet, 1, 1)
      hips.z += 0.080 * raise
      ribs += V(0.06 * slam, 0, -0.07 * raise)
      face.x += 0.10 * slam
      jaw += 0.22 * pulse(t, 468, 473, 482, 494) * quiet
      ruff += 0.7 * slam

      // Shakes its coat out, nose first and the rest behind it.
      let shake = pulse(t, 540, 548, 566, 582) * quiet
      let w = (t - 540) * 0.46
      face += V(0.12, 0.17 * sin(w), 0.11 * sin(w)) * shake
      ribs += V(0.04, 0.095 * sin(w - 0.8), 0.03 * sin(w - 0.8)) * shake
      hips += V(0, 0.070 * sin(w - 1.6), 0) * shake
      ruff += 0.5 * shake
      twitch = (pulse(t, 186, 189, 190, 198) + 0.7 * pulse(t, 201, 204, 205, 213)
        + pulse(t, 402, 405, 406, 415)) * quiet
      tail.y += 0.30 * (pulse(t, 594, 602, 604, 612) - pulse(t, 606, 614, 616, 626)) * quiet
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    // Sinks onto its heels with the shoulders rolled in.
    mutating func hunker(_ w: Float) {
      shift += V(0, -0.080, -0.030) * w
      hips.x += 0.10 * w
      ribs.x += 0.26 * w
      face.x -= 0.10 * w
      ears += 0.4 * w
    }

    // Flat-footed, one short leg at a time, as many steps as the ground
    // takes. The body rides over whichever foot is down.
    mutating func lumber(to end: V, _ u: Float, lift: Float = 0.10, first: Int = 1) {
      guard u > 0 else { return }
      let start = track
      let going = end - start
      let count = max(2, min(5, Int((length(going) / 0.30).rounded(.up))))
      let n = Float(count)
      track += going * smooth(u, 0.02, 0.98) * 0.35 + going * u * 0.65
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
          track.y += 0.020 * arc(a)
        }
      }
      shift.x -= 0.050 * roll
      hips.z += 0.075 * roll
      ribs += V(0, -0.14 * roll, -0.060 * roll)
      arm[0].upper.z -= 0.24 * roll
      arm[1].upper.z += 0.24 * roll
    }

    // Both feet off the ground, for as long as that lasts.
    mutating func heave(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      let start = track
      track += (end - start) * smooth(u, 0, 1)
      track.y += height * arc(u)
      for i in 0..<2 {
        let late: Float = i == 0 ? 0 : 0.10
        let a = phase(u, late, late + 0.90)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.05) * arc(a)
        heel[i] = max(heel[i], 0.5 * pulse(u, 0, 0.05, 0.08, 0.2))
      }
    }

    // Drops to four legs and gallops: paws reach and stay, haunches pass
    // under, haunches push. Three prints a side, none of them slide.
    mutating func gallop(to end: V, _ u: Float, _ down: Float, strides: Int = 2) {
      let n = Float(strides)
      let start = track
      let going = end - start
      let ahead: Float = 0.74
      var spine: Float = 0
      track += going * u
      for i in 0..<2 {
        let late: Float = i == 0 ? 0 : 0.08
        var at = start + V(0, 0, ahead - 0.10), lift: Float = 0
        for k in 0..<strides {
          let a = phase(u * n - Float(k), late, 0.42 + late)
          let b = phase(u * n - Float(k), 0.40 + late, 0.92 + late * 0.99)
          let mark = start + going * (Float(k + 1) / n)
          at += (mark + V(0, 0, ahead - 0.10) - at) * smooth(a, 0, 1)
          lift += arc(a)
          foot[i] += (mark - foot[i]) * smooth(b, 0, 1)
          foot[i].y += 0.13 * arc(b)
          if i == 0 { spine += arc(a) - arc(b) }
        }
        let side: Float = i == 0 ? 1 : -1
        paw[i] = Print(at: V(side * 0.34, 0.16 + 0.17 * lift, at.z), hold: down)
      }
      let w = down
      shift += (V(0, -0.060 + 0.040 * spine, -0.10) - shift) * w
      hips += (V(0.74 - 0.14 * spine, 0.02, 0) - hips) * w
      ribs += (V(1.14 - 0.12 * spine, 0.02, 0) - ribs) * w
      face += (V(0.20 + 0.10 * spine, 0.02, 0) - face) * w
      ears += 0.7 * w
      ruff += 0.4 * w * abs(spine)
      tail.x += 0.3 * spine * w
    }

    // Everything that touches.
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
      let strike = snap * (1 - smooth(h, delay + 6, delay + 18))
      let home = phase(h, delay + 8, 35)
      let settle = pulse(h, 30, 34, 35, 38)

      switch b.move {
      case .bite, .astonish:
        // Takes hold with both paws, then the mouth. Three worries of the head.
        let walk = phase(t, 42, 100)
        let hold = smooth(t, 62, 112) * before
        hunker(0.8 * pulse(t, 6, 28, 38, 56) * before)
        lumber(to: V(0, 0, 1.02), walk)
        arms(.wide, 0.85 * hold)
        ribs.x -= 0.12 * hold
        face.x -= 0.14 * hold
        jaw += 0.42 * hold
        lumber(to: V(0, 0, 1.36), drive, lift: 0.05, first: 0)
        arms(.hug, strike)
        ribs += V(0.30, -0.05, 0) * strike
        shift += V(0, -0.030, 0.06) * strike
        let gapeOpen = pulse(h, -1, delay * 0.55, delay * 0.7, delay + 1)
        jaw += 0.30 * gapeOpen
        let worry = strike * sin((h - delay) * 0.62)
        face += V(0.10, 0.34 * worry, 0.22 * worry) * strike
        ribs.y += 0.10 * worry
        ears += strike
      case .tackle, .quickAttack, .pursuit, .doubleEdge, .outrage, .rollout, .flail, .spark, .flameWheel,
        .waterfall, .facade:
        // On all fours, straight at it, and up through the shoulder.
        let quick = b.move == .quickAttack || b.move == .pursuit
        let start: Float = quick ? 38 : 86
        let end: Float = quick ? 92 : 150
        let down = pulse(t, start - 26, start - 4, end + 2, end + 26) * before
        let paws = pulse(t, start - 58, start - 44, start - 34, start - 24) * before
        hunker(0.7 * pulse(t, 4, 26, start - 28, start - 12) * before)
        // Rakes the turf once before it goes.
        foot[1] += V(0, 0.085, -0.14) * paws
        face.x += 0.14 * paws
        jaw += 0.18 * paws
        gallop(to: V(0, 0, 0.92), phase(t, start, end), down)
        let coil = smooth(t, end + 6, end + 30) * before
        hunker(coil)
        ribs.y += 0.34 * coil
        arm[0].pull(.guarded, 0.8 * coil)
        arm[1].pull(.behind, 0.7 * coil)
        heave(to: V(0, 0, 1.46), drive, height: 0.05)
        let butt = b.move == .facade
        arm[0].pull(.guarded, strike)
        arm[1].pull(.behind, strike)
        hips += V(0.22, -0.30, 0) * strike
        ribs += V(0.34, butt ? 0 : -0.66, 0.08) * strike
        face += V(0.16, butt ? 0 : 0.40, 0) * strike
        shift += V(0, -0.020, 0.10) * strike
        heel[1] = max(heel[1], 0.6 * strike)
        jaw += 0.35 * strike
        gut += 1.0 * strike
        ears += strike
      case .headbutt:
        let walk = phase(t, 92, 156)
        let draw = smooth(t, 134, 176) * before
        hunker(0.7 * pulse(t, 10, 46, 80, 104) * before)
        lumber(to: V(0, 0, 1.10), walk)
        arms(.wide, 0.7 * draw)
        ribs.x -= 0.40 * draw
        face.x -= 0.34 * draw
        hips.x -= 0.10 * draw
        shift.z -= 0.05 * draw
        lumber(to: V(0, 0, 1.36), drive, lift: 0.05, first: 0)
        arms(.hug, 0.7 * strike)
        ribs.x += 0.58 * strike
        face.x += 0.74 * strike
        shift += V(0, -0.050, 0.09) * strike
        heel[1] = max(heel[1], 0.6 * strike)
        ears += strike
      case .lowKick, .doubleKick:
        // A stamp, sole first.
        let walk = phase(t, 96, 158)
        let draw = smooth(t, 142, 176) * before
        hunker(0.7 * pulse(t, 14, 50, 84, 106) * before)
        lumber(to: V(0, 0, 1.02), walk)
        foot[0] += V(0, 0.15, -0.04) * draw
        shift += V(-0.10, -0.02, -0.03) * draw
        hips += V(-0.12, 0, 0.08) * draw
        arms(.wide, 0.8 * max(draw, strike))
        track.z += 0.12 * drive * (1 - home)
        let stamp = snap * (1 - smooth(h, delay + 4, delay + 12))
        foot[0] += V(-0.02, b.move == .lowKick ? 0.13 : 0.24, 0.40) * stamp
        shift += V(-0.10, -0.03, -0.02) * stamp
        hips += V(-0.32, -0.20, 0) * stamp
        ribs += V(-0.40, 0.08, 0) * stamp
        face.x += 0.16 * stamp
        jaw += 0.3 * stamp
      case .strength, .vitalThrow, .bide:
        // The hug. Arms out as wide as it goes, shut, and it leans back with
        // the other one in them.
        let walk = phase(t, 96, 160)
        let draw = smooth(t, 60, 140) * before
        hunker(0.6 * pulse(t, 10, 44, 80, 104) * before)
        lumber(to: V(0, 0, 1.08), walk)
        arms(.wide, draw)
        ribs.x -= 0.24 * draw
        face.x += 0.10 * draw
        jaw += 0.20 * draw
        ruff += 0.6 * draw
        lumber(to: V(0, 0, 1.34), drive, lift: 0.05, first: 0)
        arms(.hug, strike)
        let squeeze = pulse(h, delay, delay + 5, delay + 8, delay + 15)
        ribs.x += 0.14 * strike - 0.42 * squeeze
        hips.x -= 0.16 * squeeze
        shift += V(0, 0.030, -0.05) * squeeze
        face += V(0.12, 0.16, 0.10) * squeeze
        for i in 0..<2 { arm[i].fore.x -= 0.25 * squeeze; arm[i].claw += 0.4 * squeeze }
        jaw += 0.12 * strike
        gut -= 0.8 * squeeze
      case .focusPunch, .rockSmash, .armThrust, .pound, .counter:
        // One straight paw with the whole back foot behind it.
        let walk = phase(t, 96, 158)
        let draw = smooth(t, 20, 78) * before
        let over = b.move == .rockSmash || b.move == .pound
        hunker((0.7 * smooth(t, 16, 66) * (1 - smooth(t, 96, 114)) + 0.8 * smooth(t, 150, 178)) * before)
        lumber(to: V(0, 0, 1.02), walk)
        arm[0].pull(over ? .raised : .fist, draw)
        arm[1].pull(.shove, 0.5 * draw)
        ribs += V(over ? -0.12 : 0, 0.55, 0) * draw
        face.y -= 0.24 * draw
        if b.move == .focusPunch {
          let tremble = sin(t * 0.93) * pulse(t, 40, 80, 170, 190) * before
          arm[0].claw += 0.04 * tremble
          ribs.z += 0.008 * tremble
          ruff += 0.7 * draw
        }
        lumber(to: V(0.02, 0, 1.24), drive, lift: 0.05, first: 0)
        arm[0].pull(over ? .mauled : .punched, strike)
        if over { arm[0].claw += 0.6 * strike }
        arm[1].pull(.behind, strike)
        hips.y -= 0.34 * strike
        ribs += V(over ? 0.36 : 0.20, -0.70, 0) * strike
        face += V(0, 0.36, 0) * strike
        shift += V(0, -0.050, 0.09) * strike
        heel[1] = max(heel[1], 0.65 * strike)
        jaw += 0.25 * strike
      default:
        // The maul. Up on its hind toes with one paw above its ear, walks in
        // like that, and brings the whole bear down behind five claws. The
        // other paw comes back the same way while it is there.
        let both = b.move == .aerialAce || b.move == .dragonClaw || b.move == .wingAttack
        let low = b.move == .cut || b.move == .leafBlade || b.move == .furyCutter
        let spare = b.move == .falseSwipe
        let walk = phase(t, 92, 164)
        let rear = pulse(t, 18, 62, 90, 112) * before
        let hold = smooth(t, 18, 62) * before
        hunker(0.7 * pulse(t, 2, 14, 18, 40) * before)
        lumber(to: V(0, 0, 0.98), walk, lift: 0.13)
        shift.y += 0.030 * hold
        heel[0] = max(heel[0], 0.28 * rear)
        heel[1] = max(heel[1], 0.28 * rear)
        ribs += V(low ? 0.04 : -0.30, 0.42, 0.06) * hold
        hips += V(-0.06, 0.16, 0) * hold
        face += V(low ? 0 : 0.10, -0.24, 0) * hold
        arm[0].pull(low ? .drawn : .raised, hold)
        arm[1].pull(both ? .raised : .wide, (both ? 1 : 0.5) * hold)
        jaw += 0.34 * rear + 0.16 * hold
        ruff += 0.5 * hold
        ears += 0.4 * hold
        lumber(to: V(0.02, 0, 1.20), drive, lift: 0.06, first: 0)
        arm[0].pull(.mauled, strike)
        if low { arm[0].upper.y += 0.30 * strike; arm[0].fore.y += 0.55 * strike }
        arm[1].pull(both ? .mauled : .behind, strike)
        hips += V(0.14, both ? 0 : -0.34, 0) * strike
        ribs += V(low ? 0.18 : 0.42, both ? 0 : -0.76, both ? 0 : -0.10) * strike
        face += V(0, both ? 0 : 0.44, 0) * strike
        shift += V(0, -0.070, 0.09) * strike
        heel[1] = max(heel[1], 0.6 * strike)
        jaw += 0.42 * strike
        ears += 0.6 * strike
        if !both {
          let cock = pulse(h, 1, delay + 1, delay + 3, delay + 7)
          let answer = pulse(h, delay + 3, delay + 8, delay + 11, delay + 19) * (spare ? 0.5 : 1)
          arm[1].pull(.raised, 0.85 * cock)
          arm[1].pull(.mauled, answer)
          hips.y += 0.46 * answer
          ribs.y += 1.10 * answer
          face.y -= 0.50 * answer
        }
      }
      lumber(to: .zero, home, lift: 0.10, first: 0)
      hunker(0.6 * settle)
      gut += 0.6 * settle
      // Nothing to hit. It stops, looks at the place, and walks back.
      let abort = b.missed ? phase(b.age, 99, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        lumber(to: .zero, abort, first: 0)
        face += V(0.06, 0.24, 0.05) * arc(abort)
      }
    }

    // Up on its toes with both paws over its head, then down on them.
    mutating func pummel(_ rise: Float, _ drop: Float, reach: Float = 0.82) {
      arms(.raised, rise)
      ribs.x -= 0.36 * rise
      face.x -= 0.16 * rise
      shift.y += 0.034 * rise
      for i in 0..<2 { heel[i] = max(heel[i], 0.42 * rise) }
      jaw += 0.38 * rise
      ruff += 0.5 * rise
      ears += 0.4 * rise
      let w = drop
      shift += (V(0, -0.120, -0.05) - shift) * w
      hips += (V(0.58, 0.02, 0) - hips) * w
      ribs += (V(1.02, 0.02, 0) - ribs) * w
      face += (V(0.24, 0.02, 0) - face) * w
      for i in 0..<2 {
        let side: Float = i == 0 ? 1 : -1
        paw[i] = Print(at: V(side * 0.34, 0.16, track.z + reach - 0.03 * Float(i)), hold: max(paw[i].hold, w))
        arm[i].claw += (-0.2 - arm[i].claw) * w
      }
      jaw += 0.12 * w
      ears += 0.6 * w
      gut += 0.8 * w
    }

    // Moves the ground. Earthquake is one great fall on both paws, Magnitude
    // is three stamps and a fourth that means it.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, 4))
      if b.move == .earthquake {
        hunker(0.9 * pulse(t, 2, 16, 20, 34) * w)
        let rise = max(pulse(t, 22, 42, 46, 54) * ready, pulse(h, -1, 0, 1, 4)) * w
        let drop = max(pulse(t, 47, 54, 200, 246) * ready, pulse(h, 1, 4, 13, 31)) * w
        let bounce = arc(phase(t, 55, 66)) + 0.7 * arc(phase(h, 5, 14))
        pummel(rise, drop)
        shift.y += 0.030 * bounce * w
        // Leans on it.
        ribs.z += 0.020 * sin((t - 54) * 0.23) * drop * ready
      } else {
        for (i, at) in [Float(28), 55, 84].enumerated() {
          let k = i == 1 ? 1 : 0
          let side: Float = k == 0 ? 1 : -1
          let power = (0.6 + 0.2 * Float(i)) * ready * w
          let lift = arc(phase(t, at - 20, at)) * power
          let slam = pulse(t, at - 3, at + 1, at + 4, at + 17) * power
          foot[k].y += 0.17 * lift
          shift += V(-0.080 * side * lift, -0.055 * slam, 0)
          hips.z += 0.12 * side * lift
          ribs += V(0.12 * slam, -0.14 * side * lift, -0.10 * side * lift)
          arm[k].pull(.wide, 0.7 * lift)
          arm[1 - k].pull(.wide, 0.5 * lift)
          jaw += 0.28 * slam
          gut += 0.8 * slam
          ruff += 0.7 * slam
        }
        let hold = smooth(t, 90, 112) * ready * w
        pummel(hold, pulse(h, 0, 6, 14, 31) * w)
      }
    }

    // Weather, storms and falling rock. A roar straight up, one paw hauling
    // the sky down after it.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 158 : 194
      let load = pulse(a, 8, 40, 54, 78) * w
      let raise = pulse(a, 46, 84, end - 16, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      hunker(0.8 * load)
      arm[0].pull(.raised, raise)
      arm[1].pull(.behind, 0.8 * raise)
      arm[1].claw -= 0.2 * raise
      ribs += V(-0.32, -0.16, -0.10) * raise + V(0.34, -0.44, 0) * drop
      face += V(-0.46, 0.06, 0) * raise + V(0, 0.22, 0) * drop
      let rasp = sin(a * 0.66) * raise
      jaw += 0.60 * raise + 0.03 * rasp + 0.2 * drop
      face.x += 0.012 * rasp
      heel[0] = max(heel[0], 0.25 * raise)
      arm[0].pull(.mauled, drop)
      arm[1].pull(.wide, 0.6 * drop)
      shift += V(0, 0.020, 0) * raise + V(0, -0.075, 0.05) * drop
      ruff += 0.9 * raise + 0.5 * drop
      gut += 0.7 * raise
    }

    // Holds itself. Guard goes up like a gate. Strength is drummed on the
    // ring, left, right, left, right, and then shown.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute:
        let lock = pulse(a, 10, 40, end - 54, end - 22) * w
        hunker(1.0 * lock)
        arms(.guarded, lock)
        ribs.x += 0.10 * lock
        face.x += 0.16 * lock
        ruff += 0.9 * lock
        ears += 0.6 * lock
        shift.y += 0.004 * sin(a * 0.16) * lock
      case .bulkUp, .swordsDance, .focusEnergy, .howl, .dragonDance:
        let set = pulse(a, 8, 32, end - 100, end - 84) * w
        let show = pulse(a, end - 96, end - 76, end - 44, end - 10) * w
        hunker(0.5 * pulse(a, 4, 22, 30, 46) * w)
        arms(.drum, set)
        ribs.x -= 0.16 * set
        for k in 0..<6 {
          let at = 40 + Float(k) * (end - 142) / 5
          let i = k % 2
          let away = pulse(a, at - 13, at - 5, at - 3, at + 1) * w
          let hit = pulse(a, at - 1, at + 1, at + 2, at + 9) * w
          arm[i].upper += V(0.26, 0.14, 0.02) * away
          arm[i].fore += V(0.62, 0.16, 0.10) * away
          gut -= 0.9 * hit
          ribs.y += (i == 0 ? 0.05 : -0.05) * hit
          jaw += 0.05 * hit
        }
        arms(.flexed, show)
        let strain = sin(a * 0.8) * show
        ribs += V(-0.14 * show, 0, 0.006 * strain)
        face += V(-0.24, 0, 0) * show
        jaw += 0.55 * show + 0.02 * strain
        shift.y += 0.018 * show
        ruff += 1.1 * show
        gut += 0.7 * show
      default:
        // Sits on its temper. Eyes down, long breaths, paws open.
        let still = pulse(a, 12, 52, end - 60, end - 14) * w
        let slow = sin((a - 12) * 0.075) * still
        hunker(0.35 * still)
        arm[0].pull(.drum, 0.8 * still)
        arm[1].pull(.drum, 0.8 * still)
        face += V(0.30 - 0.05 * slow, 0, 0) * still
        ribs.x -= 0.06 * still + 0.045 * slow
        gut += 0.9 * slow
        shift.y += 0.008 * slow
      }
    }

    // Roars, stares, and anything thrown down the lane.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = b.move == .growl || b.move == .roar || b.move == .screech || b.move == .supersonic
        || b.move == .howl
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      // Anything it throws is held in its teeth until it lands.
      let held = b.status ? min(1, max(0, b.force)) : pulse(a, 66, 94, 196, 250) * (b.impact < 0 ? 1 : 0)
      let out = max(held * w * (1 - 0.7 * load), shot)
      hunker(0.8 * load)
      gut += 1.1 * load
      switch b.move {
      case _ where voice:
        // Fills up, then leans the whole chest into it.
        ribs.x -= 0.34 * load
        face.x -= 0.10 * load
        arms(.behind, max(load, out))
        for i in 0..<2 { arm[i].claw -= 0.25 * out }
        ribs.x += 0.20 * out
        face.x -= 0.30 * out
        shift += V(0, -0.050, 0.080) * out
        let rasp = sin(a * 0.71) * out
        jaw += 0.70 * out + 0.04 * rasp
        face += V(0.014, 0, 0.012) * rasp
        ribs.x += 0.008 * rasp
        gut += (0.10 * rasp - 0.9) * out
        ruff += 1.2 * out
      case .leer, .yawn:
        // Lowers its head until it is looking up at them, and shows a tooth.
        ribs.x += 0.26 * out
        face += V(-0.05, 0.08, b.move == .yawn ? 0 : -0.13) * out
        shift += V(0, -0.045, 0.080) * out
        arm[0].pull(.wide, 0.45 * out)
        arm[0].claw += 0.30 * sin(a * 0.17) * out
        jaw += (b.move == .yawn ? 0.75 : 0.16) * out
        ruff += 0.7 * out
      case .mudSlap, .sandAttack:
        // Scoops the ground with the near paw.
        let dig = pulse(a, 34, 58, 62, 74) * w
        hips.x += 0.34 * dig
        ribs += V(0.72, 0.30, 0) * dig + V(-0.10, -0.40, 0) * out
        face.x += 0.20 * dig
        shift += V(0, -0.080, -0.060) * dig
        paw[0] = Print(at: V(0.34, 0.17, 0.92 - 0.22 * smooth(a, 54, 66)), hold: dig)
        arm[0].pull(.shove, out)
        arm[0].fore.y += 0.45 * out
      case .hyperBeam, .solarBeam, .flamethrower, .fireSpin, .fireBlast, .overheat, .ember, .waterGun, .hydroPump,
        .iceBeam, .dragonBreath, .waterPulse, .hydroCannon:
        // Out of the mouth, feet set, claws in the turf if there were any.
        ribs.x -= 0.30 * load
        face.x -= 0.16 * load
        jaw += 0.10 * load + 0.62 * out
        ribs.x += 0.30 * out
        face.x -= 0.06 * out
        arms(.behind, 0.9 * out)
        shift += V(0, -0.070, 0.040) * out
        let kick = sin(a * 0.9) * out
        ribs.x += 0.007 * kick
        ruff += 1.0 * out
        gut -= 0.6 * out
      default:
        // Shoves it off both palms.
        arms(.fist, load)
        ribs.y += 0.26 * load
        arms(.shove, out)
        ribs += V(0.12, -0.05, 0) * out
        shift += V(0, -0.055, 0.060) * out
        jaw += 0.24 * out
        ruff += 0.6 * out
      }
      ears += 0.5 * out
    }

    // Sits down hard where it stands, and is gone.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let drop = pulse(b.age, 14, 42, end - 42, end - 8) * w
      let sleep = pulse(b.age, 44, 84, end - 74, end - 46) * w
      let slow = sin(b.age * 0.070)
      sit(drop)
      let yawn = pulse(b.age, 40, 52, 58, 72) * w
      face += V(-0.38, 0, 0) * yawn
      jaw += 0.85 * yawn
      face += V(0.42, 0.10, 0.20) * sleep
      ribs += V(0.14 - 0.045 * slow, 0, 0.05) * sleep
      jaw += (0.10 + 0.07 * slow) * sleep
      gut += 1.1 * slow * sleep
      // Jolts itself half awake once.
      let start = pulse(b.age, end - 92, end - 88, end - 84, end - 72) * w
      face += V(-0.30, -0.06, -0.14) * start
      ears += 0.8 * start
    }

    // Rump on the turf, soles forward, paws in its lap.
    mutating func sit(_ w: Float) {
      seat = max(seat, w)
      let fall = arc(w)
      shift += (V(0, -0.255, -0.24) - shift) * w
      shift.y += 0.03 * fall
      hips += (V(-0.10, 0.05, 0) - hips) * w
      ribs += (V(0.20, 0.05, 0) - ribs) * w
      let lap = Arm(
        upper: V(0.52, -0.72, 0.46), fore: V(-0.34, -0.42, 0.84), palm: V(-0.35, -0.9, -0.2), wrist: 0.35, claw: 0.2)
      arms(lap, w)
      for i in 0..<2 { arm[i].upper.z += 0.35 * fall; arm[i].fore.y -= 0.3 * fall }
      tail.x += 0.2 * w
      gut += 0.5 * w
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Two steps to the side with its paws up. It does not hurry back.
        let out = phase(b.age, 47, 84), back = phase(b.age, 97, 140)
        let slip = pulse(b.age, 47, 80, 100, 138)
        track = moved
        track.y = 0.035 * (arc(out) + arc(back))
        let far = V(moved.x < 0 ? -0.50 : 0.50, 0, 0)
        let s: Float = moved.x < 0 ? -1 : 1
        for i in 0..<2 {
          // The outside foot opens the step and the inside foot closes it.
          let lead = (i == 0) == (s > 0)
          let u = lead ? phase(out, 0, 0.60) : phase(out, 0.36, 1)
          let v = lead ? phase(back, 0.36, 1) : phase(back, 0, 0.60)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.12 * (arc(u) + arc(v))
        }
        hips.z -= 0.10 * s * (arc(out) - arc(back))
        ribs += V(-0.16, 0.20, 0.14 * s) * slip
        face += V(0.10, -0.26, -0.10 * s) * slip
        arms(.guarded, 0.55 * slip)
        shift.y -= 0.030 * slip
        jaw += 0.18 * pulse(b.age, 84, 90, 98, 110)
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
      let blow = pulse(t, 0, 2.5, 6, 17) * ease
      let toss = pulse(t, 1, 6, 9, 21) * ease
      let snarl = b.knockout ? 0 : pulse(t, 13, 20, 23, 33) * ease
      // Chin down, forearms up. It would rather take it than move.
      hunker(0.7 * brace)
      arms(.guarded, 0.75 * max(brace, 0.9 * press))
      face.x += 0.08 * brace
      ears += 0.6 * max(brace, press)
      ribs.x -= 0.10 * press
      shift += V(0, -0.035, -0.040) * press
      // The paunch takes it first, the chest folds over, the head goes last.
      gut -= 1.4 * blow
      shift += V(-0.01, -0.040, -0.060) * blow
      hips += V(-0.14, 0.12, 0) * blow
      ribs += V(-0.26, 0.34, 0.12) * blow
      face += V(-0.40, 0.30, 0.20) * toss
      arm[0].pull(.wide, blow)
      arm[1].pull(.wide, 0.7 * blow)
      jaw += 0.40 * toss
      ears += 0.7 * toss
      ruff += 0.9 * blow
      hunker(0.7 * snarl)
      arms(.behind, 0.5 * snarl)
      face += V(-0.10, -0.05, -0.08) * snarl
      jaw += 0.45 * snarl
      ruff += 0.9 * snarl
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Stagger back to those
        // prints, stand on them, then walk home one foot at a time.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side) * 0.8
        let step = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        track = mark * (smooth(out, 0, 1) - smooth(home, 0, 1))
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.30 : 0, i == 0 ? 1 : 0.66)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.070 * arc(u) + 0.070 * arc(v)) * step
        }
        // Only a real throw takes it off the ground.
        let air = max(0, lift - 0.24) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.020 * arc(out) * step + air
        for i in 0..<2 { foot[i].y += air }
      }
      if b.knockout { faint(t) }
    }

    // The legs go first. It sits, sways, has one more try at a snarl, and
    // goes over backwards like a felled tree.
    mutating func faint(_ t: Float) {
      let drop = phase(t, 7, 16)
      let plop = arc(phase(t, 16, 21))
      sit(drop * drop * (3 - 2 * drop))
      shift.y += 0.020 * plop
      gut += 1.2 * plop - 0.8 * pulse(t, 14, 17, 18, 21)
      let sway = pulse(t, 13, 18, 21, 27)
      ribs += V(0.12, 0.05, 0.13) * sway
      face += V(0.16, -0.06, -0.20) * sway
      jaw += 0.16 * sway
      let u = phase(t, 22, 34)
      let lie = u * u * (1.6 - 0.6 * u)
      topple(lie)
      let bounce = arc(phase(t, 34, 41))
      shift.y += 0.030 * bounce
      ribs.x += 0.05 * bounce
      gut += 1.4 * pulse(t, 33, 36, 37, 44)
      for i in 0..<2 { foot[i].y += 0.11 * arc(phase(t, 27 + 2 * Float(i), 42 + 2 * Float(i))) }
      face.y += 0.42 * smooth(t, 36, 48)
    }

    mutating func topple(_ w: Float) {
      flat = max(flat, w)
      shift += (V(0, -0.215, -0.30) - shift) * w
      hips += (V(-1.60, 0.05, 0) - hips) * w
      ribs += (V(-1.68, 0.03, 0) - ribs) * w
      face += (V(-1.42, 0.06, 0.06) - face) * w
      let near = Arm(
        upper: V(0.90, 0.36, -0.22), fore: V(0.74, 0.66, -0.12), palm: V(0, 0.1, 1), wrist: 0.12, claw: 0.25)
      let far = Arm(
        upper: V(0.98, -0.06, -0.20), fore: V(0.90, 0.40, -0.14), palm: V(0, 0.1, 1), wrist: 0.12, claw: 0.3)
      arm[0].pull(near, w)
      arm[1].pull(far, w)
      jaw += (0.34 - jaw) * w
      ears += (0.5 - ears) * w
      tail += (V.zero - tail) * w
      twitch *= 1 - w
    }

    // Beside a beaten opponent it wipes a paw down its chest and snorts. For
    // the trainer it rears up, roars at the sky and beats the ring twice.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let sink = pulse(t, 0, 9, 11, 19) * w
        let rear = pulse(t, 11, 24, 40, 50) * w
        let set = pulse(t, 42, 50, 68, 82) * w
        hunker(1.0 * sink)
        arms(.behind, sink)
        arms(.raised, rear)
        for i in 0..<2 {
          arm[i].upper.x += 0.22 * rear
          arm[i].fore.x += 0.30 * rear
          heel[i] = max(heel[i], 0.45 * rear)
        }
        ribs.x -= 0.30 * rear
        face.x -= 0.42 * rear
        let rasp = sin(t * 0.75) * rear
        jaw += 0.75 * rear + 0.03 * rasp
        face.z += 0.014 * rasp
        gut += 0.8 * rear
        ruff += 1.2 * rear
        // One stamp on the way down.
        let raise = arc(phase(t, 40, 52)) * w
        foot[0].y += 0.10 * raise
        shift.x -= 0.05 * raise
        hunker(0.6 * pulse(t, 50, 53, 54, 62) * w)
        arms(.drum, set)
        ribs.x -= 0.20 * set
        face += V(-0.12, 0.14, 0.07) * set
        for k in 0..<2 {
          let at = 58 + 9 * Float(k)
          let away = pulse(t, at - 8, at - 4, at - 3, at) * w
          let hit = pulse(t, at - 1, at + 1, at + 2, at + 8) * w
          arm[k].upper += V(0.26, 0.14, 0.02) * away
          arm[k].fore += V(0.62, 0.16, 0.10) * away
          gut -= 1.1 * hit
          jaw += 0.10 * hit
        }
      } else {
        let wipe = pulse(t, 4, 14, 26, 38) * w
        let drag = smooth(t, 14, 26)
        let snort = pulse(t, 36, 42, 46, 56) * w
        let proud = pulse(t, 30, 44, 60, 78) * w
        arm[0].pull(.drum, wipe)
        arm[0].fore.y += (0.55 - 0.75 * drag) * wipe
        face += V(0.16, 0.10, 0) * wipe
        ribs.x -= 0.15 * proud
        face += V(-0.20, 0.20, 0.06) * proud + V(0.16, 0, 0) * snort
        jaw += 0.24 * snort
        gut += 0.7 * proud - 0.6 * snort
        ruff += 0.6 * proud
      }
    }

    // Lands on four paws from the ball, and gets up angry.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -16, 0)
      hunker(1.0 * tuck)
      arms(.guarded, tuck)
      face.x += 0.25 * tuck
      for i in 0..<2 { foot[i].y += (0.11 - 0.03 * Float(i)) * tuck }
      let land = pulse(t, -5, 1, 4, settle + 6)
      pummel(0, land, reach: 0.80)
      shift.y += 0.025 * arc(phase(t, 1, 9))
      let roar = pulse(t, settle + 4, settle + 15, settle + 24, settle + 42)
      arms(.wide, 0.8 * roar)
      ribs.x -= 0.16 * roar
      face.x -= 0.20 * roar
      jaw += 0.65 * roar + 0.03 * sin(t * 0.72) * roar
      ruff += 1.1 * roar
      gut += 0.5 * roar
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Paunch,
  // jowls, shags and tail are driven by the difference between samples.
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
            .blizzard, .sheerCold, .rockSlide, .twister, .surf, .muddyWater, .waterSpout:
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
    guard joints.count == 47, joints[6].name == "Jaw", joints[12].name == "LArm",
      joints[30].name == "RArm", joints[46].name == "RToes"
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

  // Circle of intersection of the two reach spheres, on the pole's side.
  private static func hinge(_ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    let along = (u * u - v * v + d * d) / (2 * d)
    let radius = sqrt(max(0, u * u - along * along))
    return a + line * along + radial / max(0.0001, length(radial)) * radius
  }

  // Frame of a limb from its direction and the way the palm faces.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(x.y, -x.x, 0.01) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (x, y, cross(x, y))))
  }

  private static func nearer(_ q: Q) -> Q { q.real < 0 ? Q(vector: -q.vector) : q }

  // Lowest parts of a paw at rest: claw tips, thumb, heel of the palm.
  private static let pads: [V] = [
    V(1.375, 1.112, 0.300), V(1.388, 1.100, 0.240), V(1.378, 1.098, 0.178), V(1.334, 1.118, 0.120),
    V(1.268, 1.033, 0.368), V(1.186, 1.115, 0.232), V(1.085, 1.103, 0.225), V(1.056, 1.118, 0.142),
  ]

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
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
    let bounce = max(-0.6, min(0.6, -sink0 * 9))
    let jolt = max(-1, min(1, (sink0 - sink1) * 16))
    let nod = (late.stance.face - p.face) * angles
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles

    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.42))
    // The paunch hangs from the belly: it swells, drops late, swings late.
    let gut = max(-1.6, min(1.8, p.gut + 0.35 * (later.stance.gut - p.gut)))
    let paunch = simd_slerp(hips, ribs, 0.42)
      * turn(V(0.10 * jolt + 0.25 * swing.x, 0.65 * (0.5 * swing.y + 0.5 * sway.y), 0.5 * swing.z))
    attach(2, paunch)
    m[2].columns.3 += SIMD4(paunch.act(V(0, -0.055 * jolt, 0.030 * gut - 0.030 * surge)), 0)
    attach(3, ribs)
    // Lying down, the skull follows the chest instead of the horizon.
    attach(4, simd_slerp(ribs, head, 0.42))
    attach(5, head)
    let gape = max(-0.03, min(0.95, p.jaw + 0.04 * jolt + 0.10 * abs(nod.y)))
    attach(6, head * turn(V(0.62 * gape, 0.16 * nod.y, 0.10 * nod.z)))

    // Ears pin with temper. The near one twitches on its own.
    let pin = max(-0.3, min(1.2, p.ears + 0.4 * max(0, rush)))
    for (k, s) in [(7, Float(1)), (8, Float(-1))] {
      let flick = s == near ? p.twitch : 0
      attach(k, head * turn(V(
        -0.30 * pin + 0.18 * bounce + 0.45 * nod.x, s * 0.12 * pin + 0.35 * nod.y,
        -s * (0.20 * pin + 0.34 * flick) + 0.35 * nod.z)))
    }

    // A bobtail has nowhere to go. It wags, and it jumps when the rump does.
    let stub = V(
      p.tail.x * 0.45 + 0.22 * bounce + 0.10 * surge + 0.6 * sway.x,
      near * p.tail.y * 0.5 + 0.8 * sway.y + 0.25 * swing.y, 0)
    // Sat on, it is squeezed flat between the bear and the ground.
    let dock = hips * turn(V(-1.35 * p.flat + 0.30 * p.seat * (1 - p.flat), 0, 0) + stub * 0.6)
    attach(9, dock)
    let bob = dock * turn(stub * 0.8)
    attach(10, bob)
    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched shins.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    var feet = [(V, Q)]()
    let toe = j[28].pivot - j[27].pivot
    let sat = max(p.seat, p.flat)
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 25 : 43
      let base = j[k + 2].pivot
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      let print = V(base.x + s * 0.010, 0, base.z + (i == 0 ? 0.050 : -0.050))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, p.foot[i].y)
      let heel = p.heel[i] * (1 - smooth(height, 0, 0.12)) * (1 - sat)
      // Roll over the ball of the foot.
      ankle.y = base.y + height + toe.z * sin(heel) + (base.y - 0.03) * (cos(heel) - 1)
      ankle.z += toe.z * (1 - cos(heel)) + (base.y - 0.03) * sin(heel)
      let hang = min(0.55, 1.3 * height)
      var stand = turn(V(heel + hang, 0.08 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0))
      if sat > 0 {
        // Heels on the ground out in front, soles to the opponent.
        let out = V(base.x + s * 0.045, 0.205, base.z + 0.225 - 0.10 * p.flat)
        ankle += (out + up * height - ankle) * smooth(sat, 0, 1)
        ankle.y += 0.05 * arc(sat)
        let sole = turn(V(-1.02 - 0.16 * p.flat, s * (0.22 + 0.16 * p.flat), 0))
        stand = simd_slerp(stand, sole, smooth(sat, 0.1, 1))
      }
      let socket = point(m[0], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(base - j[k + 1].pivot) - 0.003
      let flat = (ankle - socket - center) * V(1, 0, 1)
      if length(flat) > total * 0.90 {
        ankle -= flat * (1 - total * 0.90 / length(flat))
      }
      let run = length((ankle - socket - center) * V(1, 0, 1))
      let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, stand))
    }

    // The ball gives where the ground is and never goes through it.
    let rump = V(0, 0.518, -0.434)
    var ball = point(m[10], rump)
    let deep = max(0, 0.300 - ball.y - center.y)
    if deep > 0 {
      let squash = min(0.32, deep * 0.9)
      ball.y += max(0, 0.300 * (1 - squash) - ball.y - center.y)
      var squeeze = matrix_identity_float4x4
      squeeze.columns.0.x = 1 + 0.35 * squash
      squeeze.columns.1.y = 1 - squash
      squeeze.columns.2.z = 1 + 0.35 * squash
      m[10] = transform(none, .zero, ball) * squeeze * transform(bob, rump, .zero)
      m[9].columns.3.y += 0.5 * (ball.y - point(transform(bob, j[10].pivot, point(m[9], j[10].pivot)), rump).y)
    }

    // Arms, in the chest frame. The claws trail the wrist by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 11 : 29
      let side = V(s, 1, 1)
      var a = p.arm[i]
      a.pull(late.stance.arm[i], 0.24)
      let restUpper = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restFore = normalize(j[k + 3].pivot - j[k + 2].pivot)
      let restPalm = V(0, -1, 0)
      var upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      var palm = a.palm * side
      // The blade gives before the socket does.
      let blade = ribs * simd_slerp(none, Q(from: restUpper, to: upper), 0.20)
      attach(k, blade)
      let hold = p.paw[i].hold
      var set = none
      if hold > 0 {
        let shoulder = point(m[k], j[k + 1].pivot)
        let print = yaw.act((p.paw[i].at - p.track * V(1, 0, 1)) * V(near, 1, 1))
        let reach = length(j[k + 2].pivot - j[k + 1].pivot), low = length(j[k + 3].pivot - j[k + 2].pivot)
        var span = print - center - shoulder
        span *= min(1, (reach + low - 0.004) / max(0.0001, length(span)))
        let elbow = hinge(shoulder, shoulder + span, reach, low, V(s * 0.75, 0.2, -0.65))
        let q = ribs.inverse
        upper = normalize(upper + (q.act(normalize(elbow - shoulder)) - upper) * hold)
        fore = normalize(fore + (q.act(normalize(shoulder + span - elbow)) - fore) * hold)
        palm += (q.act(V(-s * 0.1, -1, 0.2)) - palm) * hold
        set = grip(V(s * 0.16, 0.10, 1), V(0, -1, 0)) * grip(restFore, restPalm).inverse
      }
      let before = late.stance.arm[i]
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - normalize(a.fore * side), normalize(palm)) * 0.8))
        * (1 - hold)
      var fold = a.wrist - lag
      let plain = Q(from: restUpper, to: upper)
      var hand = ribs
      // Claws rest on the ground and never pass through it. Give at the
      // wrist first, then open the elbow.
      for pass in 0..<7 {
        let twist = grip(fore, palm) * grip(restFore, restPalm).inverse
        let bend = Q(from: normalize(plain.act(restFore)), to: fore) * plain
        // Carry some of the forearm's roll into the upper arm.
        let share = simd_slerp(none, nearer(bend.inverse * twist), 0.40)
        attach(k + 1, ribs * plain * share)
        attach(k + 2, ribs * nearer(simd_slerp(bend * share, twist, 0.60)))
        hand = ribs * twist * Q(angle: -s * fold, axis: forward)
        if hold > 0 { hand = simd_slerp(hand, set, hold) }
        attach(k + 3, hand)
        let low = Self.pads.map { point(m[k + 3], $0 * side).y }.min() ?? 0
        let deep = 0.012 - low - center.y
        if deep <= 0 || pass == 6 { break }
        let world = ribs.act(fore) + up * (deep * 1.9)
        fore = normalize(ribs.inverse.act(world))
        fold -= deep * 0.9
      }
      let close = a.claw - 0.6 * lag
      for n in 0..<4 {
        let spread = 1.5 - Float(n)
        let late = 1 + 0.12 * Float(n)
        attach(k + 4 + n, hand * turn(V(0, -s * spread * -0.20 * close, -s * 0.85 * close * late)))
      }
      attach(k + 8, hand * turn(V(0, s * 0.55 * close, -s * 0.40 * close)))

      // Shags hang with the arm, half a beat behind it, and stand with temper.
      let hang = simd_slerp(none, Q(from: restUpper, to: upper), 0.62)
      let drag = simd_slerp(none, Q(from: upper, to: normalize(before.upper * side)), 0.75)
      let rise = max(-0.3, min(1.4, p.ruff)) * 0.34 + 0.40 * bounce
      for n in 0..<5 {
        let u = Float(n) / 4
        let whip = 0.8 + 0.5 * u
        attach(k + 9 + n, ribs * drag * hang * turn(V(
          0.10 * surge * whip, s * 0.14 * (u - 0.5) * p.ruff,
          s * (rise * whip + 0.10 * (1 - abs(2 * u - 1)))) + swing * V(0, 0.4, 0.5) * whip))
      }
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 25 : 43
      let (ankle, stand) = feet[i]
      let hip = point(m[0], j[k].pivot)
      let target = ankle - center
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.012, min(thigh + shin - 0.001, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let pole = V(s * 0.55, 0, 1) * (1 - sat) + V(s * 0.7, 0.8, 0.2) * sat
      let knee = hinge(hip, end, thigh, shin, pole)
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(stand, j[k + 2].pivot, target)
      attach(k + 3, stand * turn(V(-p.heel[i] * (1 - sat) * (1 - smooth(p.foot[i].y, 0, 0.12)), 0, 0)))
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
