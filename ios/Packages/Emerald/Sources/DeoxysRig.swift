import simd

// Deoxys 386 (BPEE 410), Speed Forme, as built by skin386: a body on two
// points and two long arms without a bone in them. It has no wasted motion.
// It is perfectly still, and then it is already done. Acting happens in the
// battle lane: +Z toward the opponent, "lead" is the limb on the camera side.
enum DeoxysRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let still = Q(angle: 0, axis: V(0, 1, 0))
  private static let links = 12
  private static let reach: Float = 1.62   // rest length of an arm
  private static let toe = V(0.4505, 0, 0.0535)
  // Where a blow lands on the opponent, on the near face of its body.
  private static let mark = V(0.04, 0.86, 2.06)

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y, axis: y) * Q(angle: a.x, axis: x) * Q(angle: a.z, axis: z)
  }

  private static func beat(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  private static func clip(_ w: Float) -> Float { min(1, max(0, w)) }

  // Four headings from the socket to the tip: outward, up, forward. The arm
  // is the path walked along them, so it keeps its length in every blend.
  private struct Arm {
    var a, b, c, d: V

    init(_ a: V, _ b: V, _ c: V, _ d: V) {
      self.a = a
      self.b = b
      self.c = c
      self.d = d
    }

    mutating func aim(_ w: Float, _ g: Arm) {
      let w = clip(w)
      a += w * (g.a - a)
      b += w * (g.b - b)
      c += w * (g.c - c)
      d += w * (g.d - d)
    }

    func heading(_ u: Float) -> V {
      let s = min(2.999, u * 3), k = Int(s), f = s - Float(k), g = f * f * (3 - 2 * f)
      let p = [a, b, c, d]
      let v = p[k] + (0.5 * f + 0.5 * g) * (p[k + 1] - p[k])
      return v / max(0.05, length(v))
    }

    static let ready = Arm(V(0.92, -0.42, 0.02), V(0.42, -0.92, -0.04), V(0.10, -0.96, 0.22), V(0.22, -0.18, 0.96))
    static let stream = Arm(V(0.42, 0.10, -0.90), V(0.10, 0.02, -1), V(0.04, -0.03, -1), V(0.06, 0.10, -1))
    static let cocked = Arm(V(0.72, 0.62, -0.32), V(0.12, 0.66, -0.74), V(-0.18, -0.10, -0.98), V(-0.10, -0.92, -0.10))
    static let thrown = Arm(V(0.34, 0.10, 0.94), V(0.04, -0.06, 1), V(-0.06, -0.20, 0.98), V(-0.30, -0.42, 0.84))
    static let wide = Arm(V(1, 0.10, 0.05), V(0.93, 0.34, 0.04), V(0.62, 0.78, 0.08), V(-0.22, 0.94, 0.26))
    static let brace = Arm(V(0.72, -0.34, -0.60), V(0.36, -0.62, -0.70), V(0.10, -0.90, -0.42), V(0.10, -0.62, -0.78))
    static let halo = Arm(V(0.92, 0.40, 0.10), V(0.40, 0.92, 0.04), V(-0.48, 0.88, 0), V(-0.96, 0.10, 0.10))
    static let cradle = Arm(V(0.86, -0.38, 0.34), V(0.10, -0.62, 0.78), V(-0.80, 0.22, 0.54), V(-0.46, 0.84, -0.24))
    static let cocoon = Arm(V(0.80, -0.44, 0.40), V(-0.44, -0.30, 0.84), V(-0.94, -0.16, -0.30), V(0.10, -0.28, -0.95))
    static let spear = Arm(V(0.62, 0.62, 0.40), V(0.06, -0.30, 0.95), V(0, -0.98, 0.22), V(0, -1, 0.02))
    static let guarded = Arm(V(0.78, 0.10, 0.62), V(-0.42, 0.52, 0.74), V(-0.94, 0.34, 0.05), V(-0.30, 0.94, 0.10))
    static let flung = Arm(V(0.72, 0.18, 0.66), V(0.42, 0.10, 0.90), V(0.16, 0.34, 0.92), V(0, 0.80, 0.58))
    static let limp = Arm(V(0.78, -0.62, 0.02), V(0.20, -0.98, 0), V(0.10, -0.99, 0.02), V(0.30, -0.90, 0.30))
  }

  private struct Motion {
    var travel = V(0, -0.045, 0)
    var hip = V(0.05, 0, 0)          // pelvis against the horizon
    var spine = V(-0.10, 0, 0)
    var chest = V(0.02, 0, 0)
    var face = V(0.03, 0, 0)         // against the horizon
    var spin = V.zero                // whole-body turns about the pelvis
    var lead = Arm.ready, far = Arm.ready
    var ripple = SIMD2<Float>(0.10, 0.10)
    var phase = SIMD2<Float>(0, 1.9)
    var grab = SIMD2<Float>(0, 0)    // pull each tip onto a place in the lane
    var spot = [V.zero, V.zero]
    var step = [V(-0.05, 0, 0.13), V(-0.03, 0, -0.13)]
    var fly: Float = 0               // legs leave the ground and trail
    var trail = [V(-0.24, -0.92, -0.30), V(-0.26, -0.98, -0.18)]
    var flare: Float = 0             // hip blades, open like an air brake
    var crest = V.zero
    var fallen: Float = 0

    init(_ tick: Int, _ quiet: Float) { idle(tick, quiet) }

    // Long stillness. Only the arms are never quite asleep: a slow ripple
    // runs out of each at its own pace. Everything else is a sudden, exact
    // correction, held until the next one.
    private mutating func idle(_ tick: Int, _ quiet: Float) {
      let f = Float(tick % 1260)
      phase = SIMD2(Float(tick % 251) / 251 * 2 * .pi, Float(tick % 293) / 293 * 2 * .pi + 1.9)
      ripple = SIMD2(repeating: 0.10 + 0.07 * quiet)
      let lung = f.truncatingRemainder(dividingBy: 180)
      let breath = (smooth(lung, 0, 58) - smooth(lung, 74, 176)) * quiet
      travel.y -= 0.012 * breath
      chest.x -= 0.030 * breath
      flare += 0.05 * breath

      // Glances land in four ticks, the way a bird looks.
      func tickTo(_ keys: [(Float, V)]) -> V {
        var v = keys[keys.count - 1].1
        for (at, goal) in keys { v += smooth(f, at, at + 4) * (goal - v) }
        return v
      }
      let gaze = tickTo([(96, V(0.02, 0.34, 0)), (171, V(0.05, 0.30, 0.20)), (238, V(0, 0, 0)),
                         (452, V(-0.06, -0.26, 0)), (517, V(0.06, 0.04, -0.16)), (640, V(0, 0, 0)),
                         (905, V(0.10, 0.44, 0.06)), (962, V(0, 0, 0))]) * quiet
      face += gaze
      chest.y += 0.22 * gaze.y
      crest -= 0.16 * (gaze - tickToLate(f, gaze, quiet))

      // It studies one of its own tips, turns it over, and lets it drop.
      let study = beat(f, 300, 322, 414, 436) * quiet
      lead.aim(0.92 * study, Arm(V(0.80, -0.50, 0.34), V(0.34, 0.10, 0.94), V(-0.10, 0.96, 0.22), V(-0.62, 0.40, -0.66)))
      face += V(0.10, 0.20, 0.10) * beat(f, 312, 317, 398, 403) * quiet
      ripple.x += 0.12 * beat(f, 336, 350, 392, 412) * quiet

      // Weight from one point to the other, with the free toe drawn in.
      let shift = beat(f, 690, 716, 858, 884) * quiet
      travel += V(0.075, -0.012, 0.01) * shift
      hip.z -= 0.075 * shift
      spine.z += 0.10 * shift
      let draw = beat(f, 704, 722, 846, 864) * quiet
      step[1] += V(-0.13, 0.055 * (arc(f, 704, 722) + arc(f, 846, 864)) * quiet, 0.10 * draw - 0.02)
        * V(draw, 1, 1) + V(0, 0, 0.02)

      // Both arms wind up tight and spring loose again.
      let wind = beat(f, 1042, 1080, 1096, 1103) * quiet
      let loose = beat(f, 1097, 1105, 1112, 1160) * quiet
      lead.aim(wind, .cradle)
      far.aim(wind, .cradle)
      travel.y -= 0.05 * wind
      hip.x += 0.10 * wind
      face.x += 0.12 * wind
      lead.aim(0.6 * loose, .wide)
      far.aim(0.6 * loose, .wide)
      travel.y += 0.022 * loose
      face.x -= 0.10 * loose
      flare += 0.35 * loose
      ripple += SIMD2(repeating: 0.16 * beat(f, 1100, 1114, 1122, 1190) * quiet)
    }

    // The crest arrives a moment after the skull does.
    private func tickToLate(_ f: Float, _ now: V, _ quiet: Float) -> V {
      let hits: [(Float, V)] = [(96, V(0.02, 0.34, 0)), (171, V(0.03, -0.04, 0.2)), (238, V(-0.05, -0.30, -0.2)),
                                (452, V(-0.06, -0.26, 0)), (517, V(0.12, 0.30, -0.16)), (640, V(-0.06, -0.04, 0.16)),
                                (905, V(0.10, 0.44, 0.06)), (962, V(-0.10, -0.44, -0.06))]
      var lag = V.zero
      for (at, d) in hits { lag += d * (smooth(f, at, at + 4) - smooth(f, at + 3, at + 16)) * quiet }
      return now - lag
    }

    mutating func arms(_ w: Float, _ pose: Arm) {
      lead.aim(w, pose)
      far.aim(w, pose)
    }

    mutating func pin(_ k: Int, _ w: Float, at p: V) {
      let w = clip(w)
      guard w > 0 else { return }
      grab[k] += w * (1 - grab[k])
      spot[k] += w / grab[k] * (p - spot[k])
    }

    // A foot is lifted, carried and set down again. It never slides.
    mutating func stride(_ k: Int, _ w: Float, _ by: V, _ height: Float = 0.10) {
      let w = clip(w)
      step[k] += by * w + V(0, height * 4 * w * (1 - w), 0)
    }

    mutating func pitch(_ w: Float, hip h: Float, spine s: Float, chest c: Float, look: Float) {
      let w = clip(w)
      hip.x += w * (h - hip.x)
      spine.x += w * (s - spine.x)
      chest.x += w * (c - chest.x)
      face.x += w * (look - face.x)
    }

    // One dart from the crest to the toes.
    mutating func dart(_ w: Float, _ nose: Float) {
      let w = clip(w)
      pitch(w, hip: nose, spine: 0.04, chest: -0.02, look: nose - 0.42)
      arms(w, .stream)
      fly = max(fly, w)
      trail[0] += w * (V(-0.36, -1.06, -0.12) - trail[0])
      trail[1] += w * (V(-0.38, -1.09, -0.02) - trail[1])
      flare -= 0.30 * w
      ripple += w * (SIMD2(0.12, 0.12) - ripple)
    }

    // Display contact follows the HP write by a move-specific interval.
    static func delay(_ b: BattleBeat) -> Float {
      switch b.move {
      case .headbutt, .rockSlide, .armThrust, .spark, .furyCutter: return 6
      case .facade, .focusPunch, .lowKick, .dig, .poisonSting, .pursuit: return 7
      case .rockSmash, .bide: return 8
      case .fireBlast, .strength: return 5
      case .bite, .peck, .earthquake, .thunderShock: return 4
      case .magnitude: return 11
      case .leafBlade, .karateChop:
        let leaf = b.move == .leafBlade
        let hold = 1 - smooth(b.age, leaf ? 221 : 220, 263)
        let ready = smooth(b.performanceAge, leaf ? 103 : 96, leaf ? 170 : 165)
        return (leaf ? 3 : 4) + (3 * (1 - ready * hold * hold)).rounded()
      case .wingAttack, .aerialAce:
        let ace = b.move == .aerialAce
        let ready = smooth(b.performanceAge, 20, ace ? 68 : 88) * (1 - smooth(b.age, 216, 263))
        return 5 + ((ace ? 5 : 4) * (1 - ready)).rounded()
      case .mudSlap: return 3
      case .waterGun: return 2
      case .ember: return 10
      case .doubleKick: return b.knockout ? 7 : 19
      case .vitalThrow: return 22
      case .dragonBreath, .fly:
        let ready = smooth(b.age, 27, 69) * (1 - smooth(b.age, 215, 262))
        return (b.move == .fly ? 8 : 4) + (5 * (1 - ready)).rounded()
      case .scratch, .cut:
        let cut = b.move == .cut
        let ready = smooth(b.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
        return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready * (1 - smooth(b.age, 217, 262)))
      default: return 0
      }
    }

    // Shared clock of every blow: a wind-up, a snap that ends exactly on the
    // display contact, a held shock, and the way home.
    struct Clock {
      let a, t, snap, near, wait, shock: Float
      let miss: Bool

      init(_ b: BattleBeat, _ weight: Float) {
        a = b.performanceAge
        miss = b.missed
        let delay = Motion.delay(b)
        t = miss ? b.age - 92 : (b.impact - delay) * max(1, 28 / (37 - delay))
        let c = b.contact ?? 0
        if b.move == .doubleKick && !miss && !b.knockout {
          // Two kicks off one approach: out, folded, and out again.
          snap = c < 12.5 ? smooth(c, 0, 7) - 0.60 * smooth(c, 8, 12.5) : 0.40 + 0.60 * smooth(c, 13, 19)
          near = smooth(c, 0, 7)
        } else {
          snap = miss ? smooth(b.age, 80, 92) : smooth(c, 0, max(4, delay))
          near = snap
        }
        wait = weight * (1 - near)
        shock = miss ? 0 : beat(t, 0, 1, 3, 9)
      }
    }

    enum Blow { case lash, twin, ram, heel }

    mutating func strike(_ b: BattleBeat, _ weight: Float, _ blow: Blow) {
      let c = Clock(b, weight), a = c.a, t = c.t, snap = c.snap
      let sight = beat(a, 2, 8, 26, 44) * c.wait
      let coil = smooth(a, 28, 62) * c.wait
      let home = smooth(t, blow == .ram || blow == .heel ? 5 : 11, 28) * (c.miss ? 1 : 1)
      let on = c.near * (1 - home)
      // It looks first, then sinks. While it waits, only the tips tremble.
      face += V(0.06, 0, 0.16) * sight
      flare += 0.25 * sight + 0.30 * coil - 0.4 * on
      ripple += (SIMD2(repeating: 0.05) - ripple) * max(coil, on)
      let target = mark + (c.miss ? V(-0.52, 0.10, 0.16) : V.zero)

      switch blow {
      case .lash:
        // The whole arm goes back over the shoulder, and the body uncoils
        // under it. Everything is in the wrist it does not have.
        travel += V(0.03, -0.12, -0.13) * coil
        hip.y += 0.42 * coil
        spine.y += 0.30 * coil
        pitch(coil, hip: -0.06, spine: -0.14, chest: -0.04, look: 0.12)
        lead.aim(coil, .cocked)
        far.aim(coil, Arm(V(0.70, -0.20, 0.68), V(0.10, -0.30, 0.95), V(-0.34, 0.30, 0.88), V(-0.50, 0.84, 0.20)))
        stride(0, beat(t, -4, 0, 13, 25) * snap, V(-0.10, 0, 0.44))
        stride(1, beat(t, -3, 1, 15, 28) * snap, V(0, 0, 0.10), 0.05)
        travel += V(-0.02, -0.15, 0.42) * on
        hip.y -= 0.34 * on
        spine.y -= 0.34 * on
        chest.y -= 0.18 * on
        pitch(on, hip: 0.20, spine: 0.16, chest: 0.06, look: 0.10)
        // Root first, tip last. The tip rises over the top and comes down.
        lead.aim(smooth(snap, 0, 0.6) * (1 - home), .thrown)
        far.aim(0.9 * on, .stream)
        let whip = smooth(snap, 0.22, 1)
        let over = V(0.26, 0.86, -0.62) * (1 - whip) * (1 - whip)
        let drag = smooth(t, 2, 12)
        let cut = V(-0.34, -0.30, -0.06) * drag
        pin(0, smooth(snap, 0.12, 0.7) * (1 - smooth(t, 4, 12)), at: target + over + cut)
        crest.y += 0.24 * beat(t, -3, 1, 3, 12) * snap
      case .twin:
        // Both arms, wound together, driven straight through the guard.
        travel += V(0, -0.16, -0.17) * coil
        pitch(coil, hip: 0.20, spine: 0.08, chest: 0.02, look: 0.04)
        arms(coil, Arm(V(0.72, 0.16, -0.66), V(-0.18, 0.05, -0.97), V(-0.30, 0.50, 0.40), V(0.02, 0.10, 0.99)))
        stride(0, beat(t, -4, 0, 13, 25) * snap, V(-0.08, 0, 0.46))
        stride(1, beat(t, -3, 1, 15, 28) * snap, V(0, 0, 0.12), 0.05)
        travel += V(0, -0.17, 0.48) * on
        pitch(on, hip: 0.30, spine: 0.12, chest: 0.04, look: 0.06)
        arms(smooth(snap, 0, 0.6) * (1 - home), Arm(V(0.40, -0.02, 0.92), V(-0.06, -0.02, 1), V(-0.12, -0.02, 1), V(0, 0, 1)))
        for k in 0...1 {
          pin(k, smooth(snap, 0.1, 0.75) * (1 - smooth(t, 5, 13)),
               at: target + V(0, k == 0 ? 0.07 : -0.07, -0.5 * (1 - snap)))
        }
        spine.x += 0.10 * c.shock
        face.x += 0.12 * c.shock
      case .ram:
        // Gone. Then there, crown first, with the air still closing behind.
        travel += V(0, -0.20, -0.16) * coil
        pitch(coil, hip: 0.46, spine: 0.16, chest: 0.04, look: 0.08)
        arms(coil, Arm(V(0.72, -0.10, -0.68), V(0.30, 0.10, -0.95), V(0.10, 0.30, -0.95), V(0, 0.70, -0.70)))
        step[1] += V(0, 0, -0.10 * coil)
        let nose: Float = 1.22
        dart(on > 0 ? smooth(snap, 0, 0.35) * (1 - smooth(t, 4, 9)) : 0, nose)
        travel += V(target.x - 0.04, -0.34, 1.16 + (c.miss ? 0.16 : 0)) * on
        travel.z -= 0.07 * c.shock
        neckDown(0.30 * c.shock)
        // Off the hit into one tight back flip, toes down on the mark.
        flip(t, 5, 27, snap)
      case .heel:
        // A cartwheel of one leg: the toe is the blade.
        travel += V(0, -0.15, -0.08) * coil
        hip.y -= 0.40 * coil
        spine.y -= 0.22 * coil
        face.y += 0.50 * coil
        arms(0.9 * coil, .cradle)
        let kick = smooth(snap, 0.05, 0.8) * (1 - smooth(t, 5, 12))
        travel += V(0, -0.02, 1.02) * on
        fly = max(fly, max(kick, arc(t, 5, 27) * snap))
        hip += (V(-0.72, 0.34, 0.20) - hip) * kick
        spine.x += 0.40 * kick
        face.x += 0.10 * kick
        let low = b.move == .lowKick || b.move == .stomp
        strikeToe = kick
        toeSpot = target + V(0, low ? -0.52 : 0, 0.02)
        trail[1] += kick * (V(-0.20, -0.62, -0.42) - trail[1])
        arms(kick, Arm(V(0.92, 0.10, -0.40), V(0.72, 0.30, -0.62), V(0.40, 0.66, -0.62), V(0.10, 0.95, -0.20)))
        flip(t, 7, 27, snap)
      }
      if c.miss {
        // Nothing there. The head is the first to know.
        face.y += 0.46 * beat(b.age, 96, 100, 120, 138)
        crest.y -= 0.3 * beat(b.age, 96, 100, 104, 122)
      }
    }

    var strikeToe: Float = 0, toeSpot = V.zero

    private mutating func neckDown(_ w: Float) {
      face.x += w
      chest.x += 0.4 * w
    }

    private mutating func flip(_ t: Float, _ a: Float, _ b: Float, _ snap: Float) {
      guard snap > 0.99, t > a, t < b else { return }
      let u = smooth(t, a, b), air = arc(t, a, b)
      spin.x -= 2 * .pi * u
      travel.y += 0.46 * air
      let tuck = beat(t, a, a + 6, b - 8, b - 1)
      fly = max(fly, beat(t, a, a + 2, b - 5, b))
      for k in 0...1 { trail[k] += tuck * (V(-0.24, -0.62, 0.36 - 0.10 * Float(k)) - trail[k]) }
      arms(0.9 * tuck, Arm(V(0.70, -0.30, -0.64), V(0.24, -0.66, -0.70), V(0.05, -0.92, -0.36), V(0, -0.96, 0.26)))
      pitch(0.8 * tuck, hip: 0.30, spine: 0.34, chest: 0.20, look: 0.62)
      let land = beat(t, b - 5, b, b + 1, b + 9)
      travel.y -= 0.08 * land
    }

    // The stage would carry it up. It climbs on its own spin and falls as a
    // spike, arms wound into one point.
    mutating func soar(_ b: BattleBeat, _ weight: Float) {
      let c = Clock(b, weight), a = c.a, t = c.t
      let load = beat(a, 0, 12, 15, 21) * c.wait
      let up = smooth(a, 16, 50) * c.wait
      let on = c.snap * (1 - smooth(t, 4, 26))
      travel.y -= 0.20 * load
      pitch(load, hip: 0.36, spine: 0.10, chest: 0, look: -0.30)
      arms(load, .cradle)
      travel += V(0, 1.75, 0.10) * up
      spin.y += 4 * .pi * smooth(a, 16, 58) * (c.wait > 0 && a < 58 ? 1 : 0)
      arms(up, .wide)
      fly = max(fly, up)
      face.x += 0.42 * up
      flare += 0.6 * up
      dart(smooth(c.snap, 0, 0.3) * (1 - smooth(t, 3, 8)), 1.72)
      travel += V(0, -0.02, 1.06) * on
      travel.y += 1.2 * (c.snap > 0 ? 1 - c.snap : 0)
      flip(t, 5, 27, c.snap)
    }

    // Into the ground like a drill bit, and out under the target.
    mutating func plunge(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge, h = b.impact
      let wind = weight * (1 - smooth(h, 0, 3))
      let load = beat(a, 2, 14, 18, 26) * wind
      let dive = smooth(a, 20, 34) * wind
      let clear = beat(h, 0, 5, 12, 26)
      travel.y += 0.28 * load
      arms(load, .halo)
      dart(dive, 2.7)
      fly = max(fly, max(load, dive))
      travel.y += 0.30 * dive
      spin.y += 6 * .pi * smooth(a, 20, 64) * dive * (a < 64 ? 1 : 0)
      dart(clear, 0.10)
      arms(clear, .halo)
      travel += V(0, 0.42 * arc(h, 0, 26), 0.46 * clear)
      free = max(dive, h >= 0 ? 1 - smooth(h, 3, 9) : 0)
    }
    var free: Float = 0

    // Both arms are driven into the turf on the beats of MoveQuake and
    // MoveAvalanche. The body hangs over them and takes the shock.
    mutating func slam(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let slide = b.move == .rockSlide, quake = b.move == .earthquake
      let first: Float = slide ? 46 : quake ? 54 : 84
      let at: Float = slide ? 6 : quake ? 4 : 11
      let hit = smooth(h, at - 4, at)
      let wait = weight * (1 - hit)
      let rise = beat(a, 6, first - 16, first - 8, first) * wait
      let down = beat(a, first - 4, first, first + 10, first + 30) * wait
      let again = smooth(a, first + 26, first + 60) * wait
      let blow = hit * (1 - smooth(h, at + 8, at + 26))
      let up = max(rise, 0.7 * again), drive = max(down, blow)
      let ring = beat(h, at, at + 2, at + 4, at + 18) + 0.7 * beat(a, first, first + 2, first + 4, first + 20) * wait
      travel += V(0, 0.52, -0.04) * up
      fly = max(fly, up)
      pitch(up, hip: -0.10, spine: -0.16, chest: -0.12, look: 0.20)
      arms(up, .halo)
      travel += V(0, -0.24, 0.10) * drive
      pitch(drive, hip: 0.36, spine: 0.22, chest: 0.14, look: 0.10)
      arms(drive, .spear)
      for k in 0...1 {
        let s: Float = k == 0 ? 1 : -1
        pin(k, drive, at: V(s * 0.34, 0.03, 0.80))
      }
      let shudder = ring * sin((h >= 0 ? h - at : a - first) * 1.4)
      travel.y += 0.018 * shudder
      face.x += 0.10 * ring
      crest.x -= 0.28 * ring
      flare += 0.5 * ring
      ripple += SIMD2(repeating: 0.10 * ring)
    }

    enum Voice { case beam, mind, whirl, stare }

    mutating func cast(_ b: BattleBeat, _ weight: Float, _ voice: Voice) {
      let a = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let wind = weight * (1 - smooth(h, 8, 26))
      let first: Float = voice == .stare ? 76 : b.move == .dragonBreath ? 56 : 64
      let fill = beat(a, 5, first - 24, first - 8, first) * wind
      let push = max(smooth(a, first - 5, first + 1) * (1 - (b.status ? smooth(a, 150, 191) : 0)) * wind,
                     beat(h, 0, 4, 9, 24))
      let kick = beat(a, first - 3, first + 1, first + 4, first + 26) * wind + beat(h, 0, 2, 5, 18)
      ripple += (SIMD2(0.06, 0.06) - ripple) * push
      switch voice {
      case .beam:
        // The weapon is the crystal. Arms wind in around it to load it, then
        // go down behind like the legs of a gun.
        travel += V(0, -0.07, -0.08) * fill
        pitch(fill, hip: 0.14, spine: 0.20, chest: 0.12, look: 0.24)
        arms(fill, .cradle)
        pitch(push, hip: -0.12, spine: -0.24, chest: -0.16, look: 0.02)
        travel += V(0, -0.15, 0.03) * push + V(0, 0, -0.09) * kick
        arms(push, .brace)
        for k in 0...1 {
          let s: Float = k == 0 ? 1 : -1
          pin(k, push, at: V(s * 0.66, 0.03, -0.78))
        }
        face.x += 0.08 * sin(a * 0.9) * kick
        crest.x += 0.24 * kick
        flare += 0.7 * push
      case .mind:
        // It lets go of the ground. The arms close a ring over the head,
        // and the thought leaves through the open palms of a creature that
        // has no hands.
        let float = max(fill, push)
        travel += V(0, 0.20 * float + 0.014 * sin(a * 0.07) * float, -0.03 * float)
        fly = max(fly, 0.92 * float)
        trail[0] += float * (V(-0.20, -1.04, 0.04) - trail[0])
        trail[1] += float * (V(-0.22, -0.92, -0.16) - trail[1])
        pitch(fill, hip: 0.04, spine: 0.04, chest: 0.06, look: 0.40)
        arms(fill, .halo)
        pitch(push, hip: -0.08, spine: -0.10, chest: -0.10, look: -0.02)
        arms(push, .flung)
        travel.z += 0.10 * push - 0.09 * kick
        flare += 0.3 * fill + 0.8 * push
        crest.x += 0.20 * kick
        ripple += SIMD2(repeating: 0.06 * push)
      case .whirl:
        // Two turns to load and one to throw. The arms are the sling.
        let turnIn = smooth(a, 18, first - 2)
        let live = (a < first - 2 ? 1 : 0) * (wind > 0 ? Float(1) : 0)
        spin.y -= 4 * .pi * turnIn * turnIn * live
        let out = beat(a, 14, 40, first - 8, first) * wind
        travel += V(0, 0.16, 0) * out
        fly = max(fly, out)
        arms(out, Arm(V(1, 0, -0.10), V(0.94, 0.05, -0.34), V(0.80, 0.10, -0.60), V(0.55, 0.16, -0.82)))
        arms(push, Arm(V(0.80, 0.06, 0.60), V(0.44, 0.10, 0.90), V(0.30, 0.26, 0.92), V(0.40, 0.66, 0.64)))
        pitch(push, hip: 0.10, spine: 0.04, chest: 0, look: 0.04)
        travel += V(0, -0.08, 0.07) * push
        flare += 0.7 * out + 0.4 * push
      case .stare:
        // The body is a post. The head alone comes forward and tips over.
        travel += V(0, -0.05, 0.05) * push
        pitch(push, hip: 0.14, spine: 0.16, chest: 0.12, look: 0.12)
        face.z += 0.38 * smooth(a, first - 4, first) * push
        face.y += 0.12 * push
        arms(push, Arm(V(0.96, -0.20, -0.16), V(0.80, -0.52, 0.10), V(0.46, 0.10, 0.88), V(-0.10, 0.90, 0.42)))
        ripple += SIMD2(repeating: 0.10 * push)
        flare += 0.6 * push
        face.z -= 0.70 * smooth(a, first + 38, first + 42) * push
      }
    }

    mutating func pose(_ b: BattleBeat, _ weight: Float) {
      let a = b.performanceAge
      let end = b.statusDuration
      switch b.move {
      case .protect, .harden, .defenseCurl, .block, .reflect, .lightScreen, .substitute:
        // Arms cross and lock in front, high and low, wound around nothing.
        let shut = beat(a, 30, 42, end - 64, end - 26) * weight
        let set = beat(a, 6, 22, 30, 40) * weight
        let ring = beat(a, 40, 43, 46, 62) * weight
        arms(set, .wide)
        travel += V(0, -0.13, -0.10) * shut + V(0, 0, -0.04) * ring
        pitch(shut, hip: 0.10, spine: 0.16, chest: 0.08, look: 0.16)
        lead.aim(shut, .guarded)
        far.aim(shut, Arm(V(0.80, -0.44, 0.40), V(-0.30, -0.20, 0.94), V(-0.98, 0.10, 0.10), V(-0.30, 0.90, -0.10)))
        flare += 0.9 * shut
        ripple += (SIMD2(0.03, 0.03) - ripple) * shut
      case .recover, .rest, .refresh, .healBell, .yawn:
        // It wraps itself up and hangs there while the cells knit.
        let wrap = beat(a, 8, 44, end - 62, end - 34) * weight
        let burst = beat(a, end - 52, end - 40, end - 32, end - 6) * weight
        let lung = sin(max(0, a - 44) * 0.085) * wrap
        travel += V(0, 0.16 + 0.018 * lung, 0) * wrap
        fly = max(fly, wrap)
        trail[0] += wrap * (V(-0.16, -0.70, 0.36) - trail[0])
        trail[1] += wrap * (V(-0.16, -0.64, 0.26) - trail[1])
        pitch(wrap, hip: 0.20, spine: 0.26 + 0.03 * lung, chest: 0.20, look: 0.66)
        arms(wrap, .cocoon)
        flare -= 0.25 * wrap
        ripple += (SIMD2(0.03, 0.03) - ripple) * wrap
        arms(burst, .wide)
        pitch(burst, hip: -0.06, spine: -0.18, chest: -0.12, look: -0.22)
        flare += 0.9 * burst
      case .calmMind, .meditate, .cosmicPower, .amnesia, .rainDance, .sunnyDay, .hail, .bulkUp, .focusEnergy,
        .dragonDance, .swordsDance, .curse, .mudSport:
        // Up, arms to the sky, one slow turn. It is calling home.
        let load = beat(a, 4, 20, 26, 40) * weight
        let rise = beat(a, 26, 56, end - 70, end - 30) * weight
        let open = beat(a, 62, 72, end - 78, end - 40) * weight
        travel.y -= 0.12 * load
        pitch(load, hip: 0.24, spine: 0.16, chest: 0.10, look: 0.44)
        arms(load, .cradle)
        travel.y += 0.34 * rise
        fly = max(fly, rise)
        trail[0] += rise * (V(-0.27, -1.05, 0.02) - trail[0])
        trail[1] += rise * (V(-0.29, -0.96, -0.14) - trail[1])
        pitch(rise, hip: -0.05, spine: -0.16, chest: -0.12, look: -0.40)
        arms(rise, .halo)
        arms(open, Arm(V(0.72, 0.70, 0), V(0.52, 0.86, 0), V(0.62, 0.78, 0.05), V(0.95, 0.30, 0.10)))
        spin.y += 2 * .pi * smooth(a, 40, end - 34) * (a < end - 34 && weight > 0 ? 1 : 0)
        flare += 0.9 * open
        ripple += SIMD2(repeating: 0.10 * open)
      default:
        // Toxic, Flash, Thunder Wave: a flick off the end of one arm.
        let draw = beat(a, 16, 44, 62, 70) * weight
        let toss = beat(a, 64, 70, 96, 136) * weight
        lead.aim(draw, .cocked)
        hip.y += 0.24 * draw - 0.26 * toss
        spine.y += 0.20 * draw - 0.20 * toss
        travel += V(0, -0.06, -0.06) * draw + V(0, -0.05, 0.10) * toss
        lead.aim(toss, .thrown)
        far.aim(0.8 * toss, .stream)
        face.x += 0.05 * draw
        crest.y += 0.2 * beat(a, 64, 68, 70, 84) * weight
      }
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // It is simply standing somewhere else. Four ticks there, four back,
        // and the arms take longer to believe it.
        let there = beat(b.age, 74, 80, 112, 119)
        let move = arc(b.age, 74, 80) + arc(b.age, 112, 119)
        travel += V(-0.66, -0.04 + 0.05 * move, -0.16) * V(there, 1, there) + V(0, 0.04, 0)
        fly = max(fly, 0.9 * clip(move))
        for k in 0...1 { step[k] += V(k == 0 ? -0.66 : 0.66, 0, -0.16) * there }
        hip.z += 0.34 * arc(b.age, 74, 80) - 0.34 * arc(b.age, 112, 119)
        let lag = beat(b.age, 75, 79, 81, 96), back = beat(b.age, 113, 117, 119, 136)
        lead.aim(0.8 * lag, .wide)
        far.aim(0.8 * lag, Arm(V(0.30, -0.30, 0.10), V(-0.80, -0.20, 0.10), V(-0.98, 0.10, 0.10), V(-0.90, 0.30, 0.10)))
        far.aim(0.8 * back, .wide)
        lead.aim(0.8 * back, Arm(V(0.30, -0.30, 0.10), V(-0.80, -0.20, 0.10), V(-0.98, 0.10, 0.10), V(-0.90, 0.30, 0.10)))
        face += V(0.04, 0.34, 0.14) * beat(b.age, 82, 86, 108, 112)
        flare += 0.5 * (lag + back)
        return
      }
      let h = b.impact
      let delay = Self.delay(b)
      let t = (h - delay) * max(1, 29 / (37 - delay))
      let brace = smooth(b.age, 18, 70) * weight * (1 - smooth(t, 0, 3))
      let strain = min(1, b.pressure) * weight * (1 - smooth(t, 0, 11))
      travel += V(0, -0.06, -0.03) * brace + V(0, -0.02, -0.07) * strain
      pitch(0.7 * brace, hip: 0.10, spine: 0.06, chest: 0.04, look: 0.14)
      lead.aim(0.55 * brace, .guarded)
      far.aim(0.35 * brace, .guarded)
      face += V(0.04, 0.22, 0.10) * strain
      flare += 0.4 * brace
      if b.status { return }

      let live = b.knockout ? 1 : 1 - smooth(h, 28, 37)
      let hit = beat(t, 0, 1.5, 4, 11) * live
      let whip = beat(t, 1, 6, 8, 18) * live
      let catching = beat(t, 8, 13, 17, 30) * live
      let home = b.knockout ? 0 : smooth(t, 17, 30)
      let slide = smooth(t, 0, 9) * (1 - home)
      // It is light. It folds around the blow, leaves the ground, and lands
      // on its points with the arms flung out for balance.
      travel += V(-0.04, 0, -0.40) * slide
      travel.y += 0.17 * arc(t, 1, 12) * live - 0.10 * catching
      fly = max(fly, beat(t, 0, 2, 7, 11) * live * 0.85)
      for k in 0...1 {
        step[k] += V(0, 0, -0.40) * slide
        step[k].y += 0.06 * arc(t, k == 0 ? 17 : 20, k == 0 ? 27 : 30) * live * (b.knockout ? 0 : 1)
      }
      pitch(hit, hip: 0.44, spine: 0.30, chest: 0.22, look: 0.56)
      travel.z -= 0.10 * hit
      arms(hit, .flung)
      pitch(whip, hip: -0.26, spine: -0.22, chest: -0.16, look: -0.36)
      hip.z += 0.10 * whip
      face += V(0, 0.34, 0.24) * whip
      crest.x += 0.4 * hit - 0.36 * whip
      arms(0.8 * whip, Arm(V(0.80, 0.20, 0.50), V(0.66, 0.50, 0.50), V(0.40, 0.90, 0.20), V(0.20, 0.80, -0.50)))
      arms(0.85 * catching, .wide)
      flare += 0.9 * hit + 0.5 * catching
      face.z -= 0.14 * catching
      if b.knockout {
        // Whatever held it upright is switched off. Knees, trunk, and at
        // the last the arms come down like cut cable.
        let buckle = smooth(t, 13, 24)
        let topple = smooth(t, 20, 34)
        let fall = topple * topple
        let bounce = arc(t, 34, 41) * 0.05
        let sway = beat(t, 10, 16, 18, 26)
        fallen = topple
        travel += (V(0.02, -0.50, -0.42) - travel) * buckle * (1 - fall)
        travel += (V(-0.20, 0.285 - 1.2344, -0.40) - travel) * fall
        travel.y += bounce
        pitch(buckle * (1 - fall), hip: 0.22, spine: 0.34, chest: 0.26, look: 0.86)
        hip += (V(0.16, 0.34, 1.42) - hip) * fall
        spine += (V(0.14, 0, 0.10) - spine) * fall
        chest += (V(0.10, 0, 0.06) - chest) * fall
        face += (V(0.30, 0.42, 1.50 + bounce) - face) * fall
        for k in 0...1 { step[k].x += -0.06 * buckle }
        flare *= 1 - fall
        crest *= 1 - fall
        arms(sway, .limp)
        let late = smooth(t, 26, 43)
        lead.aim(max(buckle * (1 - late), 0), Arm(V(0.70, 0.30, 0.50), V(0.50, 0.20, 0.80), V(0.30, -0.50, 0.80), V(0.20, -0.95, 0.20)))
        far.aim(max(buckle * (1 - late), 0), Arm(V(0.50, 0.80, 0.10), V(0.10, 0.98, 0.10), V(-0.20, 0.70, 0.40), V(-0.20, -0.20, 0.90)))
        lead.aim(late, Arm(V(0.40, -0.80, 0.50), V(0.20, -0.20, 0.96), V(0.50, -0.10, 0.86), V(0.94, -0.10, 0.20)))
        far.aim(late, Arm(V(-0.30, 0.10, 0.94), V(-0.50, -0.86, 0.50), V(-0.20, -0.40, 0.90), V(0.70, -0.20, 0.66)))
        ripple += (SIMD2(repeating: 0) - ripple) * buckle
      }
    }

    // It has won. A corkscrew hop, and a pose held a little too long.
    mutating func salute(_ t: Float, _ strength: Float, loop: Bool) {
      let load = beat(t, 0, 7, 9, 13) * strength
      let up = beat(t, 9, 14, 24, 33) * strength
      let show = beat(t, 28, 34, 60, 76) * strength
      travel.y -= 0.16 * load
      pitch(load, hip: 0.30, spine: 0.14, chest: 0.10, look: 0.30)
      arms(load, .cradle)
      travel.y += (loop ? 0.34 : 0.26) * arc(t, 9, 33) * strength
      fly = max(fly, up)
      if strength > 0.01, t < 33 { spin.y += (loop ? 4 : 2) * .pi * smooth(t, 9, 33) }
      arms(up, .halo)
      flare += 0.7 * up
      travel.y -= 0.07 * beat(t, 30, 34, 36, 46) * strength
      hip.z -= 0.10 * show
      spine.z += 0.14 * show
      face += V(-0.12, 0.10, 0.18) * show
      lead.aim(show, Arm(V(0.80, 0.56, 0.10), V(0.30, 0.94, 0.10), V(-0.36, 0.90, 0.20), V(-0.92, 0.10, 0.36)))
      far.aim(show, Arm(V(0.90, -0.42, 0), V(0.88, -0.10, 0.44), V(0.36, 0.40, 0.84), V(-0.40, 0.86, 0.30)))
      ripple += SIMD2(repeating: 0.08 * show)
      flare += 0.5 * show
    }

    // Out of the ball as a falling star. It stands before the dust does.
    mutating func arrive(_ t: Float) {
      let fall = 1 - smooth(t, -12, 0)
      travel += V(0.06, 1.30, -0.30) * fall
      spin.y += 2 * .pi * fall
      fly = max(fly, clip(fall * 4))
      arms(clip(fall * 2.4), Arm(V(0.60, 0.78, 0), V(0.12, 0.99, 0), V(0, 1, 0), V(0.10, 0.99, 0)))
      let land = beat(t, -2, 2, 6, 18)
      travel.y -= 0.24 * land
      pitch(land, hip: 0.30, spine: 0.18, chest: 0.10, look: 0.06)
      arms(land, Arm(V(0.80, 0.56, -0.10), V(0.60, 0.78, -0.10), V(0.70, 0.50, -0.40), V(0.80, -0.10, -0.60)))
      let open = beat(t, 14, 22, 30, 46)
      arms(0.8 * open, .wide)
      face.x -= 0.08 * open
      flare += 0.8 * land + 0.5 * open
      crest.x -= 0.3 * land
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 38, joints[0].name == "Hips", joints[4].name == "Head", joints[8].name == "LArm1",
      joints[31].name == "RArm12", joints[33].name == "RBlade", joints[37].name == "RLeg"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let own = event.ally.species == species
    let side: Float = own ? 1 : -1
    let shot = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer = own ? finish?.cheer ?? 0 : 0
    var stage = Pose(position: .zero, yaw: 0)
    var offset = V.zero
    var weight: Float = 1
    var busy = beat(cheer, 0, 6, 62, 80)
    if let b = shot {
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let limit: Float = b.status ? b.statusDuration - 1 : b.move == .absorb ? 425 : stone ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, limit - 42, limit)
      let end: Float = b.move == .absorb ? 134 : b.knockout ? 89 : 37
      if b.side == side || !b.targetsSelf {
        busy = max(busy, max(smooth(b.age, 0, 15) * weight, smooth(b.impact, 0, 3))
          * (1 - smooth(b.impact, end - 15, end)))
      }
      b.apply(&stage, actor: side)
      let lift = b.knockout && b.side != side ? 1 - smooth(b.impact, 33, 40) : 1
      let across = dot(stage.position, SIMD2(-0.6, -0.8) * side)
      let forward = dot(stage.position, SIMD2(0.8, -0.6) * side)
      offset = V(across, stage.lift * lift, forward) / max(stage.scale, 0.1)
    }

    var m = Motion(event.tick, 1 - busy)
    var size: Float = 1
    if let b = shot {
      if b.side == side {
        switch b.move {
        case .fly, .skyAttack, .bodySlam: m.soar(b, weight)
        case .dig, .dive:
          if b.missed { m.strike(b, weight, .ram) } else {
            m.plunge(b, weight)
            offset = V(offset.x, 0, offset.z)
          }
        case .earthquake, .magnitude, .rockSlide: m.slam(b, weight)
        case .lowKick, .doubleKick, .stomp, .skyUppercut: m.strike(b, weight, .heel)
        case .brickBreak, .focusPunch, .strength, .vitalThrow, .armThrust, .rockSmash, .counter, .steelWing:
          m.strike(b, weight, .twin)
        case .scratch, .cut, .dragonClaw, .furyCutter, .karateChop, .falseSwipe, .knockOff, .fakeOut, .pound,
          .pursuit, .outrage, .wingAttack, .leafBlade, .airCutter, .poisonSting:
          m.strike(b, weight, .lash)
        case .roar, .growl, .howl, .screech, .supersonic, .leer, .taunt, .attract, .confuseRay, .hypnosis:
          m.cast(b, weight, .stare)
        case .gust, .twister, .sandstorm, .swift, .magicalLeaf: m.cast(b, weight, .whirl)
        case .psychic, .confusion, .futureSight, .weatherBall, .waterPulse, .megaDrain, .gigaDrain, .absorb,
          .painSplit, .skillSwap, .shadowPunch, .rockTomb, .rockThrow, .thunder, .shockWave, .frenzyPlant,
          .surf, .muddyWater, .sheerCold, .blizzard:
          m.cast(b, weight, .mind)
        default:
          if b.status { m.pose(b, weight) }
          else if b.ranged { m.cast(b, weight, .beam) }
          else { m.strike(b, weight, .ram) }
        }
        if b.move == .rollout || b.move == .rapidSpin {
          size = 1 / max(stage.scale, 0.3)
          offset /= size
        }
        if b.knockout && !b.missed {
          let start: Float = b.move == .absorb ? 67 : 33
          m.salute(b.impact - start, 1 - smooth(cheer, 0, 7), loop: false)
        }
      } else {
        m.defend(b, weight)
      }
    } else if event.inBattle {
      if own && event.sending && event.throwTime >= 52 { m.arrive(event.throwTime - 79) }
      if !own, let t = event.foeThrow, t >= 32 { m.arrive(Float(t - 57)) }
      if !own && finish?.won == false { m.arms(0.7, .wide) }
    }
    if cheer > 0 { m.salute(cheer, 1, loop: true) }

    var out = solve(joints, m, -side)
    // Field tilts, turns and moves the unskinned root after this. Undo it.
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    var frame = M(undo)
    frame.columns.3 = SIMD4(undo.act(-offset), 1)
    frame = M(diagonal: SIMD4(size, size, size, 1)) * frame
    for i in out.indices { out[i] = frame * out[i] }
    return out
  }

  private static func place(_ pivot: V, _ r: Q, at target: V) -> M {
    var m = M(r)
    m.columns.3 = SIMD4(target - r.act(pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // The shortest turn from one heading to another, safe when they oppose.
  private static func swing(_ a: V, _ b: V) -> Q {
    let c = dot(a, b)
    if c < -0.9995 {
      let side = abs(a.y) < 0.8 ? cross(a, y) : cross(a, x)
      return Q(angle: .pi, axis: normalize(side))
    }
    let v = cross(a, b)
    return simd_normalize(Q(ix: v.x, iy: v.y, iz: v.z, r: 1 + c))
  }

  private static func solve(_ j: [RescueJoint], _ p: Motion, _ near: Float) -> [M] {
    let mirror = V(1, near, near), across = V(near, 1, 1)
    var out = Array(repeating: matrix_identity_float4x4, count: j.count)
    var q = Array(repeating: still, count: j.count)
    func put(_ i: Int, _ r: Q) {
      q[i] = r
      out[i] = place(j[i].pivot, r, at: point(out[j[i].parent], j[i].pivot))
    }
    let whole = Q(angle: p.spin.y * near, axis: y) * Q(angle: p.spin.x, axis: x)
    let base = j[0].pivot + p.travel * across
    q[0] = whole * turn(p.hip * mirror)
    out[0] = place(j[0].pivot, q[0], at: base)
    put(1, q[0] * turn(p.spine * mirror))
    put(2, q[1] * turn(p.chest * mirror))
    let skull = whole * turn(p.face * mirror)
    put(3, simd_slerp(q[2], skull, 0.45))
    put(4, skull)
    put(5, skull * turn(p.crest * mirror))
    put(6, q[2])
    put(7, q[2])
    for i in [32, 33] {
      let s: Float = i == 32 ? 1 : -1
      put(i, q[0] * Q(angle: s * 0.30 * p.flare, axis: y) * Q(angle: s * 0.16 * p.flare, axis: z))
    }

    // Legs. Two bones to a toe that is a place in the lane, or, off the
    // ground, a place that hangs from the pelvis.
    for (k, i) in [(near > 0 ? 0 : 1, 34), (near > 0 ? 1 : 0, 36)] {
      let s: Float = i == 34 ? 1 : -1
      let hip = point(out[0], j[i].pivot)
      let plant = V(s * toe.x, 0, toe.z) + p.step[k] * V(s, 1, 1)
      let hang = hip + q[0].act(p.trail[k] * V(-s, 1, 1))
      var goal = plant + clip(p.fly) * (hang - plant)
      if k == 0 && p.strikeToe > 0 { goal += p.strikeToe * (p.toeSpot * across - goal) }
      if p.fallen > 0 {
        // Down, the legs lie where the hips have dropped them.
        var line = q[0].act(V(0, -1, 0))
        line.y = 0
        let along = line / max(0.2, length(line))
        let rest = V(hip.x, 0.045, hip.z) + along * (hip.y > base.y ? 0.92 : 1.06)
          + V(0, 0, hip.y > base.y ? 0.34 : -0.10)
        goal += p.fallen * p.fallen * (rest - goal)
      }
      goal.y = max(goal.y, p.free > 0 ? goal.y : 0)
      let foot = V(s * toe.x, 0, toe.z)
      let thigh = j[i + 1].pivot - j[i].pivot, shin = foot - j[i + 1].pivot
      let a = length(thigh), b = length(shin)
      var way = goal - hip
      let d = min(max(length(way), 0.25), (a + b) * 0.999)
      way /= max(0.001, length(way))
      // Knees point outward and a little ahead, as they are built.
      var pole = q[0].act(V(s * 0.62, 0.10, 0.78))
      pole += p.fallen * (V(0, hip.y > base.y ? 0.45 : 0.12, 1) - pole)
      pole -= way * dot(pole, way)
      pole = normalize(pole)
      let along = (a * a - b * b + d * d) / (2 * d)
      let knee = hip + way * along + pole * max(0, a * a - along * along).squareRoot()
      // Carry the bend plane too, so that the shin keeps its spines in line.
      func frame(_ v: V, _ bend: V) -> simd_float3x3 {
        let f = normalize(v), side = normalize(cross(f, bend))
        return simd_float3x3(columns: (f, cross(side, f), side))
      }
      let line = normalize(foot - j[i].pivot)
      var bend = V(s * 0.62, 0.10, 0.78)
      bend = normalize(bend - line * dot(bend, line))
      let up = Q(frame(knee - hip, pole) * frame(thigh, bend).transpose)
      let low = Q(frame(hip + way * d - knee, pole) * frame(shin, bend).transpose)
      q[i] = up
      out[i] = place(j[i].pivot, up, at: hip)
      q[i + 1] = low
      out[i + 1] = place(j[i + 1].pivot, low, at: knee)
    }

    // Arms. They mostly follow the chest, but they have a mind of their own.
    let carry = simd_slerp(whole, q[2], 0.62)
    let steps = 44
    for first in [8, 20] {
      let s: Float = first == 8 ? 1 : -1
      let k = s == near ? 0 : 1
      let arm = k == 0 ? p.lead : p.far
      let socket = point(out[first == 8 ? 6 : 7], j[first].pivot)
      var path = [socket]
      path.reserveCapacity(steps + 1)
      let stride = reach / Float(steps)
      // It always leaves the socket along the socket, so the joint stays shut.
      let mouth = normalize(j[first + 1].pivot - j[first].pivot)
      var ahead = carry.inverse.act(q[2].act(mouth))
      for n in 0..<steps {
        let u = (Float(n) + 0.5) / Float(steps)
        var d = arm.heading(u)
        // A travelling ripple that grows toward the tip, never at the root.
        let wave = p.ripple[k] * u * (1.6 - 0.4 * u)
        d += V(0.8 * sin(p.phase[k] - 6.2 * u), 0.25 * sin(p.phase[k] - 5.1 * u + 0.8),
               0.9 * cos(p.phase[k] * 1 - 5.6 * u + 0.4)) * wave
        d = normalize(d) * V(s, 1, 1)
        // It bends round, never sharp, however two shapes are blended.
        if n < 2 {
          d = ahead
        } else {
          let turn = swing(ahead, d), limit: Float = 0.21
          if turn.angle > limit { d = Q(angle: limit, axis: turn.axis).act(ahead) }
        }
        ahead = d
        path.append(path[n] + carry.act(d) * stride)
      }
      if p.grab[k] > 0 {
        let miss = p.grab[k] * (p.spot[k] * across - path[steps])
        for n in 1...steps {
          let u = Float(n) / Float(steps)
          path[n] += miss * (u * u * (2.2 - 1.2 * u))
        }
      }
      // Lie on the turf, never in it.
      if p.free == 0 {
        for n in 1...steps {
          let low: Float = 0.042 - 0.008 * Float(n) / Float(steps), h = path[n].y - low
          path[n].y = low + 0.5 * (h + (h * h + 0.0016).squareRoot())
        }
      }
      var run: [Float] = [0]
      run.reserveCapacity(steps + 1)
      for n in 1...steps { run.append(run[n - 1] + length(path[n] - path[n - 1])) }
      func sample(_ d: Float) -> V {
        let d = min(max(d, 0), run[steps])
        var n = 1
        while n < steps && run[n] < d { n += 1 }
        return path[n - 1] + (path[n] - path[n - 1]) * ((d - run[n - 1]) / max(1e-5, run[n] - run[n - 1]))
      }
      var last = carry
      for n in 0..<links {
        let i = first + n
        let at = run[steps] * Float(n) / Float(links - 1), pad = run[steps] * 0.045
        let from = j[first + max(0, n - 1)].pivot, to = j[first + min(links - 1, n + 1)].pivot
        let was = last.act(normalize(to - from))
        let now = normalize(sample(at + pad) - sample(at - pad))
        last = simd_normalize(swing(was, now) * last)
        q[i] = last
        out[i] = place(j[i].pivot, last, at: sample(at))
      }
    }
    return out
  }
}
