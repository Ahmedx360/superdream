import simd

extension RigSurface {
  // The forehead leads a body check, above the mouth.
  fileprivate func dustoxBrow(or fallback: V) -> V {
    tip(3, toward: V(0, 0.75, 1), or: fallback)
  }
}

// National 269, species 294. A fat night moth on a small motor. It does not
// glide and it does not float: the wings whirr all the time, the heavy egg
// hangs under them, and it gets about in sudden hops from one spot of air to
// the next with its head held dead level, the way moths work round a lamp.
// Joint order comes from skin269. +X is its own left, +Z leaves the face.
enum DustoxRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: V(0, 1, 0)) * Q(angle: pitch, axis: V(1, 0, 0))
      * Q(angle: roll, axis: V(0, 0, 1))
  }
  private static func turn(_ v: V) -> Q { turn(v.x, v.y, v.z) }
  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // MARK: Wings

  // One side. Zero is the export, 30 degrees behind the shoulders. Positive
  // sweep folds it back onto its twin, half a radian forward lays it flat.
  private struct Wing {
    var sweep: Float = 0.06
    var raise: Float = 0  // whole side, up in its own plane
    var twist: Float = 0  // leading edge forward and down
    var cup: Float = 0  // outer half, positive bends aft
    var hem: Float = 0  // lower panels and tail, positive blown aft

    mutating func pose(_ to: Wing, _ w: Float) {
      sweep += (to.sweep - sweep) * w
      raise += (to.raise - raise) * w
      twist += (to.twist - twist) * w
      cup += (to.cup - cup) * w
      hem += (to.hem - hem) * w
    }
    static let shut = Wing(sweep: 0.86)
    static let flat = Wing(sweep: -0.44, raise: 0.10, cup: -0.04)
    static let shield = Wing(sweep: -0.54, raise: -0.02, twist: 0.06, cup: -1.45, hem: -0.35)
    static let dart = Wing(sweep: 0.66, raise: -0.10, twist: 0.10, cup: 0.10, hem: 0.12)
    static let brake = Wing(sweep: -0.40, raise: 0.16, twist: -0.16, cup: -0.34, hem: 0.20)
  }

  // MARK: Performance

  // Positive yaw and roll open toward the camera side, which is the bind
  // right for the partner and the bind left for a foe.
  private struct Moth {
    var keel = V(0, 0.22, 0)
    var body = V(0.08, 0.05, 0)
    var head = V(-0.04, 0, 0)
    var rump = V(-0.06, 0, 0)  // positive swings it out behind
    var bell: Float = 0  // fringe flared
    var full: Float = 0  // the belly after a meal
    var near = Wing(), far = Wing()
    var lid = SIMD2<Float>(0.08, 0)  // upper to about 0.9, lower to 1
    var wink: Float = 0
    var feel = SIMD2<Float>(0, 0)  // antennae, near and far, positive forward
    var part: Float = 0  // antennae apart
    var hold = SIMD4<Float>(repeating: 0)  // near hand, far hand, near foot, far foot: round to the front
    var lift = SIMD4<Float>(repeating: 0)  // the same four, raised
    var land: Float = 0
    var ascend: Float = 0
    var bump: Float = 0  // weights of the contact solve
    var slash: Float = 0
    var cuff: Float = 0
    var mark = V(0, 0.62, 2.12)

    mutating func both(_ to: Wing, _ w: Float) {
      near.pose(to, w)
      far.pose(to, w)
    }
    mutating func edit(_ change: (inout Wing) -> Void) {
      change(&near)
      change(&far)
    }
    mutating func shut(_ w: Float, _ smile: Float = 0) {
      lid += (SIMD2(0.90 - 0.30 * smile, 0.45 + 0.55 * smile) - lid) * w
    }

    // The motor. The haul forward is quicker than the way back, and the
    // egg jolts under it a quarter turn late.
    mutating func whirr(_ t: Float, _ power: Float, _ period: Float = 10) {
      guard power > 0.002 else { return }
      let a = 2 * .pi * t / period
      func stroke(_ a: Float) -> Float { sin(a + 0.42 * sin(a)) }
      let n = stroke(a), f = stroke(a - 0.22)
      near.sweep += (0.10 + 0.47 * n) * power
      far.sweep += (0.10 + 0.47 * f) * power
      near.raise += 0.07 * cos(a) * power
      far.raise += 0.07 * cos(a - 0.22) * power
      near.twist -= 0.13 * cos(a) * power
      far.twist -= 0.13 * cos(a - 0.22) * power
      keel.y += 0.016 * sin(a - 1.9) * power
      body.x += 0.018 * sin(a - 1.4) * power
      rump.x += 0.045 * sin(a - 2.6) * power
    }
    mutating func burst(_ t: Float, _ length: Float, _ power: Float) {
      whirr(t, pulse(t, -2, 3, length - 6, length + 7) * power, 8.6)
    }

    // Hops between stations in the air. x runs to the camera side.
    private static let stations: [(at: Float, to: V)] = [
      (0, V(0.02, 0.03, 0)), (58, V(0.13, 0.08, -0.04)), (84, V(0.07, -0.02, 0.05)),
      (158, V(-0.12, 0.05, 0.03)), (184, V(-0.06, 0.10, -0.05)), (262, V(0.03, -0.03, 0.02)), (330, V(0.02, 0.03, 0)),
    ]

    init(_ tick: Float, _ ally: Bool, _ quiet: Float) {
      let clock = tick + (ally ? 0 : 191)
      let t = clock.truncatingRemainder(dividingBy: 330)
      whirr(clock, 0.60)
      let all = Moth.stations
      for k in 0..<all.count - 1 {
        let u = t - all[k].at, stay = all[k + 1].at - all[k].at
        let previous = k == 0 ? all.count - 2 : k - 1
        let from = all[previous].to
        let hop = all[k].to - from
        guard u >= 0, u < stay else { continue }
        // Falls a little for as long as it stays, then has to catch it.
        keel += from + hop * smooth(u, 0, 11)
        keel.y -= 0.075 * smooth(u, 14, stay + 6)
        // Pick up the weight from the last hover, even across the loop.
        let held = all[previous + 1].at - all[previous].at
        let drop = 0.075 * smooth(held, 14, held + 6)
        keel.y -= drop * (1 - smooth(u, 0, 9)) * quiet
        let go = pulse(u, 0, 4, 6, 14), stop = pulse(u, 7, 13, 15, 29)
        let bank = simd_clamp(hop.x * 2.4, -0.34, 0.34)
        body.z -= bank * go - 0.62 * bank * stop
        head.z += bank * go - 0.62 * bank * stop
        body.x += 0.9 * hop.z * (go - 0.6 * stop) + 0.10 * go
        head.x -= 0.9 * hop.z * (go - 0.6 * stop) + 0.10 * go
        rump.z += 0.8 * bank * go - 1.1 * bank * stop
        rump.x += 0.16 * stop
        whirr(u, 0.55 * pulse(u, 0, 4, 11, 24), 10)
      }

      // Small business, one errand at a time.
      let m = clock.truncatingRemainder(dividingBy: 990)
      for k in [Float(44), 133, 142, 398, 612, 846] { shut(pulse(m, k, k + 2, k + 4, k + 9) * quiet) }
      // Tastes the air. The clubs turn one after the other and settle on it.
      let taste = pulse(m, 196, 208, 262, 280) * quiet
      feel += SIMD2(0.42 * sin((m - 196) * 0.21), 0.42 * sin((m - 196) * 0.21 - 1.7)) * pulse(m, 196, 208, 240, 252) * quiet
      feel += SIMD2(0.34, 0.26) * pulse(m, 244, 254, 264, 282) * quiet
      head += V(-0.10, 0.10, 0) * taste
      // Pulls the near club down and combs it with both near paws.
      let comb = pulse(m, 440, 456, 512, 530) * quiet
      let rake = sin((m - 452) * 0.33)
      feel.x += (0.95 + 0.10 * rake) * comb
      head += V(0.16, 0.05, 0.20 + 0.03 * rake) * comb
      hold += SIMD4(0.75 - 0.2 * rake, 0.25, 0.45, 0.1) * comb
      lift += SIMD4(0.95 + 0.30 * rake, 0.1, 0.55 - 0.3 * rake, 0) * comb
      lid += (SIMD2(0.46, 0.2) - lid) * comb
      // Nods off in the light, drops, and wakes with all six panels out.
      let doze = pulse(m, 668, 736, 744, 749) * quiet
      let jolt = pulse(m, 745, 750, 756, 778) * quiet
      lid += (SIMD2(0.72 + 0.14 * sin((m - 668) * 0.12), 0.1) - lid) * doze
      head += V(0.30, 0, 0.10) * doze - V(0.18, 0, 0) * jolt
      keel.y -= 0.10 * doze
      feel -= SIMD2(0.35, 0.35) * doze - SIMD2(0.30, 0.30) * jolt
      both(.flat, 0.55 * jolt)
      lid *= 1 - jolt
      bell += 0.35 * jolt
      hold -= SIMD4(repeating: 0.4) * jolt
      // A shiver from the clubs down to the fringe shakes the scales loose.
      let shiver = pulse(m, 890, 897, 916, 930) * quiet
      let run = sin(m * 1.35)
      body.z += 0.035 * run * shiver
      rump.z -= 0.10 * run * shiver
      bell += (0.22 + 0.08 * run) * shiver
      edit { $0.hem += 0.13 * run * shiver }
      shut(0.8 * shiver, 0.7)
    }

    // Out of the ball rolled up in its own wings, like something in a leaf.
    // They snap open, and the face behind them is already grinning.
    mutating func emerge(_ t: Float) {
      let packed = 1 - smooth(t, 6, 14)
      let bloom = pulse(t, 7, 14, 24, 40)
      both(.shield, packed)
      both(.flat, bloom)
      edit { $0.hem += 0.34 * pulse(t, 9, 14, 16, 28) }
      body += V(0.30, 0, 0) * packed - V(0.22, 0, 0) * bloom
      body.y -= 2 * .pi * (1 - smooth(t, -8, 13))
      head += V(0.24, 0, 0) * packed - V(0.10, 0, 0) * bloom
      rump.x += -0.55 * packed + 0.28 * bloom
      bell += 0.45 * bloom
      shut(1 - smooth(t, 10, 17))
      feel += SIMD2(0.8, 0.8) * packed - SIMD2(0.3, 0.3) * bloom
      part += 0.35 * bloom
      hold += SIMD4(repeating: 0.9) * packed - SIMD4(repeating: 0.5) * bloom
      keel.y += 0.09 * bloom - 0.13 * pulse(t, 26, 38, 40, 54)
      burst(t - 30, 26, 0.6)
    }

    // MARK: Contact moves

    // It flies at you as it flies at a lamp: two wrong turns, then straight
    // in with the top of its head.
    mutating func ram(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let left = pulse(t, 6, 14, 26, 34) * wait, right = pulse(t, 28, 36, 50, 60) * wait
      let ready = smooth(t, 54, 84) * wait
      let hurl = pulse(h, 0, touch * 0.8, touch, touch + 6)
      let bonk = pulse(h, touch - 2, touch, touch + 1, touch + 9)
      let off = pulse(h, touch + 2, touch + 9, touch + 13, touch + 27)
      whirr(t, 0.55 * wait, 8)
      keel += V(0.17, 0.10, -0.06) * left + V(-0.15, 0.03, -0.09) * right + V(0, 0.06, -0.05) * ready
      body += V(-0.10, 0, -0.26) * left + V(-0.06, 0, 0.26) * right + V(0.20, 0, 0) * ready
      head += V(0.05, 0, 0.24) * left + V(0.05, 0, -0.24) * right - V(0.12, 0, 0) * ready
      rump.x -= 0.30 * ready
      both(.dart, hurl)
      both(.brake, off)
      edit { $0.cup -= 0.34 * bonk; $0.hem -= 0.46 * bonk }
      body += (V(0.98, 0, 0) - body) * (0.94 * hurl)
      head += (V(0.12, 0, 0) - head) * hurl - V(0.24, 0, 0.05) * bonk
      body.x -= 0.46 * off
      rump.x += 0.44 * hurl - 0.72 * bonk - 0.20 * off  // the egg piles into its own head
      bell += 0.55 * bonk + 0.25 * off
      lid += SIMD2(0.30, 0.1) * ready
      shut(max(bonk, 0.7 * hurl))
      feel -= SIMD2(0.75, 0.75) * max(hurl, 0.4 * ready)
      feel += SIMD2(1.05, 0.90) * bonk
      hold += SIMD4(0.8, 0.8, 0.7, 0.7) * max(0.6 * ready, hurl) - SIMD4(repeating: 0.6) * off
      // Shakes the stars out on the way home.
      let shake = pulse(h, touch + 12, touch + 16, touch + 24, touch + 30) * live
      head.z += 0.20 * sin((h - touch) * 0.9) * shake
      burst(h - touch - 9, 20, 0.6 * live)
      bump = pulse(h, 0, touch, touch + 1, touch + 10)
      mark = V(0, 0.62, 2.12)
    }

    // Aerial Ace and every other blade. It winds up like a top and goes
    // round once, whole, with the near wing out as the edge.
    mutating func slice(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch * 0.6))
      let set = smooth(t, 12, 60) * wait
      let blade = pulse(h, 0, touch * 0.7, touch + 2, touch + 16)
      whirr(t, 0.42 * wait, 8)
      body += V(0.06, 0.62, 0.08) * set
      head += V(0, -0.46, -0.06) * set
      rump.y += 0.24 * set
      near.pose(Wing(sweep: 0.60, raise: 0.14, twist: -0.10, cup: 0.12), 0.8 * set)
      let round = -1.72 * smooth(h, 0, touch) - (2 * .pi - 1.72) * smooth(h, touch, touch + 21)
      body.y += round
      body.x += 0.92 * blade  // tipped over, so the wing comes round edge on like a saw
      head.y += 0.40 * blade * smooth(h, touch - 1, touch + 5)  // spots like a dancer
      near.pose(Wing(sweep: -0.42, raise: 0.02, twist: 0.05, cup: -0.10, hem: -0.05), blade)
      far.pose(Wing(sweep: 0.05, raise: 0.10), blade)
      edit { $0.cup += 0.22 * pulse(h, touch, touch + 3, touch + 6, touch + 16) }
      bell += 0.7 * pulse(h, touch - 2, touch + 4, touch + 12, touch + 24)
      lid += SIMD2(0.34, 0.1) * max(set, blade)
      feel -= SIMD2(0.35, 0.35) * blade
      part += 0.5 * pulse(h, touch, touch + 6, touch + 12, touch + 24)
      hold += SIMD4(repeating: 0.6) * max(0.5 * set, blade)
      burst(h - touch - 16, 18, 0.6 * live)
      slash = pulse(h, 0, touch, touch + 1, touch + 8)
      mark = V(0, 0.68, 2.20)
    }

    // Two paws down the near side, one after the other, and away.
    mutating func snatch(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let sneak = smooth(t, 10, 60) * wait
      let hit = pulse(h, 0, touch, touch + 2, touch + 10)
      let follow = pulse(h, touch + 1, touch + 5, touch + 7, touch + 15)
      whirr(t, 0.4 * wait, 8)
      body += V(0.10, 0.34, 0) * sneak + V(0.10, -0.86, -0.10) * hit + V(0, -0.50, -0.22) * follow
      head += V(0, -0.22, 0) * sneak + V(0, 0.50, 0.08) * hit + V(0, 0.30, 0.10) * follow
      hold += SIMD4(-0.55, 0.5, -0.4, 0.5) * sneak + SIMD4(0.35, 0.6, -0.2, 0.5) * hit
      lift += SIMD4(0.85, 0, 0.5, 0) * sneak + SIMD4(0.10, 0, 0.75, 0) * hit - SIMD4(0.7, 0, 0.15, 0) * follow
      both(.dart, 0.8 * hit)
      let back = pulse(h, touch + 5, touch + 11, touch + 14, touch + 27)
      both(.brake, 0.8 * back)
      body.x -= 0.20 * back
      lid += SIMD2(0.36, 0.2) * max(sneak, hit)
      feel -= SIMD2(0.4, 0.4) * hit
      rump += V(0.25, 0.30, 0) * hit
      bell += 0.3 * back
      burst(h - touch - 9, 20, 0.6 * live)
      cuff = pulse(h, 0, touch, touch + 1, touch + 9)
      mark = V(0, 0.66, 2.12)
    }

    // MARK: Drain, silk and scales

    // Reels the light in hand over hand, and the belly takes it in gulps
    // that travel down to the fringe.
    mutating func reel(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age
      let slow = b.move == .absorb  // damage arrives late here
      let gather = pulse(t, 3, 20, 25, 40) * live * (1 - smooth(h, 0, 6))
      let end: Float = slow ? 104 : 27
      let out = max(smooth(t, 24, 44), smooth(h, 0, 4)) * live * (1 - smooth(h, end, end + 10))
      both(.shut, 0.7 * gather)
      both(Wing(sweep: 0.20, raise: 0.12, cup: 0.10, hem: 0.08), 0.6 * out)
      whirr(t + h, 0.30 * out, 9)
      body += V(-0.14, 0, 0) * gather + V(0.16, 0, 0) * out
      head += V(0.10, 0, 0) * gather - V(0.10, 0, 0) * out
      feel += SIMD2(0.62, 0.56) * out - SIMD2(0.3, 0.3) * gather
      part -= 0.25 * out
      let pull = (t + h) * 0.23, n = sin(pull), f = sin(pull + .pi)
      hold += SIMD4(0.35 + 0.45 * n, 0.35 + 0.45 * f, 0.35 + 0.45 * f, 0.35 + 0.45 * n) * out
      lift += SIMD4(0.30 * cos(pull), -0.30 * cos(pull), -0.30 * cos(pull), 0.30 * cos(pull)) * out
      body.y += 0.05 * n * out
      lid += SIMD2(0.30, 0.3) * out
      let first: Float = slow ? 34 : 5, gap: Float = slow ? 20 : 7
      for k in 0..<3 {
        let u = h - first - gap * Float(k)
        let gulp = pulse(u, 0, 4, 5, 13) * live
        head.x -= 0.13 * gulp
        rump.x -= 0.22 * pulse(u, 5, 9, 11, 20) * live
        full += 0.55 * pulse(u, 3, 8, 10, 20) * live
        bell += 0.35 * pulse(u, 9, 13, 15, 24) * live
        shut(0.75 * gulp, 1)
      }
      let sated = pulse(h, end + 2, end + 9, end + 15, end + 27) * live
      full += 0.45 * sated
      shut(sated, 1)
      head += V(-0.10, 0, 0.12) * sated
      hold += SIMD4(0.8, 0.8, 0.6, 0.6) * sated  // pats what it ate
    }

    // Silk from the mouth. The whole front end writes a lazy eight.
    mutating func spin(_ t: Float, _ live: Float) {
      let gather = pulse(t, 8, 36, 48, 62) * live
      let out = pulse(t, 50, 66, 208, 246) * live
      let x = sin((t - 66) * 0.105) * out, y = sin((t - 66) * 0.21) * out
      body += V(-0.24, 0, 0) * gather + V(0.14, 0, 0) * out + V(0.03 * y, 0.10 * x, 0)
      head += V(-0.12, 0, 0) * gather + V(0.02, 0, 0) * out + V(0.11 * y, 0.30 * x, -0.06 * x)
      rump += V(-0.25, 0, 0) * gather + V(0.10 * y, -0.20 * x, 0)
      full += 0.6 * gather - 0.2 * out
      keel += V(0.05 * x, 0.02 * y, 0)
      whirr(t, 0.12 * out, 9)
      lid += SIMD2(0.26, 0.2) * max(gather, out)
      feel -= SIMD2(0.30 + 0.12 * x, 0.30 - 0.12 * x) * out
      hold += SIMD4(0.6 + 0.3 * x, 0.6 - 0.3 * x, 0.4 - 0.3 * x, 0.4 + 0.3 * x) * out
    }

    // Toxic, spores and every plain nuisance. It climbs, hangs over the
    // target and shakes itself out like a rug.
    mutating func dust(_ t: Float, _ live: Float) {
      let climb = pulse(t, 6, 40, 138, 172) * live
      let shake = pulse(t, 48, 58, 124, 146) * live
      let beat = sin(t * 1.12)
      whirr(t, 0.45 * climb * (1 - shake), 8)
      both(Wing(sweep: 0.02, raise: 0.10), 0.8 * shake)
      near.sweep += 0.17 * beat * shake
      far.sweep += 0.17 * sin(t * 1.12 - 0.5) * shake
      edit { $0.hem += 0.20 * sin(t * 1.12 - 1.2) * shake }
      keel += V(0, 0.19, 0.05) * climb
      body += V(0.44, 0, 0) * climb + V(0, 0.05 * beat, 0.07 * sin(t * 0.19)) * shake
      head += V(-0.24, 0, 0) * climb - V(0, 0.05 * beat, 0.07 * sin(t * 0.19)) * shake
      rump += V(0.18, 0, 0) * climb + V(0, 0, 0.20 * sin(t * 1.12 - 1.8)) * shake
      bell += (0.42 + 0.20 * beat) * shake
      lid += (SIMD2(0.42, 0.35) - lid) * climb
      feel += SIMD2(0.30 + 0.05 * beat, 0.30 - 0.05 * beat) * shake
      part += 0.3 * climb
      hold += SIMD4(-0.3, -0.3, -0.4, -0.4) * climb
      lift += SIMD4(0.25, 0.25, -0.2, -0.2) * climb
    }

    // Gust, Whirlwind, Silver Wind. It backs up, digs in and rows.
    mutating func gale(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (1 - smooth(h, 6, 24))
      var back: Float = 0, fore: Float = 0
      for (k, p) in [(Float(12), Float(1)), (37, 0.92), (56, 0.86), (75, 0.9)] {
        let gain = p * hold, wind: Float = k < 20 ? 22 : 9
        back += pulse(t, k, k + wind, k + wind + 2, k + wind + 8) * gain
        fore += pulse(t, k + wind + 2, k + wind + 8, k + wind + 9, k + wind + 17) * gain
      }
      both(Wing(sweep: 0.80, raise: 0.12, twist: -0.14, hem: 0.05), min(1, back))
      both(Wing(sweep: -0.50, raise: -0.02, twist: 0.20, cup: -0.46, hem: 0.24), min(1, fore))
      body += V(-0.26, 0, 0) * back + V(0.26, 0, 0) * fore
      head += V(0.18, 0, 0) * back - V(0.20, 0, 0) * fore
      keel += V(0, -0.05, 0.06) * back + V(0, 0.07, -0.13) * fore
      rump.x += -0.34 * back + 0.42 * fore
      bell += 0.4 * fore
      lid += SIMD2(0.32, 0.25) * max(back, fore)
      feel += SIMD2(0.4, 0.4) * back - SIMD2(0.55, 0.55) * fore
      self.hold += SIMD4(repeating: 0.6) * back - SIMD4(repeating: 0.4) * fore
      whirr(t, 0.45 * smooth(t, 96, 110) * hold, 8)
    }

    // MARK: Mind and light

    // Confusion, Psybeam, Psychic. The one time it holds still. The wings
    // open flat, two red rings beside two lamps of eyes, and only the clubs
    // and the rims tremble.
    mutating func gaze(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (b.status ? 1 : 1 - smooth(h, 12, 28))
      let veil = pulse(t, 3, 22, 32, 43) * hold
      let open = pulse(t, 33, 45, 400, 401) * hold
      let push = max(pulse(t, 46, 56, 60, 84) * hold, pulse(h, 0, 4, 9, 22) * live)
      let slow = sin((t - 40) * 0.062) * open, hum = sin(t * 1.4) * open
      both(.shield, 0.62 * veil)
      both(Wing(sweep: -0.42, raise: 0.14, cup: -0.08), 0.96 * open)
      near.raise += 0.10 * slow
      far.raise -= 0.10 * slow
      edit { $0.cup += -0.26 * push + 0.022 * hum; $0.hem += -0.20 * push + 0.03 * hum }
      body += V(0.12, 0, 0) * veil + (V(-0.02, 0, 0) - body) * open + V(0.14 * push, 0, 0.07 * slow)
      head += V(0.20, 0, 0) * veil + (V(0.10, 0, 0) - head) * open - V(0, 0, 0.10 * slow)
      keel += V(0, 0.08, 0) * open + V(0, 0, 0.07) * push
      rump += V(-0.20 * open + 0.15 * push, 0, 0)
      bell += 0.30 * open
      shut(veil)
      lid *= 1 - open
      feel += SIMD2(0.40, 0.40) * veil + SIMD2(0.30 + 0.04 * hum + 0.35 * push, 0.30 - 0.04 * hum + 0.35 * push) * open
      part += -0.3 * veil + 0.38 * open
      // Fingertips to the temples, as anyone would.
      self.hold += SIMD4(0.55, 0.55, 0.4, 0.4) * max(veil, open)
      lift += SIMD4(0.85, 0.85, 0.15, 0.15) * max(veil, open)
    }

    // Beams, bombs and balls. It packs the shot between belly and paws and
    // throws it off with everything it weighs.
    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let heavy = b.move == .solarBeam || b.move == .hyperBeam
      let fire: Float = heavy ? 74 : 45
      let hold = live * (1 - smooth(h, 9, 24))
      let fill = pulse(t, 3, fire - 12, fire - 5, fire + 3) * hold
      let flow = max(smooth(t, fire, fire + 9) * hold, pulse(h, 0, 4, 10, 21) * live)
      let jolt = pulse(t, fire - 1, fire + 4, fire + 6, fire + 21) * hold + pulse(h, 0, 4, 6, 18) * live
      let hum = sin(t * 0.92) * flow
      both(heavy ? .flat : Wing(sweep: 0.62, raise: 0.10), 0.9 * fill)
      both(Wing(sweep: -0.10, raise: 0.12, twist: -0.10, cup: -0.10), 0.7 * flow)
      edit { $0.sweep += 0.30 * jolt; $0.hem += 0.26 * jolt + 0.05 * hum }
      whirr(t, 0.32 * flow, 8)
      body += V(heavy ? -0.34 : -0.20, 0, 0) * fill + V(0.12 - 0.26 * jolt, 0, 0) * flow
      head += V(heavy ? -0.10 : 0.20, 0, 0) * fill - V(0.06, 0, 0) * flow
      rump.x += -0.58 * fill + 0.30 * jolt * flow
      full += 0.5 * fill
      bell += -0.10 * fill + 0.5 * jolt
      keel += V(0, 0.05, -0.05) * fill - V(0, 0, 0.11 * jolt) * flow
      shut(heavy ? 0.9 * fill : 0.4 * fill)
      lid += SIMD2(0.22, 0.2) * flow
      feel += SIMD2(0.6, 0.6) * fill - SIMD2(0.5, 0.5) * flow
      self.hold += SIMD4(0.95, 0.95, 0.8, 0.8) * fill - SIMD4(0.35, 0.35, 0.45, 0.45) * jolt
      lift -= SIMD4(0.35, 0.35, -0.35, -0.35) * fill
    }

    // Moonlight and its daytime cousins. The lamp it has been looking for
    // all its life. It turns its face up and goes to it, slowly for once.
    mutating func bathe(_ t: Float, _ live: Float) {
      let see = pulse(t, 8, 26, 44, 62) * live
      let rise = pulse(t, 34, 78, 144, 178) * live
      let still = pulse(t, 64, 88, 142, 166) * live
      whirr(t, -0.0 + 0.30 * rise * (1 - still), 8)
      feel += SIMD2(-0.35, -0.10) * see
      body += V(-0.22, 0, 0) * see + V(-0.52, 0, 0) * rise
      body.y += 2 * .pi * smooth(t, 50, 128)
      head += V(-0.24, 0, 0.12) * see - V(0.18, 0, 0) * rise
      keel.y += 0.24 * rise
      keel.x += 0.05 * sin((t - 60) * 0.07) * rise
      let breath = sin((t - 88) * 0.11) * still
      both(Wing(sweep: -0.34, raise: 0.18, cup: 0.06), still)
      edit { $0.sweep += 0.10 * breath; $0.hem -= 0.08 * breath }
      rump += V(-0.18 + 0.08 * breath, 0, 0) * rise
      bell += 0.35 * still
      lid *= 1 - see
      shut(still, 0.8)
      part += 0.42 * still
      hold -= SIMD4(repeating: 0.45) * still
      lift += SIMD4(0.45, 0.45, 0.1, 0.1) * still
    }

    // The old cocoon trick. Wings round the front, knees up, one hard
    // shudder, and it is a pod again.
    mutating func harden(_ t: Float, _ live: Float) {
      let pod = pulse(t, 8, 34, 142, 156) * live
      let set = pulse(t, 58, 64, 82, 104) * live
      let burst = pulse(t, 146, 158, 164, 184) * live
      let tremor = sin(t * 2.0) * set
      both(.shield, pod)
      edit { $0.cup -= 0.12 * set; $0.sweep += 0.01 * tremor }
      body += (V(0.10, 0, 0.022 * tremor) - body) * pod
      head += (V(0.22, 0, 0) - head) * pod
      rump.x -= 0.40 * pod
      bell -= 0.12 * pod
      keel.y -= 0.06 * pod
      shut(pod)
      feel += SIMD2(0.75, 0.75) * pod
      hold += SIMD4(repeating: 0.85) * pod
      both(.flat, burst)
      bell += 0.4 * burst
    }

    // Protect and the screens. The same wings, held open like two hands,
    // with a look over the top of them.
    mutating func screen(_ t: Float, _ live: Float) {
      let up = pulse(t, 6, 28, 148, 164) * live
      let struck = pulse(t, 86, 90, 93, 114) * live
      both(Wing(sweep: -0.52, raise: -0.05, twist: 0.04, cup: -1.0, hem: -0.25), up)
      edit { $0.cup += 0.30 * struck; $0.hem += 0.26 * struck }
      body.x += 0.12 * up - 0.24 * struck
      keel.z -= 0.10 * struck
      head += V(-0.06, 0, 0) * up + V(0.18, 0, 0) * struck
      rump.x += -0.18 * up - 0.24 * struck
      bell += 0.35 * struck
      lid += SIMD2(0.36, 0.25) * up
      shut(struck)
      feel += SIMD2(-0.20, -0.20) * up
      hold += SIMD4(0.6, 0.6, 0.4, 0.4) * up
      lift += SIMD4(0.35, 0.35, 0, 0) * up
      both(.brake, 0.6 * pulse(t, 150, 160, 165, 184) * live)
    }

    // Rest. Down on its belly in the grass with the wings laid back over
    // it like a roof, which is how a moth has always slept.
    mutating func roost(_ t: Float, _ live: Float) {
      let tip = smooth(t, 8, 34) * (1 - smooth(t, 160, 180)) * live
      let down = smooth(t, 16, 38) * (1 - smooth(t, 158, 178)) * live
      let sleep = pulse(t, 44, 62, 150, 162) * live
      let thud = pulse(t, 35, 38, 40, 52) * live
      land = down
      keel.y += 0.30 * pulse(t, 2, 10, 14, 34) * live
      let breath = sin((t - 60) * 0.098) * sleep
      body += (V(1.02, 0.10, 0) - body) * tip
      both(Wing(sweep: 0.30, raise: 0.03, cup: -0.03), tip)
      edit { $0.sweep += 0.035 * breath - 0.14 * thud; $0.hem -= 0.10 * thud }
      head += (V(-0.34, 0.10, 0.10) - head) * tip + V(0.04 * breath + 0.12 * thud, 0, 0)
      rump += (V(0.34, 0, 0) - rump) * tip + V(0.03 * breath, 0, 0)
      full += 0.16 * breath + 0.25 * thud
      bell += 0.4 * thud
      shut(max(sleep, 0.6 * tip), 0.4)
      feel -= SIMD2(0.62 - 0.04 * breath, 0.54 - 0.04 * breath) * tip
      hold += SIMD4(0.2, 0.2, 0.1, 0.1) * tip
      lift += SIMD4(0.35, 0.35, 0.3, 0.3) * tip
      feel.x += 0.30 * pulse(t, 104, 107, 109, 116) * live  // a dream
      burst(t - 158, 24, 0.7 * live)
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        // Cuts the motor, drops under it and rolls out the other side.
        let duck = pulse(b.age, 44, 60, 76, 94), out = pulse(b.age, 78, 92, 104, 132)
        both(.shut, 0.85 * duck)
        keel.y -= 0.16 * duck
        body += V(-0.10, 0, 0.52) * duck + V(0, 0.10, -0.26) * out
        head += V(-0.08, 0.10, -0.34) * duck + V(0, 0, 0.20) * out
        rump.z -= 0.30 * duck - 0.35 * out
        lid += SIMD2(0.35, 0.4) * out
        feel += SIMD2(-0.5, 0.4) * duck
        both(.flat, 0.5 * out)
        burst(b.age - 88, 26, 0.6)
        return
      }
      let h = b.impact
      let flinch = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 3, 6, 15), reel = pulse(h, 5, 12, 15, 29)
      // Too heavy to blow away. The middle goes back first, both ends wrap
      // round the blow, then the egg swings through like a bell clapper.
      both(Wing(sweep: 0.34, raise: 0.05), 0.5 * flinch)
      both(Wing(sweep: -0.44, raise: 0.10, twist: -0.10, cup: -0.70, hem: -0.42), max(hit, 0.5 * shove))
      near.pose(Wing(sweep: -0.12, raise: 0.30, cup: 0.16, hem: 0.16), reel)
      far.pose(Wing(sweep: 0.50, raise: -0.12, cup: 0.08, hem: 0.10), reel)
      body += V(-0.12, -0.06, 0) * flinch + V(-0.30, 0.16, 0.10) * hit + V(0.10, 0.22, 0.38) * reel
      body.x -= 0.16 * shove
      head += V(0.12, 0, 0) * flinch + V(0.40, 0.06, -0.16) * hit + V(-0.22, -0.10, -0.26) * reel
      rump += V(-0.20, 0, 0) * flinch + V(-0.62, 0, 0) * hit + V(0.36, 0, -0.42) * reel
      bell += 0.15 * flinch + 0.65 * hit + 0.3 * reel
      lid += SIMD2(0.18, 0.4) * flinch
      shut(min(1, max(hit, max(0.75 * reel, 0.8 * shove))), 0.3)
      feel += SIMD2(-0.5, -0.5) * (flinch + shove) + SIMD2(1.0, 0.85) * hit - SIMD2(0.5, 0.2) * reel
      hold += SIMD4(0.85, 0.85, 0.7, 0.7) * flinch - SIMD4(0.75, 0.75, 0.65, 0.65) * hit
      lift += SIMD4(0.2, 0.2, 0.1, 0.1) * flinch + SIMD4(0.4, 0.7, -0.4, -0.2) * hit
      guard b.knockout else {
        burst(h - 14, 24, 0.75 * live)
        return
      }
      // The motor coughs twice and stops. It goes over backward and lands
      // the way beetles and moths do, legs up, on its own open wings.
      whirr(h, 0.7 * pulse(h, 5, 8, 9, 12) + 0.5 * pulse(h, 13, 15, 15, 18), 6)
      let tip = smooth(h, 8, 25), flat = smooth(h, 14, 26)
      let puff = pulse(h, 24, 27, 28, 37), sigh = pulse(h, 38, 45, 48, 60)
      land = smooth(h, 11, 25)
      ascend = 0.57 * smooth(h, 33, 78)
      body += (V(-1.64, 0.16, 0.05) - body) * tip
      body.x += 0.06 * puff
      head += (V(0.08, 0.18, 0.10) - head) * tip - V(0.10, 0, 0) * puff
      rump += (V(-0.12, 0, 0.04) - rump) * tip - V(0.26, 0, 0) * puff
      both(Wing(sweep: -0.46, raise: 0.02), flat)
      edit { $0.cup -= 0.18 * puff; $0.hem -= 0.14 * puff }
      full += 0.20 * puff - 0.18 * sigh
      bell += 0.35 * puff
      shut(max(hit, smooth(h, 6, 16)))
      feel += (SIMD2(-0.10, -0.30) - feel) * flat
      part += 0.35 * flat
      let curl = smooth(h, 26, 48)
      let kick = pulse(h, 31, 33, 34, 38) + 0.7 * pulse(h, 41, 43, 44, 48)
      hold += (SIMD4(0.10, 0.30, 0.05, 0.25) + SIMD4(0.65, 0.5, 0.6, 0.45) * curl - hold) * tip
      hold -= SIMD4(0.45, 0.2, 0.1, 0.4) * kick
      lift += (SIMD4(0.35, 0.15, -0.15, 0.05) * (1 - curl) - lift) * tip
    }

    // Twice round an invisible lamp, then it stops dead and gloats.
    mutating func triumph(_ t: Float, _ live: Float) {
      let lap = pulse(t, 2, 9, 32, 41) * live
      let show = pulse(t, 34, 42, 64, 77) * live
      let a = 4 * .pi * smooth(t, 2, 40)
      keel += V(0.30 * sin(a), 0.16 + 0.05 * sin(a * 0.5), 0.24 * (cos(a) - 1) * 0.6) * lap
      body += V(0.16, 0.30 * cos(a), -0.34) * lap
      head += V(-0.10, 0, 0.24) * lap
      rump.z += 0.34 * lap
      whirr(t, 0.55 * lap, 7.6)
      feel -= SIMD2(0.4, 0.4) * lap
      lid += SIMD2(0.2, 0.5) * lap
      let clap = sin((t - 38) * 0.74) * show, sway = sin((t - 38) * 0.37) * show
      keel.y += (0.08 + 0.03 * abs(clap)) * show
      both(Wing(sweep: -0.36, raise: 0.20), show)
      edit { $0.cup += 0.22 * pulse(t, 36, 42, 43, 52) * live + 0.04 * clap; $0.hem += 0.26 * pulse(t, 37, 43, 44, 54) * live }
      body += V(-0.16, 0, 0.09 * sway) * show
      head += V(0.04, 0.06, -0.13 * sway) * show
      rump.z -= 0.30 * sway
      bell += (0.35 + 0.12 * clap) * show
      lid += (SIMD2(0.44, 0.75) - lid) * show
      feel += SIMD2(0.30 * sway, -0.30 * sway)
      part += 0.40 * show
      hold += SIMD4(0.45 + 0.45 * clap, 0.45 + 0.45 * clap, 0.45 - 0.45 * clap, 0.45 - 0.45 * clap) * show
      lift += SIMD4(0.45, 0.45, 0.15, 0.15) * show
    }
  }

  // MARK: Timing

  // Ticks between the HP write and the visible blow in each move's file.
  private static func touch(_ b: BattleBeat) -> Float {
    let t = b.performanceAge
    func late(_ ticks: Float, _ a: Float, _ c: Float, _ end: Float) -> Float {
      (ticks * (1 - smooth(t, a, c) * (1 - smooth(t, end, end + 47)))).rounded()
    }
    switch b.move {
    case .bite: return 4
    case .peck: return 4 + late(7, 26, 73, 216)
    case .fly: return 8 + late(5, 27, 69, 215)
    case .wingAttack: return 5 + late(4, 20, 88, 216)
    case .aerialAce: return 5 + late(5, 20, 68, 216)
    case .pursuit: return 7 + late(3, 32, 81, 211)
    case .facade: return 7
    case .headbutt: return 6
    default: return 3
    }
  }

  // The announcement clock stops when the result lands. Step back along
  // the result first, then along the announcement.
  private static func rewind(_ beat: BattleBeat?, _ ticks: Float) -> BattleBeat? {
    guard var b = beat, ticks > 0 else { return beat }
    if let c = b.contact {
      b.contact = c >= ticks ? c - ticks : nil
      b.age -= max(0, ticks - c)
    } else {
      b.age -= ticks
    }
    return b
  }

  private static func perform(_ event: Encounter, _ ally: Bool, _ lag: Float) -> (Moth, Pose) {
    let actor: Float = ally ? 1 : -1
    let beat = event.inBattle ? rewind(event.shot, lag) : nil
    let cheer = event.inBattle && ally ? max(0, (event.finish?.cheer ?? 0) - lag) : 0
    var stage = Pose(position: .zero, yaw: 0)
    var live: Float = 0, busy = pulse(cheer, 0, 6, 62, 78)
    if let b = beat {
      b.apply(&stage, actor: actor)
      let length: Float = b.status ? b.statusDuration : b.move == .absorb ? 426
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : 264
      live = b.missed ? 1 - b.resolve : 1 - smooth(b.age, length - 40, length - 2)
      if b.side == actor || !b.targetsSelf {
        let out: Float = b.knockout && b.side != actor ? 1
          : 1 - smooth(b.impact, b.move == .absorb ? 108 : 26, b.move == .absorb ? 133 : 37)
        busy = max(busy, max(smooth(b.age, 0, 18) * live, smooth(b.impact, 0, 4)) * out)
      }
    }
    var p = Moth(Float(event.tick) - lag, ally, 1 - busy)
    if let b = beat {
      if b.side == actor {
        let t = b.status ? b.age * 215 / max(1, b.statusDuration) : b.age
        switch b.move.rawValue {
        case "absorb", "mega drain", "giga drain", "leech life": p.reel(b, live)
        case "string shot", "spider web": p.spin(b.age, live)
        case "gust", "twister", "whirlwind", "silver wind", "air cutter", "razor wind": p.gale(b, live)
        case "confusion", "psybeam", "psychic", "hypnosis", "confuse ray", "supersonic", "skill swap": p.gaze(b, live)
        case "aerial ace", "wing attack", "steel wing", "cut", "fury cutter", "false swipe": p.slice(b, touch(b), live)
        case "thief", "knock off", "pursuit", "covet", "scratch":
          if b.ranged { p.cast(b, live) } else { p.snatch(b, touch(b), live) }
        case "moonlight", "morning sun", "synthesis", "sunny day", "rain dance": p.bathe(t, live)
        case "harden", "defense curl", "bide", "endure": p.harden(t, live)
        case "protect", "detect", "safeguard", "light screen", "reflect": p.screen(t, live)
        case "rest", "recover", "refresh", "sleep talk", "snore": p.roost(t, live)
        default:
          if b.status { p.dust(t, live) }
          else if b.ranged { p.cast(b, live) }
          else { p.ram(b, touch(b), live) }
        }
        if b.knockout { p.triumph(b.impact - 30, (1 - smooth(b.impact, 78, 90)) * (1 - smooth(cheer, 0, 6))) }
      } else if !b.targetsSelf {
        p.defend(b, live)
      }
    } else if event.inBattle {
      if ally, event.sending { p.emerge(event.throwTime - 74 - lag) }
      if !ally, let t = event.foeThrow, t >= 32 { p.emerge(Float(t) - 52 - lag) }
    }
    if cheer > 0 { p.triumph(cheer, 1) }
    if !ally, event.inBattle, event.finish?.won == false {
      // Hold the field for as long as the message box is open.
      let proud = beat.map { smooth($0.impact, 90, 108) } ?? 1
      let t = (Float(event.tick) - lag).truncatingRemainder(dividingBy: 196)
      p.triumph(t - 71, proud)
    }
    return (p, stage)
  }

  // MARK: Solve

  private struct Still {  // where the body was a moment ago
    var root = V.zero
    var near: Float = 0, far: Float = 0  // sweeps, for everything that trails
  }
  private static func still(_ p: Moth, _ s: Pose, _ yaw: Float, _ near: Float, _ pivot: V) -> Still {
    let along = V(dot(s.position, SIMD2(cos(yaw), -sin(yaw))), s.lift,
      dot(s.position, SIMD2(sin(yaw), cos(yaw))))
    return Still(root: along + turn(s.tilt, s.yaw).act(pivot + p.keel * V(near, 1, 1)),
      near: p.near.sweep, far: p.far.sweep)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 42, joints[0].name == "Thorax", joints[3].name == "Head",
      joints[8].name == "LBrow", joints[28].name == "LFore", joints[41].name == "RTail"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let ally = species == event.ally.species
    let near: Float = ally ? -1 : 1
    let yaw: Float = ally ? 2.215 : -0.927
    let (p, stage) = perform(event, ally, 0)
    let trail = lags.map { lag -> Still in
      let (q, s) = perform(event, ally, lag)
      return still(q, s, yaw, near, joints[0].pivot)
    }
    return solve(joints, p, stage, near, still(p, stage, yaw, near, joints[0].pivot), trail)
  }
  private static let lags: [Float] = [1.5, 3, 5, 7.5]

  private static func solve(
    _ j: [RescueJoint], _ p: Moth, _ stage: Pose, _ near: Float, _ now: Still, _ trail: [Still]
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    func set(_ i: Int, _ q: Q, _ at: V) {
      var a = M(q)
      a.columns.3 = SIMD4(at - q.act(j[i].pivot), 1)
      m[i] = a
    }
    func limit(_ x: Float, _ a: Float) -> Float { a * tanh(x / a) }
    // Everything loose reads the real path of the body, stage travel and
    // all, seen from the actor's own frame before the stage turns it.
    let frame = turn(stage.tilt, stage.yaw)
    let flow = trail.indices.map { i -> V in frame.inverse.act(now.root - trail[i].root) / lags[i] }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, limit: Float) -> Q {
      let a = q.act(normalize(rest))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return Q(from: a, to: normalize(a - push)) * q
    }

    let airy = 1 - min(1, p.land)
    let body = turn(p.body * mirror)
    set(0, body, j[0].pivot + p.keel * V(near, 1, 1))
    let rump = simd_clamp(p.rump, V(-0.95, -0.4, -0.6), V(0.62, 0.4, 0.6)) * mirror
    let belly = drag(body * turn(0.45 * rump), V(0, -1, 0), flow[1], 1.2 * airy, limit: 0.13)
    set(1, belly, point(0, j[1].pivot))
    let seat = drag(belly * turn(0.55 * rump), V(0, -1, 0), flow[2], 1.6 * airy, limit: 0.18)
    set(2, seat, point(1, j[2].pivot))
    let head = body * turn(simd_clamp(p.head, V(-0.46, -0.55, -0.40), V(0.40, 0.55, 0.40)) * mirror)
    set(3, head, point(0, j[3].pivot))
    // The rolls swell sideways and forward, never into the wings.
    let swell = 0.085 * limit(p.full, 1.4)
    if abs(swell) > 0.001 {
      for (i, k) in [(1, Float(1)), (2, Float(0.75))] {
        var grow = matrix_identity_float4x4
        let c = V(0, 0, j[i].pivot.z - 0.10), s = V(1 + swell * k, 1, 1 + swell * k)
        grow.columns.0.x = s.x
        grow.columns.2.z = s.z
        grow.columns.3 = SIMD4(c - c * s, 1)
        m[i] = m[i] * grow
      }
    }
    // The fringe: four petals, front, left, back, right.
    let bell = simd_clamp(p.bell, -0.12, 0.75)
    for (k, open) in [turn(-bell), turn(0, 0, bell), turn(bell), turn(0, 0, -bell)].enumerated() {
      let q = drag(seat * open, V(0, -1, 0), flow[3], 2.6 * airy, limit: 0.34)
      set(4 + k, q, point(2, j[4 + k].pivot))
    }

    for (n, s) in [Float(1), -1].enumerated() {
      let mine = s == near
      // Lids run along the curve of the eye. The brow goes down whole until
      // the short end is closed, then the upper lid finishes.
      var lid = simd_clamp(p.lid, SIMD2(0, 0), SIMD2(0.90, 1))
      if mine { lid += (SIMD2(0.90, 0.6) - lid) * min(1, max(0, p.wink)) }
      let rail = V(0.7314, 0, -s * 0.6820)
      let i = 8 + 3 * n
      let brow = head * Q(angle: 1.02 * min(lid.x, 0.42), axis: rail)
      set(i, brow, point(3, j[i].pivot))
      set(i + 1, brow * Q(angle: 1.02 * max(0, lid.x - 0.42), axis: rail), point(3, j[i].pivot))
      set(i + 2, head * Q(angle: -0.20 * lid.y, axis: rail), point(3, j[i].pivot))
      // Clubs are heavy at the end. Each link gives a little more.
      let lean = mine ? p.feel.x : p.feel.y
      var a = head
      for k in 0..<3 {
        let i = 14 + 3 * n + k
        a = a * turn(lean * [0.44, 0.34, 0.28][k], 0, -s * p.part * [0.45, 0.2, 0.1][k])
        a = drag(a, V(s * 0.48, 0.88, 0), flow[k + 1], 0.8 + 0.6 * Float(k), limit: 0.07 + 0.05 * Float(k))
        set(i, a, k == 0 ? point(3, j[i].pivot) : point(i - 1, j[i].pivot))
      }
      // Paws. Stubs with one bend, so they work in small gestures.
      for (row, i) in [20 + 2 * n, 24 + 2 * n].enumerated() {
        let k = 2 * row + (mine ? 0 : 1)
        let hold = simd_clamp(p.hold[k], -0.8, 1.05), lift = simd_clamp(p.lift[k], -0.8, 1.2)
        let q = drag(body * turn(0, -s * 0.52 * hold, s * 0.52 * lift), V(s * 0.8, 0.1, 0.55), flow[1], 0.9 * airy,
          limit: 0.12)
        set(i, q, point(0, j[i].pivot))
        let tip = drag(q * turn(0, -s * 0.50 * hold, s * 0.42 * lift), V(s * 0.8, 0.1, 0.55), flow[2], 1.5 * airy,
          limit: 0.20)
        set(i + 1, tip, point(i, j[i + 1].pivot))
      }
    }

    func sail(_ first: Int, _ s: Float, _ hoist: Float) {
      let w = s == near ? p.near : p.far
      func past(_ k: Int) -> Float { s == near ? trail[k].near : trail[k].far }
      // Aft it stops on its twin. Forward it eases to a stop at the back.
      let ahead = -0.40 - w.sweep, behind = w.sweep - 0.66
      let sweep = ahead > 0 ? -0.40 - limit(ahead, 0.15) : behind > 0 ? 0.66 + limit(behind, 0.20) : w.sweep
      // Late parts still travel toward where the root was.
      let late1 = past(1) - w.sweep, late2 = past(2) - past(1), late3 = past(3) - past(2)
      let room = 0.03 + 0.9 * max(0, 0.80 - sweep)  // no bending through the twin
      func aft(_ x: Float) -> Float { x > 0 ? room * tanh(x / max(0.03, room)) : x }
      let upper = aft(w.cup + limit(0.42 * late1, 0.34))
      let tipped = aft(w.cup + limit(0.42 * late1 + 0.30 * late2, 0.42))
      let lower = aft(0.55 * w.cup + w.hem + limit(0.36 * late1 + 0.30 * late2, 0.42))
      let tail = aft(0.15 * w.cup + 0.9 * w.hem + limit(0.24 * late1 + 0.34 * late2 + 0.30 * late3, 0.40))
      let hinge = V(s * 0.0097, -0.945, -0.327)
      let foreFace = V(s * 0.5, 0, 0.866), hindFace = normalize(V(s * 0.32, -0.295, 0.90))
      let foreOut = V(s * 0.866, 0, -0.5)
      let hindOut = normalize(V(s * 0.75, -0.52, -0.41)), tailOut = normalize(V(s * 0.17, -0.92, -0.36))
      func bend(_ out: V, _ front: V, _ angle: Float) -> Q { Q(angle: angle, axis: normalize(cross(out, -front))) }
      let root = body * Q(angle: -s * sweep, axis: hinge)
        * Q(angle: s * (w.raise + hoist), axis: normalize(foreFace + hindFace)) * Q(angle: w.twist * s, axis: foreOut * s)
      let shoulder = point(0, j[first].pivot)
      set(first, root, shoulder)
      let mid = root * bend(foreOut, foreFace, 0.46 * upper)
      set(first + 1, mid, point(first, j[first + 1].pivot))
      set(first + 2, mid * bend(foreOut, foreFace, 0.54 * tipped), point(first + 1, j[first + 2].pivot))
      let panel = root * bend(hindOut, hindFace, 0.80 * lower)
      set(first + 3, panel, point(first, j[first + 3].pivot))
      set(first + 4, root, shoulder)
      set(first + 5, panel, point(first + 4, j[first + 5].pivot))
      set(first + 6, root * bend(tailOut, hindFace, 0.80 * tail), point(first + 4, j[first + 6].pivot))
    }
    sail(28, 1, 0)
    sail(35, -1, 0)

    // Meet the target exactly, whatever frame the result arrived on.
    var shift = V.zero
    func reach(_ tip: V, _ weight: Float) {
      guard weight > 0 else { return }
      let at = now.root + frame.act(tip - (j[0].pivot + p.keel * V(near, 1, 1)))
      shift += (p.mark - at) * weight
    }
    if p.bump > 0 { reach(point(3, j.surface.dustoxBrow(or: j[3].pivot)), p.bump) }
    let hand = near > 0 ? 21 : 23
    if p.cuff > 0 { reach(point(hand, j.surface.end(hand, from: j[hand].pivot)), p.cuff) }
    let wing = near > 0 ? 30 : 37
    if p.slash > 0 {
      reach(point(wing, j.surface.tip(wing, toward: V(near, 0, 0), or: j[wing].pivot)), p.slash)
    }
    let vertical = frame.inverse.act(V(0, 1, 0))

    // A wing that would brush the turf swings up from its own shoulder.
    if airy > 0 {
      for (first, s) in [(28, Float(1)), (35, Float(-1))] {
        var hoist: Float = 0
        for _ in 0..<5 {
          guard let bottom = j.surface.lowest(m, first...(first + 6), up: vertical) else { break }
          let at = frame.act(bottom)
          let low = at.y + max(0, stage.lift) + shift.y
          guard low < 0.0199 else { break }
          let r = at - frame.act(point(0, j[first].pivot))
          let arm = max(0.45, (r.x * r.x + r.z * r.z).squareRoot())
          hoist = min(0.7, hoist + min(0.35, (0.02 - low) / arm) * airy)
          sail(first, s, hoist)
        }
      }
    }
    // In the air it is only kept out of the ground. On the ground the
    // lowest curve sits exactly on it.
    var low = j.surface.low(m, 0...(airy < 1 ? 41 : 27), up: vertical)
    low += max(0, stage.lift) + shift.y - p.ascend
    let clear = max(0, 0.004 - low)
    shift.y += clear + (-low - clear) * min(1, p.land)
    var space = matrix_identity_float4x4
    space.columns.3 = SIMD4(frame.inverse.act(shift), 1)
    return m.map { space * $0 }
  }

}
