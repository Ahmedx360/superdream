import simd

extension RigSurface {
  // The digging claw is the second link. The hind foot has a separate
  // third joint. Plant the sole under the center of grip.
  fileprivate func nincadaPad(_ first: Int, hind: Bool, pivots: [V]) -> V {
    let bone = first + (hind ? 2 : 1)
    return tip(bone, toward: V(0, -1, 0), or: pivots[bone])
  }
}

// National 290, species 301. A digger that has spent years in the dark. It
// hears with its feet and sees with its feelers, so it holds dead still, taps
// the ground, snaps its head to a new bearing and holds still again. The two
// green buds buzz when it is excited, and it has not yet learned that they
// cannot lift it. Every claw stands where it was put until it is picked up.
// Joint order comes from skin290. +X is its own left, +Z leaves the face.
enum NincadaRig {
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
  private static func mix(_ a: V, _ b: V, _ t: Float) -> V { a + (b - a) * t }

  // MARK: Performance

  // Sideways values open toward the camera side, which is the bind right for
  // the partner and the bind left for a foe. Limbs run near, far.
  private struct Bug {
    var keel = V(0, -0.055, 0)
    var body = V.zero  // positive pitch is nose down
    var head = V.zero
    var curl = V.zero  // whole abdomen, positive pitch lifts the tail
    var tail: Float = 0
    var feel = [V.zero, V.zero]  // up, apart, bend
    var wing = [V.zero, V.zero]  // up, back, flex
    var buzz: Float = 0
    var claw = [V.zero, V.zero]  // offset of the tip: out, up, forward
    var foot = [V.zero, V.zero]
    var loose = SIMD4<Float>(repeating: 0)  // near claw, far claw, near foot, far foot: off the ground
    var grip = [Float(0), 0]  // pull of the contact target on each claw
    var aim = [V.zero, V.zero]
    var bump: Float = 0  // head to target
    var glue: Float = 0.8  // how much of the stage's lift the legs refuse
    var level: Float = 0.45
    var land: Float = 0
    var ascend: Float = 0

    mutating func raise(_ v: V, _ w: Float) { for i in 0..<2 { claw[i] += v * w; loose[i] = max(loose[i], min(1, w)) } }
    mutating func perk(_ v: V, _ w: Float) { for i in 0..<2 { feel[i] += v * w } }
    mutating func spread(_ v: V, _ w: Float) { for i in 0..<2 { wing[i] += v * w } }
    // Front end up, abdomen left lying where it was.
    mutating func rear(_ a: Float) {
      body.x -= a
      curl.x += 0.86 * a
      tail += 0.20 * a
      keel.y += 0.24 * a
    }

    // A bearing to listen on, held, then the next. x yaw, y pitch, z cock.
    private static let bearings: [(at: Float, to: V)] = [
      (0, V(0.10, 0.02, 0)), (74, V(0.34, -0.04, 0.10)), (118, V(0.28, 0.12, -0.14)), (190, V(-0.16, 0.02, 0.05)),
      (236, V(-0.24, -0.10, -0.10)), (300, V(0.06, 0.16, 0)), (392, V(0.22, 0.02, 0.17)), (452, V(0.10, 0.02, 0)),
    ]

