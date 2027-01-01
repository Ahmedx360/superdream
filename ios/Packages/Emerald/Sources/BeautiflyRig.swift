import simd

// National 267, species 292. Beautifly flies the way butterflies do: a few
// quick claps, then a slide on open wings that loses height, then another
// snatch at the air. Nothing it owns is stiff. The wings clap about the long
// axis of the back, their hems and streamers arrive late, and the tongue is
// a watch spring that coils when it is shy and runs out straight to drink.
// Joint order comes from skin267. +X is its own left, +Z leaves the face.
enum BeautiflyRig {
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

  // One side, both pairs. Zero is the pressed specimen. Positive sweep
  // carries the wing back toward its twin behind the shoulders.
  private struct Wing {
    var sweep: Float = 0.30
    var raise: Float = 0  // whole side, up in its own plane
    var droop: Float = 0  // hind pair closing down away from the fore pair
    var twist: Float = 0.06  // leading edge forward and down
    var cup: Float = 0  // outer half, positive bends aft
    var hem: Float = 0  // scallops, positive blown aft
    var stream: Float = 0  // streamers, positive curls aft

    mutating func pose(_ to: Wing, _ w: Float) {
      sweep += (to.sweep - sweep) * w
      raise += (to.raise - raise) * w
      droop += (to.droop - droop) * w
      twist += (to.twist - twist) * w
      cup += (to.cup - cup) * w
      hem += (to.hem - hem) * w
      stream += (to.stream - stream) * w
    }
    static let clapped = Wing(sweep: 1.27, raise: 0.10, twist: 0.02, cup: 0.02)
    static let spread = Wing(sweep: -0.05, raise: 0.13, droop: 0.05, twist: 0, cup: -0.06, hem: 0.05)
    static let shield = Wing(sweep: -0.50, raise: 0.02, twist: 0.04, cup: -0.86, hem: -0.18, stream: -0.12)
    static let dart = Wing(sweep: 1.08, raise: -0.14, droop: -0.10, twist: 0.10, cup: 0.20, hem: 0.16, stream: 0.12)
    static let brake = Wing(sweep: -0.32, raise: 0.12, droop: 0.10, twist: -0.20, cup: -0.30, hem: 0.24)
    static let bed = Wing(sweep: 0.02, raise: -0.02, twist: 0, cup: 0, hem: 0)

    // Clap and fling. The way back is short, the haul forward shorter.
    mutating func beat(_ t: Float, _ power: Float) {
      let clap = pulse(t, 0, 5, 5.5, 10), haul = pulse(t, 5.5, 11, 12, 21)
      sweep += (0.74 * clap - 0.62 * haul) * power
      twist += (-0.14 * clap + 0.20 * haul) * power
      raise += (0.07 * clap - 0.09 * haul) * power
    }
  }

  // MARK: Performance

  // Positive yaw and roll open toward the camera side, which is the bind
  // right for the partner and the bind left for a foe.
  private struct Flyer {
    var keel = V(0, 0.30, 0)
    var body = V(0.15, 0.05, 0)
    var head = V(-0.07, 0, 0)
    var tail = V.zero  // abdomen
    var near = Wing(), far = Wing()
    var coil: Float = 0.27  // 0 straight, 1 a closed spring
    var aim: Float = 0  // tongue lifted off its rest line toward level
    var tuck: Float = 0  // coil drawn in under the chin
    var sway: Float = 0  // tongue sideways
    var gulps = SIMD3<Float>(repeating: -9)  // swallows, in links from the face
    var lid = SIMD2<Float>(0, 0)  // upper, lower. Together about one is shut
    var wink: Float = 0
    var feel = SIMD2<Float>(0, 0)  // antennae, near and far, positive forward
    var part: Float = 0  // antennae apart
    var palms = SIMD2<Float>(0, 0)  // hands up to the mouth
    var clasp: Float = 0
    var kick = SIMD2<Float>(0.10, -0.08)
    var perch: Float = 0
    var land: Float = 0
    var ascend: Float = 0
    var bump: Float = 0  // weights of the contact solve
    var slash: Float = 0
    var stab: Float = 0
    var mark = V(0, 0.62, 2.10)

    mutating func both(_ to: Wing, _ w: Float) {
      near.pose(to, w)
      far.pose(to, w)
    }
    mutating func edit(_ change: (inout Wing) -> Void) {
      change(&near)
      change(&far)
    }
    mutating func beat(_ t: Float, _ power: Float, lag: Float = 0.6) {
      guard t > -1, t < 48 else { return }
      near.beat(t, power)
      far.beat(t - lag, power * 0.97)
      keel.y += (0.085 * pulse(t, 7, 16, 18, 42) - 0.026 * pulse(t, 0, 5, 6, 11)) * power
      keel.z += 0.03 * pulse(t, 8, 15, 18, 36) * power
      body.x += (0.09 * pulse(t, 0, 5, 6, 11) - 0.10 * pulse(t, 7, 13, 15, 30)) * power
      tail.x += (0.15 * pulse(t, 8, 14, 17, 34) - 0.08 * pulse(t, 0, 5, 6, 11)) * power
      kick -= SIMD2(0.17, 0.21) * pulse(t, 9, 16, 19, 38) * power
    }
    mutating func shut(_ w: Float, _ smile: Float = 0) {
      lid += (SIMD2(0.70 - 0.14 * smile, 0.20 + 0.14 * smile) - lid) * w
    }

