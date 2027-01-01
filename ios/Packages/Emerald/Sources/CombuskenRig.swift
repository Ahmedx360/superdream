import simd

// National #256 (cartridge species 281, pack actor 281) on the 54 joint bind
// from skin256. Written in attack-lane coordinates (+X camera side, +Z
// opponent) and mirrored between the two sides, so the near leg leads.
// Combusken is a kickboxer with a chicken's nerves. It never stands flat, it
// looks at things in snaps rather than sweeps, and it answers everything with
// a foot if there is time and with talons if there is not.
enum CombuskenRig {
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

  // Tiles of the eye sheet, in joint order.
  private enum Look: Int { case watch, fury, heavy, pleased, shut, beaten, wince }

  // Limb directions in the chest frame, +X outward. `hand` is where the
  // talons point and `palm` the side they curl toward.
  private struct Arm {
    var upper, fore, hand, palm: V
    var curl: Float = 0.1
    var splay: Float = 0

    // Up in front, elbows down, talons loose.
    static let guarded = Arm(
      upper: V(0.62, -0.68, 0.40), fore: V(0.06, 0.66, 0.75), hand: V(-0.10, 0.80, 0.60), palm: V(-0.42, -0.52, 0.74), curl: 0.34)
    static let slack = Arm(
      upper: V(0.62, -0.78, 0.04), fore: V(0.36, -0.86, 0.36), hand: V(0.20, -0.86, 0.46), palm: V(-0.86, -0.30, -0.20), curl: 0.24)
    static let cocked = Arm(
      upper: V(0.84, 0.42, -0.36), fore: V(0.34, 0.92, -0.10), hand: V(0.12, 0.94, 0.26), palm: V(-0.10, -0.24, 0.96), curl: -0.18, splay: 0.8)
    static let raked = Arm(
      upper: V(0.24, 0.06, 0.97), fore: V(-0.10, -0.02, 0.99), hand: V(-0.20, -0.20, 0.95), palm: V(-0.66, -0.72, -0.20), curl: 0.18, splay: 0.6)
    static let followed = Arm(
      upper: V(0.20, -0.52, 0.84), fore: V(-0.62, -0.46, 0.62), hand: V(-0.70, -0.60, 0.32), palm: V(-0.50, 0.10, -0.86), curl: 0.35)
    static let scooped = Arm(
      upper: V(0.70, -0.66, -0.28), fore: V(0.22, -0.42, 0.88), hand: V(0.06, -0.10, 0.99), palm: V(-0.10, 0.98, 0.10), curl: 0.6)
    static let hoisted = Arm(
      upper: V(0.24, 0.72, 0.66), fore: V(-0.04, 0.96, 0.26), hand: V(-0.06, 0.98, 0.14), palm: V(-0.10, 0.12, -0.98), curl: 0.55)
    static let fist = Arm(
      upper: V(0.78, -0.42, -0.46), fore: V(0.30, 0.10, 0.95), hand: V(0.10, 0.10, 0.99), palm: V(-0.75, -0.65, 0.05), curl: 1.15)
    static let punched = Arm(
      upper: V(0.14, 0.04, 0.99), fore: V(-0.08, 0.06, 0.99), hand: V(-0.06, 0, 1), palm: V(-0.35, -0.93, 0), curl: 1.15)
    static let trailing = Arm(
      upper: V(0.80, -0.30, -0.52), fore: V(0.66, -0.40, -0.62), hand: V(0.60, -0.52, -0.60), palm: V(-0.55, -0.70, 0.10), curl: 0.10, splay: 0.4)
    static let spread = Arm(
      upper: V(0.92, 0.36, -0.14), fore: V(0.80, 0.58, 0.06), hand: V(0.78, 0.60, 0.18), palm: V(-0.05, -0.28, 0.95), curl: -0.12, splay: 1)
    static let crossed = Arm(
      upper: V(0.42, -0.30, 0.86), fore: V(-0.62, 0.62, 0.52), hand: V(-0.40, 0.90, 0.22), palm: V(-0.30, 0.10, -0.94), curl: 0.30)
    static let flexed = Arm(
      upper: V(0.94, -0.16, 0.26), fore: V(0.16, 0.92, 0.36), hand: V(-0.28, 0.92, 0.26), palm: V(-0.94, -0.26, 0.16), curl: 0.80)
    static let chopped = Arm(
      upper: V(0.22, -0.16, 0.96), fore: V(-0.04, -0.34, 0.94), hand: V(-0.04, -0.42, 0.90), palm: V(-0.98, -0.05, -0.05), curl: 0.05)
    static let sky = Arm(
      upper: V(0.52, 0.84, 0.10), fore: V(0.22, 0.96, 0.16), hand: V(0.16, 0.98, 0.04), palm: V(-0.20, 0.05, 0.97), curl: -0.10, splay: 1)
    static let beckon = Arm(
      upper: V(0.42, -0.34, 0.84), fore: V(0.06, 0.16, 0.98), hand: V(0.02, 0.24, 0.97), palm: V(-0.20, 0.96, -0.20), curl: 0.05)
    static let lapped = Arm(
      upper: V(0.56, -0.78, 0.26), fore: V(-0.16, -0.64, 0.74), hand: V(-0.44, -0.44, 0.76), palm: V(-0.50, -0.75, -0.45), curl: 0.30)
    static let grabbed = Arm(
      upper: V(0.36, -0.10, 0.93), fore: V(-0.06, -0.06, 1), hand: V(-0.22, 0.10, 0.97), palm: V(-0.90, -0.30, -0.18), curl: 0.70)

    mutating func pull(_ b: Arm, _ w: Float) {
      guard w > 0 else { return }
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      // Hands turn over; they do not fold through themselves.
      let mixed = simd_slerp(CombuskenRig.grip(hand, palm), CombuskenRig.grip(b.hand, b.palm), min(1, w))
      hand = mixed.act(V(1, 0, 0))
      palm = mixed.act(V(0, -1, 0))
      curl += (b.curl - curl) * w
      splay += (b.splay - splay) * w
    }
  }

  // A leg off the floor, measured from its own hip. `w` is how much of it is
  // that and how much still belongs to the footprint.
  private struct Leg {
    var dir = V(0, -1, 0)
    var reach: Float = 0.30
    // World pitch of the foot, toes down positive, and its turn outward.
    var pitch: Float = 0
    var yaw: Float = 0
    var fist: Float = 0
    var w: Float = 0

    static let chamber = Leg(dir: V(0.10, -0.30, 0.94), reach: 0.235, pitch: 0.50, fist: 0.5, w: 1)
    static let high = Leg(dir: V(0, 0.80, 0.78), reach: 0.46, pitch: -0.62, fist: 0.15, w: 1)
    static let level = Leg(dir: V(0, 0.10, 1), reach: 0.45, pitch: -0.12, fist: 0.15, w: 1)
    static let low = Leg(dir: V(0, -0.34, 0.94), reach: 0.43, pitch: 0.18, fist: 0.15, w: 1)
    static let stamp = Leg(dir: V(0, -0.06, 1), reach: 0.44, pitch: -1.20, fist: -0.3, w: 1)
    static let crane = Leg(dir: V(-0.10, -0.72, 0.62), reach: 0.215, pitch: 0.70, fist: 0.9, w: 1)
    static let trail = Leg(dir: V(0.10, -0.72, -0.68), reach: 0.33, pitch: 1.05, fist: 0.5, w: 1)
    static let tuck = Leg(dir: V(0.06, -0.86, 0.38), reach: 0.23, pitch: 0.26, fist: 0.45, w: 1)