    init(_ tick: Float, _ ally: Bool, _ quiet: Float) {
      let clock = tick + (ally ? 0 : 223)
      let t = clock.truncatingRemainder(dividingBy: 452)
      let all = Bug.bearings
      for k in 0..<all.count - 1 where t >= all[k].at && t < all[k + 1].at {
        let from = all[(k + all.count - 2) % (all.count - 1)].to, u = t - all[k].at
        let now = Self.settle(from, all[k].to, u)
        head += V(now.y, now.x, now.z) * quiet
        // The shell follows the ear, late and a quarter as far.
        let late = Self.settle(from, all[k].to, u - 7)
        body += V(0.10 * late.y, 0.20 * late.x, 0.16 * late.z) * quiet
        keel.x += 0.09 * late.x * quiet
        perk(V(0.16, 0.05, 0), pulse(u, 0, 3, 5, 16) * quiet)
      }
      // The abdomen pumps air in threes and then rests.
      let b = clock.truncatingRemainder(dividingBy: 142)
      let pump = pulse(b, 0, 9, 11, 26) + 0.8 * pulse(b, 24, 33, 35, 50) + 0.55 * pulse(b, 48, 57, 59, 78)
      curl.x += 0.050 * pump - 0.018
      tail += 0.085 * pump
      keel.y += 0.012 * pump

      let m = clock.truncatingRemainder(dividingBy: 1130)
      func on(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float { pulse(m, a, b, c, d) * quiet }
      // Reads the ground, one feeler and then the other.
      for (k, i) in [(Float(30), 0), (43, 0), (66, 1), (214, 1), (226, 0), (560, 0), (571, 1), (986, 1), (998, 0)] {
        feel[i] += V(-0.40, 0.03, -0.12) * on(k, k + 4, k + 6, k + 12)
      }
      // Tries the soil: three slow rakes with the near claw.
      let dig = on(318, 334, 402, 420)
      if dig > 0 {
        // Reach once, then lift clear before returning. The shell trails the claw.
        let stroke = min(75, max(0, m - 330)).truncatingRemainder(dividingBy: 25)
        let pull = smooth(stroke, 2.5, 15.5)
        let back = pull - smooth(stroke, 18, 25)
        let up = pulse(stroke, 15, 18.5, 21, 25)
        let reach = 0.22 - 0.42 * pull + 0.42 * smooth(stroke, 16, 24)
        claw[0] += V(-0.04, 0.30 * up + 0.008, reach) * dig
        keel += V(-0.05, -0.05, 0.02 - 0.06 * back) * dig
        body += V(0.09, 0.05 - 0.05 * back, 0.05) * dig
        head += V(0.18 + 0.05 * back, 0.12, 0.08) * dig
        feel[0] += V(0.24, 0.10, 0) * dig
      }
      // The buds itch. It gets up on its toes, buzzes with all its might and
      // comes down again exactly where it was.
      let wish = on(664, 690, 742, 750), flop = on(746, 752, 755, 778)
      buzz += wish
      spread(V(0.42, -0.30, 0), wish)
      spread(V(-0.40, 0.25, 0), flop)
      keel.y += 0.115 * wish - 0.11 * flop
      body.x -= 0.10 * wish - 0.07 * flop
      head += V(-0.14, 0, 0) * wish + V(0.24, 0, 0.06) * flop
      perk(V(0.45, 0.16, 0), wish)
      perk(V(-0.22, 0.10, 0), flop)
      tail -= 0.10 * wish
      // Draws the far feeler through the crook of the far claw.
      let comb = on(862, 882, 930, 948)
      let pull = sin((m - 878) * 0.13)
      claw[1] += V(-0.40, 0.42 + 0.05 * pull, 0.10 + 0.13 * pull) * comb
      loose[1] = max(loose[1], comb)
      feel[1] += V(-0.10 + 0.05 * pull, 0.18, -0.20 * pull) * comb
      head += V(0.10, -0.16, -0.17 - 0.03 * pull) * comb
      body += V(0.03, 0, 0.05) * comb
      keel.x += 0.07 * comb
    }
    private static func settle(_ a: V, _ b: V, _ u: Float) -> V {
      a + (b - a) * (smooth(u, 0, 6) + 0.10 * sin(.pi * smooth(u, 5, 17)))
    }

    // Tumbles out balled up, hits the ground with all four and is listening
    // before the dust is down.
    mutating func emerge(_ t: Float) {
      let ball = 1 - smooth(t, 4, 15)
      let squash = pulse(t, 13, 17, 19, 32), up = pulse(t, 26, 36, 46, 62)
      keel.y += 0.75 * (1 - smooth(t, 2, 15)) - 0.17 * squash
      body.x += -2 * .pi * (1 - smooth(t, -10, 13)) + 0.06 * squash
      curl.x -= 0.62 * ball - 0.10 * squash
      tail -= 0.3 * ball
      head += V(0.42, 0, 0) * ball + V(0.10, 0, 0) * squash - V(0.14, 0, -0.16) * up
      loose = simd_max(loose, SIMD4(repeating: 1 - smooth(t, 10, 15)))
      for i in 0..<2 { claw[i] += V(-0.26, 0.18, -0.34) * ball; foot[i] += V(-0.30, 0.12, 0.30) * ball }
      raise(V.zero, 0)
      perk(V(-0.5, -0.1, -0.3), ball)
      perk(V(0.55, 0.28, 0.1), up)
      perk(V(-0.25, 0.2, 0), squash)
      buzz += 0.8 * up
      spread(V(0.40, -0.25, 0), up)
      spread(V(-0.30, 0.55, 0), ball)
    }

    // MARK: Contact moves

    // It has one door ram and it is the front of its own skull.
    mutating func ram(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let sink = pulse(t, 14, 58, 88, 122) * wait, run = smooth(t, 104, 150) * wait
      let paw = pulse(t, 34, 42, 46, 54) + pulse(t, 54, 62, 66, 74)
      let hit = pulse(h, 0, touch, touch + 1, touch + 10), off = pulse(h, touch + 4, touch + 11, touch + 14, touch + 28) * live
      keel += V(0, -0.15, -0.24) * sink + V(0, -0.08, -0.12) * run + V(0, 0.05, 0) * hit
      body.x += 0.15 * sink + 0.06 * run + 0.12 * hit - 0.18 * off
      glue = 0.45
      raise(V(0.10, 0.16, -0.22), hit)
      raise(V(0.12, 0.30, 0.16), pulse(h, touch + 5, touch + 9, touch + 11, touch + 18) * live)
      head.x += 0.20 * sink + 0.30 * run + 0.44 * hit - 0.36 * off
      curl.x += 0.10 * sink - 0.18 * run + 0.34 * hit - 0.10 * off
      tail += 0.20 * sink + 0.30 * hit
      claw[0] += V(0, 0.02 + 0.16 * sin(.pi * smooth(t, 34, 54)), 0.16 - 0.34 * smooth(t, 42, 52)) * (paw * wait)
      perk(V(2.1, 0.40, 0.2), max(sink * 0.45, smooth(t, 104, 150) * live * (1 - smooth(h, touch + 8, touch + 18))))
      perk(V(0.35, 0.25, 0.2), hit)
      perk(V(-0.30, 0.10, -0.2), off)
      spread(V(0.10, 0.62, 0), max(run, hit))
      spread(V(0.45, -0.3, 0), off)
      buzz += 0.5 * sink + 0.7 * off
      // Rattles the stars out on the way home.
      head.z += 0.22 * sin((h - touch) * 0.95) * pulse(h, touch + 12, touch + 15, touch + 22, touch + 30) * live
      bump = pulse(h, 0, touch, touch + 1, touch + 9)
    }

    // Scratch and its family. Up on the hind legs, one claw across the
    // target and the other straight after it.
    mutating func rake(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let open = pulse(t, 18, 58, 88, 110) * wait, up = smooth(t, 92, 132) * wait
      let one = pulse(h, 0, touch - 1, touch + 4, touch + 10), two = pulse(h, touch + 2, touch + 6, touch + 9, touch + 15)
      let drive = pulse(h, 0, touch, touch + 7, touch + 17)
      keel += V(0, -0.08, -0.07) * open + V(0, 0.02, 0) * up + V(0, 0, 0.05) * drive
      rear(0.40 * up + 0.26 * drive)
      claw[0] += V(0.18, 0.16, -0.06) * open + V(0.16, 0.62, -0.04) * up
      claw[1] += V(0.04, 0.34, 0.10) * up + V(0.10, 0.60, 0.12) * one
      loose[0] = max(open, max(up, max(one, two)))
      loose[1] = max(up, max(one, two))
      body.y += 0.16 * open + 0.22 * up - 0.30 * one + 0.26 * two
      body.z += 0.08 * up - 0.14 * one + 0.12 * two
      head += V(0.10, -0.14, 0) * open + V(0.30, -0.18, 0) * up + V(0.18, 0.18, 0) * one + V(0.22, -0.18, 0) * two
      perk(V(2.1, 0.42, 0.2), max(0.4 * open, max(up, drive)))
      curl.y += -0.12 * open - 0.16 * up + 0.24 * one - 0.18 * two
      buzz += 0.6 * up + drive
      spread(V(0.35, -0.1, 0), max(up, drive))
      let a = smooth(h, touch - 3, touch + 5), c = smooth(h, touch + 3, touch + 12)
      aim[0] = V(0.34 - 0.62 * a, 1.02 - 0.72 * a, 2.05)
      aim[1] = V(-0.32 + 0.60 * c, 0.98 - 0.68 * c, 2.05)
      grip = [one, two]
    }

    // Cut, False Swipe, Fury Cutter. One claw, level, like a scythe, with
    // the whole shell swung behind it.
    mutating func reap(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch * 0.8))
      let cock = smooth(t, 14, 66) * wait
      let cut = pulse(h, 0, touch - 1, touch + 4, touch + 10), past = pulse(h, touch, touch + 5, touch + 9, touch + 20) * live
      let air: Float = b.move == .aerialAce ? 1 : 0
      keel += V(-0.05, -0.07, -0.08) * cock + V(0, -0.02, 0.06) * cut
      rear(0.16 * cock + 0.22 * cut)
      body.y += 0.34 * cock - 0.30 * cut - 0.26 * past
      body.z += -0.10 * cock + 0.12 * past
      curl.y += -0.30 * cock + 0.26 * cut + 0.20 * past
      head += V(0.14, -0.36, 0.10) * cock + V(0.16, 0.24, 0) * cut + V(0, 0.22, 0) * past
      claw[0] += V(0.36, 0.44, -0.30) * cock + V(-0.42, 0.20, 0.10) * past
      claw[1] += V(0.10, 0, 0.10) * cock
      loose[0] = max(cock, max(cut, past))
      perk(V(1.9, 0.30, 0.2), max(cock, max(cut, past)))
      feel[1] += V(0, 0.25, 0) * past
      buzz += 0.5 * cock + cut
      spread(V(0.22, 0.15, 0), max(cock, cut))
      let a = smooth(h, touch - 3, touch + 5)
      aim[0] = V(0.56 - 1.0 * a, 0.80 - 0.20 * a, 2.05 - 0.10 * abs(2 * a - 1))
      grip[0] = cut
      if air > 0 {
        glue = 0
        level = 0
        // The claw comes down as it crosses; the shell goes over the top.
        keel.y += 0.62 * pulse(h, touch - 2, touch + 4, 19, 27)
        loose = simd_max(loose, SIMD4(repeating: live * (1 - smooth(h, 22, 27))))
        for i in 0..<2 { foot[i] += V(-0.10, 0.16, -0.18) * live }
      }
    }

