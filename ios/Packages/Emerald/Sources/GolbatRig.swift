import simd

// Regular 42. The whole front of this bat is a mouth, so the mouth leads.
// Closing it shortens the egg from below, snapping it throws the head. The
// wings are modelled as an upright cape: a stroke swings them fore and aft
// around the body and folds the hand on the way back.
// Joint order comes from skin42. +X is the bat's left, +Z leaves the mouth.
enum GolbatRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private typealias Span = SIMD4<Float>  // arm, forearm, hand, fingertip

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: V(0, 1, 0)) * Q(angle: pitch, axis: V(1, 0, 0))
      * Q(angle: roll, axis: V(0, 0, 1))
  }
  private static func turn(_ v: V) -> Q { turn(v.x, v.y, v.z) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // MARK: Wings

  // Each angle is relative to the segment before it. Rise lifts, sweep
  // goes aft and a positive twist carries the trailing hem behind the arm.
  private struct Sail {
    var rise = Span(-0.04, 0.10, -0.16, -0.04)
    var sweep = Span(0.16, -0.10, 0.12, 0.06)
    var twist: Float = 0.10
    var fold: Float = 0.10  // hand down along the forearm, fingers together
    var hem: Float = 0  // free edge, positive blown aft

    mutating func pose(_ up: Span, _ aft: Span, _ roll: Float, _ shut: Float, _ w: Float) {
      rise += (up - rise) * w
      sweep += (aft - sweep) * w
      twist += (roll - twist) * w
      fold += (shut - fold) * w
      hem *= 1 - w
    }
    // Elbow first, wrist second, fingertip last. The hand half closes on
    // the recovery so the skin spills air, then cracks open at the bottom.
    mutating func beat(_ t: Float, _ power: Float) {
      func up(_ lag: Float) -> Float { pulse(t - lag, 0, 8, 10, 16) }
      func down(_ lag: Float) -> Float { pulse(t - lag, 10, 17, 19, 32) }
      let u = Span(up(0), up(1.5), up(3), up(5)) * power
      let d = Span(down(0), down(1.7), down(3.4), down(5.6)) * power
      rise += Span(0.46, 0.20, 0.15, 0.10) * u - Span(0.36, 0.20, 0.17, 0.16) * d
      sweep += Span(0.44, 0.12, 0.30, 0.20) * u - Span(0.56, 0.22, 0.24, 0.20) * d
      twist += (0.34 * down(1) - 0.24 * up(1)) * power
      fold += 0.30 * up(3) * power
      hem += (0.46 * (down(0) - down(5)) - 0.34 * (up(0) - up(4))) * power
    }
    mutating func high(_ w: Float) {
      pose(Span(0.42, 0.20, 0.16, 0.10), Span(0.22, 0.05, 0.05, 0.05), -0.10, 0, w)
    }
    mutating func brake(_ w: Float) {
      pose(Span(0.24, 0.08, 0.05, 0.02), Span(-0.38, -0.22, -0.20, -0.16), 0.42, 0, w)
    }
    mutating func stream(_ w: Float) {
      pose(Span(0.10, -0.12, -0.24, -0.12), Span(0.86, 0.26, 0.24, 0.10), 0.24, 0.42, w)
    }
    // Arms forward, hands across the front, membrane hanging from them. The
    // outer wing laps over the inner one instead of cutting through it.
    mutating func cloak(_ w: Float, _ outer: Float = 0) {
      pose(Span(-0.16, -0.26, -0.22, -0.10) - Span(0.05, 0.05, 0, 0) * outer,
        Span(-0.72 + 0.10 * outer, -0.62, -1.10 + 0.20 * outer, -1.25), 0.04, 0.05, w)
    }
    mutating func furl(_ w: Float) {
      pose(Span(-0.42, 0.10, 0.02, -0.05), Span(0.62, 0.24, 0.10, 0.02), 0.05, 0.97, w)
    }
    // Flat on its back the wing plane is a hand above the ground.
    mutating func spill(_ w: Float) {
      pose(Span(-0.22, -0.16, -0.20, -0.12), Span(0.42, -0.12, -0.20, -0.04), 0.02, 0.16, w)
    }
  }

  // MARK: Performance

  // Pitch, yaw and roll. Positive yaw and roll open toward the camera side,
  // which is the bind right for the partner and the bind left for a foe.
  private struct Bat {
    var keel = V(0, 0.31, -0.06)
    var body = V(0.06, 0.05, 0)
    var crown = V.zero
    var shut: Float = 0.10  // 1 is lips together, below 0 is past the bind
    var skew: Float = 0  // jaw slides toward the camera side while chewing
    var near = Sail(), far = Sail()
    var kick = SIMD2<Float>(0.10, -0.06)  // camera side, far side
    var curl: Float = 0  // feet drawn up under the belly
    var ears = SIMD2<Float>(0, 0)  // positive lays them back
    var squash: Float = 0
    var gulp: Float = 0  // a swallow swelling the belly
    var perch: Float = 0  // both feet solved onto the ground
    var land: Float = 0
    var ascend: Float = 0  // the stage lifts a fainted bat out
    var fangs: Float = 0  // weights of the contact solve
    var slash: Float = 0
    var second: Float = 0
    var bump: Float = 0
    var mark = V(0, 0.62, 2.12)

    mutating func both(_ edit: (inout Sail) -> Void) {
      edit(&near)
      edit(&far)
    }
    mutating func wrap(_ w: Float) {
      near.cloak(w, 1)
      far.cloak(w)
    }
    mutating func beat(_ t: Float, _ power: Float, lag: Float = 0.8) {
      near.beat(t, power)
      far.beat(t - lag, power * 0.96)
      keel.y += (0.115 * pulse(t, 13, 25, 27, 50) - 0.052 * pulse(t, 1, 9, 11, 17)) * power
      keel.z += 0.035 * pulse(t, 14, 24, 27, 46) * power
      body.x += (0.10 * pulse(t, 2, 10, 12, 19) - 0.12 * pulse(t, 13, 21, 24, 42)) * power
      kick -= SIMD2(0.16, 0.19) * pulse(t, 14, 24, 28, 46) * power
      squash -= 0.030 * pulse(t, 13, 19, 21, 32) * power
    }

    // A heavy, irregular flier: two hauling strokes, a stall on locked
    // wings, a scrambling catch. It hunts by ear between them.
    init(_ tick: Float, _ hero: Bool, _ quiet: Float) {
      let clock = tick + (hero ? 0 : 131)
      let t = clock.truncatingRemainder(dividingBy: 214)
      for (start, power) in [
        (2, 0.94), (33, 0.78), (63, 0.88), (128, 1.08), (152, 0.62), (174, 0.70),
      ] as [(Float, Float)] {
        beat(t - start, power)
      }
      // The next cycle's first haul is already loaded at the seam.
      let stall = pulse(t, 92, 116, 128, 142)
      keel.y -= 0.10 * stall
      both { $0.pose(Span(0.12, 0.10, 0.04, 0.08), Span(0.05, -0.04, 0.06, 0.05), 0.30, 0, 0.8 * stall) }
      body.x += 0.07 * stall
      let drift = sin(clock * 0.0171), sway = cos(clock * 0.0239)
      keel += V(0.05 * drift, 0, 0.03 * sway)
      body += V(0, 0.06 * sway, -0.09 * drift)
      near.rise += Span(0.05, 0.03, 0.02, 0.02) * drift
      far.rise -= Span(0.05, 0.03, 0.02, 0.02) * drift
      kick += SIMD2(0.10, -0.08) * sway

      // Panting: the jaw hangs, never quite still, and works on the beat.
      shut += 0.07 * pulse(t, 6, 20, 26, 44) + 0.06 * pulse(t, 66, 82, 88, 104)
      let m = clock.truncatingRemainder(dividingBy: 642)
      let ping = pulse(m, 84, 88, 109, 121) - 0.85 * pulse(m, 116, 121, 143, 160)
      let cock = pulse(m, 86, 90, 106, 118)
      body.y += 0.30 * ping * quiet
      crown += V(0.02, 0.10 * ping, 0.12 * cock) * quiet
      ears += SIMD2(-0.5, 0.35) * cock * quiet
      for k in [Float(92), 98, 126, 131] {
        ears += SIMD2(0.9, 0.55) * pulse(m, k, k + 2, k + 2, k + 6) * quiet
      }
      // Something edible flies past. Lunge, snap, work it down, gape again.
      let see = pulse(m, 306, 318, 326, 333) * quiet
      let snap = pulse(m, 328, 334, 338, 353) * quiet
      let chew = pulse(m, 330, 334, 384, 398) * quiet
      let grind = sin((m - 336) * 0.42)
      shut += (-0.16 - shut) * see
      shut += (0.94 - 0.16 * max(0, grind) - shut) * chew
      skew += 0.6 * grind * chew
      keel.z += 0.13 * snap - 0.05 * see
      body.x += 0.30 * snap - 0.16 * see
      body.y += 0.22 * (see + snap)
      squash += 0.05 * see - 0.05 * snap
      gulp += pulse(m, 388, 397, 400, 415) * quiet
      crown.x -= 0.13 * pulse(m, 384, 394, 399, 414) * quiet
      ears += SIMD2(0.5, 0.5) * snap
    }

    mutating func emerge(_ t: Float) {
      // Out of the ball rolled in its own wings. They fly open on a scream
      // and the bat drops half a body length before it owns the air.
      let packed = 1 - smooth(t, -8, 5)
      let burst = pulse(t, -4, 6, 10, 24)
      wrap(packed)
      both {
        $0.high(burst)
      }
      shut += (1 - shut) * packed
      shut += (-0.22 - shut) * burst
      curl += packed
      body.x += 0.30 * packed - 0.30 * burst
      crown.x -= 0.14 * burst
      ears += SIMD2(0.7, 0.7) * packed - SIMD2(0.4, 0.4) * burst
      squash += 0.08 * packed - 0.10 * burst
      keel.y -= 0.16 * pulse(t, 14, 26, 28, 42)
      beat(t - 19, 1.15)
      beat(t - 41, 0.8)
    }

    // Hold station in front of the target until the damage arrives.
    mutating func tread(_ t: Float, _ power: Float, _ period: Float = 24) {
      guard t > 0 else { return }
      let u = t.truncatingRemainder(dividingBy: period), gain = power * smooth(t, 0, 7)
      near.beat(u, gain)
      far.beat(u, gain)
      keel.y += 0.04 * pulse(u, 13, 18, 20, period) * gain
    }

    // MARK: Contact moves

    // Every fang move: gape, hit, shut. The jaws close on the touch frame,
    // then the whole bat wrings its catch before it lets go.
    mutating func chomp(_ b: BattleBeat, _ touch: Float, _ live: Float, dive: Bool = false, sip: Bool = false) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let coil = pulse(t, 3, 24, 30, 46) * wait
      let hang = smooth(t, dive ? 66 : 44, dive ? 96 : 72) * wait
      let rush = pulse(h, 0, touch * 0.7, touch, touch + 4)
      let hold: Float = sip ? 23 : 15
      let grip = pulse(h, touch - 2.5, touch, touch + hold - 5, touch + hold)
      let wring = sin((h - touch) * (sip ? 0.62 : 0.92)) * pulse(h, touch, touch + 3, touch + hold - 7, touch + hold - 2)
      let off = pulse(h, touch + hold - 5, touch + hold + 1, touch + hold + 4, touch + hold + 15)

      shut += (0.86 - shut) * coil
      shut += (-0.24 - shut) * max(hang * 0.8, rush)
      shut += (0.80 - shut) * grip
      shut += (-0.10 - shut) * off
      ears += SIMD2(0.9, 0.9) * max(rush, grip) - SIMD2(0.25, 0.25) * hang
      squash += 0.10 * coil - 0.11 * rush + 0.09 * grip

      keel += V(0, dive ? 0.20 : 0.03, -0.11) * coil + V(0, dive ? 0.12 : 0.05, 0) * hang
      body += V(0.24, 0.18, 0.08) * coil
      body.x += ((dive ? 0.10 : -0.14) - body.x) * hang
      crown.x += 0.12 * coil - 0.16 * max(hang, rush)
      both {
        $0.pose(Span(0.28, 0.16, -0.06, 0.02), Span(0.62, 0.10, 0.22, 0.12), -0.1, 0.38, coil)
        $0.high(0.45 * hang)
      }
      tread(t - (dive ? 22 : 38), wait * 0.92)
      both {
        $0.stream(max(rush, 0.35 * grip))
        // Hug the prey with both wings while the teeth are in.
        $0.pose(Span(0.02, -0.12, -0.08, -0.06), Span(-0.42, -0.46, -0.52, -0.30), 0.10, 0.22, 0.82 * grip)
      }
      body.x += ((dive ? 0.74 : 0.42) - body.x) * max(rush, 0.75 * grip)
      body.y *= 1 - rush
      body.z *= 1 - rush
      body += V(-0.05, 0.20, 0.26) * (wring * (sip ? 0.35 : 1))
      crown.z += 0.12 * wring
      if sip {
        // Three long swallows travel from the lips down to the belly.
        for k in 0..<3 {
          let u = h - touch - 3 - 5.5 * Float(k)
          gulp += pulse(u, 0, 3, 4, 8) * live
          shut += 0.14 * pulse(u, -2, 1, 2, 5) * grip
        }
      }
      curl += 0.7 * rush + 0.35 * grip
      kick += SIMD2(-0.5, -0.36) * grip + SIMD2(0.55, 0.40) * off
      both { $0.brake(off) }
      body.x -= 0.46 * off
      keel.y += 0.05 * off
      beat(h - touch - hold - 5, 0.95 * live)
      fangs = pulse(h, 0, touch, touch + hold - 5, touch + hold + 6)
      mark = V(0.05 * wring, 0.62, 2.08 - 0.07 * grip)
    }

    // Blade work. The hand opens at the last instant and the long outer
    // finger draws the cut. Wing Attack answers it with the other side.
    mutating func rake(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let twice = b.move == .wingAttack
      let cock = pulse(t, 3, 28, 33, 50) * wait
      let set = smooth(t, 46, 78) * wait
      let whip = pulse(h, 0, touch * 0.5, touch * 0.6, touch)
      let first = pulse(h, touch * 0.4, touch, touch + 2, touch + 10)
      let next: Float = twice ? pulse(h, touch + 1, touch + 7, touch + 9, touch + 18) : 0
      tread(t - 44, wait * 0.62)
      body += V(0.14, -0.24, -0.16) * cock + V(0.02, -0.32, 0.18) * set
      crown += V(0, 0.18, 0) * (cock + set)
      squash += 0.07 * cock
      let load = Span(0.40, 0.26, 0.02, 0.10), loadAft = Span(0.70, 0.18, 0.34, 0.18)
      near.pose(load, loadAft, -0.20, 0.35, max(cock, 0.72 * set))
      near.pose(Span(0.34, 0.20, 0.10, 0.10), Span(0.30, 0.10, 0.46, 0.30), -0.1, 0.05, whip)
      far.pose(Span(0.20, 0.10, -0.02, 0), Span(0.66, 0.22, 0.24, 0.10), 0.1, 0.3, 0.7 * whip)
      near.pose(Span(-0.12, -0.10, -0.16, -0.10), Span(-0.62, -0.52, -0.42, -0.30), 0.36, -0.06, first)
      body += V(0.16, 0.44, -0.24) * (first * -1) + V(0.10, 0, 0) * first
      body.y += 0.10 * first
      crown.y += 0.18 * first
      far.pose(Span(-0.10, -0.10, -0.16, -0.10), Span(-0.62, -0.52, -0.42, -0.30), 0.36, -0.06, next)
      body += V(0.10, 0.52, 0.28) * next
      crown.y -= 0.20 * next
      shut += (0.62 - shut) * max(cock, 0.8 * set)
      shut += (-0.12 - shut) * max(first, next)
      ears += SIMD2(0.7, 0.7) * max(whip, max(first, next))
      let clear = pulse(h, touch + (twice ? 11 : 6), touch + 16, touch + 18, touch + 29)
      both { $0.brake(clear) }
      body.x -= 0.26 * clear
      kick += SIMD2(0.44, 0.58) * clear
      curl += 0.5 * (set + first)
      beat(h - touch - 20, 0.8 * live)
      slash = pulse(h, 0, touch, touch + 1, touch + 9)
      second = next
      mark = V(0, 0.66, 2.24)
    }

    // No technique at all: shut the mouth, throw the egg.
    mutating func ram(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let squeeze: Float
      if b.move == .facade {
        squeeze = (0.7 * pulse(t, 2, 12, 13, 21) + 0.85 * pulse(t, 26, 36, 37, 45)
          + pulse(t, 50, 60, 61, 70)) * wait
      } else {
        squeeze = pulse(t, 5, 32, 44, 66) * wait
      }
      let ready = smooth(t, 58, 82) * wait
      wrap(0.62 * squeeze)
      both {
        $0.high(0.5 * ready)
      }
      tread(t - 64, 0.8 * wait)
      let hurl = pulse(h, 0, touch * 0.8, touch, touch + 7)
      let bonk = pulse(h, touch - 2, touch, touch + 2, touch + 7)
      let spring = pulse(h, touch + 2, touch + 9, touch + 12, touch + 25)
      both { $0.stream(hurl) }
      shut += (1 - shut) * max(squeeze, max(0.7 * ready, hurl))
      shut += (-0.05 - shut) * spring
      squash += 0.11 * squeeze - 0.08 * hurl + 0.21 * bonk
      body.x += 0.22 * squeeze - 0.16 * ready
      body += (V(0.30, 0, 0) - body) * (0.85 * hurl)
      keel.y -= 0.08 * squeeze
      curl += hurl + 0.6 * squeeze
      ears += SIMD2(1, 1) * max(squeeze, hurl)
      both { $0.brake(spring) }
      body.x -= 0.38 * spring
      kick += SIMD2(0.6, 0.44) * spring
      beat(h - touch - 17, 0.9 * live)
      bump = pulse(h, 0, touch, touch + 2, touch + 11)
      mark = V(0, 0.60, 2.16)
    }

    // Settle to the ground, hide behind the cape, then be all mouth.
    mutating func startle(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, 3))
      let hide = smooth(t, 6, 32) * wait
      let peek = pulse(t, 46, 55, 68, 76) * wait
      let boo = pulse(h, 0, 3, 12, 23)
      wrap(0.92 * smooth(t, 6, 32) * live * (1 - smooth(h, 0, 7)))
      both {
        $0.high(pulse(h, 0, 7, 13, 24))
      }
      // Leaning into the stalk would drop the cape, so the arms lift it.
      both {
        $0.rise += Span(0.05, 0.10, 0.08, 0) * hide
        $0.twist -= 0.10 * hide
      }
      near.sweep += Span(0.06, 0.16, 0.22, 0.10) * peek
      shut += (1 - shut) * hide
      shut += (-0.28 - shut) * boo
      keel.y += -0.10 * hide + 0.17 * boo
      body += V(0.16, -0.06, 0) * hide + V(-0.18, 0, 0) * boo
      crown += V(0.04, 0.16, 0.15) * peek + V(-0.20, 0, 0) * boo
      squash += 0.07 * hide - 0.15 * boo
      ears += SIMD2(0.8, 0.8) * hide - SIMD2(0.6, 0.6) * boo + SIMD2(-0.9, 0) * peek
      curl += 0.6 * hide
      kick += SIMD2(0.5, 0.5) * boo
      let quake = sin(h * 1.3) * boo
      near.rise += Span(0, 0.03, 0.05, 0.07) * quake
      far.rise -= Span(0, 0.03, 0.05, 0.07) * quake
      crown.z += 0.05 * quake
      beat(h - 22, 0.8 * live)
    }

    // MARK: Voice, breath and air

    // The cry is sung through the open throat on the effect's own crests.
    // The body rears off its hips and the hem of both wings buzzes.
    mutating func cry(_ b: BattleBeat, _ live: Float) {
      let t = b.age * 215 / max(215, b.statusDuration)
      let crests: [Float]
      switch b.move.rawValue {
      case "screech": crests = [76, 89]
      case "roar": crests = [78, 98]
      default: crests = [59, 83, 107]
      }
      let start = crests[0], end = crests[crests.count - 1]
      let breath = pulse(t, 8, start - 18, start - 12, start - 1) * live
      let voice = pulse(t, start - 9, start + 1, end + 26, end + 50) * live
      var hit: Float = 0, rock: Float = 0
      for (k, crest) in crests.enumerated() {
        let tone = pulse(t, crest - 7, crest, crest + 4, crest + 19) * live
        hit += tone
        rock += (k % 2 == 0 ? 1 : -1) * tone
      }
      let buzz = sin(t * (b.move == .screech ? 1.45 : 1.1)) * voice
      shut += (0.78 - shut) * breath
      shut += (-0.05 - 0.22 * hit - shut) * voice
      shut += 0.035 * buzz
      squash += 0.11 * breath - 0.05 * voice - 0.05 * hit
      gulp += 0.5 * breath
      keel += V(0, 0.05 * voice - 0.05 * breath, -0.06 * breath + 0.05 * hit)
      body += V(0.17, 0, 0) * breath + V(-0.17, 0, 0) * voice + V(0.06, 0.12, 0.13) * rock
      crown += V(0.08, 0, 0) * breath + V(-0.16, 0, 0) * voice + V(-0.05, 0, 0.05) * rock
      crown.z += 0.02 * buzz
      ears += SIMD2(0.8, 0.8) * breath + SIMD2(-0.5, -0.5) * voice + SIMD2(0.35, -0.35) * buzz
      both {
        $0.pose(Span(-0.10, -0.12, -0.10, -0.05), Span(-0.10, -0.30, -0.36, -0.20), 0.1, 0.45, breath)
        $0.pose(Span(0.24, 0.12, 0.09, 0.06), Span(0.02, -0.02, 0.02, 0.05), 0.05, 0, voice)
        $0.hem += 0.13 * buzz + 0.20 * hit
      }
      near.rise += Span(0.10, 0.06, 0.05, 0.04) * rock
      far.rise -= Span(0.10, 0.06, 0.05, 0.04) * rock
      kick += SIMD2(0.22 * rock + 0.10 * voice, -0.22 * rock + 0.14 * voice)
      beat(t - end - 38, 0.9 * live)
    }

    // Anything thrown from the mouth. The belly fills, the throat opens at
    // the launch and the wings catch the kick.
    mutating func spit(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let heavy = b.move == .solarBeam || b.move == .hyperBeam
      let fire: Float = heavy ? 74 : 45
      let hold = live * (1 - smooth(h, 9, 22))
      let fill = pulse(t, 3, fire - 8, fire - 4, fire + 3) * hold
      let flow = max(smooth(t, fire, fire + 8) * hold, pulse(h, 0, 4, 10, 21) * live)
      let jolt = pulse(t, fire - 1, fire + 4, fire + 6, fire + 21) * hold + pulse(h, 0, 4, 6, 18) * live
      let shake = sin(t * 0.91) * flow
      shut += (0.72 - shut) * fill
      shut += (-0.20 - 0.08 * jolt - shut) * flow
      shut += 0.02 * shake
      gulp += 0.9 * fill
      squash += 0.08 * fill - 0.06 * flow
      both {
        $0.pose(Span(0.30, 0.16, 0.02, 0.04), Span(0.44, 0.10, 0.16, 0.10), -0.1, 0.22, fill)
        $0.brake(0.84 * flow)
        $0.sweep += Span(0.14, 0.09, 0.10, 0.08) * jolt
        $0.hem += 0.32 * jolt + 0.05 * shake
      }
      body += V(-0.20, 0, 0) * fill + V(0.13 - 0.16 * jolt, 0, 0) * flow
      crown += V(0.10, 0, 0) * fill + V(-0.14, 0, 0.02 * shake) * flow
      keel += V(0, 0.07 * fill - 0.02 * flow, -0.07 * fill - 0.07 * jolt)
      ears += SIMD2(0.7, 0.7) * flow
      kick += SIMD2(0.34, 0.24) * flow
      tread(t - fire - 16, 0.42 * flow, 22)
      beat(h - 20, 0.9 * live)
    }

    // The wings do the throwing. Two full hauls, jaw clenched.
    mutating func fanning(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (1 - smooth(h, 6, 24))
      let up = (pulse(t, 19, 42, 45, 56) + 0.85 * pulse(t, 60, 73, 75, 84)) * hold
      let down = (pulse(t, 46, 58, 61, 75) + pulse(t, 76, 86, 90, 109)) * hold
      both {
        $0.high(up)
        $0.sweep += Span(0.44, 0.10, 0.18, 0.12) * up
        $0.pose(Span(-0.18, -0.14, -0.12, -0.10), Span(-0.70, -0.42, -0.30, -0.22), 0.46, 0, down)
        $0.hem += 0.30 * up - 0.24 * down
      }
      body += V(-0.22, 0, 0) * up + V(0.30, 0, 0) * down
      keel += V(0, 0.10 * down - 0.05 * up, -0.07 * down)
      shut += (0.70 - shut) * max(up, down)
      squash += 0.05 * up - 0.06 * down
      ears += SIMD2(0.6, 0.6) * down
      kick -= SIMD2(0.40, 0.52) * down
      tread(t - 108, 0.85 * hold)
    }

    // Drink at a distance: hang in the air and swallow what comes back.
    mutating func siphon(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age
      let reach = max(smooth(t, 26, 74), smooth(h, 0, 4)) * live * (1 - smooth(h, 26, 44))
      let gather = pulse(t, 4, 22, 28, 46) * live * (1 - smooth(h, 0, 6))
      shut += (0.70 - shut) * gather
      shut += (-0.16 - shut) * reach
      wrap(0.35 * gather)
      both {
        $0.pose(Span(0.16, 0.05, 0.02, 0.02), Span(-0.32, -0.26, -0.22, -0.14), 0.12, 0, reach)
      }
      body += V(0.16, 0, 0) * gather + V(-0.06, 0, 0) * reach
      crown.x -= 0.14 * reach
      tread(t + h - 74, 0.45 * reach, 28)
      for k in 0..<4 {
        let u = h - 15 - 7 * Float(k)
        let swallow = pulse(u, 0, 3, 4, 9) * live
        shut += 0.62 * swallow
        gulp += pulse(u, 3, 7, 8, 14) * live
        crown.x -= 0.07 * swallow
      }
      squash += 0.05 * gather
      ears -= SIMD2(0.3, 0.3) * reach
      beat(h - 47, 0.8 * live)
    }

    // Climb, bank through a full turn, then shake the sky awake.
    mutating func forecast(_ t: Float, _ live: Float) {
      let bow = pulse(t, 2, 22, 27, 42) * live
      let lift = pulse(t, 30, 55, 139, 171) * live
      let whirl = pulse(t, 38, 52, 82, 100) * live
      let open = pulse(t, 92, 112, 141, 172) * live
      let shake = sin(t * 0.8) * pulse(t, 96, 106, 134, 150) * live
      body += V(0.26, 0, 0) * bow + V(0, 2 * .pi * smooth(t, 41, 96), 0.30 * whirl) + V(-0.26, 0, 0) * open
      crown.x -= 0.18 * open
      keel.y += 0.27 * lift - 0.09 * bow
      both {
        $0.furl(0.4 * bow)
        $0.pose(Span(0.16, 0.10, 0.02, 0), Span(0.20, 0.05, 0.10, 0.08), 0.30, 0, whirl)
        $0.high(open)
        $0.hem += 0.13 * shake
      }
      shut += (0.8 - shut) * max(bow, 0.8 * whirl)
      shut += (-0.20 + 0.05 * shake - shut) * open
      ears += SIMD2(0.4, -0.4) * shake
      squash += 0.08 * bow - 0.06 * open
      kick += SIMD2(0.3, 0.2) * open
      beat(t - 27, live)
      beat(t - 151, 0.9 * live)
    }

    // Feet down, cape round. Asleep it breathes there. On guard it braces
    // against its own claws, gives when struck and throws the cape open.
    mutating func roost(_ t: Float, _ live: Float, asleep: Bool) {
      let down = smooth(t, 9, 33) * (1 - smooth(t, asleep ? 162 : 152, asleep ? 180 : 170)) * live
      let caped = smooth(t, 24, asleep ? 56 : 44) * (1 - smooth(t, asleep ? 158 : 146, 168)) * live
      let thud = pulse(t, 29, 34, 35, 45) * live
      perch = down
      both {
        $0.high(0.55 * pulse(t, 6, 18, 25, 38) * live)
      }
      wrap(caped)
      body += (V(0.05, 0.05, 0) - body) * down
      squash += 0.13 * thud
      shut += (1 - shut) * smooth(t, 26, 40) * (1 - smooth(t, asleep ? 154 : 148, 164)) * live
      ears += SIMD2(0.7, 0.7) * caped
      if asleep {
        let snore = sin((t - 60) * 0.112) * smooth(t, 54, 70) * caped
        let yawn = pulse(t, 5, 17, 23, 33) * live
        shut += (-0.26 - shut) * yawn
        shut -= 0.09 * max(0, snore) * caped
        crown.x += 0.20 * caped - 0.18 * yawn - 0.04 * snore
        body += V(0.12, 0, 0.05) * caped
        gulp += 0.55 * max(0, snore)
        both { $0.sweep += Span(0.05, 0.05, 0.02, 0) * snore }
        let wake = pulse(t, 160, 170, 176, 190) * live
        shut += (-0.16 - shut) * wake
        ears -= SIMD2(0.5, 0.5) * wake
      } else {
        let struck = pulse(t, 86, 90, 93, 114) * live
        body.x += 0.08 * caped - 0.17 * struck
        squash += 0.07 * struck + 0.04 * caped
        both { $0.sweep += Span(0.06, 0.12, 0.10, 0.04) * struck }
        let fling = pulse(t, 146, 158, 164, 184) * live
        both { $0.high(fling) }
        shut += (-0.22 - shut) * fling
        crown.x -= 0.16 * fling
      }
      beat(t - (asleep ? 170 : 162), live)
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        // A bat turns side on, folds one wing and lets the blow go by.
        let slip = pulse(b.age, 46, 74, 90, 134)
        near.high(slip)
        far.furl(0.72 * slip)
        body += V(-0.05, 0, 0.52) * slip
        crown.z -= 0.20 * slip
        curl += 0.6 * slip
        let jeer = pulse(b.age, 88, 92, 95, 100) + pulse(b.age, 101, 105, 108, 114)
        shut += (0.75 - shut) * slip
        shut += (-0.15 - shut) * jeer
        return
      }
      let h = b.impact
      let flinch = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 3, 6, 16)
      let reel = pulse(h, 4, 12, 15, 28)
      both {
        $0.pose(Span(-0.02, -0.10, -0.05, 0), Span(-0.10, -0.28, -0.38, -0.20), 0.1, 0.34, 0.6 * flinch)
        // The body goes first. Arms, hands and hem are left behind it.
        $0.pose(Span(0.16, 0.12, 0.10, 0.08), Span(-0.66, -0.36, -0.42, -0.34), 0.1, 0.1, max(hit, 0.6 * shove))
        $0.hem -= 0.45 * hit + 0.18 * shove
      }
      near.pose(Span(0.50, 0.20, 0.10, 0.10), Span(0.10, 0, 0.12, 0.10), 0, 0, reel)
      far.pose(Span(-0.34, -0.20, -0.20, -0.10), Span(0.14, 0.10, 0.16, 0.10), 0.2, 0.3, reel)
      body += V(0.10, -0.06, 0) * flinch + V(-0.36, 0.14, 0.10) * hit + V(-0.06, 0.28, 0.42) * reel
      body.x -= 0.18 * shove
      crown += V(0.08, 0, 0) * flinch + V(-0.22, 0.05, -0.12) * hit + V(0.10, -0.12, -0.20) * reel
      shut += (0.72 - shut) * flinch
      shut += (0.9 - shut) * (0.7 * shove)
      shut += (-0.20 - shut) * hit
      shut += (0.45 - shut) * reel
      squash += 0.17 * hit - 0.07 * reel + 0.05 * shove
      ears += SIMD2(0.8, 0.8) * (flinch + shove) + SIMD2(1, 1) * hit
      kick += SIMD2(-0.7, -0.5) * hit + SIMD2(0.5, -0.4) * reel
      guard b.knockout else {
        beat(h - 11, 0.95 * live)
        beat(h - 25, 0.7 * live)
        return
      }
      // One stroke finds no air. It tips over backwards and comes down
      // flat, mouth to the sky, with the wings settling a moment later.
      beat(h - 8, 0.45)
      let tip = smooth(h, 8, 23)
      let slump = smooth(h, 20, 36)
      let bounce = pulse(h, 23, 27, 28, 35)
      let sigh = pulse(h, 38, 44, 48, 60)
      land = smooth(h, 12, 23)
      ascend = 0.57 * smooth(h, 33, 78)
      keel.y += 0.07 * bounce
      body += (V(-1.34, 0.22, 0.12) - body) * tip
      body.x += 0.13 * bounce
      crown += (V(-0.10, 0.12, 0.10) - crown) * tip
      both {
        $0.high(0.75 * pulse(h, 12, 20, 21, 28))
        $0.spill(slump)
        $0.rise += Span(0.10, 0.10, 0.12, 0.12) * bounce
        $0.sweep -= Span(0.22, 0.10, 0.12, 0.10) * bounce
      }
      near.rise.x += 0.10 * slump
      shut += (-0.05 - shut) * tip
      shut += (0.20 - shut) * slump
      shut -= 0.20 * sigh
      squash += (0.03 - squash) * tip + 0.09 * bounce
      kick += (SIMD2(0.55, 0.30) - kick) * tip
      kick += SIMD2(-0.22, 0.16) * pulse(h, 30, 33, 34, 39)  // one last twitch
      curl *= 1 - tip
      ears += (SIMD2(0.9, 0.5) - ears) * slump
    }

    // Roll over the top, drop onto both feet, and laugh with everything.
    mutating func triumph(_ t: Float, _ live: Float) {
      let dip = pulse(t, 0, 7, 9, 16) * live
      let loop = pulse(t, 8, 15, 24, 32) * live
      let stand = pulse(t, 25, 34, 62, 74) * live
      let thud = pulse(t, 30, 34, 35, 43) * live
      let show = pulse(t, 33, 41, 60, 72) * live
      keel.y += 0.34 * pulse(t, 8, 18, 22, 34) * live - 0.10 * dip
      body.x += 0.22 * dip
      body.z += 2 * .pi * smooth(t, 9, 30)  // never unwound
      body.x -= 0.14 * show
      perch = max(perch, stand)
      both {
        $0.furl(0.5 * dip)
        $0.pose(Span(0.02, -0.05, -0.20, -0.06), Span(0.42, 0.10, 0.20, 0.10), 0.1, 0.45, loop)
        $0.high(show)
      }
      squash += 0.08 * dip + 0.14 * thud - 0.04 * show
      shut += (0.9 - shut) * max(dip, loop)
      shut += (-0.18 - shut) * show
      for k in 0..<4 {
        let ha = pulse(t, 38 + 6 * Float(k), 40.5 + 6 * Float(k), 41 + 6 * Float(k), 44 + 6 * Float(k)) * live
        shut += 0.52 * ha
        crown.x += 0.14 * ha
        body.x += 0.05 * ha
        both { $0.rise -= Span(0.07, 0.04, 0.04, 0.05) * ha }
        ears += SIMD2(0.5, 0.5) * ha
      }
      crown.x -= 0.20 * show
      beat(t - 60, 0.95 * live)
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

  private static func perform(_ event: Encounter, _ ally: Bool, _ lag: Float) -> (Bat, Pose) {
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
        let out: Float = b.knockout && b.side != actor ? 1 : 1 - smooth(b.impact, 26, 37)
        busy = max(busy, max(smooth(b.age, 0, 18) * live, smooth(b.impact, 0, 4)) * out)
      }
    }
    var p = Bat(Float(event.tick) - lag, ally, 1 - busy)
    if let b = beat {
      if b.side == actor {
        switch b.move.rawValue {
        case "bite", "crunch", "poison fang", "hyper fang", "super fang", "peck", "pursuit", "thief",
          "cut", "scratch", "pound", "fury cutter", "false swipe", "knock off":
          p.chomp(b, touch(b), live)
        case "leech life": p.chomp(b, touch(b), live, sip: true)
        case "fly", "sky attack": p.chomp(b, touch(b), live, dive: true)
        case "wing attack", "aerial ace", "steel wing": p.rake(b, touch(b), live)
        case "astonish": p.startle(b, live)
        case "gust", "twister", "air cutter", "whirlwind", "razor wind": p.fanning(b, live)
        case "absorb", "mega drain", "giga drain": p.siphon(b, live)
        case "rain dance", "sunny day", "hail", "sandstorm": p.forecast(b.age, live)
        case "rest", "recover", "roost": p.roost(b.age, live, asleep: true)
        case "protect", "detect", "endure", "safeguard", "mist", "light screen", "reflect",
          "defense curl", "harden": p.roost(b.age, live, asleep: false)
        default:
          if b.status { p.cry(b, live) }
          else if b.ranged { p.spit(b, live) }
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

  private struct Still {  // where the bat was a moment ago
    var root = V.zero
    var spin = Q(angle: 0, axis: V(0, 1, 0))
  }

  private static func still(_ p: Bat, _ s: Pose, _ yaw: Float, _ near: Float, _ pivot: V) -> Still {
    let q = turn(s.tilt, s.yaw)
    let along = V(dot(s.position, SIMD2(cos(yaw), -sin(yaw))), s.lift,
      dot(s.position, SIMD2(sin(yaw), cos(yaw))))
    return Still(root: along + q.act(pivot + p.keel * V(near, 1, 1)),
      spin: q * turn(p.body * V(1, near, near)))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 30, joints[0].name == "Golbat", joints[4].name == "Lip",
      joints[8].name == "LArm", joints[20].name == "RArm", joints[29].name == "RFoot"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let ally = species == event.ally.species
    let near: Float = ally ? -1 : 1
    let yaw: Float = ally ? 2.215 : -0.927
    let (p, stage) = perform(event, ally, 0)
    let trail = [Float(3), 7].map { lag -> Still in
      let (q, s) = perform(event, ally, lag)
      return still(q, s, yaw, near, joints[0].pivot)
    }
    return solve(joints, p, stage, near, still(p, stage, yaw, near, joints[0].pivot), trail)
  }

  // Scale about a point of the bind, then slide it.
  private static func about(_ pivot: V, _ scale: V, _ move: V = .zero) -> M {
    var a = M(diagonal: SIMD4(scale, 1))
    a.columns.3 = SIMD4(pivot + move - pivot * scale, 1)
    return a
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Bat, _ stage: Pose, _ near: Float, _ now: Still, _ trail: [Still]
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    func rigid(_ q: Q, _ pivot: V, at: V) -> M {
      var a = M(q)
      a.columns.3 = SIMD4(at - q.act(pivot), 1)
      return a
    }

    // Everything loose reads the real path of the body, stage travel and
    // all, seen from the actor's own frame before the stage turns it.
    let frame = turn(stage.tilt, stage.yaw)
    let flow = trail.indices.map { i -> V in
      let from = i == 0 ? now : trail[i - 1]
      return frame.inverse.act(from.root - trail[i].root) / (i == 0 ? 3 : 4)
    }
    let wake = trail.map { frame.inverse * $0.spin }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, limit: Float) -> Q {
      let a = q.act(normalize(rest))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return simd_quatf(from: a, to: normalize(a - push)) * q
    }

    // The egg.
    let body = turn(p.body * mirror)
    let squash = max(-0.17, min(0.24, p.squash))
    let shut = max(-0.3, min(1, p.shut)), lips = max(0, shut)
    let swell = 1 + 0.07 * max(0, min(1.2, p.gulp))
    let lengthen = 1 - 0.34 * shut
    let tuckBelly = about(j[2].pivot, V(swell * (1 + 0.05 * lips), lengthen, swell * (1 + 0.07 * lips)))
    var root = j[0].pivot + p.keel * V(near, 1, 1)
    let hipLocal = V(0, 0.186, 0.043)
    if p.perch > 0 {
      // Carry the hips at standing height however short the egg is now.
      let bent = hipLocal.y * 1 - 0.055 * max(0, p.squash)
      let hip = tuckBelly * SIMD4(hipLocal, 1)
      let offset = body.act((V(hip.x, hip.y, hip.z) - j[0].pivot) * V(1, 1 - squash, 1))
      root.y += (bent - stage.lift - offset.y - root.y) * p.perch
      root.z += (0.02 - root.z) * p.perch * 0.6
    }
    m[0] = rigid(body, .zero, at: root) * about(.zero, V(1 + 0.46 * squash, 1 - squash, 1 + 0.46 * squash))
      * about(j[0].pivot, V(repeating: 1), -j[0].pivot)

    // The head tips back off the neck as the jaw drops, which doubles the
    // gape without tearing the corners of the mouth.
    let nod = simd_clamp(p.crown + V(-0.10 * max(0, -shut) / 0.3, 0, 0), V(-0.32, -0.26, -0.24), V(0.24, 0.26, 0.24))
    m[1] = m[0] * rigid(turn(nod * mirror), j[1].pivot, at: j[1].pivot)
    m[2] = m[0] * tuckBelly
    let slide = 0.022 * p.skew * near * lips
    // Sides of the gape: flatten toward the corners and narrow with them.
    var sides = about(j[3].pivot, V(1 - 0.16 * shut, 1 - 0.965 * shut, 1), V(slide, 0, 0))
    if shut < 0 { sides = about(j[3].pivot, V(1 - 0.10 * shut, lengthen, 1)) }
    m[3] = m[0] * sides
    // Bottom of the gape: rides up under the snout and stops short of the
    // upper fangs, which stay outside it.
    let rise: Float = shut > 0 ? 0.630 * shut : 0.206 * shut
    let chin = about(j[4].pivot, V(1 - 0.12 * lips, 1 - 0.90 * lips, 1 - 0.45 * lips),
      V(slide, rise, 0.026 * lips - 0.03 * min(0, shut)))
    m[4] = m[0] * chin
    m[5] = m[0] * about(j[5].pivot, V(1 - 0.22 * lips, 1 - 0.62 * shut, 1 - 0.34 * lips), V(0, 0, -0.02 * lips))

    // Loose teeth keep their shape while the lip around them does not.
    for (i, s) in [(6, Float(1)), (18, Float(-1))] {
      let foot = chin * SIMD4(j[i].pivot, 1)
      m[i] = m[0] * rigid(turn(0.42 * lips, 0, s * 0.10 * lips), j[i].pivot,
        at: V(foot.x, foot.y - 0.03 * lips, foot.z - 0.012 * lips))
      let lay = s == near ? p.ears.x : p.ears.y
      let ear = max(-1, min(1.2, lay))
      m[i + 1] = m[1] * rigid(turn(-0.72 * ear, 0, s * 0.10 * ear), j[i + 1].pivot, at: j[i + 1].pivot)
    }

    func sail(_ first: Int, _ s: Float, _ hoist: Q) {
      let wing = s == near ? p.near : p.far
      let fold = max(-0.1, min(1, wing.fold))
      let rise = wing.rise + Span(0.30, -0.22, -1.52, -0.10) * fold
      let rootQ = turn(wing.twist, s * wing.sweep.x, s * rise.x)
      var q = hoist * body * rootQ
      var at = point(2, j[first].pivot)
      m[first] = rigid(q, j[first].pivot, at: at)
      let sweep = [wing.sweep.y, wing.sweep.z, wing.sweep.w * 0.5, wing.sweep.w * 0.5]
      let lift = [rise.y, rise.z, rise.w * 0.5, rise.w * 0.5]
      for k in 0..<4 {
        let i = first + 1 + k
        at = point(i - 1, j[i].pivot)
        q = q * turn(0.10 * wing.hem * Float(k), s * sweep[k], s * lift[k])
        if k > 0 { q = drag(q, V(s, 0.25, 0), flow[k > 2 ? 1 : 0], 0.42 * Float(k), limit: 0.10 + 0.05 * Float(k)) }
        m[i] = rigid(q, j[i].pivot, at: at)
      }
      // Two trailing fingers hang off the wrist. Folding gathers them to
      // the long one, and the air decides the rest.
      let hand = simd_quatf(m[first + 2])
      let wrist = point(first + 2, j[first + 5].pivot)
      for (i, gather, air, rest) in [
        (first + 5, Float(0.80), Float(1.0), V(s * 0.90, -0.43, 0)),
        (first + 6, 1.24, 1.25, V(s * 0.32, -0.95, 0)),
      ] {
        var finger = hand * turn(air * wing.hem, 0, s * gather * fold)
        finger = drag(finger, rest, flow[0], 1.5 * air, limit: 0.34)
        m[i] = rigid(finger, j[i].pivot, at: wrist)
      }
    }
    let level = Q(angle: 0, axis: V(0, 1, 0))
    sail(8, 1, level)
    sail(20, -1, level)

    // Meet the target exactly, whatever frame the result arrived on.
    var shift = V.zero
    func meet() {
      shift = .zero
      let start = V(now.root.x, now.root.y, now.root.z)
      let anchor = j[0].pivot + p.keel * V(near, 1, 1)
      func reach(_ tip: V, _ weight: Float) {
        shift += (p.mark - (start + frame.act(tip - anchor))) * weight
      }
      if p.fangs > 0 {
        // Between the points of all four teeth.
        let up = V(0, 1, 0)
        var teeth = j.surface.tip(1, toward: -up, or: j[1].pivot)
        teeth.x = j[1].pivot.x
        let upper = point(1, teeth)
        let left = point(6, j.surface.tip(6, toward: up, or: j[6].pivot))
        let right = point(18, j.surface.tip(18, toward: up, or: j[18].pivot))
        let lower = (left + right) / 2
        reach(upper * 0.72 + lower * 0.28, p.fangs)
      }
      if p.bump > 0 {
        reach(point(1, j.surface.tip(1, toward: V(0, -0.25, 1), or: j[1].pivot)), p.bump)
      }
      func slice(_ index: Int, _ weight: Float) {
        guard weight > 0 else { return }
        let tip = j.surface.end(index, from: j[index].pivot)
        reach(point(index, tip), weight)
      }
      slice(near > 0 ? 12 : 24, p.slash * (1 - p.second))
      slice(near > 0 ? 24 : 12, p.second)
    }
    let vertical = frame.inverse.act(V(0, 1, 0))
    meet()

    // A wing that would cut the turf swings up from its own shoulder, so
    // the body never hops to save a fingertip.
    var hoist = [level, level]
    let airy = 1 - min(1, p.land)
    if airy > 0 {
      for _ in 0..<4 {
        var moved = false
        for (n, first) in [8, 20].enumerated() {
          guard let bottom = j.surface.lowest(m, first...(first + 6), up: vertical) else {
            continue
          }
          let worst = frame.act(bottom)
          let low = worst.y + max(0, stage.lift) + shift.y
          guard low < 0.02 else { continue }
          var arm = worst - frame.act(point(2, j[first].pivot))
          arm.y = 0
          let span = max(0.30, length(arm))
          guard length_squared(arm) > 1e-8 else { continue }
          let axis = frame.inverse.act(normalize(cross(arm, V(0, 1, 0))))
          hoist[n] = Q(angle: min(0.4, (0.02 - low) / span) * airy, axis: axis) * hoist[n]
          sail(first, first == 8 ? 1 : -1, hoist[n])
          moved = true
        }
        guard moved else { break }
        meet()
      }
    }

    func legs() {
      for (first, s) in [(15, Float(1)), (27, Float(-1))] {
        let kick = s == near ? p.kick.x : p.kick.y
        leg(j, first, s, kick, p, body, wake[0], frame, stage.lift, flow[0], &m)
      }
    }
    // Fliers are only kept out of the ground. A faint sets the lowest
    // curve exactly on it.
    legs()
    var low = min(
      j.surface.low(m, 0...7, up: vertical),
      j.surface.low(m, 15...19, up: vertical),
      j.surface.low(m, 27...29, up: vertical))
    if airy == 0 {
      low = min(
        low, j.surface.low(m, 8...14, up: vertical),
        j.surface.low(m, 20...26, up: vertical))
    }
    low += max(0, stage.lift) + shift.y - p.ascend
    let clear = max(0, 0.012 - low) * (1 - p.perch)
    shift.y += clear + (-low - clear) * min(1, p.land)
    var space = matrix_identity_float4x4
    space.columns.3 = SIMD4(frame.inverse.act(shift), 1)
    for i in m.indices { m[i] = space * m[i] }

    legs()
    return m
  }

  // Hip, knee and ankle. Loose in the air, solved with the soles flat on
  // the turf when perched. The gripping foot is one rigid piece.
  private static func leg(
    _ j: [RescueJoint], _ first: Int, _ s: Float, _ kick: Float, _ p: Bat, _ body: Q, _ wake: Q,
    _ frame: Q, _ lift: Float, _ flow: V, _ m: inout [M]
  ) {
    func place(_ q: Q, _ i: Int, _ at: V) {
      var a = M(q)
      a.columns.3 = SIMD4(at - q.act(j[i].pivot), 1)
      m[i] = a
    }
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    let hip = point(2, j[first].pivot)
    let thigh = j[first + 1].pivot - j[first].pivot, shin = j[first + 2].pivot - j[first + 1].pivot
    let curl = min(1, max(0, p.curl))
    let trail = simd_slerp(body, wake, 0.5)
    let air = V(flow.x, flow.y, flow.z)
    var push = air * 1.7
    push *= min(1, 0.55 / max(0.001, simd_length(push)))
    // Hanging: thighs drop beside the belly, the feet dangle toes down.
    let up = body * turn(-0.5 * kick - 0.45 * curl, 0, -s * (0.34 - 0.52 * curl))
    let a = normalize(up.act(thigh))
    let upper = simd_quatf(from: a, to: normalize(a - push * 0.6)) * up
    let low = trail * turn(0.34 - 0.75 * kick + 1.15 * curl, 0, -s * (0.30 + 0.34 * curl))
    let b = normalize(low.act(shin))
    let lower = simd_quatf(from: b, to: normalize(b - push)) * low
    let toe = lower * turn(0.42 + 0.35 * kick - 0.5 * curl, 0, s * 0.10)

    let w = p.perch
    guard w > 0 else {
      place(upper, first, hip)
      place(lower, first + 1, point(first, j[first + 1].pivot))
      place(toe, first + 2, point(first + 1, j[first + 2].pivot))
      return
    }
    let level = frame.inverse
    let sole = level.act(V(j[first + 2].pivot.x, j[first + 2].pivot.y - lift, j[first + 2].pivot.z))
    var span = sole - hip
    let l1 = simd_length(thigh), l2 = simd_length(shin)
    let d = min(l1 + l2 - 0.0005, max(abs(l1 - l2) + 0.0005, simd_length(span)))
    span = normalize(span)
    // Knees stay out and up, like the handles of a jug.
    let out = level.act(V(s * 0.62, 0.78, 0.05))
    let side = normalize(out - span * dot(out, span))
    let c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
    let knee = hip + span * (l1 * c) + side * (l1 * sqrt(max(0, 1 - c * c)))
    let ankle = hip + span * d
    let stood = simd_quatf(from: normalize(thigh), to: normalize(knee - hip))
    let shank = simd_quatf(from: normalize(shin), to: normalize(ankle - knee))
    place(simd_slerp(upper, stood, w), first, hip)
    place(simd_slerp(lower, shank, w), first + 1, point(first, j[first + 1].pivot))
    place(simd_slerp(toe, level, w), first + 2, point(first + 1, j[first + 2].pivot))
  }
}