    init(_ tick: Float, _ ally: Bool, _ quiet: Float) {
      let clock = tick + (ally ? 0 : 173)
      let period: Float = 276
      let t = clock.truncatingRemainder(dividingBy: period)
      for (start, power) in [
        (0, 1.0), (15, 0.72), (31, 0.90), (87, 1.12), (101, 0.66), (114, 0.52), (127, 0.70),
        (188, 0.96), (203, 1.04), (219, 0.62), (260, 0.60),
      ] as [(Float, Float)] {
        // The last stroke is still lifting the thorax when the next cycle starts.
        let age = t - start
        beat(age < 0 ? age + period : age, power)
      }
      // Two slides. The wings open flat, tip into the air and lose height.
      let slide = pulse(t, 50, 64, 84, 93), skid = pulse(t, 146, 160, 182, 192)
      both(Wing(sweep: 0.06, raise: 0.14, droop: 0.03, twist: 0.10, cup: 0.07, hem: 0.10), 0.85 * max(slide, skid))
      keel.y -= 0.09 * slide + 0.12 * skid
      keel.x += 0.10 * slide - 0.12 * skid
      body.z += -0.17 * slide + 0.20 * skid
      head.z += 0.12 * slide - 0.15 * skid
      body.x += 0.06 * (slide + skid)
      let drift = sin(clock * 0.0157), wander = sin(clock * 0.0231 + 1.1)
      keel += V(0.05 * drift, 0.02 * wander, 0.03 * wander)
      body.y += 0.08 * wander

      // Small business between the beats, one errand at a time.
      let m = clock.truncatingRemainder(dividingBy: 828)
      for k in [Float(70), 214, 224, 430, 655] {
        shut(pulse(m, k, k + 3, k + 4, k + 9) * quiet)
      }
      // Winds the tongue in, thinks about it, lets it run out again.
      let wind = pulse(m, 118, 160, 196, 214) * quiet
      let spill = pulse(m, 206, 216, 221, 238) * quiet
      coil += (0.92 - coil) * wind - 0.20 * spill
      aim += 0.12 * spill
      head.x += 0.06 * wind - 0.08 * spill
      // Listens to something on the camera side, antennae first.
      let ask = pulse(m, 300, 309, 352, 368) * quiet
      feel += SIMD2(0.42, -0.22) * pulse(m, 294, 300, 346, 362) * quiet
      for k in [Float(318), 326, 341] {
        feel += SIMD2(-0.34, 0.12) * pulse(m, k, k + 2, k + 3, k + 8) * quiet
      }
      head += V(0.02, 0.26, 0.17) * ask
      body.y += 0.12 * ask
      // Washes its face with both hands, eyes shut, then checks one wing.
      let wash = pulse(m, 482, 498, 548, 562) * quiet
      let rub = sin((m - 490) * 0.52)
      palms += SIMD2(0.86 + 0.14 * rub, 0.86 - 0.14 * rub) * wash
      clasp += 0.35 * wash
      head += V(0.15, 0.03 * rub, 0.05 * rub) * wash
      coil += (0.70 - coil) * wash
      shut(pulse(m, 494, 502, 543, 552) * quiet, 0.5)
      let check = pulse(m, 584, 598, 622, 640) * quiet
      head += V(0.06, 0.42, 0.06) * check
      near.sweep -= 0.12 * check
      near.hem += 0.20 * sin((m - 590) * 0.7) * check
      part += 0.15 * check
    }

    // Keep station with the wings going, for as long as the text waits.
    mutating func hover(_ t: Float, _ power: Float, _ period: Float = 15) {
      guard t > 0, power > 0 else { return }
      let u = t.truncatingRemainder(dividingBy: period), gain = power * smooth(t, 0, 6)
      // The haul of one stroke runs on into the clap of the next.
      for lap in [u, t > period ? u + period : 99] {
        near.beat(lap, gain)
        far.beat(lap, gain)
      }
      let rock = sin(2 * .pi * u / period)
      keel.y += 0.022 * rock * gain
      tail.x += 0.05 * rock * gain
    }

    // Out of the ball as it once left the cocoon: wings shut in a blade,
    // tongue wound, eyes closed. Then everything opens from the root out.
    mutating func emerge(_ t: Float) {
      let packed = 1 - smooth(t, -2, 9)
      let bloom = pulse(t, 0, 13, 23, 36)
      both(.clapped, packed)
      both(.spread, bloom)
      let late = pulse(t, 0, 5, 8, 17)
      edit { $0.cup += 0.36 * late; $0.hem += 0.32 * late; $0.stream += 0.30 * late }
      shut(1 - smooth(t, 5, 13))
      coil += (1 - coil) * (1 - smooth(t, 9, 28))
      feel += SIMD2(-0.9, -0.9) * (1 - smooth(t, 3, 15)) + SIMD2(0.25, 0.25) * bloom
      palms += SIMD2(0.9, 0.9) * packed
      body.x += 0.38 * packed - 0.24 * bloom
      body.y += -2.6 * (1 - smooth(t, -8, 12))
      head.x += 0.14 * packed - 0.10 * bloom
      keel.y += -0.05 * packed + 0.05 * bloom - 0.10 * pulse(t, 22, 32, 34, 48)
      kick += SIMD2(0.5, 0.5) * packed - SIMD2(0.35, 0.25) * bloom
      beat(t - 32, 1.05)
      beat(t - 46, 0.8)
    }

    // MARK: Contact moves

    // A gram of butterfly has one way to hit hard. It climbs, shuts its
    // wings and drops forehead first, tongue safely under the chin.
    mutating func ram(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let coiled = pulse(t, 4, 30, 38, 58) * wait
      let ready = smooth(t, 46, 78) * wait
      let hurl = pulse(h, 0, touch * 0.8, touch, touch + 6)
      let bonk = pulse(h, touch - 2, touch, touch + 1, touch + 9)
      let spring = pulse(h, touch + 2, touch + 9, touch + 13, touch + 26)
      hover(t - 40, 0.95 * wait * (1 - 0.7 * coiled), 13)
      both(.clapped, 0.66 * coiled)
      both(.dart, hurl)
      both(.brake, spring)
      // The body stops dead. Hems and streamers keep going.
      edit { $0.cup -= 0.30 * bonk; $0.hem -= 0.34 * bonk; $0.stream -= 0.45 * bonk }
      keel += V(0, 0.10, -0.12) * coiled + V(0, 0.07, 0) * ready
      body += V(-0.26, -0.12, 0) * coiled + V(0.08, 0, 0) * ready
      body += (V(0.62, 0, 0) - body) * (0.92 * hurl)
      body.x -= 0.44 * spring
      head += (V(-0.12, 0, 0) - head) * hurl + V(0.20, 0, 0.05) * bonk - V(0.08, 0, 0) * spring
      coil += (1 - coil) * max(max(coiled, ready), max(hurl, 0.8 * spring))
      tuck += max(0.8 * ready, hurl)
      feel += SIMD2(-0.75, -0.75) * max(hurl, 0.5 * ready) + SIMD2(0.8, 0.7) * bonk
      lid += SIMD2(0.24, 0.12) * ready
      shut(max(bonk, 0.8 * hurl))
      palms += SIMD2(0.6, 0.6) * hurl
      kick += SIMD2(-0.7, -0.6) * hurl + SIMD2(0.7, 0.5) * spring
      tail.x += 0.30 * spring - 0.22 * hurl
      beat(h - touch - 17, 0.95 * live)
      bump = pulse(h, 0, touch, touch + 1, touch + 10)
      mark = V(0, 0.62, 2.12)
    }