    // Leech Life and Bite. Claws take hold on both sides, the beak goes in
    // between them, and every swallow can be followed down to the tail.
    mutating func sip(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let creep = pulse(t, 12, 48, 90, 120) * wait, near = smooth(t, 70, 118) * wait
      let hold = pulse(h, 0, touch - 1, touch + 9, touch + 17), bite = pulse(h, 0, touch, touch + 8, touch + 15)
      keel += V(0, -0.12, -0.05) * creep + V(0, 0.03, 0) * near + V(0, 0.02, 0.04) * bite
      body.x += 0.05 * creep
      rear(0.14 * near + 0.20 * bite)
      head += V(-0.12, 0, 0.12) * creep + V(-0.26, 0, 0) * near + V(0.10, 0, 0) * bite
      raise(V(0.12, 0.30, 0.06), near)
      loose = simd_max(loose, SIMD4(hold, hold, 0, 0))
      aim = [V(0.36, 0.72, 2.04), V(-0.36, 0.72, 2.04)]
      grip = [hold, hold]
      perk(V(0.3, 0.30, 0), creep)
      perk(V(2.1, 0.70, 0.2), max(near, pulse(h, 0, touch, touch + 14, touch + 27)))
      for k in 0..<2 {
        let u = h - touch - 1 - 5 * Float(k)
        head.x += 0.10 * pulse(u, 0, 2, 3, 6)
        curl.x += 0.16 * pulse(u, 2, 5, 6, 11)
        tail += 0.34 * pulse(u, 5, 8, 9, 15)
      }
      buzz += 0.6 * bite
      bump = bite
    }

    // Dig. The stage takes it down head first and throws it up again; the
    // claws do the work at both ends.
    mutating func burrow(_ b: BattleBeat, _ live: Float) {
      let t = b.performanceAge, h = b.impact
      glue = 0
      level = 0
      let down = pulse(t, 2, 10, 44, 58) * (h < 0 ? live : 0)
      let burst = pulse(h, 3, 7, 14, 27), drop = pulse(h, 22, 27, 30, 36)
      let stroke = sin(t * 0.72)
      claw[0] += V(-0.12, 0.10 + 0.24 * max(0, -stroke), 0.12 + 0.30 * stroke) * down
      claw[1] += V(-0.12, 0.10 + 0.24 * max(0, stroke), 0.12 - 0.30 * stroke) * down
      let under = smooth(t, 26, 36) * (h < 0 ? 1 : 0) * live
      loose = simd_max(loose, SIMD4(repeating: max(under, h >= 0 ? 1 - smooth(h, 25, 30) : 0)))
      head += V(0.28, 0, 0.06 * stroke) * down - V(0.34, 0, 0) * burst
      body.z += 0.05 * stroke * down
      curl.x += 0.16 * down - 0.22 * burst + 0.12 * drop
      perk(V(-0.10, -0.06, -0.2), down)
      perk(V(2.0, 0.3, 0.2), burst)
      for i in 0..<2 {
        foot[i] += V(0.05, 0.04, -0.26) * under + V(-0.06, -0.04, -0.20) * burst
        claw[i] += V(0.02, 0.86, 0.12) * burst
      }
      spread(V(-0.2, 0.7, 0), max(down, under))
      spread(V(0.5, -0.3, 0), burst)
      buzz += burst
      keel.y -= 0.12 * drop
      // It has its hands full, so it makes contact with both of them.
      if h >= 0 {
        aim = [V(0.22, 0.62, 2.06), V(-0.22, 0.62, 2.06)]
        let hook = pulse(h, 5, 7, 8, 13)
        grip = [hook, hook]
        rear(0.45 * burst)
      }
    }