    mutating func pull(_ b: Leg, _ w0: Float) {
      guard w0 > 0 else { return }
      let mine = w <= 0.001 ? b : self
      dir = mine.dir + (b.dir - mine.dir) * w0
      reach = mine.reach + (b.reach - mine.reach) * w0
      pitch = mine.pitch + (b.pitch - mine.pitch) * w0
      yaw = mine.yaw + (b.yaw - mine.yaw) * w0
      fist = mine.fist + (b.fist - mine.fist) * w0
      w = 1 - (1 - w) * (1 - w0 * b.w)
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    var heel: [Float] = [0.10, 0.34]
    var leg = [Leg(), Leg()]
    var shift = V(0, -0.045, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.10, -0.14, 0)
    var ribs = V(0.17, -0.20, 0)
    var face = V(0.02, 0.0, 0)
    var arm = [Arm.guarded, Arm.guarded]
    var beak: Float = 0
    // Comb raised, tail raised, down ruffled, talons and toes clenched.
    var crest: Float = 0
    var tail = V(0.05, 0, 0)
    var ruff: Float = 0
    var look = Look.watch
    // Squatting on its legs like a hen, then flat on its face.
    var brood: Float = 0
    var flat: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 617)
      arm[1].upper += V(0.02, 0.10, -0.10)
      arm[1].fore += V(-0.16, 0.10, -0.08)
      arm[1].hand += V(-0.18, 0.10, -0.08)
      let calm = 0.3 + 0.7 * quiet
      let cycle = Float(tick % 96) / 96
      let breath = smooth(cycle, 0, 0.38) * (1 - smooth(cycle, 0.46, 0.92))
      shift.y += 0.007 * breath * calm
      ribs.x -= 0.026 * breath * calm
      ruff += 0.12 * breath * calm
      for i in 0..<2 { arm[i].upper += V(0.05, 0.03, 0) * breath * calm }

      // Bounces on its toes in two bouts. Every beat pushes off quickly and
      // is caught slowly, on one foot and then on the other.
      for (start, beats) in [(Float(34), 7), (Float(396), 6)] {
        let at = (t - start) / 21
        guard at > 0, at < Float(beats) else { continue }
        let k = Int(at), u = at - Float(k)
        let hop = arc(phase(u, 0.10, 0.60)) * quiet
        let sink = (pulse(u, 0.55, 0.70, 0.76, 1.0) + (k > 0 ? 1 - smooth(u, 0, 0.12) : 0) * 0) * quiet
        let side: Float = k % 2 == 0 ? 1 : -1
        shift += V(0.018 * side * hop, 0.042 * hop - 0.020 * sink, 0)
        for i in 0..<2 {
          let own: Float = (i == 0) == (side > 0) ? 1 : 0.55
          foot[i].y += 0.034 * own * arc(phase(u, 0.20, 0.56)) * quiet
          heel[i] += (0.30 * hop - 0.10 * sink) * own
          arm[i].fore.y += (0.10 * sink - 0.12 * hop) * own
          arm[i].hand.y += 0.10 * hop * own
        }
        hips.z -= 0.035 * side * hop
        ribs.y += 0.05 * side * hop
        ruff += 0.35 * sink
        crest -= 0.2 * hop
      }

      // Snaps its head to a noise, away, and back again.
      func snap(_ from: Float, _ to: Float, _ a: V) {
        face += a * smooth(t, from, from + 4) * (1 - smooth(t, to, to + 4)) * quiet
      }
      snap(200, 232, V(-0.04, 0.46, 0.14))
      snap(236, 262, V(0.05, -0.42, -0.10))
      snap(356, 378, V(-0.10, 0.20, 0.22))
      snap(566, 590, V(0.10, 0.34, -0.12))
      crest += 0.6 * (pulse(t, 199, 203, 206, 224) + pulse(t, 355, 359, 361, 376)) * quiet

      // Two flicks of the near foot at nobody, without putting it down.
      // Settle onto the far foot before lifting the knee. Keep the weight
      // there until the near toes are back under the bird.
      let support = pulse(t, 276, 287, 329, 341) * quiet
      shift.x -= 0.070 * support
      heel[1] -= 0.22 * support
      let raise = pulse(t, 280, 289, 326, 337) * quiet
      if raise > 0 {
        leg[0].pull(.chamber, raise)
        for at in [Float(293), 308] {
          let out = pulse(t, at, at + 4, at + 5, at + 11) * quiet
          leg[0].pull(at < 300 ? .level : .high, 0.92 * out)
          hips.x -= 0.12 * out
          ribs.x -= 0.14 * out
          shift.z -= 0.02 * out
          beak += 0.25 * out
        }
        shift += V(0, 0.030, -0.020) * raise
        hips.z -= 0.10 * raise
        ribs.z -= 0.03 * raise
        arm[1].pull(.trailing, 0.35 * raise)
        tail.x += 0.20 * raise
        look = raise > 0.6 ? .fury : look
      }

      // Opens its talons and closes them again, one hand after the other.
      for i in 0..<2 {
        let at = Float(536 + 15 * i)
        let open = pulse(t, at, at + 9, at + 15, at + 22) * quiet
        let shut = pulse(t, at + 17, at + 24, at + 30, at + 44) * quiet
        arm[i].splay += 0.9 * open
        arm[i].curl += 0.75 * shut - 0.30 * open
        arm[i].fore += V(0.10, 0.16, 0) * open
      }
      // Shakes the down back into place.
      let shiver = pulse(t, 488, 494, 504, 516) * quiet
      ribs.y += 0.07 * sin(t * 1.15) * shiver
      face.z += 0.10 * sin(t * 1.15 + 0.9) * shiver
      ruff += 0.9 * shiver
      tail.y += 0.22 * sin(t * 1.15 - 0.6) * shiver

      if quiet > 0.6 {
        for at in [Float(18), 197, 234, 263, 352, 472, 480, 563, 592] where t >= at && t < at + 5 { look = .shut }
      }
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func crouch(_ w: Float) {
      shift.y -= 0.085 * w
      hips.x += 0.10 * w
      ribs.x += 0.16 * w
      face.x -= 0.04 * w
      for i in 0..<2 { heel[i] += (0.05 - heel[i]) * min(1, max(0, 0.6 * w)) }
      ruff += 0.20 * w
    }

    // Quick high steps on the toes. Each print is held until the next one.
    mutating func skip(to end: V, _ u: Float, steps: Int, lift: Float = 0.10, first: Int = 1) {
      guard u > 0 else { return }
      let start = track, going = end - start, n = Float(steps), from = foot
      track += going * (0.35 * smooth(u, 0, 1) + 0.65 * u)
      for i in 0..<2 {
        for k in 0..<steps where (k % 2 == 0) == (i == first) {
          let a = phase(u, Float(k) / n, (Float(k) + 1.02) / n)
          guard a > 0 else { continue }
          let mark = start + going * min(1, Float(k + 1) / max(1, n - 1))
          let last = k < 2 ? from[i] : start + going * min(1, Float(k - 1) / max(1, n - 1))
          let up = arc(a)
          foot[i] = last + (mark - last) * smooth(a, 0, 1)
          foot[i].y += lift * up
          heel[i] += 0.45 * pulse(a, 0, 0.12, 0.2, 0.5)
          let side: Float = i == 0 ? 1 : -1
          shift += V(-0.022 * side * up, 0.018 * up, 0)
          hips += V(0, 0.09 * side * up, -0.035 * side * up)
          ribs.y -= 0.12 * side * up
          arm[i].upper.z -= 0.16 * up
          arm[1 - i].upper.z += 0.10 * up
        }
      }
      let run = pulse(u, 0, 0.12, 0.88, 1)
      ribs.x += 0.10 * run * (going.z >= 0 ? 1 : -0.8)
      tail.x += 0.16 * run
    }

    // Off both feet at once. They leave together and land one after the other.
    mutating func spring(to end: V, _ u: Float, height: Float, tuck: Float = 0.6) {
      guard u > 0 else { return }
      let air = arc(u)
      // Clear of the floor from the first frame, toes and all.
      let clear = 0.07 * pulse(u, 0, 0.10, 0.90, 1) * min(1, length(end - track) * 3)
      track += (end - track) * (0.30 * smooth(u, 0, 1) + 0.70 * u)
      track.y += height * air
      for i in 0..<2 {
        let a = phase(u, i == 0 ? 0.06 : 0, i == 0 ? 1 : 0.94)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += height * air + clear
        leg[i].pull(.tuck, tuck * pulse(u, 0.06, 0.34, 0.50, 0.84))
        heel[i] += 0.4 * pulse(u, 0, 0.05, 0.08, 0.3)
      }
      ruff += 0.5 * air
      tail.x += 0.25 * air
    }

    // Everything that touches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let delay = CombuskenRig.delay(b)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - smooth(h, 0, delay))
      let strike = smooth(h, max(0, delay - 4), delay) * (1 - smooth(h, delay + 4, delay + 12))
      let through = pulse(h, delay, delay + 4, delay + 6, delay + 13)
      let home = phase(h, delay + 7, 34)
      // Rocks between its feet in front of the target while it waits.
      let poised = smooth(t, 152, 170) * before
      let rock = sin((t - 152) * 0.23) * poised
      shift.x += 0.016 * rock
      ribs.y += 0.05 * rock
      hips.z -= 0.02 * rock
      if t > 20 && before > 0.4 || h >= 0 && h < delay + 10 { look = .fury }