    // Aerial Ace and its cousins. The near wing is laid back like a page,
    // then turned through the target, and the body goes round with it.
    mutating func slice(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let set = smooth(t, 40, 80) * wait
      let cock = pulse(t, 4, 26, 32, 50) * wait
      hover(t - 34, 0.7 * wait, 13)
      let whip = pulse(h, 0, touch * 0.5, touch * 0.6, touch)
      let cut = pulse(h, touch * 0.4, touch, touch + 2, touch + 11)
      let open = Wing(sweep: 1.12, raise: 0.24, twist: -0.12, cup: 0.26, hem: 0.18)
      near.pose(open, max(max(cock, 0.8 * set), whip))
      far.pose(.dart, 0.6 * whip)
      near.pose(Wing(sweep: -0.45, raise: -0.14, twist: 0.30, cup: -0.56, hem: 0.26, stream: 0.30), cut)
      far.pose(Wing(sweep: 0.86, raise: 0.10, cup: 0.10), 0.8 * cut)
      body += V(0.02, 0.36, 0.10) * max(cock, 0.8 * set) + V(0.20, -0.62, -0.42) * cut
      head += V(0, -0.24, -0.06) * max(cock, 0.8 * set) + V(-0.06, 0.34, 0.20) * cut
      keel += V(0, 0.08, -0.08) * cock
      coil += (0.85 - coil) * max(set, max(whip, cut))
      tuck += 0.8 * max(whip, cut)
      lid += SIMD2(0.30, 0.16) * max(set, max(whip, cut))
      feel += SIMD2(-0.6, -0.4) * max(whip, cut)
      kick += SIMD2(-0.5, 0.4) * cut
      tail.y -= 0.24 * cut
      // Follow the cut into one whole pirouette on the way home.
      body.y -= 2 * .pi * smooth(h, touch + 5, touch + 25)
      let round = pulse(h, touch + 5, touch + 11, touch + 17, touch + 26)
      both(Wing(sweep: 0.34, raise: 0.16, twist: 0.12, cup: 0.22, hem: 0.24, stream: 0.24), round)
      beat(h - touch - 23, 0.9 * live)
      slash = pulse(h, 0, touch, touch + 1, touch + 9)
      mark = V(0, 0.68, 2.20)
    }

    // A jab with the tongue: wound tight, run out in three frames, back.
    mutating func prick(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let wind = smooth(t, 8, 44) * wait
      let run = pulse(h, 0, touch, touch + 4, touch + 13)
      hover(t - 34, 0.85 * wait, 13)
      coil += (1 - coil) * wind
      coil += (0 - coil) * run
      aim += 0.92 * run
      tuck -= 0.2 * wind
      body += V(-0.18, 0.08, 0) * wind + V(0.10, 0, 0) * run
      head += V(0.10, 0, 0) * wind - V(0.10, 0, 0) * run
      keel.z -= 0.06 * wind
      both(.dart, 0.85 * run)
      let back = pulse(h, touch + 4, touch + 11, touch + 14, touch + 27)
      both(.brake, back)
      body.x -= 0.24 * back
      lid += SIMD2(0.22, 0.16) * max(wind, run)
      feel += SIMD2(0.5, 0.5) * wind - SIMD2(0.6, 0.6) * run
      palms += SIMD2(0.5, 0.5) * wind
      beat(h - touch - 16, 0.9 * live)
      stab = pulse(h, 0, touch, touch + 3, touch + 9)
      mark = V(0, 0.66, 2.16)
    }

    // MARK: Tongue

    // The signature. It runs the tongue out, holds it in both hands like a
    // straw, and three swallows travel up to a very contented face.
    mutating func drink(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age
      let slow: Float = b.move == .absorb ? 1 : 0  // damage arrives late here
      let gather = pulse(t, 3, 21, 25, 40) * live * (1 - smooth(h, 0, 6))
      let end: Float = slow > 0 ? 104 : 27
      let out = max(smooth(t, 24, 46), smooth(h, 0, 4)) * live * (1 - smooth(h, end, end + 10))
      coil += (1 - coil) * gather
      coil += (0.015 - coil) * out
      aim += 0.78 * out
      sway += 0.05 * sin(t * 0.09) * out
      body += V(-0.10, 0, 0) * gather + V(0.17, 0, 0) * out
      head += V(0.10, 0, 0) * gather - V(0.05, 0, 0) * out
      keel += V(0, 0.03, -0.05) * gather + V(0, 0.02, 0.10) * out
      palms += SIMD2(0.72, 0.72) * out + SIMD2(0.4, 0.4) * gather
      clasp += out
      feel += SIMD2(0.36, 0.30) * out - SIMD2(0.3, 0.3) * gather
      both(Wing(sweep: 0.52, raise: 0.12, twist: 0.02, cup: 0.10, hem: 0.08), 0.7 * out)
      hover(t + h - 40, 0.52 * out, 16)
      let first: Float = slow > 0 ? 34 : 5, gap: Float = slow > 0 ? 17 : 6.5, run: Float = slow > 0 ? 20 : 12
      for k in 0..<3 {
        let u = h - first - gap * Float(k)
        if u > 0, u < run { gulps[k] = 21 - 23 * (u / run) }
        let taste = pulse(u, run - 3, run + 1, run + 3, run + 10) * live
        head.x -= 0.10 * taste
        tail.x -= 0.16 * taste
        kick += SIMD2(0.24, 0.24) * taste
        shut(0.9 * taste, 1)
      }
      let full = pulse(h, end + 2, end + 9, end + 14, end + 26) * live
      coil += (0.95 - coil) * full
      shut(full, 1)
      head += V(-0.06, 0, 0.12) * full
      beat(h - end - 6, 0.8 * live)
    }

    // Silk leaves the same tube, in three pulls across the target.
    mutating func spin(_ t: Float, _ live: Float) {
      // On the effect's own clock: silk flies from tick 60 to about 230.
      let gather = pulse(t, 8, 34, 48, 62) * live
      let out = pulse(t, 50, 66, 208, 246) * live
      coil += (1 - coil) * gather
      coil += (0.05 - coil) * out
      aim += 0.80 * out - 0.1 * gather
      let throwing = sin((t - 66) * 0.112) * out
      sway += 0.30 * throwing
      body += V(-0.12, 0, 0) * gather + V(0.12, 0.10 * throwing, 0.12 * throwing) * out
      head += V(0.10, 0, 0) * gather + V(-0.05, 0.22 * throwing, 0) * out
      lid += SIMD2(0.16, 0.16) * max(gather, out)
      feel += SIMD2(-0.4, -0.4) * out
      palms += SIMD2(0.6 + 0.3 * throwing, 0.6 - 0.3 * throwing) * out
      hover(t - 50, 0.55 * out, 14)
      beat(t - 240, 0.8 * live)
    }

    // MARK: Wind, dust and light