    // MARK: At a distance

    // Sand-Attack, Mud-Slap. It scoops with the near claw and throws.
    mutating func fling(_ t: Float, _ live: Float) {
      for (a, w) in [(Float(8), Float(1)), (46, 1)] {
        let far = a > 20 ? 1 : 0
        let s: Float = far == 0 ? 1 : -1
        let dip = pulse(t, a, a + 12, a + 18, a + 25) * w * live, toss = pulse(t, a + 19, a + 26, a + 29, a + 44) * w * live
        claw[far] += V(-0.10, 0.02, -0.26) * dip + V(-0.14, 0.62, 0.48) * toss
        loose[far] = max(loose[far], toss)
        keel += V(-0.07 * s, -0.09, -0.04) * dip + V(0.03 * s, 0.03, 0.09) * toss
        body += V(0.10, -0.16 * s, 0.08 * s) * dip + V(-0.18, 0.20 * s, -0.06 * s) * toss
        curl += V(0, 0.16 * s, 0) * dip + V(0.14, -0.20 * s, 0) * toss
        head += V(0.24, 0.16 * s, 0) * dip + V(0.06, -0.18 * s, 0) * toss
        perk(V(0.42, 0.10, 0), max(dip, toss))
      }
      // Dusts its hands.
      let done = pulse(t, 96, 106, 126, 138) * live, rub = sin(t * 0.8)
      raise(V(-0.24, 0.40, 0.05), done)
      claw[0].z += 0.09 * rub * done
      claw[1].z -= 0.09 * rub * done
      rear(0.20 * done)
      head += V(0.12, 0, 0.12) * done
    }

    // Absorb, Mega Drain, Giga Drain. Both feelers go out like straws.
    mutating func reel(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age, slow = b.move == .absorb
      let gather = pulse(t, 3, 22, 27, 42) * live * (1 - smooth(h, 0, 6))
      let end: Float = slow ? 104 : 27
      let out = max(smooth(t, 26, 46), smooth(h, 0, 4)) * live * (1 - smooth(h, end, end + 10))
      keel += V(0, -0.10, -0.07) * gather + V(0, -0.03, 0.06) * out
      head += V(0.24, 0, 0) * gather - V(0.10, 0, 0) * out
      perk(V(-0.2, -0.06, -0.3), gather)
      let hum = sin((t + h) * 0.42)
      feel[0] += V(0.66 + 0.05 * hum, -0.10, 0.34) * out
      feel[1] += V(0.66 - 0.05 * hum, -0.10, 0.34) * out
      for i in 0..<2 { claw[i] += V(0.10, 0, 0.12) * out }
      let start: Float = slow ? 30 : 4, gap: Float = slow ? 17 : 7
      for k in 0..<4 {
        let u = h - start - gap * Float(k)
        head.x += 0.13 * pulse(u, 0, 3, 4, 9) * live
        body.x -= 0.05 * pulse(u, 2, 6, 7, 13) * live
        curl.x += 0.13 * pulse(u, 5, 9, 10, 17) * live
        tail += 0.30 * pulse(u, 9, 13, 14, 23) * live
      }
      let full = pulse(h, end + 2, end + 8, end + 13, end + 26) * live
      buzz += full
      spread(V(0.4, -0.2, 0), full)
      head += V(-0.16, 0, 0.16) * full
    }

    // Silver Wind, Gust. The one job the buds are any use for.
    mutating func gale(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let on = live * (1 - smooth(h, 12, 28))
      let wind = smooth(t, 8, 40) * on, blow = pulse(t, 42, 56, 400, 401) * on
      keel += V(0, -0.09, 0) * wind
      body.x += 0.17 * wind
      curl.x += 0.16 * wind + 0.03 * sin(t * 0.5) * blow
      tail += 0.18 * wind
      head += V(-0.02, 0.05 * sin(t * 0.19), 0) * wind
      for i in 0..<2 { claw[i] += V(0.15, 0, 0.08) * wind; foot[i] += V(0.10, 0, -0.05) * wind }
      perk(V(-0.12, -0.08, -0.1), wind)
      spread(V(0.55, -0.45, 0), wind)
      buzz += 0.4 * wind + 1.1 * blow
    }