      switch b.move {
      case .doubleKick:
        // Far foot to the shins, change in the air, near foot to the chest.
        warm(t, before)
        skip(to: V(0, 0, 1.16), phase(t, 92, 148), steps: 5)
        crouch(0.8 * smooth(t, 152, 176) * before)
        leg[1].pull(.chamber, 0.9 * pulse(h, -1, 2, 3, 5))
        skip(to: V(0, 0, 1.60), phase(h, 0, 5), steps: 2, lift: 0.04, first: 1)
        let first = pulse(h, 3, 7, 8, 13)
        leg[1].pull(.low, first)
        lean(first, 0.26, side: -1)
        if !b.knockout {
          let jump = phase(h, 10, 25)
          track.y += 0.24 * arc(jump)
          for i in 0..<2 { foot[i].y += 0.24 * arc(jump) }
          leg[1].pull(.tuck, 0.8 * pulse(h, 9, 13, 20, 25))
          leg[0].pull(.chamber, pulse(h, 10, 14, 23, 27))
          let second = pulse(h, 14, 19, 21, 25)
          leg[0].pull(.high, second)
          lean(second, 0.50, side: 1)
          arms(.trailing, 0.7 * second)
        }
        back(phase(h, b.knockout ? 12 : 25, b.knockout ? 30 : 36))
        beak += 0.8 * max(first, pulse(h, 14, 18, 20, 26))
        return finish(b, h)
      case .lowKick:
        // Drops and sweeps the standing foot away.
        warm(t, before)
        skip(to: V(0, 0, 1.20), phase(t, 92, 148), steps: 5)
        crouch(1.0 * smooth(t, 152, 178) * before)
        hips.y += 0.55 * poised
        ribs.y += 0.35 * poised
        spring(to: V(0, 0, 1.52), drive, height: 0.06, tuck: 0)
        crouch(1.15 * strike)
        var sweep = Leg.low
        sweep.dir = V(0.10 - 0.55 * through, -0.42, 0.90)
        sweep.pitch = 0.05
        leg[0].pull(.chamber, 0.5 * pulse(h, 0, 2, 4, 6))
        leg[0].pull(sweep, strike)
        lean(strike, 0.30, side: 1)
        hips.y -= 0.50 * strike
        ribs.y += 0.40 * strike
      case .stomp, .bodySlam:
        // Up, both knees, and down on them with the soles.
        let both = b.move == .bodySlam
        warm(t, before)
        skip(to: V(0, 0, 0.86), phase(t, 92, 142), steps: 4)
        crouch(1.2 * smooth(t, 152, 180) * before)
        arms(.trailing, 0.7 * poised)
        spring(to: V(0, 0, both ? 1.66 : 1.50), drive, height: 0.34, tuck: 0.9)
        let fall = pulse(h, 2, delay, delay + 3, delay + 9)
        var sole = Leg.stamp
        sole.dir = V(0, -0.36, 0.94)
        sole.pitch = -0.75
        leg[0].pull(sole, fall)
        if both { leg[1].pull(sole, fall) }
        track.y += 0.16 * fall
        for i in 0..<2 { foot[i].y += 0.16 * fall }
        arms(.sky, 0.8 * pulse(h, 0, 2, 3, delay))
        arms(.trailing, 0.8 * fall)
        lean(fall, 0.34, side: 1)
      case .skyUppercut:
        // Sinks until its talons brush the floor, then goes through the roof.
        warm(t, before)
        skip(to: V(0, 0, 1.30), phase(t, 92, 148), steps: 6)
        let coil = smooth(t, 150, 180) * before
        crouch(1.35 * coil)
        hips.y += 0.26 * coil
        ribs += V(0.22, 0.50, 0.14) * coil
        face += V(-0.16, 0, 0) * coil
        arm[0].pull(.scooped, coil)
        arm[1].pull(.guarded, 0.5 * coil)
        skip(to: V(0, 0, 1.62), phase(h, 0, max(3, delay - 2)), steps: 2, lift: 0.03, first: 0)
        arm[0].pull(.scooped, pulse(h, -1, 0, 1, delay))
        arm[0].pull(.hoisted, pulse(h, 1, delay, delay + 8, delay + 16))
        arm[1].pull(.trailing, 0.9 * pulse(h, 1, delay, delay + 8, delay + 15))
        let rise = arc(phase(h, delay - 2, delay + 17))
        track.y += 0.46 * rise
        for i in 0..<2 { foot[i].y += 0.46 * rise }
        leg[0].pull(.chamber, 0.95 * pulse(h, delay - 2, delay + 2, delay + 8, delay + 15))
        leg[1].pull(.trail, 0.9 * pulse(h, delay - 1, delay + 3, delay + 9, delay + 15))
        let reach = pulse(h, 1, delay, delay + 6, delay + 15)
        hips += V(-0.16, -0.30, 0) * reach
        ribs += V(-0.42, -0.60, -0.16) * reach
        face += V(-0.34, 0.10, 0) * reach
        crest += 0.8 * reach
        beak += reach
        back(phase(h, delay + 15, 36.5))
        return finish(b, h)
      case .peck, .headbutt, .bite, .astonish:
        // Draws the neck back like a hammer. The beak arrives before the bird.
        warm(t, before)
        skip(to: V(0, 0, 1.28), phase(t, 92, 146), steps: 6)
        let cock = max(poised, 0) * 1
        crouch(0.7 * cock)
        ribs.x -= 0.34 * cock
        face.x += 0.16 * cock
        arms(.trailing, 0.8 * cock)
        spring(to: V(0, 0, 1.54), drive, height: 0.05, tuck: 0.2)
        arms(.trailing, strike)
        let again = b.move == .peck && !b.knockout ? pulse(h, delay + 5, delay + 8, delay + 9, delay + 13) : 0
        let hit = max(strike * (1 - pulse(h, delay + 2, delay + 4, delay + 5, delay + 8) * 0.6), again)
        hips.x += 0.44 * hit
        ribs.x += 0.86 * hit
        face.x += (b.move == .headbutt ? 1.05 : 0.40) * hit
        shift += V(0, -0.035, 0.05) * hit
        beak += b.move == .headbutt ? 0 : 0.9 * pulse(h, 0, delay - 1, delay - 1, delay + 1)
        crest -= 0.5 * hit
      case .focusPunch, .rockSmash, .brickBreak, .karateChop:
        let chop = b.move != .focusPunch
        warm(t, before)
        let draw = smooth(t, 22, 74) * before
        arm[0].pull(chop ? .cocked : .fist, draw)
        if b.move == .brickBreak || b.move == .karateChop { arm[0].splay = 0 ; arm[0].curl = 0.05 }
        skip(to: V(0, 0, 1.10), phase(t, 92, 148), steps: 5)
        crouch((0.5 * draw + 0.5 * poised))
        ribs += V(-0.04, 0.42, 0.04) * draw
        hips.y += 0.20 * draw
        if !chop {
          // Holding this much still takes everything it has.
          let tremble = sin(t * 0.97) * pulse(t, 44, 80, 176, 200) * before
          arm[0].curl += 0.05 * tremble
          ribs.z += 0.010 * tremble
          crest += 0.7 * draw
          ruff += 0.4 * draw
        }
        spring(to: V(0, 0, 1.42), drive, height: 0.06, tuck: 0.2)
        arm[0].pull(chop ? .chopped : .punched, strike)
        arm[1].pull(.trailing, 0.9 * strike)
        twist(strike, chop ? 0.30 : 0.10)
        shift += V(0, chop ? -0.05 : -0.02, 0.05) * strike
        beak += strike
      case .strength, .vitalThrow, .counter, .bide:
        // Both hands on, one foot against them, and over it goes.
        warm(t, before)
        skip(to: V(0, 0, 1.06), phase(t, 92, 148), steps: 5)
        arms(.spread, 0.5 * poised)
        crouch(0.6 * poised)
        skip(to: V(0, 0, 1.40), drive, steps: 2, lift: 0.05, first: 0)
        let hold = smooth(h, 0, delay) * (1 - smooth(h, delay + 10, delay + 17))
        let lift = pulse(h, delay, delay + 5, delay + 7, delay + 12)
        let fling = pulse(h, delay + 5, delay + 9, delay + 12, delay + 19)
        arms(.grabbed, hold)
        crouch(0.8 * hold * (1 - lift))
        hips.x -= 0.18 * lift
        ribs.x -= 0.36 * lift
        for i in 0..<2 { arm[i].upper.y += 0.5 * lift; arm[i].fore.y += 0.5 * lift }
        hips.y -= 0.40 * fling
        ribs.y -= 0.72 * fling
        face.y += 0.24 * fling
        arm[0].pull(.followed, 0.8 * fling)
        beak += lift
      case .scratch, .cut, .falseSwipe, .furyCutter, .aerialAce, .dragonClaw, .knockOff, .wingAttack, .steelWing, .fakeOut,
        .pound, .leafBlade, .armThrust, .faintAttack:
        // Near talons across, far talons back the other way.
        let twin = b.move == .aerialAce || b.move == .dragonClaw || b.move == .wingAttack
        warm(t, before)
        let draw = smooth(t, 26, 74) * before
        arm[0].pull(.cocked, draw)
        if twin { arm[1].pull(.cocked, draw) }
        ribs += V(-0.05, twin ? 0 : 0.44, 0.05) * draw
        hips.y += (twin ? 0 : 0.20) * draw
        skip(to: V(0, 0, 1.08), phase(t, 92, 148), steps: 5)
        crouch(0.7 * poised)
        arm[1].pull(.cocked, 0.45 * poised)
        spring(to: V(0, 0, 1.38), drive, height: 0.07, tuck: 0.3)
        arm[0].pull(.cocked, pulse(h, -1, 0, 1, delay))
        arm[0].pull(.raked, smooth(h, 0, delay) * (1 - smooth(h, delay + 8, delay + 16)))
        arm[0].pull(.followed, through)
        if twin {
          arm[1].pull(.raked, smooth(h, 0, delay) * (1 - smooth(h, delay + 8, delay + 16)))
          arm[1].pull(.followed, through)
          ribs.x += 0.26 * strike
        } else {
          twist(strike, 0.14)
          let cock = pulse(h, 0, delay + 1, delay + 3, delay + 6)
          let answer = b.move == .falseSwipe ? 0 : pulse(h, delay + 3, delay + 7, delay + 9, delay + 15)
          arm[1].pull(.cocked, cock)
          arm[1].pull(.raked, answer)
          ribs.y += 0.86 * answer
          hips.y += 0.40 * answer
        }
        shift += V(0, -0.02, 0.06) * strike
        beak += strike
      case .tackle, .quickAttack, .pursuit, .doubleEdge, .rollout, .flail, .spark, .flameWheel, .waterfall, .outrage, .rapidSpin,
        .skyAttack:
        // Scratches the ground twice and runs straight through.
        let quick = b.move == .quickAttack || b.move == .pursuit
        if !quick { rake(0, phase(t, 24, 44), before); rake(0, phase(t, 50, 70), before) }
        let go: Float = quick ? 70 : 100
        crouch(0.9 * pulse(t, go - 30, go - 10, go, go + 12) * before)
        ribs.x += 0.22 * smooth(t, go - 24, go) * before
        arms(.trailing, 0.9 * smooth(t, go - 16, go + 10) * before)
        skip(to: V(0, 0, 1.10), phase(t, go, go + (quick ? 30 : 46)), steps: quick ? 5 : 6, lift: 0.12)
        crouch(0.6 * poised)
        spring(to: V(0, 0, 1.72), drive, height: 0.12, tuck: 0.2)
        arms(.trailing, 0.6 * strike)
        arm[0].pull(.crossed, strike)
        leg[0].pull(.chamber, 0.8 * pulse(h, 0, delay - 1, delay + 3, delay + 9))
        leg[1].pull(.trail, 0.8 * pulse(h, 0, delay - 1, delay + 2, delay + 8))
        track.y += 0.08 * strike
        for i in 0..<2 { foot[i].y += 0.08 * strike }
        hips += V(0.20, -0.34, 0) * strike
        ribs += V(0.34, -0.50, 0) * strike
        face += V(-0.02, 0.12, 0) * strike
        beak += 0.7 * strike
      default:
        // Roundhouse. The hip opens and the shin comes over the top.
        warm(t, before)
        skip(to: V(0, 0, 1.18), phase(t, 92, 148), steps: 5)
        crouch(0.6 * poised)
        hips.y += 0.40 * poised
        ribs.y += 0.30 * poised
        skip(to: V(0, 0, 1.46), phase(h, 0, max(3, delay - 1)), steps: 2, lift: 0.03, first: 1)
        var wide = Leg.level
        wide.dir = V(0.62 - 0.62 * smooth(h, 1, delay) - 0.66 * through, 0.28, 0.92)
        wide.yaw = -0.35 - 0.5 * through
        wide.pitch = -0.30
        leg[0].pull(.chamber, 0.9 * pulse(h, 0, 2, delay + 6, delay + 12))
        leg[0].pull(wide, pulse(h, 1, delay, delay + 5, delay + 10))
        lean(strike, 0.40, side: 1)
        hips.y -= 0.62 * max(strike, through)
        ribs.y += 0.24 * strike
        arm[0].pull(.trailing, strike)
        beak += strike
      }
      back(home)
      finish(b, h)
    }