    // Gust and Silver Wind. Two enormous claps: open behind, meet in front.
    mutating func fan(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (1 - smooth(h, 6, 24))
      let up = (pulse(t, 14, 40, 45, 55) + 0.9 * pulse(t, 61, 73, 76, 84)) * hold
      let down = (pulse(t, 46, 57, 61, 74) + pulse(t, 77, 86, 91, 110)) * hold
      both(Wing(sweep: 1.22, raise: 0.16, twist: -0.16, cup: 0.10, hem: 0.10), up)
      both(Wing(sweep: -0.50, raise: -0.04, twist: 0.24, cup: -0.52, hem: 0.18, stream: 0.24), down)
      body += V(-0.24, 0, 0) * up + V(0.24, 0, 0) * down
      head += V(0.12, 0, 0) * up - V(0.14, 0, 0) * down
      keel += V(0, -0.05, 0.03) * up + V(0, 0.11, -0.12) * down
      coil += (0.9 - coil) * max(up, down)
      lid += SIMD2(0.26, 0.14) * max(up, down)
      feel += SIMD2(0.45, 0.45) * up - SIMD2(0.55, 0.55) * down
      tail.x += 0.26 * down - 0.15 * up
      kick -= SIMD2(0.42, 0.54) * down
      hover(t - 106, 0.9 * hold, 13)
    }

    // Scales shaken off open wings: spore, flash and every plain status.
    mutating func dust(_ t: Float, _ live: Float) {
      let fold = pulse(t, 4, 26, 40, 54) * live
      let show = pulse(t, 46, 60, 140, 170) * live
      let shake = sin(t * 0.94) * pulse(t, 60, 70, 128, 148) * live
      both(.clapped, 0.9 * fold)
      both(.spread, show)
      near.sweep += 0.10 * shake
      far.sweep -= 0.10 * shake
      edit { $0.hem += 0.16 * shake; $0.stream -= 0.14 * shake }
      body += V(0.10, 0, 0) * fold + V(-0.16, 0, 0.05 * shake) * show
      head += V(0.08, 0, 0) * fold + V(0.02, 0, -0.05 * shake) * show
      keel.y += -0.05 * fold + 0.10 * show
      coil += (0.88 - coil) * max(fold, 0.8 * show)
      shut(fold)
      feel += SIMD2(-0.5, -0.5) * fold + SIMD2(0.20 + 0.10 * shake, 0.20 - 0.10 * shake) * show
      part += 0.3 * show
      palms += SIMD2(0.7, 0.7) * fold
      kick += SIMD2(0.3, 0.22) * show
      beat(t - 158, 0.9 * live)
    }

    // Swift, Shadow Ball, Psychic, the beams. Light pools between closed
    // wings and the opening throws it. A beam keeps them open as sails.
    mutating func cast(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let heavy = b.move == .solarBeam || b.move == .hyperBeam
      let fire: Float = heavy ? 74 : 45
      let hold = live * (1 - smooth(h, 9, 24))
      let fill = pulse(t, 3, fire - 12, fire - 5, fire + 3) * hold
      let flow = max(smooth(t, fire, fire + 9) * hold, pulse(h, 0, 4, 10, 21) * live)
      let jolt = pulse(t, fire - 1, fire + 4, fire + 6, fire + 21) * hold + pulse(h, 0, 4, 6, 18) * live
      let hum = sin(t * 0.88) * flow
      // Solar Beam drinks the sun on flat wings first.
      both(heavy ? .spread : Wing(sweep: 1.16, raise: 0.14, cup: 0.06), heavy ? fill : 0.95 * fill)
      both(.brake, 0.9 * flow)
      edit { $0.sweep += 0.20 * jolt + 0.014 * hum; $0.hem += 0.24 * jolt + 0.05 * hum; $0.stream += 0.30 * jolt }
      body += V(heavy ? -0.30 : -0.12, 0, 0) * fill + V(0.10 - 0.18 * jolt, 0, 0) * flow
      head += V(heavy ? -0.12 : 0.10, 0, 0) * fill
      keel += V(0, 0.06, -0.05) * fill + V(0, 0.02, -0.08 * jolt) * flow
      coil += (1 - coil) * fill
      coil += (0.05 - coil) * flow
      aim += 0.85 * flow
      shut(heavy ? 0.9 * fill : 0.35 * fill)
      lid += SIMD2(0.16, 0.18) * flow
      feel += SIMD2(0.7, 0.7) * fill - SIMD2(0.55, 0.55) * flow
      palms += SIMD2(0.8, 0.8) * fill
      kick += SIMD2(0.30, 0.22) * flow
      hover(t - fire - 20, 0.36 * flow, 14)
      beat(h - 20, 0.9 * live)
    }

    // Sunny Day and Morning Sun: rises, turns its open wings to the light
    // and basks with both eyes closed.
    mutating func bask(_ t: Float, _ live: Float) {
      let climb = pulse(t, 22, 58, 142, 174) * live
      let open = pulse(t, 60, 88, 142, 168) * live
      for (k, p) in [(Float(8), Float(1)), (21, 0.95), (34, 0.85), (47, 0.7)] { beat(t - k, p * live) }
      both(.spread, open)
      let breath = sin((t - 88) * 0.105) * open
      edit { $0.sweep += 0.13 * breath; $0.raise += 0.05 * breath }
      keel.y += 0.24 * climb + 0.02 * breath
      body += V(-0.40, 0, 0) * open
      body.y += 2 * .pi * smooth(t, 24, 74) * (live > 0 ? 1 : 0)
      head += V(-0.10, 0, 0.06 * breath) * open
      shut(open, 0.8)
      coil += (0.60 - coil) * open
      feel += SIMD2(-0.24, -0.24) * open
      part += 0.45 * open
      kick += SIMD2(0.35, 0.28) * open
      palms -= SIMD2(0.5, 0.5) * open
      beat(t - 158, 0.9 * live)
    }

    // Attract. One slow turn to show both sides, a bow, a wink.
    mutating func court(_ t: Float, _ live: Float) {
      let twirl = pulse(t, 14, 30, 58, 74) * live
      let pose = pulse(t, 66, 82, 138, 164) * live
      body.y += 2 * .pi * smooth(t, 20, 70)
      both(Wing(sweep: 0.42, raise: 0.20, twist: 0.12, cup: 0.18, hem: 0.18, stream: 0.22), twirl)
      keel.y += 0.10 * twirl
      let fan = sin((t - 80) * 0.15) * pose
      both(Wing(sweep: 0.24 + 0.34 * fan, raise: 0.14, cup: 0.04), pose)
      body += V(-0.06, 0.16, 0.13) * pose
      head += V(0.06, 0.05, 0.22) * pose
      coil += (0.86 - coil) * max(twirl, pose)
      let blow = pulse(t, 104, 110, 114, 128) * live
      coil -= 0.62 * blow
      aim += 0.35 * blow
      wink += pulse(t, 92, 97, 108, 115) * live
      feel += SIMD2(0.34, 0.10) * pose
      palms += SIMD2(0.95, 0.70) * pose
      clasp += 0.5 * pose
      kick += SIMD2(0.42, -0.20) * pose
      beat(t - 156, 0.8 * live)
    }

