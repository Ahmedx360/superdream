import simd

// Regular #195, Emerald 195, on the 49 joint bind from skin195.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near hand always leads.
// Quagsire is a pear of cool pudding with nothing on its mind. It does not
// hurry, it does not brace, and news travels slowly: the belly reacts first,
// then the arms, and the face finds out last. When it does commit, all that
// weight arrives at once.
enum QuagsireRig {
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

  // A blow to pudding: out at once, back past the middle, and dead by `life`.
  private static func ring(_ t: Float, _ life: Float, _ rate: Float = 0.42) -> Float {
    guard t > 0, t < life else { return 0 }
    let u = 1 - t / life
    return sin(t * rate) * u * u
  }

  // Tiles of the eye sheet, in the order skin195 binds them.
  private enum Look: Int { case awake, heavy, shut, dazed, glare, happy, sad, startled }

  // Limb directions in the chest frame, +X outward. The bind holds the arms
  // straight ahead with the palms to the ground. Wrist and digits fold
  // toward the palm.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var digits: Float = 0

    // Held out in front and forgotten about.
    static let idle = Arm(upper: V(0.30, -0.36, 0.88), fore: V(0.02, -0.14, 0.99), palm: V(0, -1, -0.1), wrist: 0.30, digits: 0.12)
    static let hang = Arm(upper: V(0.42, -0.76, 0.50), fore: V(0.12, -0.80, 0.58), palm: V(-0.4, -0.5, -0.8), wrist: 0.25, digits: 0.2)
    static let wide = Arm(upper: V(0.90, 0.06, 0.42), fore: V(0.88, 0.30, 0.36), palm: V(0, -0.7, 0.7), wrist: -0.25, digits: -0.25)
    static let skyward = Arm(upper: V(0.62, 0.62, 0.48), fore: V(0.30, 0.92, 0.24), palm: V(-0.2, -0.2, 1), wrist: -0.2, digits: -0.25)
    static let cocked = Arm(upper: V(0.72, 0.44, 0.54), fore: V(0.20, 0.96, 0.16), palm: V(0, -0.1, 1), wrist: -0.35, digits: 0.1)
    static let slapped = Arm(upper: V(0.16, -0.28, 0.95), fore: V(-0.14, -0.50, 0.85), palm: V(-0.1, -1, -0.2), wrist: 0.1, digits: -0.2)
    static let shove = Arm(upper: V(0.22, 0.10, 0.97), fore: V(-0.04, 0.08, 1), palm: V(0, -0.6, 0.9), wrist: -0.5, digits: -0.2)
    static let guarded = Arm(upper: V(0.34, 0.30, 0.90), fore: V(-0.62, 0.62, 0.50), palm: V(-0.2, -0.1, -1), wrist: 0.2, digits: 0.1)
    static let tummy = Arm(upper: V(0.62, -0.62, 0.52), fore: V(-0.52, -0.48, 0.72), palm: V(-0.5, 0.1, -0.9), wrist: 0.25, digits: 0.15)
    static let chin = Arm(upper: V(0.44, 0.08, 0.90), fore: V(-0.52, 0.80, 0.30), palm: V(-0.3, 0.2, -0.9), wrist: 0.3, digits: 0.2)
    static let flung = Arm(upper: V(0.86, 0.16, -0.20), fore: V(0.80, 0.10, -0.36), palm: V(0.1, -0.9, 0.3), wrist: -0.2, digits: -0.2)
    static let splat = Arm(upper: V(0.94, 0.30, 0.10), fore: V(0.62, 0.78, 0.02), palm: V(0, 0, 1), wrist: 0, digits: -0.1)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
      digits += (b.digits - digits) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    var heel: [Float] = [0, 0]
    var toes: [Float] = [0, 0]
    // How far the body has turned round, and each print separately.
    var spin: Float = 0
    var pivot: [Float] = [0, 0]
    var shift = V(0, -0.010, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0, 0.03, 0)
    var ribs = V(0, 0.05, 0)
    var face = V(0, 0.03, 0)
    var arm = [Arm.idle, Arm.idle]
    // Lift, swing toward the camera, and curl along its length.
    var tail = V(0.03, 0, 0)
    // Air in the belly, air in the cheeks, and how far the jaw hangs, 0...1.
    var fill: Float = 0
    var puff: Float = 0
    var gape: Float = 0
    var crest: Float = 0
    // Extra slap to the belly, on top of what motion gives it.
    var jelly: Float = 0
    var look = [Look.awake, Look.awake]
    var sit: Float = 0
    var prone: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 647)
      let cycle = Float(tick % 137) / 137
      let breath = smooth(cycle, 0, 0.44) * (1 - smooth(cycle, 0.52, 0.98))
      let calm = 0.4 + 0.6 * quiet
      fill = 0.30 * breath * calm
      shift.y += 0.005 * breath * calm
      ribs.x -= 0.022 * breath * calm
      face.x += 0.016 * breath * calm
      for i in 0..<2 {
        arm[i].upper.y += (0.055 + 0.015 * Float(i)) * breath * calm
        arm[i].wrist += 0.10 * breath * calm
      }

      // The jaw sinks by itself while it looks at nothing. It notices, and
      // shuts it with a gulp that goes all the way down.
      let slack = pulse(t, 34, 104, 186, 193) * quiet
      let gulp = pulse(t, 189, 197, 200, 216) * quiet
      let swallow = pulse(t, 197, 207, 212, 236) * quiet
      gape += 0.42 * slack
      face += V(-0.05, 0.05, 0.03) * slack + V(0.09, 0, 0) * gulp
      puff += 0.40 * gulp
      fill += 0.42 * swallow
      jelly += 0.30 * ring(t - 206, 40) * quiet

      // Something made a sound. The whole head goes over like a dog's, the
      // tail pats the ground while it waits for an idea.
      let hark = pulse(t, 246, 276, 352, 384) * quiet
      let idea = pulse(t, 316, 330, 346, 372) * quiet
      face += V(-0.02, 0.22, 0.24) * hark + V(-0.03, -0.30, -0.36) * idea
      ribs += V(0, 0.05, 0.05) * hark + V(0, -0.07, -0.07) * idea
      hips.z -= 0.025 * hark
      for start in [274, 296, 356] as [Float] {
        let raise = pulse(t, start - 16, start, start + 1, start + 5) * quiet
        tail.x += 0.30 * raise
        jelly += 0.14 * ring(t - start - 5, 24) * quiet
      }

      // Shuffles its feet back under it, near and then far.
      let one = phase(t, 392, 414), two = phase(t, 416, 438)
      foot[0].y += 0.050 * arc(one) * quiet
      foot[1].y += 0.050 * arc(two) * quiet
      let rock = (arc(two) - arc(one)) * quiet
      shift.x += 0.045 * rock
      hips.z -= 0.060 * rock
      ribs.z -= 0.035 * rock
      face.z += 0.060 * rock
      tail.y -= 0.20 * rock

      // Finds its own hand, wiggles it, and is rather pleased with it.
      let find = pulse(t, 462, 496, 566, 600) * quiet
      let over = pulse(t, 512, 532, 548, 564) * quiet
      arm[0].pull(.chin, 0.72 * find)
      arm[0].fore += V(0.25, -0.35, 0.55) * find
      arm[0].wrist += 0.38 * sin((t - 512) * 0.17) * over
      arm[0].digits += (0.45 * sin((t - 500) * 0.17 - 0.8) - 0.1) * find
      face += V(0.13, 0.24, 0.09) * find
      gape += 0.16 * over
      if over > 0.45 { look = [.happy, .happy] }

      // The two eyes have never quite agreed on when to blink.
      if look[0] == .awake && quiet > 0.4 {
        for start in [22, 150, 232, 306, 446, 624] as [Float] {
          for i in 0..<2 {
            let late: Float = start == 150 ? 9 : start == 446 ? 5 : 2
            let b = t - start - (i == 0 ? 0 : late)
            if b >= 0 && b < 9 { look[i] = b < 2 || b >= 7 ? .heavy : .shut }
          }
        }
      }
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func eyes(_ l: Look, _ on: Bool) { if on { look = [l, l] } }

    // The belly is nearly on the ground already, so it sinks a little and
    // spreads a lot.
    mutating func squat(_ w: Float) {
      shift += V(0, -0.052, -0.030) * w
      hips.x += 0.06 * w
      ribs.x += 0.16 * w
      face.x -= 0.08 * w
      jelly += 0.42 * w
      tail.x += 0.10 * w
    }

    // A waddle: the weight goes right over one foot before the other is let
    // off the ground. Every print holds until its own foot comes up.
    mutating func waddle(to end: V, _ u: Float, steps n: Int, turn angle: Float? = nil) {
      guard u > 0 else { return }
      let gap = end - track, count = Float(n), s = u * count
      let from = spin, sweep = (angle ?? spin) - spin
      let j = Int(min(count - 1, s))
      func place(_ i: Int) -> Float {
        var k = j
        if k % 2 != i { k -= 1 }
        if k < 0 { return 0 }
        func stop(_ k: Int) -> Float { k < 0 ? 0 : k >= n - 2 ? 1 : (Float(k) + 1.35) / count }
        let v = smooth(min(1, s - Float(k)), 0.08, 0.94)
        return stop(k - 2) + (stop(k) - stop(k - 2)) * v
      }
      var beat: Float = 0
      for i in 0..<2 {
        let w = place(i), v = j % 2 == i ? smooth(s - Float(j), 0, 1) : 0
        foot[i] += (end - foot[i]) * V(1, 0, 1) * w
        pivot[i] += ((angle ?? pivot[i]) - pivot[i]) * w
        foot[i].y += 0.082 * arc(v)
        toes[i] -= 0.22 * arc(v)
        beat += (i == 0 ? 1 : -1) * arc(v)
      }
      let live = pulse(u, 0, 0.08, 0.90, 1)
      let ease = 0.55 * u + 0.45 * smooth(u, 0, 1)
      track += gap * ease
      spin = from + sweep * ease
      shift.x -= 0.075 * beat * live
      track.y += 0.014 * abs(beat) * live
      hips.z -= 0.105 * beat * live
      hips.y += 0.09 * beat * live
      ribs.z -= 0.025 * beat * live
      ribs.y -= 0.07 * beat * live
      face.z += 0.085 * beat * live
      ribs.x += (gap.z >= 0 ? 0.07 : -0.04) * live
      for i in 0..<2 {
        arm[i].upper.y += (i == 0 ? -0.16 : 0.16) * beat * live
        arm[i].wrist += 0.10 * live
      }
      tail.y += 0.34 * beat * live
      tail.x += 0.05 * live
      jelly -= 0.24 * (1 - abs(beat)) * live
    }

    // Both feet at once. Not far, and not high, but there is a lot of it.
    mutating func leap(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<2 {
        let a = phase(u, i == 0 ? 0 : 0.07, i == 0 ? 0.90 : 0.97)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.03) * arc(a)
        toes[i] += 0.3 * arc(a)
      }
      tail.x -= 0.16 * fly
      jelly -= 0.5 * fly
      arms(.wide, 0.40 * fly)
    }

    // MARK: Water

    // Cheeks first, then the belly takes the rest like a bucket.
    mutating func inhale(_ w: Float) {
      fill += 1.05 * w
      puff += 0.95 * w
      shift += V(0, 0.006, -0.055) * w
      hips.x -= 0.05 * w
      ribs.x -= 0.20 * w
      face.x -= 0.10 * w
      arms(.wide, 0.55 * w)
      crest += 0.6 * w
      tail.x -= 0.08 * w
    }

    mutating func exhale(_ w: Float, _ force: Float) {
      fill += 0.55 * w - 0.60 * force
      puff += 0.70 * w * (1 - 0.75 * force)
      gape += (0.42 + 0.30 * force) * w
      shift += V(0, -0.030, 0.050) * w - V(0, 0, 0.034) * force
      hips.x += 0.05 * w
      ribs.x += 0.20 * w + 0.04 * force
      face.x -= 0.16 * w + 0.03 * force
      arms(.flung, 0.42 * w)
      crest += 0.5 * w + 0.4 * force
      tail.x += 0.10 * w + 0.07 * force
      for i in 0..<2 { toes[i] += 0.25 * w }
    }

    mutating func spout(_ b: BattleBeat, _ w: Float) {
      let t = b.age + max(0, b.impact), h = b.impact
      switch b.move {
      case .mudSlap, .sludgeBomb, .poisonSting, .bulletSeed, .ember, .sonicBoom, .rockThrow, .rockTomb:
        // Works something up from the bottom, chews it over, and lobs it.
        // Three lumps, each with a nod behind it.
        let chew = pulse(t, 6, 24, 44, 54) * w
        inhale(0.55 * pulse(t, 8, 34, 44, 52) * w)
        face.z += 0.07 * sin(t * 0.34) * chew
        puff += 0.30 * abs(sin(t * 0.34)) * chew
        let spit = pulse(t, 48, 54, 82, 96) * w
        var shot: Float = 0
        for i in 0..<3 { shot += pulse(t, 52 + 9 * Float(i), 55 + 9 * Float(i), 57 + 9 * Float(i), 61 + 9 * Float(i)) }
        shot *= w
        exhale(0.6 * spit, shot)
        face.x += 0.14 * spit - 0.24 * shot
        jelly += 0.5 * shot
        eyes(.shut, t > 26 && t < 48)
        // Smacks its lips afterwards.
        let after = pulse(t, 104, 112, 138, 152) * w * (h < 0 ? 1 : 0)
        gape += 0.14 * abs(sin((t - 104) * 0.24)) * after
      default:
        let gulp = pulse(t, 5, 43, 49, 60) * w
        let out = smooth(t, 52, 63) * (1 - max(smooth(h, 5, 18), smooth(b.age, 214, 250))) * w
        let first = pulse(t, 58, 70, 74, 96), second = 0.7 * pulse(t, 98, 116, 122, 146)
        let force = (first + second + 0.8 * pulse(t, 148, 162, 170, 194)) * out
        // Something this size is braced once and then left running.
        let big = b.move == .hydroPump || b.move == .hyperBeam || b.move == .hydroCannon || b.move == .waterSpout
        inhale((big ? 1.2 : 1) * gulp)
        exhale(out, force)
        if big {
          let set = pulse(t, 14, 34, 52, 60) * w
          foot[1].z -= 0.13 * smooth(t, 14, 30) * w
          foot[1].y += 0.06 * arc(phase(t, 14, 30)) * w + 0.05 * arc(w)
          squat(0.5 * max(set, out))
          track.z -= 0.05 * out
        }
        // The stream shakes the belly, and the belly does not shake quickly.
        jelly += 0.16 * sin(t * 0.55) * out
        face += V(0.008 * sin(t * 0.9), 0.05 * sin(t * 0.075), 0) * out
        eyes(.shut, t > 28 && t < 54)
        // Shut, then a last dribble it had not planned on.
        let done = pulse(h, 14, 19, 26, 36)
        gape += 0.16 * done
        face += V(0.10, 0.10, 0.08) * done
        eyes(.heavy, done > 0.3)
      }
    }

    // Raises the water with both arms from the ground up, and lets the tail
    // tell it when to break.
    mutating func swell(_ b: BattleBeat, _ w: Float) {
      let t = b.age + max(0, b.impact)
      let stoop = pulse(t, 6, 30, 38, 58) * w
      let rise = smooth(t, 38, 84) * (1 - smooth(b.impact, 0, 7)) * (1 - smooth(b.age, 206, 246)) * w
      let drop = max(pulse(b.impact, 0, 6, 12, 28), 0)
      squat(0.9 * stoop)
      arms(.hang, stoop)
      face.x += 0.12 * stoop
      arms(.skyward, rise)
      let sway = sin((t - 60) * 0.082) * rise
      ribs += V(-0.13, 0, 0.055 * sway) * V(rise, 1, 1)
      hips.z -= 0.050 * sway
      face += V(-0.20 * rise, 0, 0.07 * sway)
      shift.x -= 0.030 * sway
      tail += V(0.26 * rise, 0.45 * sway, 0)
      gape += 0.34 * rise
      fill += 0.5 * rise
      crest += 0.9 * rise
      eyes(.shut, t > 24 && t < 60)
      arms(.slapped, drop)
      ribs.x += 0.30 * drop
      hips.x += 0.05 * drop
      tail.x -= 0.10 * drop
      squat(0.5 * drop)
    }

    // MARK: Ground

    // Rocks from foot to foot until there is enough swing in the belly,
    // hops once, and sits the whole weight down on the world.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let left = arc(phase(t, 10, 32)) * w, other = arc(phase(t, 32, 56)) * w
      foot[0].y += 0.12 * left
      foot[1].y += 0.12 * other
      let rock = other - left
      shift.x += 0.085 * rock
      hips.z -= 0.15 * rock
      ribs.z -= 0.05 * rock
      face.z += 0.10 * rock
      tail.y -= 0.4 * rock
      for i in 0..<2 { arm[i].pull(.wide, 0.6 * max(left, other)) }
      jelly += 0.5 * (pulse(t, 30, 33, 34, 42) + pulse(t, 54, 57, 58, 66)) * w
      squat(1.0 * pulse(t, 56, 68, 71, 77) * w)
      arms(.hang, 0.7 * pulse(t, 56, 68, 71, 77) * w)
      let u = phase(t, 72, 96)
      let air = arc(u) * w
      track.y += 0.30 * air
      foot[0].y += 0.33 * air
      foot[1].y += 0.31 * arc(phase(t, 73, 96)) * w
      arms(.skyward, 0.85 * pulse(t, 72, 82, 90, 98) * w)
      gape += 0.30 * pulse(t, 72, 82, 92, 104) * w
      jelly -= 0.8 * air
      // Down. The shock goes up through it and out of the crown.
      let land = t - 96
      squat(1.15 * pulse(land, -1, 2, 10, 38) * w)
      arms(.slapped, 0.8 * pulse(land, -1, 3, 16, 46) * w)
      let wave = ring(land, 74, 0.36) * w
      jelly += 0.95 * wave
      fill += 0.18 * ring(land - 3, 70, 0.36) * w
      face += V(0.11, 0, 0.03) * ring(land - 6, 66, 0.36) * w
      tail.x += 0.34 * pulse(land, 1, 6, 8, 16) * w
      eyes(.shut, land > -6 && land < 20)
      // Stands there with its feet apart, listening to it go.
      let proud = pulse(t, 128, 150, 190, 226) * w * (h < 0 ? 1 : 0)
      face += V(-0.03, 0.10, 0.12) * proud
      jelly += 0.3 * ring(h, 30)
    }

    // MARK: Contact

    enum Strike { case slam, tail, slap, gulp }

    static func strike(_ m: BattleBeat.Move) -> Strike {
      switch m {
      case .pound, .cut, .scratch, .waterfall, .wingAttack, .aerialAce, .knockOff, .steelWing, .rapidSpin, .flail,
        .falseSwipe, .leafBlade, .dragonClaw, .lowKick, .doubleKick, .furyCutter: return .tail
      case .focusPunch, .rockSmash, .armThrust, .karateChop, .brickBreak, .skyUppercut, .vitalThrow, .fakeOut,
        .counter: return .slap
      case .bite, .astonish, .peck: return .gulp
      default: return .slam
      }
    }

    static func delay(_ m: BattleBeat.Move) -> Float {
      switch m {
      case .headbutt, .aerialAce, .doubleEdge, .spark, .vitalThrow: return 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: return 7
      case .rockSmash: return 8
      case .falseSwipe, .strength, .dragonClaw: return 5
      case .scratch, .cut: return 3
      default: return 4
      }
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let delay = Stance.delay(b.move)
      let kind = Stance.strike(b.move)
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 4, delay + 14))
      let home = phase(h, delay + 8, 36)
      let run = phase(t, 58, 160)
      let set = smooth(t, 148, 178) * before
      // It takes a moment to remember what the plan was.
      let think = pulse(t, 8, 26, 40, 58) * before
      face += V(-0.02, 0.10, 0.16) * think
      let nod = pulse(t, 44, 52, 54, 64) * before
      face.x += 0.14 * nod
      eyes(.glare, t > 52 && h < delay + 10)
      crest += 0.7 * smooth(t, 50, 70) * before + 0.7 * strike

      switch kind {
      case .slam:
        // Leans right back on the tail, then all of it goes over the toes.
        waddle(to: V(0, 0, 0.62), run, steps: 6)
        shift += V(0, -0.030, -0.095) * set
        hips.x -= 0.17 * set
        ribs.x -= 0.24 * set
        face.x += 0.02 * set
        fill += 0.55 * set
        puff += 0.55 * set
        tail.x += 0.04 * set
        arms(.cocked, 0.75 * set)
        leap(to: V(0, 0, 1.02), drive, height: 0.12)
        hips.x += 0.30 * strike
        ribs.x += 0.42 * strike
        face.x += 0.20 * strike
        shift += V(0, -0.015, 0.070) * strike
        arms(.flung, 0.9 * strike)
        for i in 0..<2 { heel[i] = max(heel[i], 0.45 * strike) }
        gape += 0.22 * strike
        jelly += 0.9 * ring(h - delay, 30, 0.40)
        fill -= 0.25 * strike
        tail.x += 0.30 * strike
        eyes(.shut, strike > 0.3)
      case .tail:
        // Walks up, turns its back, and looks over its shoulder to check.
        // Then the hips come round, and the tail arrives after them.
        let turned: Float = 1.75
        waddle(to: V(-0.02, 0, 0.72), phase(t, 58, 126), steps: 4)
        waddle(to: V(-0.02, 0, 0.72), phase(t, 126, 174), steps: 3, turn: turned)
        ribs.y -= 0.16 * set
        face.y -= 0.62 * smooth(t, 134, 170) * before
        face.z += 0.08 * set
        tail += V(0.14, -1.05, -0.65) * set
        shift += V(0, -0.030, 0) * set
        arms(.wide, 0.4 * set)
        if h >= 0 {
          let start = spin, half = Float.pi, full = 2 * Float.pi
          let past = smooth(h, delay, delay + 13)
          spin = start + (half + 0.10 - start) * drive * (1.35 - 0.35 * drive) + (full - half - 0.10) * past
          // Hops the short way round, then steps out of it, near foot first.
          let there = V(0.02, 0, 1.08) - track
          track += there * smooth(drive, 0, 1)
          let hop = arc(phase(h, 0, delay + 2))
          track.y += 0.030 * hop
          for i in 0..<2 {
            let v = phase(h, i == 0 ? delay + 1 : delay + 6, i == 0 ? delay + 8 : delay + 14)
            foot[i] += (V(0.02, 0, 1.08) - foot[i]) * V(1, 0, 1) * smooth(drive, 0, 1)
            pivot[i] += (half - pivot[i]) * smooth(drive, 0, 1) + (full - half) * smooth(v, 0, 1)
            foot[i].y += 0.075 * hop + 0.085 * arc(v)
          }
          let whip = pulse(h, 0, delay, delay + 2, delay + 10)
          tail += V(0.12, 0.70, 0.75) * whip
          hips.z += 0.07 * strike
          ribs += V(0.12, 0.16, 0) * strike
          face.y += 0.36 * pulse(h, delay, delay + 4, delay + 7, delay + 14)
          arms(.flung, 0.7 * strike)
          gape += 0.20 * strike
          jelly += 0.7 * ring(h - delay, 28, 0.40)
        }
      case .slap:
        // Holds both mitts up, thinks about it, and lets them fall.
        waddle(to: V(0, 0, 0.74), run, steps: 6)
        let raise = smooth(t, 126, 172) * before
        let single = b.move == .focusPunch || b.move == .skyUppercut || b.move == .karateChop
        arm[0].pull(.cocked, raise)
        arm[1].pull(single ? .shove : .cocked, (single ? 0.5 : 1) * raise)
        ribs += V(-0.20, single ? 0.30 : 0, 0) * raise
        face += V(0.06, single ? -0.18 : 0, 0) * raise
        shift += V(0, 0, -0.050) * raise
        fill += 0.4 * raise
        leap(to: V(0.02, 0, 1.04), drive, height: 0.07)
        arm[0].pull(single ? .shove : .slapped, strike)
        arm[1].pull(single ? .flung : .slapped, strike)
        ribs += V(0.34, single ? -0.42 : 0, 0) * strike
        hips += V(0.10, single ? -0.16 : 0, 0) * strike
        face += V(0.05, single ? 0.24 : 0, 0) * strike
        shift += V(0, -0.030, 0.040) * strike
        jelly += 0.7 * ring(h - delay, 28, 0.42)
        gape += 0.22 * strike
      case .gulp:
        // It is nearly all mouth, and for once it opens the whole thing.
        waddle(to: V(0, 0, 0.72), run, steps: 6)
        gape += 1.0 * set
        face.x -= 0.24 * set
        ribs.x -= 0.10 * set
        arms(.wide, 0.7 * set)
        leap(to: V(0, 0, 1.06), drive, height: 0.06)
        let clamp = smooth(h, delay - 1, delay + 1)
        gape += (0.95 * (1 - clamp) + 0.12 * clamp) * strike
        ribs.x += 0.34 * strike
        face.x += 0.14 * strike
        let chew = pulse(h, delay + 1, delay + 4, delay + 9, delay + 14)
        face += V(0, 0.22 * sin(h * 0.7), 0.16 * sin(h * 0.7)) * chew
        puff += 0.5 * chew
        arms(.shove, 0.8 * strike)
        eyes(.shut, strike > 0.4)
      }
      waddle(to: .zero, home, steps: 4)
      squat(0.35 * pulse(h, 32, 35, 35, 38))
      let abort = b.missed ? phase(b.age, 100, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        waddle(to: .zero, abort, steps: 5, turn: 0)
        eyes(.awake, true)
        // Looks where they were. Looks again.
        face.y += 0.32 * sin(abort * 9.4) * (1 - abort)
      }
    }

    // MARK: Status

    // Face up, mouth open, arms out. Rain is the best thing there is.
    mutating func bask(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end: Float = b.status ? 178 : 200
      let up = pulse(a, 14, 58, end - 24, end + 12) * w * (1 - smooth(b.impact, 0, 8))
      squat(0.7 * pulse(a, 4, 16, 20, 34) * w)
      arms(.skyward, 0.55 * up)
      arms(.wide, 0.45 * up)
      ribs.x -= 0.17 * up
      face.x -= 0.24 * up
      gape += 0.62 * up
      fill += 0.45 * up
      crest += 0.8 * up
      // Steps round on the spot, one foot and then the other.
      let go = pulse(a, 62, 74, end - 40, end - 24) * w
      let s = (a - 62) / 26, k = Int(max(0, s)), v = max(0, s) - Float(k)
      let beat = (k % 2 == 0 ? 1 : -1) * arc(v) * go
      foot[k % 2].y += 0.085 * arc(v) * go
      shift.x -= 0.075 * beat
      hips.z -= 0.10 * beat
      ribs.z -= 0.05 * beat
      face.z += 0.09 * beat
      tail += V(0.14 * up, 0.42 * beat, 0)
      arm[0].upper.y += 0.18 * beat
      arm[1].upper.y -= 0.18 * beat
      eyes(.happy, a > 50 && up > 0.35)
      let gulp = pulse(a, end - 26, end - 20, end - 16, end - 2) * w
      gape -= gape * gulp
      puff += 0.7 * gulp
      let drop = pulse(b.impact, 0, 4, 10, 26)
      arms(.slapped, drop)
      ribs.x += 0.26 * drop
    }

    mutating func gather(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let hold = pulse(a, 10, 46, end - 72, end - 46) * w
      switch b.move {
      case .amnesia:
        // Reaches for a thought. Watches it leave.
        let reach = pulse(a, 14, 38, 66, 84) * w
        let gone = pulse(a, 78, 100, end - 62, end - 40) * w
        arm[0].pull(.chin, reach)
        face += V(0.05, 0.18, 0.22) * reach
        eyes(.heavy, reach > 0.4)
        face += V(-0.13, -0.06, -0.10) * gone
        face.z += 0.07 * sin(a * 0.05) * gone
        ribs.x += 0.05 * gone
        arms(.hang, 0.9 * gone)
        gape += 0.55 * gone
        jelly += 0.2 * ring(a - 84, 40) * w
        shift.y -= 0.018 * gone
        tail.x -= 0.10 * gone
        if gone > 0.3 { look = [.awake, sin(a * 0.05) > 0.2 ? .heavy : .awake] }
        let what = pulse(a, end - 52, end - 44, end - 34, end - 16) * w
        gape -= gape * what
        face += V(0.03, 0.26, 0.05) * what
        eyes(.startled, what > 0.4)
      case .calmMind, .meditate, .recover, .cosmicPower:
        sit = hold
        arms(.tummy, hold)
        face.x += 0.05 * hold
        fill += 0.45 * sin(a * 0.07) * hold
        eyes(.shut, hold > 0.5)
      case .protect, .harden, .defenseCurl, .reflect, .lightScreen, .block, .substitute:
        // Sinks into its own middle and puts the mitts up.
        squat(0.9 * hold)
        arms(.guarded, hold)
        face.x += 0.16 * hold
        fill += 0.7 * hold
        tail += V(0, 0.5, 0.45) * hold
        eyes(.shut, hold > 0.5)
      case .mudSport:
        // Flops down in it and paddles.
        sit = hold
        let splash = sin(a * 0.26) * hold
        arm[0].pull(.slapped, hold)
        arm[1].pull(.slapped, hold)
        arm[0].upper.y += 0.35 * splash
        arm[1].upper.y -= 0.35 * splash
        ribs.z += 0.05 * splash
        jelly += 0.25 * splash
        tail += V(0.16 * abs(splash), 0.25 * splash, 0)
        gape += 0.42 * hold
        eyes(.happy, hold > 0.4)
      default:
        // Pats the belly like a drum, slowly, until it means it.
        let drum = a * 0.21
        arms(.tummy, hold)
        arm[0].fore.z += 0.34 * max(0, sin(drum)) * hold
        arm[1].fore.z += 0.34 * max(0, -sin(drum)) * hold
        jelly += 0.42 * sin(drum * 2 - 0.9) * hold
        fill += 0.5 * smooth(a, 30, end - 80) * hold
        ribs.z += 0.035 * sin(drum) * hold
        face += V(-0.06, 0, 0.05 * sin(drum)) * hold
        eyes(.glare, hold > 0.4)
        let burst = pulse(a, end - 72, end - 58, end - 42, end - 12) * w
        arms(.skyward, burst)
        gape += 0.8 * burst
        ribs.x -= 0.14 * burst
        face.x -= 0.18 * burst
        crest += burst
        tail.x += 0.3 * burst
      }
    }

    mutating func gaze(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      switch b.move {
      case .yawn:
        // It starts in the belly. By the end the arms and tail are in it.
        let brew = pulse(a, 8, 34, 42, 58) * w
        let wide = pulse(a, 34, 74, 112, 146) * w
        let after = pulse(a, 138, 152, 176, 204) * w
        fill += 0.8 * max(brew, wide)
        gape += 0.22 * brew + 1.0 * wide
        face.x -= 0.04 * brew + 0.23 * wide
        ribs.x -= 0.15 * wide
        shift += V(0, 0.004, -0.040) * wide
        arm[0].pull(.skyward, 0.85 * wide)
        arm[1].pull(.chin, 0.8 * wide)
        tail += V(0.24, 0.12 * sin(a * 0.3), -0.3) * wide
        crest += 0.8 * wide
        gape += 0.12 * abs(sin((a - 138) * 0.20)) * after
        face += V(0.10, 0.04, 0.10) * after
        arms(.hang, 0.6 * after)
        eyes(.heavy, a > 12 && a < 50 || after > 0.3)
        eyes(.shut, wide > 0.45)
      default:
        // Comes closer, and simply looks. It is not clear at what.
        let near = pulse(a, 24, 62, 150, 188) * w
        let sway = sin(a * 0.075) * near
        shift += V(0.030 * sway, -0.010, 0.050 * near)
        ribs += V(0.17 * near, 0, 0.04 * sway)
        face += V(-0.10 * near, 0.05 * sway, 0.20 * sway)
        gape += (b.move == .roar || b.move == .screech || b.move == .growl || b.move == .supersonic ? 0.75 : 0.18) * near
        arms(.hang, 0.7 * near)
        tail += V(0.12 * near, 0.35 * sway, 0)
        crest += 0.9 * near
        jelly += 0.14 * sin(a * 0.4) * near
        eyes(.glare, near > 0.4 && a < 128)
      }
    }

    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration, a = b.age
      let down = pulse(a, 20, 44, end - 38, end - 14) * w
      let sleep = pulse(a, 44, 86, end - 56, end - 38) * w
      gape += 0.55 * pulse(a, 4, 18, 24, 40) * w
      squat(0.5 * pulse(a, 10, 26, 30, 44) * w)
      sit = down
      jelly += 0.8 * ring(a - 42, 40) * w
      arms(.tummy, down)
      let snore = 0.5 + 0.5 * sin(a * 0.075)
      fill += 0.75 * snore * sleep
      ribs += V(0.13 - 0.05 * snore, 0, 0.04) * sleep
      face += V(0.17 - 0.09 * snore, 0.05, 0.15) * sleep
      gape += (0.10 + 0.24 * (1 - snore)) * sleep
      puff += 0.45 * (1 - snore) * sleep
      tail += V(-0.08, 0.6, 0.45) * down
      let wake = pulse(a, end - 54, end - 47, end - 40, end - 26) * w
      face.x -= 0.18 * wake
      eyes(.heavy, a > 10 && a < 46)
      eyes(.shut, a >= 46 && a < end - 50)
      if a >= end - 50 && a < end - 24 { look = [.awake, .heavy] }
    }

    // MARK: Reactions

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Leans over to look at something. The attack goes past.
        let over = phase(b.age, 49, 84), back = phase(b.age, 97, 140)
        let slip = pulse(b.age, 49, 78, 98, 138)
        let s: Float = moved.x < 0 ? -1 : 1
        track = moved
        track.y = 0
        let far = V(0.52 * s, 0, 0)
        for i in 0..<2 {
          // The foot on the leaning side goes first and comes back last.
          let first = (i == 0) == (s > 0)
          let u = phase(over, first ? 0 : 0.42, first ? 0.58 : 1), v = phase(back, first ? 0.42 : 0, first ? 1 : 0.58)
          foot[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.085 * (arc(u) + arc(v))
        }
        hips.z -= 0.09 * s * slip
        ribs += V(0.12, 0.20, -0.14 * s) * slip
        face += V(0.12, 0.34 * s, -0.10 * s) * slip
        arms(.wide, 0.55 * slip)
        tail.y -= 0.6 * s * slip
        gape += 0.16 * slip
        let oh = pulse(b.age, 92, 98, 112, 126)
        face += V(-0.16, -0.40 * s, 0.10 * s) * oh
        eyes(.startled, oh > 0.4)
        return
      }
      let t = h - Stance.delay(b.move)
      let brace = smooth(b.performanceAge, 50, 116) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 31, 38)
      let blow = pulse(t, -0.5, 2, 6, 18) * ease
      // Watches it come. Tilts its head to see it better.
      face += V(-0.02, 0.05, 0.15) * brace
      arms(.guarded, 0.5 * press)
      squat(0.4 * press)
      hips.x -= 0.06 * press
      gape += 0.20 * press
      eyes(.sad, press > 0.35)
      // The belly takes it, folds round it, and gives it back.
      shift += V(0, -0.024, -0.075) * blow
      hips.x -= 0.10 * blow
      ribs += V(0.10, 0.10, 0.03) * pulse(t, 0, 2, 3, 7) * ease + V(-0.24, 0.16, 0.06) * pulse(t, 3, 8, 11, 22) * ease
      face += V(0.06, 0, 0) * pulse(t, 0, 3, 5, 10) + V(-0.12, 0.05, 0.05) * pulse(t, 5, 11, 13, 24) * ease
      let wave = ring(t, 36, 0.44) * ease
      jelly += 1.15 * wave
      fill -= 0.40 * blow
      puff += 0.45 * pulse(t, 2, 5, 8, 14)
      arms(.wide, 0.75 * pulse(t, 0, 3, 8, 20) * ease)
      for i in 0..<2 { arm[i].wrist -= 0.6 * wave; arm[i].upper.y += 0.22 * wave }
      tail += V(0.30 * blow, 0.35 * wave, 0)
      crest += 0.8 * blow
      // The face has not changed. About now, it finds out.
      let oh = pulse(t, 13, 17, 26, 32) * ease
      gape += 0.34 * oh
      face += V(-0.03, 0, 0.10) * oh
      eyes(.awake, t >= 0 && t < 14)
      eyes(.sad, t >= 14 && t < 31 && !b.knockout)
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, hold them, then waddle home.
        let contact = min(20, Stance.delay(b.move) + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, Stance.delay(b.move) + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.12 : 0, i == 0 ? 1 : 0.86)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.050 * arc(u) + 0.060 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.020 * arc(out) * hop + air
        for i in 0..<2 { foot[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // Stands there. Sways. Nobody has told it yet. Then the whole pear goes
    // over on its front in one piece and the tail comes down last.
    mutating func faint(_ t: Float) {
      let out = smooth(t, 7, 14)
      let reel = pulse(t, 8, 13, 17, 25)
      let tip = phase(t, 17, 33)
      let fall = tip * tip * (0.35 + 0.65 * tip)
      ribs += (V.zero - ribs) * out
      hips += (V.zero - hips) * out
      face += (V.zero - face) * out
      let sway = sin((t - 8) * 0.40) * reel
      hips += V(-0.09, 0, 0.07 * sway) * V(reel, 1, 1)
      ribs += V(-0.13, 0, 0.09 * sway) * V(reel, 1, 1)
      face += V(-0.12, 0, 0.16 * sway) * V(reel, 1, 1)
      arms(.hang, out * (1 - fall))
      arms(.splat, fall)
      prone = fall
      let thud = ring(t - 33, 30, 0.44)
      jelly += 1.0 * thud
      fill -= 0.18 * pulse(t, 33, 35, 36, 50)
      face.x += 0.09 * arc(phase(t, 33, 41)) * -1
      for i in 0..<2 { arm[i].wrist -= 0.5 * thud }
      puff *= 1 - out
      gape += (0.24 + 0.28 * fall - gape) * out
      crest += (-0.7 - crest) * out
      eyes(.dazed, t >= 9)
    }

    // Beside a beaten opponent it stamps from foot to foot. For the trainer
    // it gets off the ground, which is a great deal for a Quagsire.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let sink = pulse(t, 0, 9, 12, 17) * w
        let air = arc(phase(t, 14, 37)) * w
        let land = t - 37
        squat(1.1 * sink)
        arms(.hang, sink)
        track.y += 0.30 * air
        foot[0].y += 0.34 * air
        foot[1].y += 0.31 * air
        for i in 0..<2 { toes[i] += 0.5 * air }
        let cheer = pulse(t, 13, 22, 50, 64) * w
        arms(.skyward, cheer)
        gape += 0.85 * cheer
        ribs.x -= 0.12 * cheer
        face.x -= 0.14 * cheer
        tail.x += 0.30 * air
        jelly -= 0.7 * air
        squat(1.0 * pulse(land, -1, 2, 6, 16) * w)
        jelly += 0.95 * ring(land, 50, 0.40) * w
        eyes(.happy, t > 10 && t < 66)
        // A slow wave at the trainer, tail going, mouth still open.
        let proud = pulse(t, 60, 78, 400, 401) * w
        arm[0].pull(.skyward, 0.9 * proud)
        arm[0].fore.x += 0.42 * sin((t - 60) * 0.13) * proud
        arm[1].pull(.tummy, 0.8 * proud)
        ribs += V(-0.03, 0.06, 0.05) * proud
        face += V(-0.05, 0.14, 0.15) * proud
        gape += 0.42 * proud
        tail.y += 0.32 * sin((t - 60) * 0.11) * proud
      } else {
        guard t > 0, w > 0 else { return }
        let go = pulse(t, 0, 8, 46, 56) * w
        for i in 0..<3 {
          let u = phase(t, 4 + 15 * Float(i), 20 + 15 * Float(i))
          let k = i % 2, s: Float = k == 0 ? 1 : -1
          foot[k].y += 0.090 * arc(u) * go
          shift.x -= 0.080 * s * arc(u) * go
          hips.z -= 0.12 * s * arc(u) * go
          face.z += 0.12 * s * arc(u) * go
          tail.y += 0.4 * s * arc(u) * go
          arm[k].upper.y += 0.3 * arc(u) * go
        }
        arms(.skyward, 0.6 * go)
        gape += 0.62 * go
        eyes(.happy, go > 0.3)
      }
    }

    // Drops out of the ball like a full sack. The wobble takes a while.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let tuck = 1 - smooth(t, -14, 0)
      arms(.wide, 0.8 * tuck)
      tail += V(0.35, 0, 0) * tuck
      for i in 0..<2 { foot[i].y += 0.03 * tuck; toes[i] += 0.5 * tuck }
      squat(1.2 * pulse(t, -2, 2, 6, settle + 8))
      arms(.slapped, 0.5 * pulse(t, -2, 3, 8, settle + 10))
      let wave = ring(t, 58, 0.38)
      jelly += 1.1 * wave
      fill += 0.22 * ring(t - 2, 56, 0.38)
      face += V(0.09, 0, 0.06) * ring(t - 5, 50, 0.38)
      ribs.z -= 0.04 * wave
      for i in 0..<2 { arm[i].wrist -= 0.4 * wave }
      tail.x += 0.26 * pulse(t, 0, 4, 5, 11)
      eyes(.shut, t < 6)
      // Looks one way. The fight is the other way.
      let lost = pulse(t, settle + 6, settle + 14, settle + 24, settle + 34)
      face += V(0, 0.42, 0.10) * lost
      ribs.y += 0.10 * lost
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Belly,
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
          case .waterGun, .hydroPump, .iceBeam, .hyperBeam, .solarBeam, .waterPulse, .hydroCannon, .waterSpout,
            .weatherBall, .shadowBall, .flamethrower, .fireBlast, .fireSpin, .dragonBreath, .overheat, .psychic,
            .confusion, .gust, .twister, .mudSlap, .sludgeBomb, .poisonSting, .bulletSeed, .ember, .sonicBoom,
            .rockThrow, .rockTomb:
            // Performed on the spot, so the shared hops and skids would only
            // fight it. A planted animal this heavy gives a little instead.
            out.yaw *= 0.3
            out.stance.track = moved * V(0.25, 0, 0.25)
            out.stance.spout(b, weight)
          case .surf, .muddyWater, .blizzard, .rockSlide, .futureSight, .swift, .thunder, .shockWave,
            .thunderbolt, .thunderShock, .sheerCold, .blastBurn, .frenzyPlant, .magicalLeaf, .airCutter,
            .megaDrain, .gigaDrain, .absorb, .shadowPunch:
            out.yaw *= 0.2
            out.stance.swell(b, weight)
          case .earthquake, .magnitude:
            out.yaw = 0
            out.stance.quake(b, weight)
          case .rainDance, .sunnyDay, .hail, .sandstorm:
            out.yaw *= 0.3
            out.stance.bask(b, weight)
          case _ where b.targetsSelf:
            out.yaw *= 0.3
            out.stance.gather(b, weight)
          default:
            out.yaw *= 0.3
            out.stance.gaze(b, weight)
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

  // Joint numbers in skin195. The right side follows the left.
  private static let left = 10, span = 9, tails = 28, sheet = 33
  // Spare looks wait this far inside the skull, toward the middle and back.
  private static let wait: Float = 46 / 768

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 49, joints[4].name == "Head", joints[left].name == "LCheek",
      joints[left + span].name == "RCheek", joints[tails].name == "Tail1", joints[sheet].name == "LAwake"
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

  // Limb frame from its direction and the way the palm faces. In the bind
  // an arm points out along Z with the palm to the ground.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let z = normalize(dir)
    var n = palm - z * dot(palm, z)
    if length_squared(n) < 0.0004 { n = V(0, -z.z, z.y) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (cross(y, z), y, z)))
  }

  // Places on the front of the animal that can meet the floor when it falls.
  private static let front: [(Int, V)] = [
    (0, V(0, 0.174, 0.71)), (0, V(0, 0.277, 0.805)), (2, V(0, 0.427, 0.855)), (2, V(0, 0.60, 0.870)),
    (3, V(0, 0.90, 0.780)), (4, V(0, 1.38, 0.82)), (4, V(0, 1.52, 0.870)), (4, V(0, 1.60, 0.84)),
    (4, V(0, 1.72, 0.76)),
  ]

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    // Going over turns every mass about the hips together. The chin stops
    // the head a little early.
    let hips = turn(V(1.24 * p.prone, 0, 0)) * turn(p.hips * angles)
    let ribs = turn(V(1.30 * p.prone, 0, 0)) * turn(p.ribs * angles)
    let skull = turn(V(1.06 * p.prone, 0, 0)) * turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1), _ slide: V = .zero) {
      let pivot = j[i].pivot, parent = j[i].parent
      m[i] = transform(q, pivot, (parent < 0 ? pivot : point(m[parent], pivot)) + slide, size)
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 3
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 12))
    let rush = max(-1, min(1, v0.z * 12))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 3
    let bounce = max(-0.6, min(0.6, -sink * 11))
    let whirl = max(-0.30, min(0.30, (p.spin - late.stance.spin) / 3))
    let swing = (late.stance.ribs - p.ribs) * angles
    let sway = (late.stance.hips - p.hips) * angles

    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    // Positive jelly is wide and low, negative is drawn up tall.
    let fill = max(-0.5, min(1.4, p.fill))
    let slop = max(-1.1, min(1.3, p.jelly + 0.8 * bounce))
    attach(2, simd_slerp(hips, ribs, 0.3) * turn(V(0.22 * swing.x + 0.10 * bounce, 0.45 * sway.y - near * 0.6 * whirl, 0.55 * sway.z)),
      V(1 + 0.060 * fill + 0.085 * slop, 1 + 0.035 * fill - 0.075 * slop, 1 + 0.085 * fill + 0.070 * slop))
    attach(3, ribs, V(1 + 0.020 * fill + 0.022 * slop, 1, 1 + 0.024 * fill + 0.015 * slop))
    // The head is late, and tips against the way the body has just gone.
    let head = skull * turn(V(-0.07 * surge + 0.03 * bounce, 0, 0.12 * sway.z))
    attach(4, head)
    let gape = max(0, min(1.15, p.gape))
    let puff = max(0, min(1.3, p.puff))
    attach(5, head * turn(V(0.62 * gape, 0, 0)), V(1 - 0.03 * gape, 1, 1))
    attach(6, head * turn(V(0.20 * gape, 0, 0)), V(1, 1 + 0.10 * gape, 1), head.act(V(0, -0.020 * gape, 0)))

    // The crest is one membrane in three lengths. It stands up when the
    // animal is moved by something, and rattles down its length after that.
    let stand = max(-0.8, min(1.3, p.crest))
    for n in 0..<3 {
      let base = [hips, simd_slerp(hips, ribs, 0.5), ribs][n]
      let late = 0.6 + 0.3 * Float(n)
      attach(7 + n, base * turn(V(0.14 * bounce * late, -near * 0.5 * whirl, 0.9 * sway.z * late + 0.5 * swing.z)),
        V(1, 1 + 0.03 * stand, 1 + 0.16 * stand))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? left : left + span
      attach(k, head, V(1 + 0.34 * puff, 1 + 0.30 * puff, 1 + 0.16 * puff),
        head.act(V(s * 0.030 * puff - s * 0.010 * gape, -0.030 * gape - 0.010 * puff, 0.015 * puff)))
      for l in 0..<8 {
        let e = (s > 0 ? sheet : sheet + 8) + l
        let shown = p.look[i].rawValue == l
        // The open pair is in place already. Every other pair is behind it.
        let away = l == 0 ? (shown ? Float(0) : -1) : (shown ? Float(1) : 0)
        attach(e, head, V(1, 1, 1), head.act(V(s * wait * away, 0, wait * away)))
      }
    }

    // Tail: as thick as a leg and in no hurry. Each length follows the one
    // before it, and the ground is always there to rest on.
    let level = simd_slerp(turn(V(p.hips.x * 0.3 + 0.06 * p.sit, p.hips.y * near, 0)), hips, 0.3 * (1 - p.prone))
    let wag = (late.stance.tail - p.tail) * angles
    var brush = level
    let drape: [Float] = [0.55, -0.22, -0.85, -1.10, -1.15]
    for n in 0..<5 {
      let whip = 0.5 + 0.22 * Float(n)
      let lift = p.tail.x * (n < 2 ? 0.55 : 0.14) + 0.16 * bounce - 0.03 * rush + 0.05 * surge
      let yaw = near * (0.20 * p.tail.y + 0.30 * p.tail.z * (n > 1 ? 1 : 0.4) - 0.55 * whirl)
        + 0.16 * sway.y + 0.25 * wag.y * whip + 0.05 * sway.z
      brush = brush * turn(V(lift + 0.10 * wag.x * whip, yaw, 0))
      attach(tails + n, simd_slerp(brush, turn(V(drape[n], 0.10 * near * Float(n), 0)), p.prone))
    }

    // Arms, in the chest frame. The digits trail the wrist by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + 1
      let side = V(s, 1, 1)
      let before = late.stance.arm[i]
      var a = p.arm[i]
      a.pull(before, 0.30)
      let upper = normalize(a.upper * side), fore = normalize(a.fore * side)
      let twist = grip(fore, a.palm * side)
      let plain = Q(from: forward, to: upper)
      // Carry some of the forearm's roll into the upper arm.
      let bend = Q(from: upper, to: fore) * plain
      var roll = bend.inverse * twist
      if roll.real < 0 { roll = Q(vector: -roll.vector) }
      let share = simd_slerp(Q(angle: 0, axis: up), roll, 0.30)
      attach(k, ribs * plain * share)
      attach(k + 1, ribs * simd_slerp(bend * share, twist, 0.55))
      let lag = max(-0.6, min(0.6, dot(normalize(before.fore * side) - fore, normalize(a.palm * side)) * 0.9 - 0.4 * bounce))
      let hand = ribs * twist * Q(angle: a.wrist + lag, axis: right)
      attach(k + 2, hand)
      attach(k + 3, hand * Q(angle: 0.8 * a.digits + 0.5 * lag, axis: right))
    }

    // Seat on the floor, or the whole front of it. Whatever part of the
    // front is lowest carries the weight.
    let facing = now.yaw + near * p.spin
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    center.y += (-0.092 - center.y) * p.sit
    if p.prone > 0 {
      var low: Float = 0
      for (k, spot) in front { low = min(low, point(m[k], spot).y) }
      center.y = max(center.y * (1 - p.prone), -low - 0.008)
      center.z += 0.20 * p.prone
    }
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = (s > 0 ? left : left + span) + 5
      let base = j[k + 2].pivot
      // Every print has its own heading. The body turns over the top of it.
      let heading = near * p.pivot[i]
      let excursion = (p.foot[i] - p.track) * V(near, 0, 1)
      let print = V(base.x, 0, base.z + (i == 0 ? 0.030 : -0.030))
      var ankle = Q(angle: -facing, axis: up).act(Q(angle: heading, axis: up).act(print) + excursion)
      let height = max(0, p.foot[i].y)
      let heel = p.heel[i] * (1 - smooth(height, 0, 0.12))
      ankle.y = base.y + height + 0.28 * sin(heel)
      ankle.z += 0.28 * (1 - cos(heel))
      let hang = min(0.40, 1.6 * height)
      var stand = turn(V(heel + hang, heading - facing + 0.07 * s, 0))
      if p.sit > 0 {
        // Legs out in front, soles to the opponent.
        ankle += V(s * 0.055, 0.142, 0.30) * p.sit + up * 0.03 * arc(p.sit)
        stand = simd_slerp(stand, turn(V(-0.95, 0.24 * s, 0)), p.sit)
      }
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(base - j[k + 1].pivot)
      let total = thigh + shin - 0.0015
      var hip = point(m[0], j[k].pivot)
      if p.prone > 0 {
        // They have gone out from under it, toes trailing.
        let trail = smooth(p.prone, 0.10, 0.85)
        var loose = center + hip + V(s * 0.07, -0.16, -0.21)
        loose.y = max(loose.y, 0.422)
        ankle += (loose - ankle) * trail
        ankle.y += 0.05 * arc(trail)
        stand = simd_slerp(stand, turn(V(1.02, 0.42 * s, 0)), trail)
      }
      // The top of each leg is out of sight and loose in all that body, so
      // it may follow the foot instead of dragging it.
      var gap = (ankle - center - hip) * V(1, 0, 1)
      let give = min(0.26, 0.85 * length(gap)) * (1 - 0.8 * p.prone)
      if length(gap) > 0.001 { hip += gap * give / length(gap) }
      var target = ankle - center
      gap = (target - hip) * V(1, 0, 1)
      let run = min(0.92 * total, length(gap))
      if length(gap) > run { target -= gap * (1 - run / length(gap)) }
      let rise = sqrt(max(0, total * total - run * run))
      hip.y = max(target.y - rise, min(target.y + rise, hip.y))
      let line = target - hip
      let d = max(0.03, min(total, length(line)))
      let end = hip + line / max(0.0001, length(line)) * d
      let knee = hinge(hip, end, thigh, shin, V(s * 0.35, 0.9 * p.sit, 1))
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(stand, base, target)
      attach(k + 3, stand * turn(V(-0.9 * p.heel[i] * (1 - p.sit) + 0.5 * p.toes[i], 0, 0)))
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