    // Tests its spring before it goes: two bounces and a cluck.
    private mutating func warm(_ t: Float, _ w: Float) {
      for (k, at) in [Float(10), 32, 54].enumerated() {
        let hop = arc(phase(t, at + 3, at + 15)) * w
        shift.y += 0.055 * hop
        for i in 0..<2 {
          foot[i].y += 0.050 * arc(phase(t, at + 5, at + 14)) * w
          heel[i] += 0.30 * hop
        }
        shift.y -= 0.030 * pulse(t, at + 13, at + 16, at + 17, at + 23) * w
        ribs.y += (k % 2 == 0 ? 0.06 : -0.06) * hop
      }
      beak += 0.4 * pulse(t, 58, 61, 63, 68) * w
      crest += 0.5 * pulse(t, 56, 62, 80, 110) * w
    }

    // The trunk goes the other way when a leg goes up.
    private mutating func lean(_ w: Float, _ amount: Float, side: Float) {
      hips.x -= amount * w
      ribs.x -= (amount + 0.12) * w
      face.x -= 0.06 * w
      hips.z += 0.10 * side * w
      shift += V(-0.045 * side, 0.020, 0.05) * w
      tail.x += 0.30 * w
      crest += 0.4 * w
    }

    private mutating func twist(_ w: Float, _ pitch: Float) {
      hips.y -= 0.36 * w
      ribs += V(pitch, -0.68, -0.05) * w
      face.y += 0.18 * w
    }

    // One long scratch at the dirt, claws in, thrown out behind.
    private mutating func rake(_ i: Int, _ u: Float, _ w: Float) {
      guard u > 0, u < 1 else { return }
      foot[i] += V(0, 0.10 * arc(phase(u, 0, 0.40)) + 0.13 * arc(phase(u, 0.72, 1)),
        0.10 * smooth(u, 0, 0.36) - 0.30 * smooth(u, 0.40, 0.74) + 0.20 * smooth(u, 0.76, 1)) * w
      heel[i] += 0.55 * pulse(u, 0.40, 0.55, 0.74, 0.95) * w
      shift.x -= 0.040 * arc(u) * w
      ribs.x += 0.14 * arc(u) * w
      face.x += 0.16 * arc(u) * w
    }

    // Home in one long backward spring, caught in a squat.
    private mutating func back(_ u: Float) {
      guard u > 0 else { return }
      spring(to: .zero, u, height: 0.20, tuck: 0.7)
      let air = arc(u)
      ribs.x -= 0.10 * air
      arms(.spread, 0.45 * air)
    }

    private mutating func finish(_ b: BattleBeat, _ h: Float) {
      crouch(0.7 * pulse(h, 32, 34.5, 35, 38))
      // Nothing to hit. It looks behind it, twice, and skips back.
      let abort = b.missed ? phase(b.age, 99, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        skip(to: .zero, abort, steps: 6, first: 0)
        face += V(0, 0.40, 0.10) * pulse(abort, 0, 0.12, 0.30, 0.42)
        look = abort < 0.5 ? .heavy : .watch
      }
    }