    // Every other shot. It gathers behind the claws and lets fly from the
    // whole length of the shell.
    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let heavy = b.move == .solarBeam || b.move == .hyperBeam
      let fire: Float = heavy ? 74 : 45
      let on = live * (1 - smooth(h, 9, 24))
      let fill = pulse(t, 3, fire - 12, fire - 5, fire + 3) * on
      let flow = max(smooth(t, fire, fire + 8) * on, pulse(h, 0, 4, 10, 21) * live)
      let kick = pulse(t, fire - 1, fire + 4, fire + 6, fire + 21) * on + pulse(h, 0, 4, 6, 18) * live
      rear(0.40 * fill)
      raise(V(-0.18, 0.40, 0.12), fill)
      claw[0].z += 0.02 * sin(t * 0.9) * fill
      keel += V(0, -0.02, -0.06) * fill + V(0, -0.10, -0.09 * kick) * flow
      head += V(0.34, 0, 0) * fill - V(0.10 + 0.10 * kick, 0, 0) * flow
      curl.x += 0.10 * flow + 0.12 * kick
      tail += -0.22 * fill + 0.34 * kick
      for i in 0..<2 { claw[i] += V(0.16, 0, 0.10) * flow }
      perk(V(0.55, 0.05, -0.3), fill)
      perk(V(0.62 + 0.12 * kick, 0.42, 0.2), flow)
      buzz += 0.7 * fill + 0.5 * kick
      spread(V(0.35, 0, 0), fill)
      spread(V(0, 0.45, 0), kick)
    }

    // MARK: On itself

    // Harden. Legs in, chin in, belly on the ground. Nothing left but shell,
    // and one shudder as it sets.
    mutating func harden(_ t: Float, _ live: Float) {
      let shut = pulse(t, 8, 32, 142, 164) * live, set = pulse(t, 54, 60, 76, 98) * live
      let shake = sin(t * 2.1) * set
      keel.y -= 0.25 * shut
      keel.x += 0.008 * shake
      body += V(0.02, 0, 0.018 * shake) - V(body.x, body.y, body.z) * shut
      head += (V(0.30, 0, 0) - head) * shut
      curl += (V(-0.10, 0, 0) - curl) * shut
      tail -= 0.16 * shut
      for i in 0..<2 {
        claw[i] += V(-0.12, 0, -0.16) * shut
        foot[i] += V(-0.24, 0, 0.16) * shut
      }
      perk(V(-0.15, -0.09, -0.35), shut)
      spread(V(-0.45, 0.85, 0), shut)
      let wake = pulse(t, 156, 168, 176, 196) * live
      buzz += wake
      spread(V(0.35, -0.2, 0), wake)
      perk(V(0.4, 0.2, 0), wake)
    }

    // Protect, screens. Two broad claws are a door.
    mutating func screen(_ t: Float, _ live: Float) {
      let up = pulse(t, 6, 28, 148, 166) * live, struck = pulse(t, 86, 90, 93, 114) * live
      rear(0.30 * up + 0.08 * struck)
      raise(V(-0.30, 0.60, 0.10), up)
      for i in 0..<2 { claw[i] += V(0, 0.02, -0.15) * struck; foot[i] += V(0.10, 0, 0) * up }
      keel += V(0, 0, -0.11) * struck
      head += V(0.34, 0, 0) * up + V(0.10, 0, 0) * struck
      perk(V(0.85, 0.52, 0.3), up)
      perk(V(-0.25, 0.1, -0.2), struck)
      buzz += struck
      spread(V(0.1, 0.4, 0), up)
    }

    // Mind Reader, Focus Energy and the rest of the plain ones. It stops
    // breathing and listens. The feelers find the bearing, then lock.
    mutating func listen(_ t: Float, _ live: Float) {
      let still = pulse(t, 8, 30, 150, 178) * live, lock = pulse(t, 104, 109, 140, 164) * live
      let sweep = still * (1 - smooth(t, 96, 106))
      keel.y -= 0.12 * still
      body.x += 0.06 * still
      curl.x += (0.12 - curl.x) * still
      head += V(0.05, 0.30 * sin(t * 0.078), 0.12 * sin(t * 0.078 + 1)) * sweep - V(0.12, 0, 0) * lock
      feel[0] += V(0.34 + 0.24 * sin(t * 0.21), 0.28, 0.1) * sweep
      feel[1] += V(0.34 + 0.24 * sin(t * 0.21 - 2.1), 0.28, 0.1) * sweep
      perk(V(0.74, -0.09, 0.32), lock)
      for i in 0..<2 { claw[i] += V(0.13, 0, 0.05) * still }
      buzz += pulse(t, 102, 107, 112, 128) * live
      spread(V(0.4, -0.2, 0), lock)
    }

    // Rest. Down flat, legs folded, claws under the chin.
    mutating func sleep(_ t: Float, _ live: Float) {
      let down = pulse(t, 8, 40, 160, 184) * live, deep = pulse(t, 46, 66, 150, 162) * live
      let breath = sin((t - 66) * 0.098) * deep
      keel.y -= 0.26 * down - 0.012 * breath
      head += (V(0.22 + 0.02 * breath, 0.08, 0.12) - head) * down
      curl.x += 0.05 * breath
      tail += 0.10 * breath - 0.14 * down
      for i in 0..<2 { claw[i] += V(-0.20, 0, 0.02) * down; foot[i] += V(-0.10, 0, 0.12) * down }
      perk(V(-0.20 + 0.03 * breath, 0.16, -0.25), down)
      spread(V(-0.42, 0.75, 0), down)
      feel[0] += V(0.3, 0.1, 0) * pulse(t, 104, 107, 109, 117) * live  // digging, in a dream
      claw[0] += V(0, 0.03, 0.07) * (pulse(t, 106, 109, 110, 114) + pulse(t, 116, 119, 120, 124)) * live
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        let duck = pulse(b.age, 42, 60, 88, 112), peek = pulse(b.age, 104, 116, 126, 142)
        keel.y -= 0.20 * duck
        body += V(0.04, 0, -0.14) * duck
        head += V(0.24, 0.10, 0) * duck + V(-0.16, -0.30, 0.16) * peek
        perk(V(-0.12, 0.30, -0.2), duck)
        perk(V(0.5, 0.2, 0), peek)
        spread(V(-0.3, 0.7, 0), duck)
        return
      }
      let h = b.impact
      let brace = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 3, 6, 16), reel = pulse(h, 6, 13, 17, 31)
      // The shell takes it. The skull is driven back into the collar, the
      // abdomen bucks, and the claws plough backward without letting go.
      keel += V(0, -0.09, -0.02) * brace + V(0, 0.02, -0.17) * hit + V(0, -0.11, -0.03) * reel
      keel.z -= 0.08 * shove
      body += V(0.06, 0, 0) * brace + V(-0.20, 0.13, 0.10) * hit + V(0.10, -0.05, -0.12) * reel
      head += V(0.18, 0, 0) * brace + V(-0.34, 0.16, 0.20) * hit + V(0.26, -0.12, -0.18) * reel + V(0.16, 0, 0) * shove
      curl += V(0.04, 0, 0) * brace + V(0.42, 0.10, 0) * hit + V(-0.14, -0.12, 0) * reel
      tail += 0.32 * hit - 0.12 * reel
      claw[0] += V(0.16, 0.02, 0.05) * brace + V(0.10, 0.24, 0.02) * hit
      claw[1] += V(0.16, 0, 0.05) * brace + V(0.12, 0, -0.10) * hit
      loose[0] = max(loose[0], 0.7 * hit)
      perk(V(0.5, 0.3, 0.2), max(brace, shove))
      perk(V(-0.55, 0.35, -0.55), hit)
      perk(V(0.35, 0.1, 0.3), reel)
      spread(V(-0.25, 0.5, 0), max(brace, shove))
      spread(V(0.65, -0.45, 0), hit)
      buzz += 0.6 * reel
      guard b.knockout else { return }
      // Beetles, cicadas, all of them: over on the back, legs in the air.
      // It rocks on the round of the shell, scrabbles twice, and folds.
      glue = 1
      level = 1
      let over = smooth(h, 9, 25), rock = exp(-max(0, h - 24) * 0.075) * sin((h - 24) * 0.40) * smooth(h, 24, 26)
      land = smooth(h, 13, 25)
      ascend = 0.57 * smooth(h, 33, 78)
      keel += V(0.12 * smooth(h, 9, 25), 0.30 * pulse(h, 8, 15, 17, 25), 0)
      body += (V(0.02, 0.22, -2.86 + 0.28 * rock) - body) * over
      head += (V(-0.10, 0.10, -0.12) - V(0, 0.10, 0) * rock - head) * over
      curl += (V(-0.10, 0.05, 0) - curl) * over
      tail += (-0.12 - tail) * over
      loose = simd_max(loose, SIMD4(repeating: smooth(h, 8, 16)))
      let kick = pulse(h, 24, 27, 38, 47), fold = smooth(h, 28, 50)
      for i in 0..<2 {
        let k = sin(h * 0.62 + Float(i) * 2.6) * kick
        claw[i] += (V(-0.10, 0.10, -0.20) + V(-0.16, 0.14, -0.22) * fold + V(0, 0.05, 0.18) * k - claw[i]) * over
        foot[i] += (V(-0.20, 0.06, 0.16) + V(-0.24, 0.16, 0.26) * fold - V(0, 0.05, 0.16) * k - foot[i]) * over
        feel[i] += (V(0.30, 0.10, 0.18 * fold) - feel[i]) * over
        wing[i] += (V(-0.10, 0.35, 0) - wing[i]) * over
      }
      buzz = 0.8 * pulse(h, 26, 29, 33, 40)
    }

    // Up on the hind legs, claws over its head, buds going like mad. Two
    // stamps, one each side, so that the whole tunnel hears it.
    mutating func triumph(_ t: Float, _ live: Float) {
      let dip = pulse(t, 0, 6, 9, 16) * live, up = pulse(t, 9, 18, 58, 74) * live
      let beat = sin((t - 18) * 0.31) * pulse(t, 18, 24, 50, 60) * live
      keel.y -= 0.12 * dip
      head += V(0.16, 0, 0) * dip
      rear(0.62 * up)
      raise(V(0.02, 0.86, 0.02), up)
      claw[0] += V(0.05, 0.20, 0) * beat
      claw[1] -= V(0.05, 0.20, 0) * beat
      body += V(0, 0.10 * beat, 0.09 * beat)
      curl.y -= 0.16 * beat
      head += V(0.24, 0, 0) * up - V(0, 0.06, 0.16) * beat
      perk(V(0.62, 0.42, 0.25), up)
      feel[0].x += 0.20 * beat
      feel[1].x -= 0.20 * beat
      buzz += 1.2 * up
      spread(V(0.55, -0.35, 0), up)
      let drop = pulse(t, 68, 75, 77, 90) * live
      keel.y -= 0.08 * drop
      head += V(0.10, 0, 0) * drop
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
    case .aerialAce: return 5 + late(5, 20, 68, 216)
    case .pursuit: return 7 + late(3, 32, 81, 211)
    case .facade: return 7
    case .headbutt: return 6
    case .falseSwipe, .furyCutter, .cut, .scratch: return 5
    case .tackle: return 4
    default: return 4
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

  // Where it stands on the ground, before any posture.
  private struct Spot {
    var at = V.zero
    var lift: Float = 0
    var yaw: Float = 0, tilt: Float = 0
    var stage = Pose(position: .zero, yaw: 0)
    var melee = false
  }

  private static func perform(_ event: Encounter, _ ally: Bool, _ lag: Float) -> (Bug, Spot) {
    let actor: Float = ally ? 1 : -1
    let beat = event.inBattle ? rewind(event.shot, lag) : nil
    let cheer = event.inBattle && ally ? max(0, (event.finish?.cheer ?? 0) - lag) : 0
    var stage = Pose(position: .zero, yaw: 0)
    var live: Float = 0, busy = pulse(cheer, 0, 6, 74, 90)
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
    if cheer > 0 {
      // The stage's own victory hop. Known here so that it can be taken off.
      let jump = sin(.pi * smooth(cheer, 13, 39)), dip = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
    }
    var p = Bug(Float(event.tick) - lag, ally, 1 - busy)
    var cap: Float = 0
    if let b = beat {
      if b.side == actor {
        let t = b.status ? b.age * 215 / max(1, b.statusDuration) : b.age
        let blow = touch(b), h = b.impact
        // Waits coiled a little short of the target, goes in with the blow
        // and is out again before the target comes back.
        func reach(_ wait: Float, _ full: Float, _ stay: Float = 2) {
          cap = wait + (full - wait) * pulse(h, 0, blow, blow + stay, blow + stay + 9)
        }
        if !b.ranged { reach(0.70, 1.12) }
        switch b.move.rawValue {
        case "scratch", "fury swipes", "metal claw", "slash", "crush claw", "thief", "knock off", "covet",
          "rock smash", "brick break":
          if b.ranged { p.cast(b, live) } else { reach(0.60, 0.84, 9); p.rake(b, blow, live) }
        case "cut", "false swipe", "fury cutter", "leaf blade", "steel wing", "wing attack", "pursuit":
          reach(0.60, 0.84, 4)
          p.reap(b, blow, live)
        case "aerial ace", "fly", "sky attack":
          cap = 0
          p.reap(b, blow, live)
        case "leech life", "bite", "peck", "poison fang":
          if b.ranged { p.reel(b, live) } else { reach(0.66, 1.08, 9); p.sip(b, blow, live) }
        case "faint attack" where !b.missed:
          // Its shadow carries it round behind the target, past the usual stop.
          cap = 0
          p.burrow(b, live)
        case "dig", "dive":
          // Comes up at arm's length from the target, not inside it.
          cap = b.impact >= 0 ? 0.88 : 0
          p.burrow(b, live)
        case "absorb", "mega drain", "giga drain": p.reel(b, live)
        case "sand-attack", "mud-slap", "mud sport": p.fling(b.status ? t : b.age, live)
        case "gust", "silver wind", "whirlwind", "razor wind", "air cutter", "twister", "sandstorm": p.gale(b, live)
        case "harden", "defense curl", "bide", "endure", "iron defense": p.harden(t, live)
        case "protect", "detect", "safeguard", "light screen", "reflect", "substitute": p.screen(t, live)
        case "rest", "recover", "refresh", "sleep talk", "snore": p.sleep(t, live)
        default:
          if b.status { p.listen(t, live) }
          else if b.ranged { p.cast(b, live) }
          else { p.ram(b, blow, live) }
        }
        if b.knockout { p.triumph(b.impact - 34, (1 - smooth(b.impact, 78, 90)) * (1 - smooth(cheer, 0, 6))) }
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
      let t = (Float(event.tick) - lag).truncatingRemainder(dividingBy: 206)
      p.triumph(t - 71, proud)
    }

    let frame: Float = ally ? 2.215 : -0.927
    var spot = Spot(stage: stage)
    let along = dot(stage.position, SIMD2(sin(frame), cos(frame)))
    // Its feelers and claws arrive well before its shoulders do. Pull up in
    // front of the target and let the limbs cover the rest.
    let edge = cap - 0.2
    spot.melee = cap > 0
    spot.at = V(dot(stage.position, SIMD2(cos(frame), -sin(frame))), 0,
      cap > 0 && along > edge ? edge + 0.2 * tanh((along - edge) / 0.2) : along)
    spot.lift = max(-2, stage.lift - (p.ascend > 0 ? p.ascend : 0)) * (1 - p.glue) + p.ascend
    spot.yaw = stage.yaw
    spot.tilt = stage.tilt * (1 - p.level)
    return (p, spot)
  }

  // MARK: Solve

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 25, joints[0].name == "Thorax", joints[4].name == "Head",
      joints[9].name == "LClaw", joints[12].name == "LFoot", joints[24].name == "RWingTip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    guard [9, 12, 19, 22].allSatisfy({ !joints.surface[$0].isEmpty }) else {
      return Array(repeating: matrix_identity_float4x4, count: joints.count)
    }
    let j = joints.map(\.pivot)
    let ally = species == event.ally.species
    let near: Float = ally ? -1 : 1
    let mirror = V(1, near, near)
    let (p, spot) = perform(event, ally, 0)
    let up = V(0, 1, 0)

    // Everything is posed on the ground the stage stands on. The stage's own
    // transform comes off again at the end.
    func facing(_ s: Spot) -> Q { Q(angle: s.yaw, axis: up) }
    func trunk(_ p: Bug, _ s: Spot) -> (Q, V) {
      let q = facing(s) * turn(s.tilt) * turn(p.body * mirror)
      return (q, s.at + V(0, s.lift, 0) + facing(s).act(p.keel * V(near, 1, 1) + V(0, 0, j[0].z)) + V(0, j[0].y, 0))
    }
    var m = Array(repeating: matrix_identity_float4x4, count: joints.count)
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    func set(_ i: Int, _ q: Q, _ at: V) {
      var a = M(q)
      a.columns.3 = SIMD4(at - q.act(j[i]), 1)
      m[i] = a
    }

    let (body, start) = trunk(p, spot)
    let head = body * turn(simd_clamp(p.head, V(-0.52, -0.55, -0.35), V(0.52, 0.55, 0.35)) * mirror)
    let curl = simd_clamp(p.curl, V(-0.9, -0.5, -0.4), V(0.9, 0.5, 0.4)) * mirror
    let waist = body * turn(0.36 * curl), belly = waist * turn(0.34 * curl)
    let tail = belly * turn(0.30 * curl + V(simd_clamp(p.tail, -0.4, 0.45), 0, 0))
    func shell(_ root: V) {
      set(0, body, root)
      set(1, waist, point(0, j[1]))
      set(2, belly, point(1, j[2]))
      set(3, tail, point(2, j[3]))
      set(4, head, point(0, j[4]))
    }
    shell(start)
    var root = start
    if p.bump > 0 {
      // Whatever part of the skull is foremost is the part that arrives.
      let front = -joints.surface.low(m, 4...4, up: V(0, 0, -1))
      let brow = joints.surface.tip(4, toward: V(0, 0, 1), or: j[4])
      root += V(-point(4, brow).x, 0, 2.13 - front) * p.bump
      shell(root)
    }
    // The shell never sinks into the turf. On its back it lies on it.
    let low = joints.surface.low(m, 0...4)
    if spot.lift > -0.05 {
      let clear = max(0, 0.012 - low)
      root.y += clear + (p.ascend - low - clear) * min(1, p.land)
      shell(root)
    }

    // What the air and the last few ticks do to anything loose.
    let trail = lags.map { lag -> V in
      let (q, s) = perform(event, ally, lag)
      let (b, r) = trunk(q, s)
      return b.act(j[4] - j[0] + V(0, 0, 0.45)) + r
    }
    let now = body.act(j[4] - j[0] + V(0, 0, 0.45)) + start
    let flow = trail.indices.map { (now - trail[$0]) / lags[$0] }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, _ limit: Float) -> Q {
      let a = q.act(normalize(rest))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return Q(from: a, to: normalize(a - push)) * q
    }

    // One pair of legs swings while the other holds. A held tip stays at the
    // place it was put down, whatever the shell above it does.
    let clock = Float(event.tick)
    let steps = [Float(0), 6].map { phase -> (Spot, Float, Float) in
      let u = (clock + phase).truncatingRemainder(dividingBy: 12)
      return u < 5 ? (perform(event, ally, u + 7).1, smooth(u, 0, 5), sin(.pi * u / 5)) : (perform(event, ally, u - 5).1, 0, 0)
    }
    let ground = max(0, p.ascend)

    for (n, s) in [Float(1), -1].enumerated() {
      let base = 5 + 10 * n, k = s == near ? 0 : 1, flip = V(s, 1, 1)
      // Feelers. They bend away from the ground before they would enter it.
      let f = p.feel[k]
      let rest = normalize(j[base + 1] - j[base])
      var hoist: Float = 0
      let soft = 1 - smooth(-spot.lift, 0, 0.45)
      for _ in 0..<7 {
        var a = head
        let lift = f.x + min(hoist, 2.4) * soft
        for i in 0..<3 {
          a = a * turn(-lift * [0.52, 0.28, 0.20][i] - f.z * [0, 0.45, 0.55][i], 0, 0)
            * Q(angle: s * f.y * [0.75, 0.2, 0.05][i], axis: up)
          a = drag(a, rest, flow[min(i, lags.count - 1)], [0.6, 1.0, 1.5][i], [0.10, 0.16, 0.22][i])
          set(base + i, a, i == 0 ? point(4, j[base]) : point(base + i - 1, j[base + i]))
        }
        let end = joints.surface.end(base + 2, from: j[base + 2])
        let tip = point(base + 2, end)
        let low = 0.012 - min(tip.y, point(base + 2, j[base + 2]).y - 0.03) + ground
        let deep = spot.melee ? max(tip.z, point(base + 2, j[base + 2]).z, point(base + 1, j[base + 1]).z) - 2.08 : 0  // nor through whoever is being hit
        guard max(low, deep) > 0, p.land < 0.5, soft > 0 else { break }
        hoist += min(0.6, max(low + 0.004, deep + 0.01) / 0.4)
      }

      // Limbs. Two bones, solved to the tip, knee kept on its own side.
      func bend(_ from: V, _ first: Int, _ second: Int, _ end: V, _ target: V) -> (Q, Q) {
        let u = j[second] - j[first], l = end - j[second], a = length(u), b = length(l)
        var line = target - from
        let d = simd_clamp(length(line), abs(a - b) + 0.03, (a + b) * 0.992)
        line = normalize(line)
        let straight = normalize(end - j[first])
        var pole = body.act(u - straight * dot(u, straight))
        pole = normalize(pole - line * dot(pole, line))
        let c = simd_clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1)
        let knee = line * (a * c) + pole * (a * (1 - c * c).squareRoot())
        let shin = line * d - knee
        func basis(_ x: V, _ y: V) -> simd_float3x3 {
          let n = normalize(cross(u, l)), n2 = normalize(cross(knee, shin))
          let (e, z) = x == y ? (normalize(x), n) : (normalize(y), n2)
          return simd_float3x3(e, z, cross(e, z))
        }
        return (Q(basis(u, knee) * basis(u, u).transpose), Q(basis(l, shin) * basis(l, l).transpose))
      }
      for hind in 0..<2 {
        let i = base + (hind == 0 ? 3 : 5)
        let pad = joints.surface.nincadaPad(i, hind: hind != 0, pivots: j)
        let clawSole = hind == 0 ? max(0, pad.y) : 0
        let tip = pad + up * clawSole
        let offset = (hind == 0 ? p.claw[k] : p.foot[k]) * flip
        let (held, swing, arc) = steps[(k + hind) % 2]
        func home(_ q: Spot) -> V { q.at + facing(q).act(V(tip.x, 0, tip.z)) }
        let a = home(held), b = home(spot)
        var planted = mix(a, b, swing)
        planted.y = clawSole + min(0.17, 0.55 * length(b - a)) * arc
        planted += facing(spot).act(offset)
        let carried = point(0, tip + offset)
        let free = max(p.loose[2 * hind + k], smooth(spot.lift, 0.05, 0.2), spot.lift < -0.05 ? 1 : 0)
        var target = mix(planted, carried, free)
        if spot.lift > -0.05 { target.y = max(target.y, clawSole + ground) }
        let hip = point(0, j[i])
        if hind == 0 {
          if p.grip[k] > 0 {
            var mark = p.aim[k] * V(near, 1, 1)
            mark.z -= 0.09
            target = mix(target, mark, p.grip[k])
          }
          let (arm, claw) = bend(hip, i, i + 1, tip, target)
          set(i, arm, hip)
          set(i + 1, claw, point(i, j[i + 1]))
        } else {
          let sole = tip - j[i + 2]
          var level = facing(spot), shin = level, thigh = level
          for _ in 0..<3 {
            (thigh, shin) = bend(hip, i, i + 1, j[i + 2], target - level.act(sole))
            level = simd_slerp(facing(spot), shin, 0.42 + 0.58 * free)
          }
          set(i, thigh, hip)
          set(i + 1, shin, point(i, j[i + 1]))
          set(i + 2, level, point(i + 1, j[i + 2]))
        }
      }

      // Buds. Stiff at the hinge, so a buzz is mostly at the tips.
      let w = p.wing[k], i = base + 8
      let out = normalize(j[i + 1] - j[i]), front = normalize(V(s * 240, 0, 406))
      let hum = simd_clamp(p.buzz, 0, 1.3) * sin(clock * 2.35 + (k == 0 ? 0 : 0.5))
      var bud = body * Q(angle: -s * (w.x + 0.20 * hum), axis: V(0, 0, -1)) * Q(angle: s * (w.y + 0.05 * hum), axis: up)
      bud = drag(bud, out, flow[1], 0.9, 0.18)
      set(i, bud, point(0, j[i]))
      let flex = bud * Q(angle: s * (w.z + 0.24 * hum), axis: front)
      set(i + 1, drag(flex, out, flow[2], 1.4, 0.24), point(i, j[i + 1]))
    }

    // Going over, it rolls across its own folded legs, not through the turf.
    if p.land > 0 {
      let under = min(joints.surface.low(m, 8...12), joints.surface.low(m, 18...22))
      let rise = max(0, 0.012 + p.ascend - under)
      for i in m.indices { m[i].columns.3.y += rise }
    }

    let off = (facing(spot) * turn(spot.stage.tilt)).inverse
    var undo = M(off)
    undo.columns.3 = SIMD4(-off.act(V(along(spot, ally).x, spot.stage.lift, along(spot, ally).z)), 1)
    return m.map { undo * $0 }
  }
  private static func along(_ s: Spot, _ ally: Bool) -> V {
    let f: Float = ally ? 2.215 : -0.927, p = s.stage.position
    return V(dot(p, SIMD2(cos(f), -sin(f))), 0, dot(p, SIMD2(sin(f), cos(f))))
  }
  private static let lags: [Float] = [1.5, 3.5, 6]
}
