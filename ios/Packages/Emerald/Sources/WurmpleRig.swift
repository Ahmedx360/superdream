import simd

// Regular Wurmple, packed by skin265.mjs. A caterpillar walks from the back:
// a hump sets out at the tail and each pair of feet lets go only as it passes.
// Four pairs hold the turf, the front third rears, chews and strikes, and the
// horns answer late. Feet keep their marks in the lane until the body has
// pulled past them, so travel is always made of steps.
enum WurmpleRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let still = Q(angle: 0, axis: V(0, 1, 0))
  private static let head = 7, crown = 10, tip = 11, thorn = 12, nape = 13
  private static let horn = V(0, 0.663, 0.634), lips = V(0, 0.43, 0.553)

  private static func turn(_ pitch: Float, _ yaw: Float, _ roll: Float) -> Q {
    Q(angle: yaw, axis: y) * Q(angle: pitch, axis: x) * Q(angle: roll, axis: z)
  }
  private static func frame(_ pivot: V, _ at: V, _ q: Q, scale: V = V(repeating: 1)) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    m.columns.3 = SIMD4(at - q.act(pivot * scale), 1)
    return m
  }
  private static func place(_ p: V, _ q: Q, _ s: Float) -> M { frame(.zero, p, q, scale: V(repeating: s)) }
  private static func point(_ m: M, _ p: V) -> V {
    let q = m * SIMD4(p, 1)
    return V(q.x, q.y, q.z)
  }
  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func swing(from a: V, to b: V) -> Q {
    let u = normalize(a), v = normalize(b)
    return dot(u, v) > 0.99999 ? still : Q(from: u, to: v)
  }

  // Horns need to know where the head was, so the clocks can be wound back.
  private struct Cue {
    var tick: Int
    var beat: BattleBeat?
    var win: Float, emerge: Float
    let staged, gloat: Bool
    let side: Float

    func earlier(_ k: Float) -> Cue {
      var c = self
      c.tick = max(0, tick - Int(k))
      if let hit = beat?.contact {
        c.beat?.contact = hit >= k ? hit - k : nil
        if hit < k { c.beat?.age = max(0, (beat?.age ?? 0) + hit - k) }
      } else {
        c.beat?.age = max(0, (beat?.age ?? 0) - k)
      }
      if win > 0 { c.win = max(0.01, win - k) }
      if emerge > -90 { c.emerge = max(0, emerge - k) }
      return c
    }
  }

  // Ring values run middle, back, loin, rump. Feet run front to back. Every
  // lateral cue is relative to the flank that the camera sees.
  private struct Motion {
    var time: Float = 0, air: Float = 0
    var hump = SIMD4<Float>.zero, slide = SIMD4<Float>.zero, sway = SIMD4<Float>.zero
    var raise = SIMD4<Float>.zero, shift = SIMD4<Float>.zero
    var swell = SIMD4<Float>.zero
    var heave: Float = 0      // front end higher than the back, as one plank
    var curl: Float = 0       // tail tucked under, or lifted if negative
    var tailLift: Float = 0
    var roll: Float = 0
    var rear: Float = 0, dip: Float = 0, reach: Float = 0, stretch: Float = 0
    var nod: Float = 0, twist: Float = 0, look: Float = 0, cock: Float = 0
    var shove: Float = 0      // front pressed back into its own neck
    var paw: Float = 0, clap: Float = 0, reel: Float = 0, tuck: Float = 0
    var chew: Float = 0, puff: Float = 0, purse: Float = 0
    var prick: Float = 0, barb: Float = 0, bristle: Float = 0, limp: Float = 0
    var kick: Float = 0
    var owns = false, travel: Float = 0, slip: Float = 0, hang: Float = 0
    var aim: V?, aimed: Float = 0, sting = false

    // Fourteen seconds. It shuffles its feet back under itself, rears to
    // taste the air, eats a leaf that only it can see, and flicks its tail
    // at whatever might be behind.
    init(_ tick: Int, _ idle: Float) {
      time = Float(tick) / 60
      let t = Float(tick % 840)
      let b = 1.9 * time
      swell = SIMD4(sin(b - 0.9), sin(b - 0.5), sin(b), sin(b + 0.5)) * 0.018
      nod = 0.020 * sin(b - 1.5)
      rear = 0.035 * sin(b - 1.1)
      cock = 0.022 * sin(0.77 * time)
      crawl(t - 40, 1, 0.9 * idle)
      crawl(t - 690, 1.35, 0.75 * idle)

      let up = pulse(t, 168, 204, 306, 344) * idle
      let left = pulse(t, 196, 224, 246, 268), right = pulse(t, 250, 276, 298, 322)
      let sniff = (pulse(t, 226, 230, 231, 236) + pulse(t, 238, 242, 243, 249) + pulse(t, 278, 282, 283, 289)
        + pulse(t, 290, 294, 295, 301)) * idle
      rear += 0.80 * up
      twist += (0.34 * left - 0.27 * right) * idle
      look += (0.24 * left - 0.20 * right) * idle
      cock += (0.10 * left - 0.13 * right) * idle
      nod -= 0.12 * sniff
      purse += 0.8 * sniff
      paw += up

      // Three rows along the edge of the leaf, each eaten top to bottom.
      let feed = pulse(t, 376, 414, 540, 572) * idle
      let row = min(2.999, max(0, (t - 414) / 42)), u = row - Float(Int(row))
      dip += feed * (0.70 + 0.30 * smooth(u, 0.05, 0.80) * (1 - smooth(u, 0.84, 1)))
      nod += feed * (0.10 - 0.14 * smooth(u, 0.05, 0.8) * (1 - smooth(u, 0.84, 1)))
      look += feed * (0.10 - 0.09 * row)
      cock += 0.09 * feed
      chew += feed * smooth(t, 408, 420) + 0.75 * pulse(t, 560, 572, 612, 630) * idle
      paw += 0.5 * feed

      let threat = pulse(t, 638, 652, 672, 694) * idle
      let flick = pulse(t, 650, 654, 655, 661) + pulse(t, 663, 667, 668, 675)
      // Flick from the rump beyond the last planted pair. Let the spikes trail it.
      tailLift = threat * (0.26 + 0.18 * flick)
      bristle += threat
      sway += SIMD4(0, 0, 0.012, 0.035) * (threat * sin(max(0, t - 648) * 0.46))
      look += 0.20 * threat
      twist += 0.14 * threat
    }

    // One pulse of the crawl, without leaving the mark. Tail first.
    mutating func crawl(_ t: Float, _ speed: Float, _ amount: Float) {
      let a = t * speed
      guard a > 0, a < 100, amount > 0 else { return }
      for i in 0..<4 {
        let s = a - 13 * Float(3 - i)
        let w = pulse(s, 0, 13, 15, 31) * amount
        hump[i] += 0.058 * w
        slide[i] += 0.020 * pulse(s, 0, 9, 11, 20) * amount - 0.016 * pulse(s, 14, 24, 25, 38) * amount
        raise[i] += 0.042 * pulse(s, 3, 11, 13, 22) * amount
      }
      let s = a - 52
      rear += 0.16 * pulse(s, 0, 12, 14, 34) * amount
      nod += 0.08 * pulse(s, 6, 18, 20, 38) * amount
    }

    // Walk the back feet up behind the front ones, into a loaded arch.
    mutating func bunch(_ a: Float, _ b: Float, _ c: Float, hold: Float) {
      // a, b and c are how far the last, third and second pairs have come.
      hump += SIMD4(0.030 * c + 0.015 * b, 0.065 * b + 0.065 * a, 0.036 * a + 0.018 * b, 0) * hold
      slide += SIMD4(0.01 * c, 0.045 * b + 0.01 * a, 0.120 * a, 0.150 * a) * hold
      shift += SIMD4(0, 0.01 * c, 0.05 * b, 0.12 * a) * hold
      raise += SIMD4(0, 0.04 * sin(.pi * c), 0.05 * sin(.pi * b), 0.05 * sin(.pi * a)) * hold
    }

    // Tackle. Arch, scurry up the lane on real steps, arch again nose to
    // nose, then let the whole spring go and butt with both horns.
    mutating func strike(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge
      let snap = smooth(b.contact ?? 0, 0, 5), k = b.contact.map { $0 - 5 } ?? -1
      let hold = w * (1 - snap)
      let load = pulse(t, 12, 48, 84, 104) * hold
      let run = smooth(t, 86, 166) * w
      let going = pulse(t, 84, 100, 148, 170) * hold
      let poised = smooth(t, 150, 178) * hold
      let u = min(1, max(0, (k - 3) / 21)), home = b.contact == nil ? 0 : u
      let flight = 4 * u * (1 - u)
      let blow = snap * (1 - smooth(k, 3, 11))
      // The waiting clock reads -1, already inside the compression pulse.
      // Let the rings fold only once the horn thrust is underway.
      let tackle = b.move == .tackle && (b.scriptMove == 0 || b.scriptMove == 33)
      let crush = tackle && b.contact == nil ? 0 : pulse(k, -2, 1, 2, 7)
      let land = pulse(k, 23, 27, 28, 34)
      owns = true
      travel = (5 * stride * run * (1 - snap) + 1.40 * snap) * (1 - home) - 0.05 * load
      air = 0.10 * snap * (1 - smooth(k, 0, 3)) + (0.10 * (1 - u) + 0.27 * flight) * smooth(k, 0, 3)
      bunch(smooth(t, 12, 28), smooth(t, 26, 42), smooth(t, 38, 52), hold: load)
      let again = smooth(t, 150, 172)
      bunch(again, again, again, hold: poised)
      // Shudder at full draw. It cannot wait.
      let quake = sin(t * 0.9) * poised
      sway += SIMD4(0.3, 0.9, 0.6, -0.5) * (0.008 * quake)
      dip += 0.40 * load + 0.13 * going + 0.36 * poised
      nod += 0.10 * load + 0.10 * going + 0.08 * poised
      shove += 0.055 * load + 0.075 * poised
      twist += 0.10 * load - 0.05 * sin((t - 86) * 0.2) * going
      cock += 0.07 * sin((t - 86) * 0.2 + 1) * going
      bristle += load + 0.6 * going + poised + 0.8 * blow
      prick += 0.7 * load + 0.4 * going + 0.8 * poised
      // Out straight, chin down, then a hard stop runs back through it.
      reach += 0.80 * blow
      stretch += 0.17 * blow - 0.10 * crush
      nod += 0.30 * blow
      slide += SIMD4(0.02, -0.02, -0.06, -0.10) * blow + SIMD4(0.01, 0.035, 0.09, 0.14) * crush
      hump += SIMD4(0.01, 0.04, 0.045, 0.02) * crush
      heave += 0.05 * blow
      swell += SIMD4(0.10, 0.07, 0.03, 0) * crush
      kick += blow
      // Thrown clear, belly showing, and down on every foot at once.
      rear += 0.30 * flight
      curl += 0.40 * flight
      hump += SIMD4(0.03, 0.05, 0.03, 0) * flight
      cock += 0.16 * flight
      nod -= 0.10 * flight
      twist -= 0.13 * flight
      tuck += 0.25 * flight
      squat(land)
      crawl(k - 26, 6, 0.4)
    }

    mutating func squat(_ a: Float) {
      hump -= SIMD4(0.012, 0.014, 0.014, 0.012) * a
      swell += SIMD4(0.11, 0.12, 0.10, 0.07) * a
      dip += 0.26 * a
      nod += 0.10 * a
      shove += 0.03 * a
    }

    // The game's barb condenses off the tip of the face horn. Lift the horn
    // to it, lower the whole line onto the target, and flick it away.
    mutating func pierce(_ b: BattleBeat, _ w: Float, lift: Float) {
      let t = b.performanceAge, h = b.impact
      let fade = 1 - smooth(b.age, 211, 263)
      let draw = smooth(t, 19, 89) * fade, sight = smooth(t, 80, 137)
      let hold = (1 - smooth(h, 0, 5)) * w
      let up = draw * (1 - sight) * hold, level = draw * sight * hold
      let jab = pulse(h, 0, 5, 7, 18), rock = pulse(h, 14, 21, 22, 34)
      bunch(smooth(t, 16, 32), smooth(t, 30, 46), 0, hold: 0.62 * draw * hold)
      rear += 0.62 * up + 0.30 * level
      nod += -0.36 * up + 0.05 * level
      aim = V(0, 0.522 + lift + draw * (0.25 - 0.16 * sight), 0.45 + 0.14 * sight)
      aimed = draw * hold
      sting = true
      // Three squeezes push venom up to the horn, one per bead.
      for i in 0..<3 { pump(t - 28 - 32 * Float(i), 0.9 * hold) }
      barb += 0.9 * draw * hold + 0.25 * sin(t * 0.31) * level + 1.5 * jab
      prick += 0.8 * draw * hold
      bristle += draw * hold
      paw += 0.8 * up
      cock += 0.05 * level
      reach += 0.70 * jab
      stretch += 0.09 * jab
      nod += 0.16 * jab - 0.10 * rock
      dip += 0.16 * jab
      slide += SIMD4(0.045, 0.055, 0.045, 0.03) * jab
      squat(0.6 * rock)
      // The stage lunges the whole actor. Leave the feet and throw the body.
      hang = 0.23 * pulse(h, 0, 5, 6, 20)
    }

    // A squeeze that swells each ring in turn, from the tail to the lips.
    mutating func pump(_ t: Float, _ amount: Float) {
      guard t > 0, t < 60, amount > 0 else { return }
      for i in 0..<4 {
        let w = pulse(t - 6 * Float(3 - i), 0, 7, 8, 18) * amount
        swell[i] += 0.085 * w
        hump[i] += 0.013 * w
      }
      puff += 0.55 * pulse(t, 25, 32, 34, 46) * amount
    }

    // String Shot. Three lines leave at 42, 73 and 104. It hauls on them with
    // its hands while the coils tighten, then nips each one through.
    mutating func spin(_ b: BattleBeat, _ w: Float, lift: Float) {
      let t = b.age
      let set = pulse(t, 8, 36, 244, 284) * w
      let taut = pulse(t, 116, 146, 196, 212) * w
      let weave = pulse(t, 44, 62, 190, 210) * w
      bunch(smooth(t, 8, 22), smooth(t, 18, 32), 0, hold: 0.45 * set)
      rear += 0.18 * set
      aimed = 0.92 * set
      aim = V(0.030 * sin(t * 0.203) * weave, 0.455 + lift + 0.016 * sin(t * 0.406) * weave, 0.515)
      cock += 0.13 * sin(t * 0.203) * weave
      look += 0.10 * sin(t * 0.203 - 0.4) * weave
      for i in 0..<3 {
        let at = 42 + 31 * Float(i)
        pump(t - at + 27, w)
        let spit = pulse(t, at - 1, at + 3, at + 6, at + 17) * w
        let wind = pulse(t, at - 17, at - 5, at - 3, at + 2) * w
        aim?.z += 0.075 * spit - 0.065 * wind
        aim?.y += -0.018 * spit + 0.03 * wind
        nod += 0.05 * spit - 0.20 * wind
        purse += spit
        slide += SIMD4(0.022, 0.026, 0.018, 0.01) * spit
        barb += 0.3 * spit
        let nip = pulse(t, 206 + 10 * Float(i), 210 + 10 * Float(i), 211 + 10 * Float(i), 216 + 10 * Float(i)) * w
        nod += 0.22 * nip
        chew += 0.8 * nip
        aim?.y -= 0.02 * nip
      }
      let tug = (pulse(t, 122, 136, 142, 156) + pulse(t, 156, 170, 176, 192)) * w
      slide -= SIMD4(0.030, 0.034, 0.022, 0.012) * tug
      hump -= SIMD4(0.004, 0.012, 0.012, 0) * tug
      nod -= 0.09 * tug
      bristle += 0.6 * taut
      reel += taut + 0.6 * weave * (1 - taut)
      paw += 0.7 * set
      chew += 0.9 * pulse(t, 262, 276, 324, 346) * w
      crawl(t - 292, 1.6, 0.8 * w)
    }

    mutating func perform(_ b: BattleBeat, _ w: Float) {
      let t = b.age * (215 / b.statusDuration)
      switch b.move {
      case .harden, .defenseCurl, .protect, .rest, .block:
        // Draw in. Every ring thickens and only the horns are left outside.
        let shut = pulse(t, 12, 56, 150, 188) * w
        let grit = sin(t * 1.7) * pulse(t, 76, 90, 118, 136) * shut
        bunch(smooth(t, 12, 28), smooth(t, 26, 42), smooth(t, 36, 50), hold: 0.55 * shut)
        swell += SIMD4(0.07, 0.08, 0.08, 0.06) * shut
        dip += 0.72 * shut
        nod += 0.24 * shut
        shove += 0.08 * shut
        bristle += shut
        prick += shut
        sway += SIMD4(1, -0.7, 0.6, -0.8) * (0.005 * grit)
        crawl(t - 164, 1.8, w)
      default:
        // Stand on the back half, wave the hands and shake every horn at it.
        let quiet = b.move == .leer || b.move == .hypnosis || b.move == .confuseRay
        let load = pulse(t, 8, 36, 48, 68) * w, call = b.force * w
        let shake = sin(b.age * 0.52) * call * (quiet ? 0.25 : 1)
        bunch(smooth(t, 8, 24), smooth(t, 20, 36), 0, hold: 0.7 * load + 0.5 * call)
        dip += 0.40 * load
        rear += (quiet ? 0.35 : 1.0) * call
        nod += (quiet ? 0.24 : -0.05) * call + 0.12 * load
        twist += 0.10 * shake
        cock += 0.09 * shake
        paw += call
        clap += quiet ? 0 : call
        bristle += call
        prick += quiet ? 0.8 * call : 0
        purse += quiet ? 0 : 0.7 * call
      }
    }

    // Every other ranged cast. Pump it up from the tail and spit.
    mutating func spit(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let hold = (1 - smooth(h, 0, 5)) * w
      let draw = smooth(t, 10, 60) * hold, shot = pulse(h, 0, 4, 9, 20)
      bunch(smooth(t, 10, 26), smooth(t, 22, 38), 0, hold: 0.7 * draw)
      for i in 0..<4 { pump(t - 24 - 38 * Float(i), hold) }
      rear += 0.55 * draw
      nod += -0.12 * draw + 0.14 * shot
      puff += 0.4 * draw
      reach += 0.65 * shot
      stretch += 0.08 * shot
      purse += shot
      bristle += draw
      paw += 0.7 * draw
      squat(0.6 * pulse(h, 17, 24, 25, 35))
    }

    mutating func react(_ b: BattleBeat, _ w: Float) {
      if b.targetsSelf { return }
      if b.missed {
        // Gathers and hops off the line in one kink, head last.
        let s = b.age
        let crouch = pulse(s, 26, 44, 48, 58)
        let hop = pulse(s, 48, 66, 80, 98), back = pulse(s, 104, 120, 122, 138)
        squat(0.9 * crouch + 0.6 * pulse(s, 92, 98, 99, 108))
        sway += SIMD4(0, 0.03, 0.07, 0.12) * hop - SIMD4(0, 0.01, 0.02, 0.035) * back
        hump += SIMD4(0.03, 0.05, 0.03, 0) * hop
        twist -= 0.42 * hop
        look += 0.34 * hop
        cock -= 0.16 * hop
        tuck += 0.6 * hop
        bristle += crouch + hop
        crawl(s - 100, 2.6, 0.9)
        return
      }
      if b.move == .stringShot {
        // Wrapped in its own kind of line. It wriggles, end against end.
        let bind = b.pressure * w
        let squirm = sin(b.age * 0.27) * bind, late = sin(b.age * 0.27 - 1.2) * bind
        sway += SIMD4(0.012, -0.026, -0.03, 0.04) * squirm
        twist += 0.20 * late
        cock -= 0.10 * squirm
        dip += 0.34 * bind
        shove += 0.05 * bind
        swell -= SIMD4(0.05, 0.05, 0.05, 0.03) * bind
        tuck += 0.7 * bind
        return
      }
      let late: Set<BattleBeat.Move> = [.poisonSting, .facade, .doubleKick, .flail, .rockSmash, .bide, .armThrust,
                                        .headbutt, .rollout]
      let t = b.impact - (late.contains(b.move) ? 6 : b.move == .bite || b.move == .earthquake ? 4 : 0)
      let brace = smooth(b.performanceAge, 58, 138) * w * (1 - smooth(t, 0, 4)) * (b.status ? 0 : 1)
      let press = b.pressure * w * (1 - smooth(t, 0, 10))
      let live: Float = b.knockout ? 0 : 1
      // Flattens, horns out and tail spikes up.
      dip += 0.50 * brace + 0.34 * press
      nod += 0.12 * brace + 0.15 * press
      shove += 0.05 * brace + 0.05 * press
      bristle += brace + 0.7 * press
      prick += brace
      curl -= 0.16 * brace
      cock += 0.05 * sin(b.age * 0.3) * press
      // The blow folds it like a bellows. Each ring takes it from the last.
      for i in 0..<4 {
        let s = t - 1.6 * Float(i)
        let fold = pulse(s, 0, 3, 5, 12), out = pulse(s, 8, 14, 15, 24)
        hump[i] += [0.02, 0.085, 0.075, 0.02][i] * fold
        slide[i] += [-0.03, 0.01, 0.07, 0.12][i] * fold - [0, 0.01, 0.025, 0.04][i] * out
        swell[i] += 0.10 * fold - 0.03 * out
      }
      let jar = pulse(t, 0, 3, 4, 10), whip = pulse(t, 2, 8, 10, 20), flop = pulse(t, 14, 20, 21, 30)
      shove += 0.10 * jar
      nod += 0.22 * jar - 0.34 * whip + 0.20 * flop * live
      rear += 0.62 * whip
      twist += 0.20 * whip - 0.10 * flop
      cock += 0.18 * whip - 0.12 * flop * live
      tuck += 0.6 * whip
      squat(0.75 * flop * live)
      crawl(t - 27, 5, 0.7 * live)
      if [.thunderbolt, .thunderShock, .spark, .thunder, .shockWave, .thunderWave].contains(b.move) {
        let jolt = sin(t * 2.1) * pulse(t, 1, 4, 16, 25)
        sway += SIMD4(0.6, -1, 1, -1) * (0.016 * jolt)
        cock += 0.10 * jolt
        bristle += pulse(t, 0, 3, 18, 26)
      }
      if b.knockout {
        // Over on its side, back to the wall. The feet let go of the air
        // one after another and the last thing to settle is the crown.
        let over = smooth(t, 6, 21), gone = smooth(t, 14, 36)
        let knock = pulse(t, 20, 25, 26, 33)
        roll = 1.22 * over - 0.13 * knock
        air += 0.05 * knock
        tuck += 0.95 * over
        curl += 0.50 * gone
        dip += 1.30 * gone
        nod += 0.30 * gone - 0.10 * knock
        limp += gone
        bristle *= 1 - gone
        let twitch = pulse(t, 34, 37, 38, 44) + 0.6 * pulse(t, 47, 50, 51, 57)
        curl += 0.08 * twitch
        reel += 0.8 * twitch
      }
    }

    // Leaves the ball as a ball, bounces open onto its feet and shakes out.
    mutating func arrive(_ a: Float, _ end: Float) {
      let ball = 1 - smooth(a, end - 9, end + 2)
      curl += 0.62 * ball
      dip += 0.95 * ball
      nod += 0.45 * ball
      shove += 0.05 * ball
      tuck += ball
      squat(1.15 * pulse(a, end - 1, end + 4, end + 5, end + 15))
      let up = pulse(a, end + 11, end + 23, end + 32, end + 50)
      rear += 0.62 * up
      bristle += up
      paw += up
      cock += 0.10 * sin((a - end) * 0.7) * up
      crawl(a - end - 24, 2.4, 0.9)
    }

    // Springs off its back feet, lands, then stands up and applauds itself.
    mutating func rejoice(_ t: Float, gloat: Bool) {
      let s = gloat ? 48 + Float(Int(time * 60) % 132) * 0.38 : t
      let crouch = gloat ? 0 : pulse(t, 0, 9, 12, 20), leap = gloat ? 0 : pulse(t, 13, 22, 28, 40)
      let land = gloat ? 0 : pulse(t, 36, 42, 43, 51)
      let stand: Float = gloat ? 1 : pulse(t, 43, 58, 92, 118)
      let beat = gloat ? time * 5.71 : (s - 46) * 0.2856
      squat(0.95 * crouch + land)
      hump += SIMD4(0.03, 0.07, 0.05, 0) * leap
      rear += 0.40 * leap + 0.86 * stand + 0.07 * stand * sin(2 * beat)
      nod -= 0.12 * leap + 0.10 * stand
      tuck += 0.4 * leap
      sway += SIMD4(0.012, 0.004, -0.018, -0.03) * (stand * sin(beat))
      twist += 0.13 * stand * sin(beat)
      cock += 0.15 * stand * sin(beat - 0.5)
      clap += stand
      paw += leap + stand
      bristle += leap + 0.5 * stand
      bunch(1, 1, 0, hold: 0.42 * stand)
      chew += 0.5 * stand
    }
  }

  private struct Stand {
    var m: Motion
    var stage: Pose
    var world: M
    var through: Bool
    var rings: [M]
    var turns: [Q]
    var s: Float           // forward travel the feet have to step out
  }

  // Marks of the four planted pairs, in the bind.
  private static let soles: [V] = [V(0.198, 0.036, 0.160), V(0.200, 0.0065, -0.0065), V(0.198, 0, -0.185),
                                   V(0.198, 0, -0.360)]
  private static let hand = V(0.182, 0.190, 0.294)
  private static let stride: Float = 0.19
  private static func gait(_ u: Float) -> (Float, Float) {
    let whole = u.rounded(.down), a = min(1, max(0, (u - whole - 0.56) / 0.44))
    return (whole + a * a * (3 - 2 * a), sin(.pi * a))
  }

  private static func stand(_ joints: [RescueJoint], _ cue: Cue) -> Stand {
    let side = cue.side, near = -side
    var stage = Pose(position: .zero, yaw: 0)
    var weight: Float = 0, busy: Float = 0
    let attack = cue.beat?.side == side
    if let b = cue.beat {
      b.apply(&stage, actor: side)
      let end: Float = b.status ? b.statusDuration - 1
        : b.move == .absorb ? 425 : b.move == .rockTomb || b.move == .rockThrow ? 381 : 263
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 36, end)
      if attack || !b.targetsSelf {
        busy = smooth(b.age, 0, 25) * weight * (1 - smooth(b.impact, 24, 38))
        if b.knockout && !attack { busy = max(busy, smooth(b.impact, 0, 5)) }
      }
    }
    if cue.win > 0 { busy = max(busy, cue.gloat ? 1 : pulse(cue.win, 0, 8, 90, 118)) }
    if cue.emerge > -90 { busy = max(busy, 1 - smooth(cue.emerge, 50, 85)) }
    var m = Motion(cue.tick, 1 - busy)
    var through = false
    let forward = V2(0.8, -0.6) * side
    let lane = V(dot(stage.position, V2(forward.y, -forward.x)), 0, dot(stage.position, forward))
    m.air = max(0, stage.lift - 0.30 * abs(sin(stage.tilt)))
    if let b = cue.beat {
      if !attack { m.react(b, weight) }
      else if [.rollout, .dig, .fly, .dive, .waterfall, .surf, .rapidSpin, .flameWheel].contains(b.move) {
        // Shared stages that carry the whole actor, some of them inverted.
        through = true
        let ball = smooth(b.age, 8, 40) * weight * (1 - smooth(b.impact, 16, 27))
        m.curl += 0.60 * ball
        m.dip += 0.60 * ball
        m.nod += 0.30 * ball
        m.tuck += ball
      } else if b.move == .stringShot { m.spin(b, weight, lift: stage.lift) }
      else if b.status { m.perform(b, weight) }
      else if b.move == .poisonSting { m.pierce(b, weight, lift: stage.lift) }
      else if b.ranged { m.spit(b, weight) }
      else { m.strike(b, weight) }
      // These stay on the ground and only borrow the stage's place.
      if b.ranged && !through { m.air = 0 }
      if b.knockout && b.ranged && !through { m.air = 0 }
    }
    if cue.beat?.knockout == true && !attack { m.air *= 1 - smooth(cue.beat?.impact ?? 0, 20, 33) }
    if cue.emerge > -90 { m.arrive(cue.emerge, side > 0 ? 27 : 25) }
    if cue.win > 0 {
      m.rejoice(cue.win, gloat: cue.gloat)
      if cue.staged {
        // Added to the shared pose by the finish, after every rig has run.
        let c = cue.win, jump = sin(.pi * smooth(c, 13, 39))
        let dip = sin(.pi * smooth(c, 0, 15)) + 0.7 * sin(.pi * smooth(c, 37, 52))
        stage.tilt += 0.12 * (dip - jump)
        stage.lift += 0.28 * jump
        m.air += 0.28 * jump
      }
    }
    let scale = max(0.12, stage.scale)
    m.air /= scale
    var at = V(lane.x, 0, lane.z - m.hang), yaw = stage.yaw
    if m.owns {
      at = V(near * m.slip, 0, m.travel)
      yaw = 0
    }
    if !through {
      // Leave the feet facing down the lane unless the whole animal hops.
      let free = smooth(m.air, 0.02, 0.10)
      m.twist += near * yaw * (1 - free) * 0.8
      yaw *= free
    }
    let world = through ? place(V(at.x, stage.lift, at.z), turn(0, yaw, 0) * Q(angle: stage.tilt, axis: x), stage.scale)
      : place(at, turn(0, yaw, 0), stage.scale)
    if through { m.air = 0 }

    // Trailing rings. Lay out the middles first, then turn each one to
    // follow its neighbours, so a hump is a bend and never a step.
    var spots = [joints[0].pivot], angle: Float = 0
    for i in 1..<4 {
      angle -= m.curl * [0, 0.55, 1.0, 1.2][i]
      if i == 3 { angle += m.tailLift }
      spots.append(spots[i - 1] + Q(angle: angle, axis: x).act(joints[i].pivot - joints[i - 1].pivot))
    }
    // The hump of the walk rides over whichever feet are in the air.
    let walking = through ? 0 : smooth(abs(at.z), 0, 0.06) * (1 - smooth(m.air, 0.02, 0.08))
    for i in 0..<4 {
      let step = gait(at.z / stride + 0.05 + 0.14 * Float(i)).1 * walking
      m.hump[i] += 0.050 * step
      m.slide[i] += 0.012 * step
      spots[i] += V(near * m.sway[i], m.hump[i] + m.heave * (0.1 + spots[i].z), m.slide[i])
    }
    var rings = [M](), turns = [Q]()
    let bindFront = joints[0].pivot + V(0, 0, 0.17)
    for i in 0..<4 {
      let ahead = i == 0 ? spots[0] + V(0, 0.45 * (m.hump[0] - m.hump[1]) + 0.17 * m.heave, 0.17) : spots[i - 1]
      let behind = i == 3 ? spots[3] : spots[i + 1]
      let a = i == 0 ? bindFront : joints[i - 1].pivot, b = i == 3 ? joints[3].pivot : joints[i + 1].pivot
      let q = swing(from: a - b, to: ahead - behind)
      let long = min(1.3, max(0.62, length(ahead - behind) / length(a - b)))
      let fat = (1 + m.swell[i]) * (1 + 0.45 * (1 / sqrt(long) - 1))
      rings.append(frame(joints[i].pivot, spots[i], q, scale: V(fat, fat, long)))
      turns.append(q)
    }
    // Front. Each fold adds its own share of the bend.
    let back = min(1.15, max(-0.3, m.rear)), low = m.dip, far = m.reach
    let pitch: [Float] = [
      -0.42 * back + 0.05 * low + 0.05 * far, -0.34 * back + 0.20 * low + 0.26 * far,
      0.10 * back + 0.42 * low + 0.24 * far, 0.44 * back + 0.10 * low - 0.42 * far + m.nod,
    ]
    let share: [Float] = [0.10, 0.26, 0.34, 0.30]
    var p = point(rings[0], joints[4].pivot), q = turns[0]
    for i in 0..<4 {
      let j = joints[4 + i]
      q = q * turn(pitch[i], near * (m.twist * share[i] + (i == 3 ? m.look : 0)),
                   -near * m.cock * [0, 0.1, 0.3, 0.6][i])
      let girth = 1 + [0.8, 0.6, 0.3, 0][i] * m.swell[0]
      rings.append(frame(j.pivot, p, q, scale: V(girth, girth, 1)))
      turns.append(q)
      if i < 3 {
        let step = joints[5 + i].pivot - j.pivot
        p += q.act(step * (1 + 1.6 * m.stretch - 1.4 * m.shove))
      }
    }
    // Bring the horn or the lips to where the move's own light begins.
    if let aim = m.aim, m.aimed > 0 {
      var d = (V(near * aim.x, aim.y, aim.z) - point(rings[7], m.sting ? horn : lips)) * m.aimed
      d *= min(1, 0.32 / max(0.001, length(d)))
      for (i, share) in [(4, Float(0.10)), (5, 0.34), (6, 0.70), (7, 1)] { rings[i].columns.3 += SIMD4(d * share, 0) }
    }
    // Weight. Turn it over about its own length and rest it on the ground.
    if m.roll != 0 {
      let axle = V(0, 0.20, 0)
      let q = Q(angle: near * m.roll, axis: z), over = frame(axle, axle, q)
      for i in 0..<8 {
        rings[i] = over * rings[i]
        turns[i] = q * turns[i]
      }
    }
    // A low chin pushes its own neck up. Only the belly carries the rest.
    var floor: Float = 1, chin: Float = 1
    for (i, p) in probes {
      let h = point(rings[i], p).y
      if i > 5 && abs(m.roll) < 0.25 { chin = min(chin, h) } else { floor = min(floor, h) }
    }
    if chin < 0.012 {
      for (i, share) in [(4, Float(0.06)), (5, 0.34), (6, 0.72), (7, 1)] { rings[i].columns.3.y += (0.012 - chin) * share }
    }
    let press = smooth(abs(m.roll), 0.25, 1.0)
    let rest = 0.004 + 0.026 * press
    let settle = floor < rest ? rest - floor : (rest - floor) * press
    for i in 0..<8 { rings[i].columns.3.y += settle + (through ? 0 : m.air) }
    return Stand(m: m, stage: stage, world: world, through: through, rings: rings, turns: turns, s: at.z)
  }

  // Places that can touch the turf in some pose.
  private static let probes: [(Int, V)] = [
    (0, V(0.10, 0.034, -0.01)), (0, V(-0.10, 0.034, -0.01)), (1, V(0.10, 0.034, -0.18)), (1, V(-0.10, 0.034, -0.18)),
    (2, V(0.10, 0.035, -0.355)), (2, V(-0.10, 0.035, -0.355)), (3, V(0, 0.052, -0.54)), (3, V(0, 0.15, -0.613)),
    (0, V(0.215, 0.25, 0)), (0, V(-0.215, 0.25, 0)), (1, V(0.22, 0.24, -0.18)), (1, V(-0.22, 0.24, -0.18)),
    (3, V(0.19, 0.24, -0.47)), (3, V(-0.19, 0.24, -0.47)), (4, V(0, 0.05, 0.13)), (5, V(0, 0.15, 0.27)),
    (7, V(0, 0.31, 0.43)), (7, V(0, 0.36, 0.55)), (7, V(0.18, 0.50, 0.40)), (7, V(-0.18, 0.50, 0.40)),
    (7, V(0.17, 0.40, 0.45)), (7, V(-0.17, 0.40, 0.45)), (7, horn), (7, V(0, 0.98, 0.44)), (3, V(0, 0.60, -0.60)),
  ]

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard species == 290, joints.count == 26, joints[0].name == "Middle", joints[7].name == "Head",
      joints[13].name == "Nape", joints[25].name == "RFoot4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let side: Float = event.ally.species == species ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = side > 0 ? finish?.cheer ?? 0 : 0
    let gloat = side < 0 && finish?.won == false && beat == nil
    var win = gloat ? 80 : cheer
    if cheer == 0, !gloat, let b = beat, b.knockout, b.side == side {
      win = max(0, (b.impact - (b.move == .absorb ? 80 : 36)) * 1.5)
    }
    var emerge: Float = -99
    if event.inBattle && beat == nil && win == 0 {
      emerge = side > 0 ? event.throwTime - 52 : event.foeThrow.map { Float($0) - 32 } ?? -99
      if emerge > 90 || emerge < 0 { emerge = -99 }
    }
    let cue = Cue(tick: event.tick, beat: beat, win: win, emerge: emerge, staged: cheer > 0, gloat: gloat, side: side)
    return skin(joints, stand(joints, cue), stand(joints, cue.earlier(3)), stand(joints, cue.earlier(7)), -side)
  }

  private static func skin(
    _ joints: [RescueJoint], _ now: Stand, _ then: Stand, _ before: Stand, _ near: Float
  ) -> [M] {
    var out = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let m = now.m, stage = now.stage, t = m.time
    for i in 0..<8 { out[i] = now.rings[i] }

    func child(_ i: Int, _ q: Q, _ delta: V = .zero, _ scale: V = V(repeating: 1)) {
      let j = joints[i]
      out[i] = out[j.parent] * frame(j.pivot, j.pivot + delta, q, scale: scale)
    }
    // How far a place on the body has just come, seen from the body.
    func trail(_ ring: Int, _ p: V, _ old: Stand) -> V {
      let d = point(old.world * old.rings[ring], p) - point(now.world * now.rings[ring], p)
      let v = now.turns[ring].inverse.act(d)
      return v / (1 + 2.2 * length(v))
    }
    // Lobes of the snout grind across each other, left then right.
    let bite = 2 * Float.pi * 2.6 * t, chew = min(1, m.chew), puff = min(1.2, max(0, m.puff)), purse = min(1, m.purse)
    let jolt = trail(7, V(0, 0.4, 0.5), then)
    for (i, s) in [(8, Float(1)), (9, -1)] {
      let grind = sin(bite + s * 0.9) * chew, part = (0.5 + 0.5 * cos(bite)) * chew
      child(i, turn(0.05 * grind, s * (0.07 * part - 0.09 * purse), s * 0.05 * grind),
            V(s * (0.008 * part - 0.010 * purse), 0.012 * grind + 0.10 * jolt.y, 0.012 * puff + 0.022 * purse),
            V(1 + 0.13 * puff - 0.06 * purse, 1 + 0.10 * puff - 0.04 * purse, 1 + 0.07 * puff + 0.06 * purse))
    }
    // The soft horn bends along its length. Forward when it means it.
    let ridge = V(0, 0.95, 0.43)
    let a = trail(7, ridge, then), b = trail(7, ridge, before)
    let hang = now.turns[7].inverse.act(V(0, -1, 0)) * m.limp
    func lag(_ d: V, _ gain: Float, _ most: Float) -> Q {
      turn(max(-most, min(most, gain * d.z)), 0, max(-most, min(most, -gain * d.x)))
    }
    let sigh = 0.022 * sin(1.9 * t - 2.0)
    child(crown, lag(a, 1.0, 0.34) * turn(0.17 * m.prick + sigh + 0.30 * hang.z, 0, -0.32 * hang.x))
    child(tip, lag(b, 1.25, 0.46) * turn(0.13 * m.prick + 1.4 * sigh + 0.34 * hang.z, 0, -0.38 * hang.x))
    child(nape, lag(b, 0.7, 0.30) * turn(-0.22 * min(1.2, m.bristle) + 0.03 * sin(1.9 * t), 0, 0))
    let grow = 1 + 0.13 * max(-0.4, min(1.6, m.barb))
    child(thorn, turn(-0.04 * m.barb, 0, 0), .zero, V(1 + 0.04 * m.barb, 1 + 0.04 * m.barb, grow))
    let top = V(0, 0.55, -0.60), c = trail(3, top, then)
    for (i, s) in [(14, Float(1)), (15, -1)] {
      child(i, lag(c, 1.1, 0.40) * turn(0.20 * min(1.3, m.bristle) - 0.30 * m.limp + 0.02 * sin(1.9 * t + s), 0,
                                        -s * (0.10 * m.bristle + 0.12 * m.limp)))
    }

    // Feet. A sole keeps its mark until its step comes round or the body
    // lifts it out of reach. Then it folds in or paddles.
    let loose = min(1, max(0, m.tuck))
    for (first, s) in [(16, Float(1)), (21, -1)] {
      for i in 0..<5 {
        let j = joints[first + i], ring = j.parent, q = now.turns[ring]
        let bindTip = (i == 0 ? hand : soles[i - 1]) * V(s, 1, 1)
        let rest = bindTip - j.pivot, root = point(out[ring], j.pivot)
        let beat = 2 * Float.pi * (1.35 * t + 0.16 * Float(i)) + (s > 0 ? 0 : 0.8)
        var goal: V
        if i == 0 {
          // Hands wave, reel a line in over one another, or clap.
          let wave = sin(beat) * m.paw, haul = 2 * Float.pi * 1.9 * t + (s > 0 ? 0 : .pi)
          let meet = (0.5 + 0.5 * cos(2 * Float.pi * 2.7 * t)) * min(1, m.clap)
          goal = bindTip + V(-s * (0.02 * m.paw + 0.12 * meet), 0.022 * wave + 0.03 * meet, 0.022 * cos(beat) * m.paw)
          goal += V(-s * 0.06, 0.05 * sin(haul), 0.045 * cos(haul)) * min(1, m.reel)
          goal += V(-s * 0.09, 0.035, -0.045) * loose
          goal = point(out[0 + ring], goal)
        } else {
          let phase = 0.05 + 0.14 * Float(i - 1) + (s > 0 ? 0 : 0.035)
          let (walked, lift) = gait(now.s / stride + phase), start = gait(phase).0
          let mark = V(bindTip.x, 0.002 + 0.055 * lift + max(0, m.raise[i - 1]),
                       bindTip.z + stride * (walked - start) - now.s + m.shift[i - 1])
          let paddle = V(0, 0.018 * sin(beat), 0.03 * cos(beat)) * (1 - 0.7 * loose)
          let fold = bindTip + V(-s * 0.115, 0.055, 0.01) * loose + paddle - V(0, 0, 0.09 * m.kick)
            + V(-s * 0.03, 0.04 * sin(beat * 1.6), 0.03) * (m.roll == 0 ? 0 : m.reel)
          let hung = point(out[ring], fold)
          let gap = length(mark - root) / length(rest)
          let grip = now.through || abs(m.roll) > 0.3 ? 0 : (1 - smooth(gap, 1.18, 1.62)) * (1 - 0.9 * smooth(m.air, 0.03, 0.12))
          goal = hung + (mark - hung) * grip
        }
        let line = goal - root, long = min(1.32, max(0.66, length(line) / length(rest)))
        let dir = normalize(rest)
        var pull = matrix_identity_float4x4
        for k in 0..<3 { pull[k] += SIMD4(dir * ((long - 1) * dir[k]), 0) }
        out[first + i] = M(swing(from: q.act(rest), to: line) * q).placed(root) * pull * matrix_identity_float4x4.placed(-j.pivot)
      }
    }

    // Undo the stage and stand on the lane instead.
    if !now.through && stage.scale > 0.02 {
      let forward = V2(0.8, -0.6) * -near
      let lane = V(dot(stage.position, V2(forward.y, -forward.x)), stage.lift, dot(stage.position, forward))
      let unpitch = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
      let base = frame(.zero, .zero, unpitch, scale: V(repeating: 1))
      let undo = M(diagonal: SIMD4(V(repeating: 1 / stage.scale), 1)) * base * matrix_identity_float4x4.placed(-lane) * now.world
      for i in out.indices { out[i] = undo * out[i] }
    }
    return out
  }
}

private extension simd_float4x4 {
  func placed(_ p: SIMD3<Float>) -> simd_float4x4 {
    var m = self
    m.columns.3 = SIMD4(p, 1)
    return m
  }
}