    // The old pupa trick. Everything shuts and one shudder sets it hard.
    mutating func harden(_ t: Float, _ live: Float) {
      let shell = pulse(t, 8, 34, 142, 160) * live
      let set = pulse(t, 60, 66, 84, 104) * live
      let burst = pulse(t, 146, 158, 164, 184) * live
      both(.clapped, shell)
      let tremor = sin(t * 1.9) * set
      body += V(0.24 * shell, 0, 0.022 * tremor)
      edit { $0.sweep -= 0.02 * (1 + tremor) * set }
      head.x += 0.16 * shell
      keel.y -= 0.08 * shell
      coil += (1 - coil) * shell
      tuck += 0.9 * shell
      shut(shell)
      feel -= SIMD2(0.95, 0.95) * shell
      palms += SIMD2(1, 1) * shell
      kick += SIMD2(0.75, 0.75) * shell
      tail.x -= 0.28 * shell
      both(.spread, 0.8 * burst)
      beat(t - 166, 0.9 * live)
    }

    // Protect. Both pairs swing round and lap in front, painted side out.
    mutating func guardUp(_ t: Float, _ live: Float) {
      let up = pulse(t, 6, 30, 148, 164) * live
      let struck = pulse(t, 86, 90, 93, 114) * live
      let fling = pulse(t, 150, 160, 165, 184) * live
      both(.shield, up)
      edit { $0.cup += 0.22 * struck; $0.hem += 0.20 * struck; $0.sweep += 0.10 * struck }
      body += V(0.10 * up - 0.18 * struck, 0, 0)
      keel.z -= 0.09 * struck
      head.x += 0.10 * up + 0.10 * struck
      coil += (1 - coil) * up
      tuck += up
      lid += SIMD2(0.24, 0.14) * up
      shut(struck)
      feel -= SIMD2(0.6, 0.6) * up
      palms += SIMD2(0.8, 0.8) * up
      kick += SIMD2(0.4, 0.4) * up
      hoverLight(t, up)
      both(.brake, 0.7 * fling)
      beat(t - 166, 0.9 * live)
    }
    private mutating func hoverLight(_ t: Float, _ w: Float) {
      keel.y += 0.02 * sin(t * 0.13) * w
    }