    // Shakes the ground. Earthquake is one jump with both heels in it.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, 4)) * w
      look = .fury
      func pound(_ clock: Float, _ at: Float, _ power: Float, _ w: Float) {
        crouch(1.0 * pulse(clock, at - 30, at - 20, at - 18, at - 12) * w)
        let u = phase(clock, at - 16, at)
        let air = arc(u) * w
        track.y += 0.46 * power * air
        for i in 0..<2 {
          foot[i].y += 0.46 * power * air
          leg[i].pull(.tuck, 0.95 * pulse(u, 0.10, 0.40, 0.66, 0.96) * w)
        }
        arms(.sky, 0.9 * pulse(u, 0.05, 0.4, 0.7, 1) * w)
        let land = pulse(clock, at - 1, at + 2, at + 5, at + 20) * w
        crouch(1.5 * power * land)
        arms(.chopped, 0.8 * land)
        ruff += 1.0 * land
        beak += 0.9 * pulse(clock, at - 4, at, at + 3, at + 12) * w
      }
      if b.move == .earthquake {
        pound(t, 54, 1, ready)
        // Rides the shaking on bent knees until it is told to stop.
        let ride = pulse(t, 66, 78, 190, 240) * ready
        crouch(0.5 * ride)
        hips.z += 0.045 * sin(t * 0.29) * ride
        ribs.z -= 0.040 * sin(t * 0.29) * ride
        arms(.spread, 0.45 * ride)
      } else {
        for (k, at) in [Float(28), 56, 84].enumerated() {
          let i = k == 1 ? 1 : 0, power = 0.6 + 0.2 * Float(k)
          leg[i].pull(.chamber, 0.95 * pulse(t, at - 18, at - 6, at - 4, at + 1) * ready)
          shift += V(i == 0 ? -0.06 : 0.06, 0.02, 0) * pulse(t, at - 18, at - 6, at - 4, at + 1) * ready
          crouch(1.2 * power * pulse(t, at - 1, at + 2, at + 5, at + 18) * ready)
        }
        arms(.sky, 0.8 * smooth(t, 92, 114) * ready)
      }
      // The blow that counts, on the health bar.
      let u = phase(h, -2, 5)
      if h >= 0 {
        track.y += 0.20 * arc(u) * w
        for i in 0..<2 { foot[i].y += 0.20 * arc(u) * w; leg[i].pull(.tuck, 0.7 * arc(u) * w) }
        let land = pulse(h, 4, 6, 12, 30) * w
        crouch(1.5 * land)
        arms(.chopped, 0.8 * land)
        ruff += land
        beak += 0.9 * pulse(h, 1, 4, 8, 16) * w
      }
    }

    // Weather and falling rock. It crows at the sky until the sky gives in.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 158 : 194
      let load = pulse(a, 6, 28, 36, 54) * w
      let raise = pulse(a, 36, 72, end - 14, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      crouch(1.1 * load)
      arms(.trailing, 0.8 * load)
      crow(raise, a)
      arms(.sky, raise)
      let roll = sin(a * 0.12) * raise
      arm[0].hand += V(0.16 * roll, 0, 0.14 * roll)
      arm[1].hand += V(-0.16 * roll, 0, -0.14 * roll)
      arms(.chopped, drop)
      crouch(0.9 * drop)
      ruff += 0.8 * drop
      if raise > 0.5 { look = .shut } else if drop > 0.4 { look = .fury }
    }

    // On its toes, neck stretched, beak wide open at the sky.
    private mutating func crow(_ w: Float, _ clock: Float) {
      let rasp = sin(clock * 0.83) * w
      shift.y += 0.055 * w
      for i in 0..<2 { heel[i] += (0.48 - heel[i]) * w }
      hips.x -= 0.14 * w
      ribs.x -= 0.36 * w
      face += V(-0.62 + 0.018 * rasp, 0, 0.012 * rasp)  * w
      beak += (1.0 + 0.12 * rasp) * w
      crest += (0.9 + 0.1 * rasp) * w
      ruff += (0.6 + 0.08 * rasp) * w
      tail.x += 0.35 * w
    }

    // Holds itself together, or winds itself up.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute:
        let lock = pulse(a, 10, 30, end - 54, end - 22) * w
        let set = pulse(a, 24, 29, 33, 48) * w
        crouch(0.95 * lock + 0.4 * set)
        arms(.crossed, lock)
        face.x += 0.18 * lock
        ribs.x += 0.05 * lock
        ruff += 0.4 * lock + 0.6 * set
        if lock > 0.5 { look = .fury }
      case .bulkUp, .swordsDance, .focusEnergy, .howl, .dragonDance, .mudSport:
        // Pumps itself up one breath at a time, then lets everyone hear it.
        let set = pulse(a, 8, 28, end - 96, end - 80) * w
        for k in 0..<4 {
          let gap = (end - 130) / 4, at = 34 + Float(k) * gap
          let squeeze = pulse(a, at, at + 9, at + 13, at + gap - 2) * w
          let power = 0.55 + 0.15 * Float(k)
          crouch(0.9 * power * squeeze)
          arms(.flexed, power * squeeze)
          ruff += power * squeeze
          crest += 0.9 * power * squeeze
          face.x += 0.12 * squeeze
          ribs.z += 0.008 * sin(a * 1.05) * squeeze
        }
        arms(.fist, 0.5 * set)
        let show = pulse(a, end - 92, end - 74, end - 40, end - 10) * w
        crow(show, a)
        arms(.flexed, show)
        look = show > 0.5 ? .shut : set > 0.5 ? .fury : look
      default:
        // One leg up, talons together, not a feather moving.
        let still = pulse(a, 12, 44, end - 56, end - 14) * w
        let drift = sin((a - 12) * 0.060) * still
        leg[0].pull(.crane, still)
        shift += V(-0.115 + 0.006 * drift, 0.030, -0.01) * still
        heel[1] -= 0.30 * still
        hips.z -= 0.05 * still
        ribs += V(-0.14, 0.16, 0.02 * drift) * still
        hips.y += 0.10 * still
        arms(.lapped, still)
        face += V(0.10 - 0.02 * drift, 0, 0) * still
        if still > 0.6 { look = .shut }
      }
    }

    // Fire, noise, dirt and looks, all sent down the lane.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 40, 58, 84) * w
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      let held = b.status ? min(1, max(0, b.force)) : pulse(a, 66, 90, 196, 250) * (b.impact < 0 ? 1 : 0)
      let out = max(held * w * (1 - 0.7 * load), shot)
      switch b.move {
      case .growl, .roar, .screech, .supersonic, .howl, .yawn:
        crouch(0.7 * load)
        ribs.x -= 0.10 * load
        crow(0.8 * out, a)
        face.x += 0.36 * out
        ribs.x += 0.22 * out
        arms(.trailing, 0.6 * load)
        arms(.spread, 0.75 * out)
        shift.z += 0.05 * out
        if out > 0.4 { look = b.move == .yawn ? .heavy : .fury }
      case .leer, .taunt, .block, .confuseRay, .hypnosis, .attract:
        // Come on, then.
        ribs.x += 0.14 * out
        face += V(0.14, 0.06, -0.20) * out
        shift += V(0, -0.02, 0.06) * out
        arm[1].pull(.fist, 0.6 * out)
        arm[0].pull(.beckon, out)
        arm[0].curl += (0.55 + 0.55 * sin(a * 0.27)) * out
        look = out > 0.4 ? (b.move == .attract ? .pleased : .heavy) : look
      case .mudSlap, .sandAttack:
        // Hooks the dirt with its toes, draws it back and boots it.
        rake(0, phase(a, 22, 58), w)
        let boot = b.move == .sandAttack ? pulse(a, 60, 69, 74, 92) * w : pulse(a, 58, 68, 74, 92) * w
        leg[0].pull(.chamber, 0.8 * pulse(a, 56, 61, 78, 92) * w)
        leg[0].pull(.low, boot)
        lean(boot, 0.24, side: 1)
        heel[1] -= 0.2 * boot
        arm[1].pull(.trailing, 0.6 * boot)
        beak += 0.5 * boot
        if boot > 0.2 { look = .fury }
      default:
        // Rears back on a full chest and pours it out low.
        shift += V(0, -0.02, -0.05) * load
        ribs.x -= 0.34 * load
        face.x -= 0.10 * load
        ruff += 0.7 * load
        crest += 0.8 * max(load, out)
        arms(.trailing, 0.9 * max(load * 0.6, out))
        let kick = sin(a * 0.91) * out
        crouch(0.85 * out)
        hips.x += 0.28 * out
        ribs.x += (0.62 + 0.008 * kick) * out
        face.x += (0.10 + 0.010 * kick) * out
        shift.z += 0.04 * out
        beak += (1.05 + 0.08 * kick) * out
        tail.x += 0.30 * out
        if load > 0.5 { look = .shut } else if out > 0.3 { look = .fury }
      }
    }

    // Sinks on to its own legs like a hen on eggs.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let down = pulse(b.age, 14, 44, end - 40, end - 10) * w
      let sleep = pulse(b.age, 50, 84, end - 70, end - 46) * w
      let slow = sin(b.age * 0.070) * sleep
      brood = down
      // Shuffles itself comfortable on the way down.
      let settle = pulse(b.age, 36, 44, 58, 70) * w
      hips.z += 0.07 * sin(b.age * 0.62) * settle
      ribs += V(0.02 - 0.04 * slow, 0.10, 0.02 * slow) * down
      face += V(0.44 + 0.05 * slow, 0.16, 0.12) * sleep
      arms(.lapped, down)
      ruff += (0.8 + 0.25 * slow) * down
      crest -= 0.8 * sleep
      if down > 0.8 { look = sleep > 0.3 ? .shut : .heavy }
      let start = pulse(b.age, end - 74, end - 70, end - 66, end - 54) * w
      crest += 1.2 * start
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Reads it early, hops off the line and hops back on.
        let s: Float = moved.x < 0 ? -1 : 1
        let out = phase(b.age, 50, 76), home = phase(b.age, 100, 128)
        let slip = pulse(b.age, 48, 74, 100, 130)
        let far = V(0.52 * s, 0, 0)
        track = far * (smooth(out, 0, 1) - smooth(home, 0, 1))
        track.y = 0.15 * (arc(out) + arc(home))
        for i in 0..<2 {
          let lead: Float = (i == 0) == (s > 0) ? 0 : 0.10
          let u = phase(out, lead, 0.9 + lead), v = phase(home, 0.10 - lead, 1 - lead)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.17 * (arc(u) + arc(v))
          leg[i].pull(.tuck, 0.55 * max(pulse(u, 0.1, 0.4, 0.6, 0.95), pulse(v, 0.1, 0.4, 0.6, 0.95)))
        }
        crouch(0.8 * pulse(b.age, 40, 48, 50, 56) + 0.7 * pulse(b.age, 74, 79, 82, 96) + 0.5 * pulse(b.age, 126, 130, 132, 142))
        hips.z -= 0.16 * s * (arc(out) - arc(home))
        ribs += V(-0.10, -0.20 * s, -0.10 * s) * slip
        face += V(0, 0.22 * s, 0.06 * s) * slip
        arms(.spread, 0.45 * (arc(out) + arc(home)))
        ruff += 0.5 * (arc(out) + arc(home))
        beak += 0.5 * pulse(b.age, 82, 86, 90, 96)
        return
      }
      let late = CombuskenRig.delay(b)
      let t = h - late
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 2.5, 5, 13) * ease
      let toss = pulse(t, 1, 5, 9, 19) * ease
      let shake = b.knockout ? 0 : pulse(t, 14, 18, 25, 31) * ease
      crouch(0.8 * brace)
      arms(.crossed, 0.75 * max(brace, press))
      face.x += 0.08 * brace
      ribs.x -= 0.14 * press
      face += V(-0.10, 0.10, 0.10) * press
      shift += V(0, -0.02, -0.05) * press
      ruff += 0.5 * max(brace, press)
      // Folds round the blow, then the arms and the comb fly past it.
      hips.x += 0.16 * blow
      ribs += V(0.12, 0.30, 0.10) * blow + V(-0.42, 0.12, 0) * toss
      face += V(0.24, 0.16, 0) * blow + V(-0.50, 0.16, 0.18) * toss
      shift += V(0, -0.04, -0.06) * blow
      arms(.spread, 0.85 * toss)
      beak += 1.1 * toss
      ruff += 1.2 * blow
      crest -= 0.8 * blow
      if h >= 0 && t > -1 && t < 14 {
        look = .wince
      } else if h >= 0 && (t < 24 || b.knockout) {
        look = !b.knockout || t >= 20 && t < 29 ? .beaten : t < 20 ? .heavy : .wince
      }
      // Rattles its head clear and puts its hands up again.
      face.z += 0.22 * sin(t * 1.25) * shake
      ruff += 0.7 * shake
      if shake > 0.5 { look = .fury }
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, stand on them, then hop home.
        let contact = min(20, late + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side) * 0.9
        let step = min(1, length(mark) * 4)
        let out = phase(h, late, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        track = mark * (smooth(out, 0, 1) - smooth(home, 0, 1))
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.22 : 0, i == 0 ? 1 : 0.74)
          let v = phase(home, i == 0 ? 0 : 0.36, i == 0 ? 0.64 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.095 * (arc(u) + arc(v)) * step
          heel[i] += 0.3 * arc(v) * step
        }
        let air = max(0, lift - 0.14) * (b.knockout ? 1 - smooth(h, 20, 28) : 1)
        track.y = air
        for i in 0..<2 {
          foot[i].y += air
          leg[i].pull(.tuck, 0.6 * smooth(air, 0.04, 0.25))
        }
      }
      if b.knockout { faint(t) }
    }

    // It gets its hands up once more. The knees have already decided.
    mutating func faint(_ t: Float) {
      let guarding = pulse(t, 9, 13, 14, 18)
      arms(.guarded, 0.8 * guarding)
      let sway = pulse(t, 8, 12, 14, 20)
      ribs += V(-0.10, 0.10, 0.16) * sway
      face += V(0.16, 0, -0.18) * sway
      let knees = phase(t, 14, 21)
      crouch(1.3 * knees * knees)
      face.x += 0.24 * knees
      arms(.slack, smooth(t, 14, 21))
      let u = phase(t, 19, 30)
      let fall = u * u * (1.5 - 0.5 * u)
      flat = fall
      shift += (V(0, 0, -0.16) - shift) * fall
      hips += (V(1.30, 0.06, 0.02) - hips) * fall
      ribs += (V(1.46, 0.08, 0.03) - ribs) * fall
      face += (V(0.66, 0.40, 0.16) - face) * fall
      let near = Arm(
        upper: V(0.72, 0.66, 0.02), fore: V(0.30, 0.95, 0.04), hand: V(0.12, 0.98, -0.06), palm: V(-0.05, 0.10, 0.98), curl: 0.30)
      let far = Arm(
        upper: V(0.92, 0.28, 0.02), fore: V(0.50, 0.86, 0.04), hand: V(0.30, 0.94, -0.04), palm: V(-0.05, 0.10, 0.98), curl: 0.40)
      arm[0].pull(near, fall)
      arm[1].pull(far, fall)
      // One bounce, one kick that goes nowhere, and the tail comes down.
      let bounce = arc(phase(t, 30, 37))
      hips.x -= 0.09 * bounce
      ribs.x -= 0.05 * bounce
      ruff = ruff * (1 - fall) + 1.0 * pulse(t, 27, 31, 32, 42)
      tail = tail * (1 - fall) + V(0.55 * pulse(t, 25, 30, 32, 44) - 0.20 * smooth(t, 34, 46), 0, 0)
      crest = crest * (1 - fall) - 0.5 * fall
      beak = beak * (1 - fall) + 0.35 * fall
    }

    // Beside a beaten opponent it goes on kicking for a while. For the
    // trainer it leaps, kicks the air at the top and crows on landing.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        crouch(1.1 * pulse(t, 0, 7, 9, 14) * w)
        arms(.trailing, 0.8 * pulse(t, 0, 7, 9, 14) * w)
        let u = phase(t, 11, 36)
        let air = arc(u) * w
        track.y += 0.52 * air
        for i in 0..<2 { foot[i].y += 0.52 * air }
        leg[1].pull(.tuck, 0.9 * pulse(t, 13, 18, 29, 35) * w)
        leg[0].pull(.chamber, pulse(t, 12, 17, 29, 35) * w)
        let kick = pulse(t, 18, 22, 25, 30) * w
        leg[0].pull(.high, kick)
        lean(kick, 0.36, side: 1)
        arms(.spread, 0.9 * pulse(t, 11, 18, 30, 37) * w)
        crouch(1.2 * pulse(t, 35, 38, 41, 48) * w)
        let song = pulse(t, 44, 53, 68, 82) * w
        crow(song, t)
        arms(.flexed, song)
        ruff += 0.6 * pulse(t, 35, 38, 40, 50) * w
        look = t > 6 && t < 40 ? .fury : t < 78 ? .pleased : .watch
      } else {
        let up = pulse(t, 0, 7, 36, 44) * w
        leg[0].pull(.chamber, up)
        for (k, at) in [Float(8), 16, 24].enumerated() {
          let out = pulse(t, at, at + 3, at + 4, at + 8) * w
          leg[0].pull([Leg.low, .level, .high][k], out)
          lean(out, 0.10 + 0.09 * Float(k), side: 1)
        }
        shift += V(-0.080, 0.030, -0.020) * up
        hips.z -= 0.06 * up
        heel[1] -= 0.2 * up
        arm[1].pull(.trailing, 0.4 * up)
        let proud = pulse(t, 40, 50, 60, 76) * w
        crow(0.7 * proud, t)
        arm[0].pull(.flexed, proud)
        if w > 0.5 { look = t < 40 ? .fury : t < 70 ? .pleased : .watch }
      }
    }

    // Out of the ball feet first, into a squat, and straight on to its toes.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -14, 0)
      for i in 0..<2 { leg[i].pull(.tuck, 0.9 * tuck); foot[i].y += 0.05 * tuck }
      arms(.spread, 0.8 * tuck)
      let land = pulse(t, -4, 1, 4, settle + 5)
      crouch(1.5 * land)
      arms(.trailing, 0.7 * land)
      ruff += 1.2 * pulse(t, -5, 1, 3, 16)
      crest -= 0.8 * land
      let hop = arc(phase(t, settle, settle + 12))
      track.y += 0.10 * hop
      for i in 0..<2 { foot[i].y += 0.10 * hop }
      let flick = pulse(t, settle + 12, settle + 17, settle + 26, settle + 34)
      leg[0].pull(.chamber, flick)
      leg[0].pull(.level, pulse(t, settle + 17, settle + 20, settle + 21, settle + 26))
      shift += V(-0.080, 0.030, -0.01) * flick
      heel[1] -= 0.2 * flick
      beak += 0.8 * pulse(t, settle + 15, settle + 19, settle + 22, settle + 30)
      if t > settle && t < settle + 34 { look = .fury }
    }
  }

  // Frames from the health bar to the instant of contact.
  private static func delay(_ b: BattleBeat) -> Float {
    switch b.move {
    case .scratch, .cut, .fakeOut: return 3
    case .bite, .thunderShock, .peck, .leafBlade: return 4
    case .falseSwipe, .dragonClaw, .strength, .skyUppercut: return 5
    case .spark, .headbutt, .vitalThrow, .aerialAce, .bodySlam, .stomp, .doubleEdge: return 6
    case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter, .doubleKick: return 7
    case .rockSmash, .bide, .brickBreak: return 8
    case .waterGun, .thunderbolt: return 2
    default: return b.ranged ? 0 : 4
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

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
    guard joints.count == 54, joints[5].name == "UpperBeak", joints[13].name == "LRuffA",
      joints[30].name == "RRuffA", joints[53].name == "EyeWince"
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

  // Frame of a hand from its direction and the way the palm faces.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(x.y, -x.x, 0.01) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (x, y, cross(x, y))))
  }

  private static func aim(_ from: V, _ to: V) -> Q {
    let a = normalize(from), b = normalize(to)
    if dot(a, b) < -0.9995 { return Q(angle: .pi, axis: right) }
    return Q(from: a, to: b)
  }

  // What it lies on, as rest places on hips, chest and head.
  private static let front: [(Int, V)] = [
    (0, V(0.21, 0.33, 0.24)), (0, V(-0.21, 0.33, 0.24)), (0, V(0.20, 0.44, 0.255)), (0, V(-0.20, 0.44, 0.255)),
    (0, V(0, 0.45, 0.27)), (2, V(0, 0.70, 0.25)), (2, V(0, 0.86, 0.21)), (4, V(0, 1.00, 0.24)), (4, V(0.05, 1.015, 0.25)),
    (4, V(-0.05, 1.015, 0.25)), (4, V(0.11, 1.10, 0.19)), (4, V(-0.11, 1.10, 0.19)), (4, V(0, 1.22, 0.16)),
  ]
  // The nook in the skull where skin256 keeps the spare looks, and their size.
  private static let nook = V(0, 850, 60) / 768
  private static let tucked: Float = 0.6
  private static let seat = V(0, 0.45, 0.075)

  // How far the lowest claw hangs below the ankle.
  private static func reach(_ foot: Q, _ close: Float, _ s: Float) -> Float {
    var low = foot.act(V(0, -0.095, -0.20)).y
    low = min(low, foot.act(V(0, -0.095, 0.10)).y)
    let toes = foot * turn(V(close, 0, 0))
    for (root, tip) in [(V(-0.064, -0.057, 0.074), V(-0.035, -0.038, 0.250)), (V(0, -0.057, 0.090), V(0, -0.038, 0.252)),
      (V(0.067, -0.057, 0.074), V(0.040, -0.038, 0.250))]
    {
      low = min(low, (foot.act(root * V(s, 1, 1)) + toes.act(tip * V(s, 1, 1))).y)
    }
    return low
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, was = late.stance, old = later.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - was.track) / 3
    let v1 = (was.track - old.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 12))
    let rush = max(-1, min(1, v0.z * 11))
    let sink0 = v0.y + (p.shift.y - was.shift.y) / 3
    let sink1 = v1.y + (was.shift.y - old.shift.y) / 5
    let bounce = max(-0.7, min(0.9, -sink0 * 11))
    let jolt = max(-1, min(1, (sink0 - sink1) * 18))
    let nod = (was.face - p.face) * angles
    let swing = (was.ribs - p.ribs) * angles
    let sway = (was.hips - p.hips) * angles
    let loose = 1 - p.flat

    m[0] = transform(hips, seat, seat)
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, ribs)
    attach(3, simd_slerp(ribs, head, 0.45))
    attach(4, head)
    let beak = max(0, min(1.25, p.beak))
    attach(5, head * turn(V(-0.26 * beak, 0, 0)))
    attach(6, head * turn(V(0.50 * beak, 0, 0)))

    // The comb is three blades on one root. The side pair fans when it is up.
    let whip = 0.55 * nod.x - 0.34 * bounce - 0.20 * rush + 0.16 * surge - 0.10 * jolt
    let comb = V(whip + 0.16 * p.crest, 0.35 * nod.y, 0.40 * nod.z)
    attach(7, head * turn(comb * 0.7))
    let before = (old.face - was.face) * angles
    attach(8, head * turn(comb * 0.7 + V(0.55 * whip + 0.30 * before.x, 0, 0.35 * nod.z + 0.25 * before.z)))
    for (i, s) in [(9, Float(1)), (10, Float(-1))] {
      let fan = max(-0.5, min(0.5, 0.16 * p.crest - 0.26 * bounce + 0.10 * jolt))
      attach(i, head * turn(comb * 0.7 + V(0.4 * whip, 0, s * fan + 0.3 * nod.z)))
    }

    let tail = V(p.tail.x + 0.55 * sway.x + 0.45 * bounce + 0.18 * surge, p.tail.y - 0.9 * sway.y - 0.4 * swing.y, 0)
    let lag = V(old.tail.x - p.tail.x, p.tail.y - was.tail.y, 0)
    attach(11, hips * turn(V(tail.x * 0.7, tail.y * 0.7, 0)))
    attach(12, hips * turn(V(tail.x * 1.1 + 0.4 * lag.x + 0.25 * bounce, tail.y * 1.5 - 0.5 * lag.y, 0)))

    // Lower the body to what each leg can do before solving either.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    let squat = p.brood * loose
    do {
      let floor = p.track.y - 0.135
      let room = center.y - floor
      center.y = floor + 0.5 * (room + sqrt(room * room + 0.0004))
      center.y += (p.track.y - 0.212 - center.y) * squat
    }
    let thighLength: Float = 110.0 / 768
    var ankles = [(V, Q, Float, Float)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 23 : 40
      let base = j[k + 2].pivot
      let toe = j[k + 4].pivot - base
      let leg = p.leg[i]
      let planted = p.foot[i]
      let excursion = planted - p.track * V(1, 0, 1)
      // Side on, the near foot leads.
      let print = V(base.x + s * 0.012, 0, base.z + (i == 0 ? 0.075 : -0.085) * (1 - 0.7 * squat))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, planted.y)
      let heel = max(0, p.heel[i]) * (1 - smooth(height, 0.02, 0.16)) * (1 - squat)
      let drop = base.y - 0.02
      ankle.y = base.y + height + toe.z * sin(heel) + drop * (cos(heel) - 1)
      ankle.z += toe.z * (1 - cos(heel)) + drop * sin(heel)
      let hang = min(0.5, 0.35 * height + 1.2 * max(0, height - 0.25))
      let grounded = 1 - smooth(height, 0, 0.1)
      let stand = turn(V(heel + hang, s * (i == 0 ? 0.10 : 0.26) - now.yaw * grounded, 0))
      ankle.y = max(ankle.y, -reach(stand, -heel * loose + 0.35 * smooth(height, 0.03, 0.2), s))
      if p.flat < 1 && leg.w < 0.98 {
        let socket = point(m[0], j[k].pivot)
        let total = thighLength + length(base - j[k + 1].pivot) * 1.10
        let away = (ankle - socket - center) * V(1, 0, 1)
        let run = min(length(away), total * 0.92)
        let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004)) * (1 - leg.w) * loose
      }
      ankles.append((ankle, stand, heel, height))
    }
    if p.flat > 0 {
      var low: Float = 1
      for (i, v) in Self.front { low = min(low, point(m[i], v).y) }
      center.y += (0.012 - low - center.y) * smooth(p.flat, 0, 0.9)
      if center.y < -low { center.y = -low }
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 23 : 40
      let leg = p.leg[i]
      var (ankle, stand, heel, height) = ankles[i]
      ankle -= center
      let hip = point(m[0], j[k].pivot)
      let knee0 = j[k + 1].pivot, foot0 = j[k + 2].pivot
      let b = length(foot0 - knee0)
      if leg.w > 0 {
        let dir = normalize(leg.dir * V(s, 1, 1))
        let kicked = turn(V(leg.pitch, s * leg.yaw, 0))
        ankle += (hip + dir * leg.reach - ankle) * leg.w
        stand = simd_slerp(stand, kicked, leg.w)
      }
      var fist = leg.fist * leg.w
      if p.flat > 0 {
        // Dragged out behind it, soles to the sky.
        let slack = hip + hips.act(normalize(V(s * 0.16, -1, i == 0 ? -0.12 : 0.02))) * 0.33
        let w = smooth(p.flat, 0.1, 1)
        ankle += (slack - ankle) * w
        ankle.y = max(ankle.y, 0.12 - center.y)
        stand = simd_slerp(stand, turn(V(2.05, s * 0.30, 0)), w)
        fist += 0.5 * w
      }
      let flatten = heel * (1 - leg.w) * loose
      let close = 0.85 * fist + 0.35 * smooth(height, 0.03, 0.2) * (1 - leg.w)
      ankle.y = max(ankle.y, -reach(stand, close - flatten, s) - center.y)
      var span = ankle - hip
      let most = thighLength + b * 1.32
      if length(span) > most { span *= most / length(span); ankle = hip + span }
      let long = max(0.075, length(span)), axis = span / max(0.001, length(span))
      // Knees go where the toes go.
      let pole = normalize(hips.act(V(s * 0.16, 0.10, 1)))
      var bend = pole - axis * dot(pole, axis)
      if length_squared(bend) < 0.01 { bend = hips.act(up) - axis * dot(hips.act(up), axis) }
      bend = normalize(bend)
      let c = max(-1, min(1, (thighLength * thighLength + long * long - b * b) / (2 * thighLength * long)))
      let kneeDir = axis * c + bend * sqrt(max(0, 1 - c * c))
      let ball = aim(hips.act(V(0, -1, 0)), kneeDir)
      m[k] = transform(ball * hips, j[k].pivot, hip)
      let knee = hip + kneeDir * thighLength
      let shin = ankle - knee, bone = normalize(foot0 - knee0)
      let own = ball * hips
      let lay = aim(own.act(bone), shin) * own
      // The shank slides in its socket. At full stretch it gives a little.
      let ratio = max(0.96, min(1.36, length(shin) / b))
      var shape = matrix_identity_float4x4
      for e in 0..<3 {
        var unit = V.zero
        unit[e] = 1
        shape[e] = SIMD4(unit + bone * (bone[e] * (ratio - 1)), 0)
      }
      m[k + 1] = transform(lay, .zero, ankle) * shape * transform(Q(angle: 0, axis: up), foot0, .zero)
      m[k + 2] = transform(stand, foot0, ankle)
      // Toes stay on the ground when the heel leaves it, and close in the air.
      for n in 0..<3 { attach(k + 3 + n, stand * turn(V(-flatten + close, 0, 0))) }
      attach(k + 6, stand * turn(V(-0.7 * close + 0.35 * flatten, 0, 0)))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 16 : 33
      let side = V(s, 1, 1)
      var a = p.arm[i]
      a.pull(was.arm[i], 0.18)
      let restUpper = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restFore = normalize(j[k + 3].pivot - j[k + 2].pivot)
      let restDir = normalize(V(s * 0.79, -0.61, 0)), restPalm = normalize(V(-s * 0.61, -0.79, 0))
      let upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      var dir = normalize(a.hand * side)
      let palm = a.palm * side
      let blade = Q(from: restUpper, to: upper)
      // The shoulder rides up and round with a raised arm.
      let shrug = simd_slerp(Q(angle: 0, axis: up), blade, 0.24)
      attach(k, ribs * shrug)
      // The sleeve is flat, so share out the turn of the wrist along it.
      let still = Q(angle: 0, axis: up)
      let snap = max(-0.5, min(0.5, dot(normalize(was.arm[i].hand * side) - dir, normalize(palm)) * 0.6))
      var hand = ribs
      for pass in 0..<9 {
        let bend = aim(blade.act(restFore), fore) * blade
        let wrist = grip(dir, palm) * grip(restDir, restPalm).inverse
        var share = bend.inverse * wrist
        if share.real < 0 { share = Q(vector: -share.vector) }
        // Only the part of it about the bone, or the elbow would come off.
        let along = dot(share.imag, restFore)
        var spin = Q(ix: restFore.x * along, iy: restFore.y * along, iz: restFore.z * along, r: max(0.05, share.real))
        spin = spin.normalized
        let half = simd_slerp(still, spin, 0.30)
        let upperSpin = simd_slerp(still, Q(angle: half.angle * (dot(half.axis, restFore) < 0 ? -1 : 1), axis: restUpper), 0.8)
        attach(k + 1, ribs * blade * (half.angle > 0.0001 ? upperSpin : still))
        attach(k + 2, ribs * bend * simd_slerp(still, spin, 0.62))
        hand = ribs * wrist
        attach(k + 3, hand)
        var low: Float = 1
        for z in [Float(0.02), 0.10, 0.18] { low = min(low, point(m[k + 3], V(s * 0.812, 0.275, z)).y) }
        let deep = 0.05 - low - center.y
        if deep <= 0 || pass == 8 { break }
        let give = ribs.inverse.act(up)
        dir = normalize(dir + give * (deep * 1.3))
        fore = normalize(fore + give * (deep * 0.9))
      }
      let close = a.curl - snap
      for (n, fan) in [(4, Float(1)), (5, 0), (6, -1)] {
        let open = Q(angle: -s * fan * 0.26 * max(-0.3, a.splay), axis: restPalm)
        attach(k + n, hand * open * Q(angle: -s * close * (1 + 0.10 * fan), axis: forward))
      }
    }

    // Three tufts of the ruff to a side: front, flank and back.
    let waist = simd_slerp(hips, ribs, 0.5)
    let puff = max(-0.1, min(1.5, p.ruff + 0.45 * (old.ruff - p.ruff))) * 0.32 + 0.30 * max(-0.4, bounce) + 0.12 * jolt
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 13 : 30
      for (n, out) in [(0, V(s * 0.6, 0, 0.8)), (1, V(s, 0, 0)), (2, V(s * 0.4, 0, -0.9))] {
        let axis = normalize(cross(V(0, -1, 0), out))
        let drag = 0.5 * dot(V(swing.y * out.z, 0, -swing.y * out.x), out) - 0.14 * surge * out.z
        attach(k + n, waist * Q(angle: max(-0.08, min(0.75, puff + drag)), axis: axis))
      }
    }

    // Bring one look forward. The others stay in the skull.
    func sized(_ scale: Float) -> M {
      var g = matrix_identity_float4x4
      for c in 0..<3 { g[c][c] = scale }
      g.columns.3 = SIMD4(nook * (1 - scale), 1)
      return m[4] * g
    }
    for i in 0..<7 {
      let shown = i == p.look.rawValue
      m[47 + i] = i == 0 ? (shown ? m[4] : sized(tucked)) : shown ? sized(1 / tucked) : m[4]
    }

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