    // Rest and Recover. It settles on the grass, sits, and shuts the book.
    // Wings breathe a hand's width, the way a butterfly sleeps.
    mutating func roost(_ t: Float, _ live: Float) {
      let down = smooth(t, 10, 36) * (1 - smooth(t, 164, 182)) * live
      let closed = pulse(t, 26, 48, 158, 172) * live
      let sleep = pulse(t, 44, 62, 152, 164) * live
      let thud = pulse(t, 33, 37, 39, 50) * live
      beat(t - 5, 0.8 * live)
      beat(t - 18, 0.8 * live)
      perch = down
      body += (V(-0.04, 0.05, 0) - body) * down
      both(Wing(sweep: 1.18, raise: 0.42, droop: 0.02, twist: 0, cup: 0.04), max(closed, 0.55 * down))
      let breath = sin((t - 60) * 0.098) * sleep
      edit { $0.sweep -= 0.13 * (0.5 + 0.5 * breath) * sleep + 0.10 * thud }
      body.x -= 0.05 * thud
      head += V(0.20 + 0.035 * breath, 0.04, 0.09) * sleep
      head.x += 0.10 * thud
      tail.x -= 0.05 * breath
      shut(sleep, 0.35)
      coil += (0.95 + 0.05 * breath - coil) * max(sleep, 0.6 * down)
      aim += 1.95 * down + 0.75 * sleep
      feel += SIMD2(0.42 + 0.05 * breath, 0.34 + 0.05 * breath) * sleep
      palms += SIMD2(0.35, 0.35) * sleep
      kick += (SIMD2(0.30, 0.24) - kick) * down + 0.22 * thud
      let wake = pulse(t, 158, 167, 172, 186) * live
      feel -= SIMD2(0.5, 0.3) * wake
      both(.spread, 0.5 * wake)
      beat(t - 170, 1.05 * live)
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        // Lets the wind of the blow carry it round on one closed side.
        let slip = pulse(b.age, 46, 70, 88, 130)
        near.pose(Wing(sweep: -0.10, raise: 0.34, cup: 0.16, hem: 0.2), slip)
        far.pose(Wing(sweep: 1.05, raise: -0.05, cup: 0.1), slip)
        body += V(-0.06, -0.24, 0.62) * slip
        head += V(0, 0.26, -0.30) * slip
        coil += (0.8 - coil) * slip
        feel += SIMD2(-0.5, 0.4) * slip
        kick += SIMD2(0.5, -0.4) * slip
        beat(b.age - 118, 0.9)
        return
      }
      let h = b.impact
      let flinch = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 3, 6, 16)
      let reel = pulse(h, 5, 12, 15, 29)
      // Paper in a gale: the body is thrown, the wings wrap after it.
      both(Wing(sweep: 0.62, raise: 0.04, cup: 0.04), 0.5 * flinch)
      both(Wing(sweep: -0.44, raise: 0.10, twist: -0.10, cup: -0.58, hem: -0.30, stream: -0.40), max(hit, 0.55 * shove))
      near.pose(Wing(sweep: 0.10, raise: 0.36, cup: 0.18, hem: 0.18), reel)
      far.pose(Wing(sweep: 0.84, raise: -0.14, cup: 0.10, hem: 0.10), reel)
      body += V(-0.08, -0.06, 0) * flinch + V(-0.40, 0.14, 0.10) * hit + V(-0.04, 0.30, 0.44) * reel
      body.x -= 0.18 * shove
      head += V(0.10, 0, 0) * flinch + V(0.22, 0.05, -0.12) * hit + V(0.04, -0.12, -0.24) * reel
      coil += (0.92 - coil) * max(flinch, shove)
      coil += (0.10 - coil) * hit
      sway += 0.22 * hit - 0.26 * reel
      lid += SIMD2(0.08, 0.16) * flinch
      shut(min(1, max(hit, max(0.75 * reel, 0.8 * shove))), 0.4)
      feel += SIMD2(-0.55, -0.55) * (flinch + shove) + SIMD2(1.0, 0.85) * hit - SIMD2(0.5, 0.2) * reel
      palms += SIMD2(0.7, 0.7) * flinch - SIMD2(0.7, 0.7) * hit
      tail.x += 0.42 * hit - 0.20 * reel
      kick += SIMD2(-0.8, -0.6) * hit + SIMD2(0.5, -0.4) * reel
      guard b.knockout else {
        beat(h - 12, 1.0 * live)
        beat(h - 24, 0.75 * live)
        return
      }
      // Two torn beats, a turn like a falling leaf, and it lies open on
      // the grass, both wings flat, the pattern to the sky.
      near.beat(h - 7, 0.7)
      far.beat(h - 10, 0.4)
      let tip = smooth(h, 7, 23), flat = smooth(h, 15, 28)
      let puff = pulse(h, 23, 27, 28, 36)
      let sigh = pulse(h, 36, 43, 46, 58)
      land = smooth(h, 10, 23)
      ascend = 0.57 * smooth(h, 33, 78)
      body += (V(-1.50, -0.30, 0.06) - body) * tip
      body.y -= 1.5 * (1 - smooth(h, 8, 26)) * smooth(h, 4, 9)
      body.x += 0.05 * puff
      head += (V(0.12, 0.16, 0.12) - head) * tip
      let lift = Wing(sweep: -0.55, raise: 0.12, cup: -0.24, hem: -0.16, stream: -0.2)
      both(lift, 0.9 * pulse(h, 12, 19, 20, 28))
      both(.bed, flat)
      edit { $0.sweep -= 0.10 * puff + 0.03 * sigh; $0.cup -= 0.10 * puff; $0.stream -= 0.16 * puff }
      coil += (0.42 - coil) * tip
      aim += 0.18 * flat
      sway += (0.12 - sway) * flat
      shut(max(hit, smooth(h, 6, 16)))
      feel += (SIMD2(1.15, 1.00) - feel) * flat
      feel += SIMD2(0.16, 0) * pulse(h, 31, 34, 35, 41)  // the last twitch
      part += 0.5 * flat
      palms *= 1 - tip
      palms -= SIMD2(0.5, 0.3) * flat
      kick += (SIMD2(0.36, 0.16) - kick) * tip
      tail.x += (0.06 - tail.x) * tip
    }

    // A back loop, then the whole pattern at once and a very pleased face.
    mutating func triumph(_ t: Float, _ live: Float) {
      let dip = pulse(t, 0, 6, 8, 14) * live
      let loop = pulse(t, 7, 13, 24, 32) * live
      let show = pulse(t, 28, 37, 62, 75) * live
      let wave = sin((t - 34) * 0.62) * pulse(t, 34, 40, 58, 66) * live
      keel.y += 0.72 * pulse(t, 5, 17, 21, 36) * live - 0.09 * dip + 0.06 * show
      body.x += 0.24 * dip - 2 * .pi * smooth(t, 8, 30)  // never unwound
      both(.clapped, 0.8 * dip)
      both(.dart, 0.72 * loop)
      both(.spread, show)
      body += V(-0.14, 0.08, 0.10 + 0.05 * wave) * show
      head += V(-0.04, 0.05, 0.14 - 0.05 * wave) * show
      edit { $0.sweep += 0.05 * wave }
      let pop = pulse(t, 30, 38, 39, 50) * live
      edit { $0.cup += 0.24 * pop; $0.hem += 0.24 * pop; $0.stream += 0.34 * pop }
      coil += (0.95 - coil) * max(dip, loop)
      coil += (0.62 - 0.30 * pulse(t, 44, 49, 51, 58) - coil) * show
      shut(max(0.6 * dip, show), 1)
      feel += SIMD2(-0.6, -0.6) * loop + SIMD2(0.22 + 0.14 * wave, 0.22 - 0.14 * wave) * show
      part += 0.35 * show
      palms += SIMD2(0.75 + 0.55 * wave, 0.75 - 0.55 * wave) * show
      clasp -= 0.6 * show
      kick += SIMD2(0.55 + 0.35 * wave, 0.55 - 0.35 * wave) * show
      beat(t - 62, 0.95 * live)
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

  private static func perform(_ event: Encounter, _ ally: Bool, _ lag: Float) -> (Flyer, Pose) {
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
    var p = Flyer(Float(event.tick) - lag, ally, 1 - busy)
    if let b = beat {
      if b.side == actor {
        let t = b.status ? b.age * 215 / max(1, b.statusDuration) : b.age
        switch b.move.rawValue {
        case "absorb", "mega drain", "giga drain", "leech life": p.drink(b, live)
        case "string shot", "spider web": p.spin(b.age, live)
        case "gust", "twister", "whirlwind", "silver wind", "air cutter", "razor wind": p.fan(b, live)
        case "aerial ace", "wing attack", "steel wing", "cut", "fury cutter", "false swipe": p.slice(b, touch(b), live)
        case "bite", "peck", "poison sting", "thief", "knock off", "pursuit":
          if b.ranged { p.cast(b, live) } else { p.prick(b, touch(b), live) }
        case "sunny day", "morning sun", "synthesis", "rain dance": p.bask(t, live)
        case "attract", "charm", "sweet scent": p.court(t, live)
        case "harden", "defense curl", "bide", "endure": p.harden(t, live)
        case "protect", "detect", "safeguard", "light screen", "reflect": p.guardUp(t, live)
        case "rest", "recover", "refresh": p.roost(t, live)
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
    var spin = Q(angle: 0, axis: V(0, 1, 0))
    var near: Float = 0, far: Float = 0  // sweeps, for everything that trails
  }
  private static func still(_ p: Flyer, _ s: Pose, _ yaw: Float, _ near: Float, _ pivot: V) -> Still {
    let q = turn(s.tilt, s.yaw)
    let along = V(dot(s.position, SIMD2(cos(yaw), -sin(yaw))), s.lift,
      dot(s.position, SIMD2(sin(yaw), cos(yaw))))
    return Still(root: along + q.act(pivot + p.keel * V(near, 1, 1)),
      spin: q * turn(p.body * V(1, near, near)), near: p.near.sweep, far: p.far.sweep)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 57, joints[0].name == "Thorax", joints[3].name == "Sip1",
      joints[29].name == "LUpper", joints[37].name == "LFore", joints[56].name == "RTail4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let ally = species == event.ally.species
    let near: Float = ally ? -1 : 1
    let yaw: Float = ally ? 2.215 : -0.927
    let (p, stage) = perform(event, ally, 0)
    let trail = [Float(1.5), 3, 5, 7.5].map { lag -> Still in
      let (q, s) = perform(event, ally, lag)
      return still(q, s, yaw, near, joints[0].pivot)
    }
    return solve(joints, p, stage, near, still(p, stage, yaw, near, joints[0].pivot), trail)
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Flyer, _ stage: Pose, _ near: Float, _ now: Still, _ trail: [Still]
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
    // Everything loose reads the real path of the body, stage travel and
    // all, seen from the actor's own frame before the stage turns it.
    let frame = turn(stage.tilt, stage.yaw)
    let flow = trail.indices.map { i -> V in
      frame.inverse.act(now.root - trail[i].root) / [Float(1.5), 3, 5, 7.5][i]
    }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, limit: Float) -> Q {
      // Kept at unit length, or rounding would grow along a chain of links.
      let a = normalize(q.act(normalize(rest)))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return (Q(from: a, to: normalize(a - push)) * q).normalized
    }

    let body = turn(p.body * mirror)
    var root = j[0].pivot + p.keel * V(near, 1, 1)
    if p.perch > 0 {
      // Sits on its seat and soles, 285 units under the origin of the bind.
      root.y += (j[0].pivot.y - 0.371 - stage.lift - root.y) * p.perch
      root.x -= root.x * 0.7 * p.perch
    }
    set(0, body, root)
    let abdomen = drag(body * turn(simd_clamp(p.tail, V(-0.4, -0.3, -0.3), V(0.5, 0.3, 0.3)) * mirror),
      V(0, -1, 0), flow[1], 1.5 * (1 - p.perch), limit: 0.24)
    set(1, abdomen, point(0, j[1].pivot))
    let head = body * turn(simd_clamp(p.head, V(-0.40, -0.60, -0.42), V(0.42, 0.60, 0.42)) * mirror)
    set(2, head, point(0, j[2].pivot))

    // Tongue. The spring closes from the tip, so a half wound tongue is a
    // straight shaft with a curl on the end. Its radius shrinks steadily
    // along the tube, and no turn of the coil touches the one inside it.
    let wound = min(1.02, max(0, p.coil))
    let links = 20
    func link(_ k: Int) -> V {
      k + 1 < links ? j[4 + k].pivot - j[3 + k].pivot : j[2 + links].pivot - j[1 + links].pivot
    }
    var q = head, gone: Float = 0
    for k in 0..<links {
      let i = 3 + k, f = Float(k) / Float(links - 1), size = length(link(k))
      let close = smooth(wound, 0.72 * (1 - f) - 0.10, 0.72 * (1 - f) + 0.38)
      let radius = 0.236 * exp(-gone / 0.82)
      gone += size
      var bend = min(0.72, size / radius) * (0.35 * wound + 0.65 * close)
      if k < 4 { bend -= 0.162 * p.aim + [0.22, 0.16, 0.09, 0.05][k] * wound * (1 - p.tuck) - 0.22 * p.tuck }
      q = (q * turn(bend, near * p.sway * (k < 5 ? 0.20 : 0.036), 0)).normalized
      if k > 2 {
        let slack = 1 - 0.8 * wound - 0.5 * min(1, max(p.stab, p.aim))
        q = drag(q, V(0, -0.53, 0.85), flow[min(3, k / 5)], 0.25 * max(0, slack), limit: 0.03)
      }
      set(i, q, k == 0 ? point(2, j[3].pivot) : point(i - 1, j[i].pivot))
    }
    // A swallow swells the tube around the links it is passing.
    for k in 0..<links {
      var swell: Float = 0
      for g in 0..<3 {
        let d = (Float(k) - p.gulps[g]) / 2
        swell += exp(-d * d)
      }
      guard swell > 0.01 else { continue }
      let along = Q(from: V(0, 0, 1), to: normalize(link(k)))
      let fat = 1 + 0.95 * min(1, swell)
      let grow = M(along) * M(diagonal: SIMD4(fat, fat, 1, 1)) * M(along.inverse)
      var to = matrix_identity_float4x4, back = to
      to.columns.3 = SIMD4(j[3 + k].pivot, 1)
      back.columns.3 = SIMD4(-j[3 + k].pivot, 1)
      m[3 + k] = m[3 + k] * to * grow * back
    }

    for (n, s) in [Float(1), -1].enumerated() {
      let mine = s == near
      // Antennae whip: more give in every link.
      let lean = (mine ? p.feel.x : p.feel.y) + 0.50 * p.part
      var a = head
      for k in 0..<3 {
        let i = 23 + 3 * n + k
        a = a * turn(lean * [0.42, 0.34, 0.30][k], 0, -s * p.part * [0.5, 0.2, 0.1][k])
        a = drag(a, V(s * 0.1, 0.75, -0.65), flow[k + 1], 0.9 + 0.5 * Float(k), limit: 0.10 + 0.05 * Float(k))
        set(i, a, k == 0 ? point(2, j[i].pivot) : point(i - 1, j[i].pivot))
      }
      // Lids run along the skull. A turn of 63 degrees crosses the eye.
      var lid = simd_clamp(p.lid, SIMD2(0, 0), SIMD2(0.95, 0.80))
      if mine { lid += (SIMD2(0.52, 0.46) - lid) * min(1, max(0, p.wink)) }
      let over = lid.x + lid.y
      if over > 0.90 { lid *= 0.90 / over }
      let hinge = V(0.7254, 0, -s * 0.6884)
      set(29 + 2 * n, head * Q(angle: 1.10 * lid.x, axis: hinge), point(2, j[29 + 2 * n].pivot))
      set(30 + 2 * n, head * Q(angle: -1.10 * lid.y, axis: hinge), point(2, j[30 + 2 * n].pivot))
      // Hands have no arms. They float a little way toward what they hold.
      let palm = max(-0.8, min(1.3, mine ? p.palms.x : p.palms.y))
      let hold = V(-s * 0.030 * p.clasp, 0.052, 0.050) * palm
      set(33 + n, body * turn(-0.75 * palm, -s * 0.35 * p.clasp * palm, s * 0.16 * palm),
        point(0, j[33 + n].pivot + hold))
      let swing = mine ? p.kick.x : p.kick.y
      let leg = drag(abdomen * turn(-0.85 * swing, 0, s * 0.10 * swing), V(s * 0.1, -0.6, 0.6), flow[2],
        1.9 * (1 - p.perch), limit: 0.34)
      set(35 + n, leg, point(1, j[35 + n].pivot))
    }

    func sail(_ first: Int, _ s: Float, _ hoist: Float) {
      let w = s == near ? p.near : p.far
      func past(_ k: Int) -> Float { s == near ? trail[k].near : trail[k].far }
      func limit(_ x: Float, _ a: Float) -> Float { a * tanh(x / a) }
      // Forward it eases to a stop at the cheeks, or it would cross the face.
      let open = -0.12 - w.sweep
      let sweep = min(1.30, open > 0 ? -0.12 - 0.30 * tanh(open / 0.30) : w.sweep)
      // Late parts still travel toward where the root was.
      let late0 = past(0) - w.sweep, late1 = past(1) - w.sweep, late2 = past(2) - past(1), late3 = past(3) - past(2)
      let give = limit(0.62 * late1, 0.42)
      let hem = w.hem + limit(0.55 * late1, 0.34)
      let cup = w.cup + give
      let raise = w.raise + hoist
      let shoulder = point(0, j[first].pivot)
      let fore = body * turn(w.twist, s * sweep, s * raise)
      set(first, fore, shoulder)
      let outward = V(s * 0.657, -0.754, 0) * s  // hinge across the span
      let mid = fore * Q(angle: s * 0.46 * cup, axis: outward * -s)
      set(first + 1, mid, point(first, j[first + 1].pivot))
      let end = drag(mid * Q(angle: s * 0.54 * cup, axis: outward * -s), V(s * 0.75, 0.66, 0), flow[1], 0.9,
        limit: 0.14)
      set(first + 2, end, point(first + 1, j[first + 2].pivot))
      set(first + 3, fore * Q(angle: hem, axis: V(0.92, s * 0.38, 0)), point(first, j[first + 3].pivot))
      // The hind pair lies behind the fore pair and must stay behind it.
      let need = 0.36 * max(0, hem) + 0.30 * max(0, cup)
      let lead = late0 * 0.8 - need
      let behind = need + 0.5 * (lead + (lead * lead + 0.004).squareRoot())
      let hind = body * turn(w.twist, s * min(1.36, sweep + min(0.40, behind)), s * (raise - w.droop + 0.10 * hoist))
      set(first + 4, hind, point(0, j[first + 4].pivot))
      let lobe = hind * Q(angle: 0.55 * hem + 0.25 * cup, axis: V(0.80, s * 0.60, 0))
      set(first + 5, lobe, point(first + 4, j[first + 5].pivot))
      var t = lobe
      let lags = [0.4 * late1, 0.6 * late2, 0.8 * late3, 0.7 * late3]
      for k in 0..<4 {
        let i = first + 6 + k
        let bend = limit(w.stream * 0.42 + lags[k], 0.27)
        t = t * Q(angle: bend, axis: V(0.46, s * 0.88, 0))
        t = drag(t, V(s * 0.88, -0.46, 0), flow[min(3, k + 1)], 0.55 + 0.20 * Float(k), limit: 0.10)
        set(i, t, point(i - 1, j[i].pivot))
      }
    }
    sail(37, 1, 0)
    sail(47, -1, 0)

    // Meet the target exactly, whatever frame the result arrived on.
    var shift = V.zero
    func reach(_ tip: V, _ weight: Float) {
      guard weight > 0 else { return }
      let at = now.root + frame.act(tip - (j[0].pivot + p.keel * V(near, 1, 1)))
      shift += (p.mark - at) * weight
    }
    reach(point(2, V(0, 720, -118) / 768), p.bump)
    reach(point(22, V(0, 106, 652) / 768), p.stab)
    let blade = near > 0 ? 39 : 49
    reach(point(blade, V(near * 916, 1100, -397) / 768), p.slash)

    // A wing that would brush the turf swings up from its own shoulder.
    let airy = 1 - min(1, p.land)
    if airy > 0 {
      for (first, s) in [(37, Float(1)), (47, Float(-1))] {
        var hoist: Float = 0
        for _ in 0..<5 {
          var low: Float = 0.02, arm: Float = 1
          for (i, v) in hull where i >= first && i < first + 10 {
            let at = frame.act(point(i, v / 768)), y = at.y + max(0, stage.lift) + shift.y
            if y < low {
              low = y
              let r = at - frame.act(point(0, j[first].pivot))
              arm = max(0.45, (r.x * r.x + r.z * r.z).squareRoot())
            }
          }
          guard low < 0.0199 else { break }
          hoist = min(0.8, hoist + min(0.35, (0.02 - low) / arm) * airy)
          sail(first, s, hoist)
        }
      }
    }
    // Fliers are only kept out of the ground. A faint sets the lowest
    // curve exactly on it.
    var low = Float.greatestFiniteMagnitude
    for (i, v) in hull where airy < 1 || i < 37 {
      low = min(low, frame.act(point(i, v / 768)).y)
    }
    for i in 7..<23 { low = min(low, frame.act(point(i, j[i].pivot)).y - 0.012) }
    low += max(0, stage.lift) + shift.y - p.ascend
    let clear = max(0, 0.004 - low) * (1 - p.perch)
    shift.y += clear + (-low - clear) * min(1, p.land)
    var space = matrix_identity_float4x4
    space.columns.3 = SIMD4(frame.inverse.act(shift), 1)
    return m.map { space * $0 }
  }

  // Outermost places of each part, in packed 1/768 units.
  private static let hull: [(Int, V)] = {
    var list: [(Int, V)] = [
      (1, V(0, 302, -320)), (0, V(0, 440, -416)), (1, V(0, 340, -400)), (2, V(0, 498, -290)),
      (2, V(0, 668, -466)), (2, V(0, 560, -440)), (2, V(0, 668, -121)), (2, V(187, 668, -292)),
      (2, V(-187, 668, -292)), (22, V(0, 106, 652)),
    ]
    for (n, s) in [Float(1), -1].enumerated() {
      let wing = 37 + 10 * n
      list += [
        (25 + 3 * n, V(s * 107, 1266, -642)), (25 + 3 * n, V(s * 82, 1160, -555)),
        (35 + n, V(s * 74, 285, -240)), (35 + n, V(s * 74, 320, -206)), (33 + n, V(s * 87, 430, -230)),
        (wing + 2, V(s * 959, 1094, -397)), (wing + 2, V(s * 779, 1252, -397)), (wing + 2, V(s * 916, 1204, -397)),
        (wing + 1, V(s * 441, 1163, -397)), (wing + 1, V(s * 755, 711, -397)), (wing + 3, V(s * 636, 530, -397)),
        (wing + 5, V(s * 319, 122, -415)), (wing + 5, V(s * 240, 169, -415)), (wing + 5, V(s * 465, 503, -415)),
        (wing + 7, V(s * 590, 166, -421)), (wing + 9, V(s * 885, 0, -415)), (wing + 9, V(s * 928, 29, -415)),
        (wing + 9, V(s * 819, 94, -415)),
      ]
    }
    return list
  }()
}
