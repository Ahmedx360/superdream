import simd

// Regular 41. A small blind bat that is never still: short uneven wingbeats,
// sudden sidesteps, ears that take turns listening and two long feelers that
// say where it was a moment ago. It cannot stand. On the ground it either
// props itself on its wingtips under a cape or lies flat on its belly.
// Joint order comes from skin41. +X is the bat's left, +Z leaves the mouth.
enum ZubatRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private typealias Pair = SIMD2<Float>  // camera side, far side

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: V(0, 1, 0)) * Q(angle: pitch, axis: V(1, 0, 0))
      * Q(angle: roll, axis: V(0, 0, 1))
  }
  private static func turn(_ v: V) -> Q { turn(v.x, v.y, v.z) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // MARK: Wings

  // The export hangs at the bottom of a stroke. Raise 0 is that, 1 is level
  // and 1.6 is overhead. The hand points forward until sweep takes it aft.
  private struct Sail {
    var raise: Float = 0.98
    var sweep: Float = 0.06
    var twist: Float = 0.04  // leading edge down
    var fold: Float = 0.12  // fingers together, only as far as the skin allows
    var cape: Float = 0  // hands across the front
    var lap: Float = 0  // which hand is outside
    var flex: Float = 0  // fingertips bent up
    var sail: Float = 0  // membrane blown towards the back of the wing

    mutating func pose(
      _ raise: Float, _ sweep: Float, _ twist: Float, _ fold: Float, _ flex: Float, _ w: Float
    ) {
      self.raise += (raise - self.raise) * w
      self.sweep += (sweep - self.sweep) * w
      self.twist += (twist - self.twist) * w
      self.fold += (fold - self.fold) * w
      self.flex += (flex - self.flex) * w
      sail *= 1 - w
      cape *= 1 - w
    }
    private static func stroke(_ t: Float) -> Float {
      0.62 * pulse(t, 0, 5.5, 6, 12) - 0.80 * pulse(t, 6, 13, 14, 25)
    }
    // The arm leads. Fingers and skin arrive two ticks later, so the tips
    // droop on the way up and curl on the way down.
    mutating func beat(_ t: Float, _ power: Float) {
      guard t > -1, t < 32 else { return }
      let lag = Self.stroke(t - 2.4) - Self.stroke(t)
      let down = pulse(t, 6, 11, 14, 24), up = pulse(t, 0, 4, 6, 11)
      raise += Self.stroke(t) * power
      flex += 1.15 * lag * power
      sail += 1.1 * lag * power
      fold += 0.45 * up * power
      sweep += (0.24 * up - 0.34 * down) * power
      twist += (0.26 * down - 0.20 * up) * power
    }
    mutating func high(_ w: Float) { pose(1.56, 0.20, -0.16, 0, 0.25, w) }
    mutating func brake(_ w: Float) { pose(0.92, -0.38, -0.52, 0, 0.55, w) }
    mutating func stream(_ w: Float) { pose(1.12, 0.62, 0.10, 0.9, -0.25, w) }
    mutating func clutch(_ w: Float) { pose(0.26, -0.18, 0.06, 0.25, -0.30, w) }
  }

  // MARK: Performance

  // Pitch, yaw and roll. Positive yaw and roll open toward the camera side,
  // which is the bind right for the partner and the bind left for a foe.
  private struct Bat {
    var keel = V(0, -0.06, 0)
    var body = V(0.08, 0.05, 0)
    var crown = V.zero
    var shut: Float = 0.12  // 1 is lips together, below 0 is past the bind
    var skew: Float = 0
    var near = Sail(), far = Sail()
    var ears = Pair(0, 0)  // positive lays them back
    var cup = Pair(0, 0)  // positive turns the bowl outward
    var whip = Pair(0, 0)  // feelers lifted behind
    var spread: Float = 0  // feelers apart
    var squash: Float = 0
    var gulp: Float = 0
    var plant: Float = 0  // wingtips on the turf
    var land: Float = 0  // belly on the turf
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
      both {
        $0.pose(0.02, 0, 0, 0.12, 0, w)
        $0.cape += (1 - $0.cape) * w
      }
      near.lap = 1
    }
    mutating func beat(_ t: Float, _ power: Float, lag: Float = 0.5) {
      guard t > -2, t < 40 else { return }
      near.beat(t, power)
      far.beat(t - lag, power)
      keel.y += (0.085 * pulse(t, 8, 17, 18, 34) - 0.045 * pulse(t, 0, 5, 6, 12)) * power
      body.x += (0.09 * pulse(t, 1, 6, 7, 13) - 0.10 * pulse(t, 8, 14, 15, 28)) * power
      whip += Pair(0.10, 0.13) * (pulse(t, 9, 16, 17, 30) * power)
      squash -= 0.022 * pulse(t, 8, 13, 14, 24) * power
    }

    // Light and restless. Three quick beats, a sideways skid on locked wings,
    // a scramble back, and the ears working out what all of that sounded like.
    init(_ tick: Float, _ hero: Bool, _ quiet: Float) {
      let clock = tick + (hero ? 0 : 167)
      let t = clock.truncatingRemainder(dividingBy: 232)
      for (start, power) in [
        (0, 0.80), (21, 0.66), (41, 0.84), (62, 0.58), (113, 1.05), (133, 0.78), (152, 0.62), (170, 0.74),
        (191, 0.56),
      ] as [(Float, Float)] {
        beat(t - start, power)
      }
      // The last downstroke still carries the belly and fingertips through the wrap.
      let last = t - 211
      beat(last < 0 ? last + 232 : last, 0.70)
      let skid = pulse(t, 78, 92, 100, 124)
      keel += V(0.17 * smooth(t, 74, 98) * (1 - smooth(t, 128, 176)), -0.10 * pulse(t, 84, 110, 113, 128), 0)
      body += V(0.02, 0.10, 0.30) * skid - V(0, 0.05, 0.13) * pulse(t, 122, 136, 142, 172)
      near.pose(0.92, 0.10, 0.12, 0.05, 0.10, 0.7 * skid)
      far.pose(1.26, 0.02, 0.05, 0, 0.12, 0.7 * skid)
      whip += Pair(0.05, 0.22) * skid
      let drift = sin(clock * 0.0193), sway = cos(clock * 0.0271)
      keel += V(0.045 * drift, 0.018 * sway, 0.03 * sway)
      body += V(0, 0.05 * sway, -0.06 * drift)
      spread += 0.10 * sway

      // Clicks go out in threes, the answer comes back to one ear at a time.
      let m = clock.truncatingRemainder(dividingBy: 464)
      func listen(_ at: Float, _ toward: Float) {
        let hear = pulse(m, at, at + 7, at + 40, at + 54) * quiet
        crown += V(0.03, 0.24 * toward, 0.13 * toward) * hear
        body.y += 0.09 * toward * hear
        let open = Pair(max(0, toward), max(0, -toward)), other = Pair(1, 1) - open
        cup += (open * 0.55 - other * 0.40) * hear
        ears += (other * 0.42 - open * 0.24) * hear
        for k in 0..<3 {
          let click = pulse(m, at + 5 + 6 * Float(k), at + 7 + 6 * Float(k), at + 8 + 6 * Float(k), at + 11 + 6 * Float(k)) * quiet
          shut += 0.42 * click
          crown.x -= 0.035 * click
          ears += (Pair(0.12, 0.12) - open * 0.32) * click
        }
        ears += open * (0.5 * pulse(m, at + 33, at + 35, at + 36, at + 41) * quiet)
      }
      listen(92, 1)
      listen(252, -1)
      listen(322, 1)
      // One yawn-wide stretch of the jaw to keep the fangs clear.
      let yawn = pulse(m, 404, 416, 428, 446) * quiet
      shut += (-0.22 - shut) * yawn
      crown.x -= 0.16 * yawn
      ears += Pair(0.55, 0.62) * yawn
      crown.z += 0.14 * sin((m - 446) * 0.75) * pulse(m, 440, 444, 452, 462) * quiet
    }

    mutating func emerge(_ t: Float) {
      // Out of the ball as a wrapped bundle, spinning. It pops open, drops
      // like a stone and catches itself with a panic of tiny beats.
      let packed = 1 - smooth(t, -6, 4)
      let burst = pulse(t, -3, 5, 9, 19)
      wrap(packed)
      both { $0.high(burst) }
      body.y += 2 * .pi * (smooth(t, -22, 5) - 1)
      shut += (0.9 - shut) * packed
      shut += (-0.24 - shut) * burst
      ears += Pair(0.8, 0.8) * packed - Pair(0.3, 0.3) * burst
      squash += 0.08 * packed - 0.09 * burst
      crown.x -= 0.14 * burst
      whip += Pair(0.7, 0.7) * packed
      keel.y -= 0.24 * pulse(t, 9, 21, 23, 40)
      beat(t - 13, 1.1)
      beat(t - 27, 1.0)
      beat(t - 41, 0.8)
      for k in 0..<3 { crown.z += 0.13 * (k % 2 == 0 ? 1 : -1) * pulse(t, 44 + 5 * Float(k), 47 + 5 * Float(k), 48 + 5 * Float(k), 52 + 5 * Float(k)) }
    }

    // Hold station in front of the target until the damage arrives.
    mutating func tread(_ t: Float, _ power: Float, _ period: Float = 19) {
      guard t > 0, power > 0.001 else { return }
      let u = t.truncatingRemainder(dividingBy: period), gain = power * smooth(t, 0, 7)
      for tail in [u, u + period] {
        near.beat(tail, gain)
        far.beat(tail - 0.5, gain)
      }
      keel.y += 0.035 * sin(u / period * 2 * .pi - 1.6) * gain
      body.x -= 0.04 * sin(u / period * 2 * .pi - 0.9) * gain
    }

    // MARK: Contact moves

    // Feint one way, vanish the other, arrive mouth first. It hangs on by its
    // teeth with both wings round the prey and wriggles until it is shaken off.
    mutating func chomp(_ b: BattleBeat, _ touch: Float, _ live: Float, dive: Bool = false, sip: Bool = false) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let feint = pulse(t, 2, 12, 16, 27) * wait
      let dart = pulse(t, 18, 28, 33, 47) * wait
      let hang = smooth(t, dive ? 58 : 42, dive ? 88 : 66) * wait
      let rush = pulse(h, 0, touch * 0.7, touch, touch + 4)
      let hold: Float = sip ? 23 : 14
      let grip = pulse(h, touch - 2, touch, touch + hold - 4, touch + hold)
      let worry = sin((h - touch) * (sip ? 0.7 : 1.15)) * pulse(h, touch, touch + 2, touch + hold - 6, touch + hold - 1)
      let off = pulse(h, touch + hold - 4, touch + hold + 1, touch + hold + 4, touch + hold + 14)

      keel += V(-0.20, 0.05, -0.05) * feint + V(0.22, dive ? 0.24 : 0.10, -0.08) * dart
        + V(0, dive ? 0.16 : 0.06, 0) * hang
      body += V(-0.04, -0.16, -0.40) * feint + V(0.10, 0.20, 0.46) * dart
      far.pose(1.42, 0.12, 0, 0, 0.2, 0.7 * feint)
      near.pose(0.70, 0.10, 0.10, 0.3, 0, 0.7 * feint)
      near.pose(1.42, 0.12, 0, 0, 0.2, 0.7 * dart)
      far.pose(0.70, 0.10, 0.10, 0.3, 0, 0.7 * dart)
      ears += Pair(-0.25, -0.25) * (feint + hang) + Pair(0.9, 0.9) * max(rush, 0.8 * grip)
      cup += Pair(-0.3, -0.3) * hang
      shut += (0.55 - shut) * max(feint, dart)
      shut += (-0.26 - shut) * max(0.75 * hang, rush)
      shut += (0.62 - shut) * grip
      shut += (-0.06 - shut) * off
      body.x += ((dive ? 0.12 : -0.10) - body.x) * hang
      crown.x -= 0.18 * max(hang, rush)
      crown.y += 0.10 * sin(t * 0.19) * hang
      tread(t - (dive ? 24 : 36), wait * 0.92, 17)

      both {
        $0.stream(rush)
        $0.clutch(0.92 * grip)
      }
      body.x += ((dive ? 0.78 : 0.46) - body.x) * max(rush, 0.7 * grip)
      body.y *= 1 - rush
      body.z *= 1 - rush
      squash += -0.09 * rush + 0.08 * grip
      body += V(0.03, 0.24, 0.22) * (worry * (sip ? 0.35 : 1))
      crown.z += 0.16 * worry
      whip += Pair(0.9, 0.9) * rush + Pair(0.45 + 0.35 * worry, 0.45 - 0.35 * worry) * grip
      spread += 0.4 * grip
      near.raise += 0.10 * worry
      far.raise -= 0.10 * worry
      if sip {
        for k in 0..<4 {
          let u = h - touch - 2 - 4.8 * Float(k)
          gulp += pulse(u, 0, 2.6, 3.4, 7) * live
          shut += 0.16 * pulse(u, -2, 0.6, 1.4, 4) * grip
        }
      }
      both { $0.brake(off) }
      body.x -= 0.50 * off
      keel.y += 0.07 * off
      whip -= Pair(0.4, 0.25) * off
      beat(h - touch - hold - 3, 1.0 * live)
      fangs = pulse(h, 0, touch, touch + hold - 4, touch + hold + 6)
      mark = V(0.05 * worry, 0.69, 2.08 - 0.06 * grip)
    }

    // Blade work. It passes on its side and the last finger draws the cut.
    // Wing Attack flips over and answers with the other wing.
    mutating func rake(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let twice = b.move == .wingAttack
      let cock = pulse(t, 3, 22, 27, 42) * wait
      let set = smooth(t, 38, 68) * wait
      let whipped = pulse(h, 0, touch * 0.45, touch * 0.55, touch)
      let first = pulse(h, touch * 0.4, touch, touch + 1.5, touch + 9)
      let next: Float = twice ? pulse(h, touch + 1, touch + 7, touch + 8.5, touch + 17) : 0
      tread(t - 40, wait * 0.55, 17)
      keel += V(0.06, 0.09, -0.08) * cock
      body += V(0.10, -0.30, 0.34) * cock + V(0.04, -0.26, 0.24) * set
      crown += V(0, 0.22, -0.16) * (cock + set)
      near.pose(1.60, 0.42, -0.24, 0.25, 0.35, max(cock, 0.75 * set))
      near.pose(1.50, 0.10, 0.10, 0, 0.5, whipped)
      far.pose(1.10, 0.50, 0.10, 0.6, -0.1, 0.8 * whipped)
      near.pose(0.62, -0.55, 0.42, 0, -0.35, first)
      body += V(0.10, 0.46, -0.52) * first
      crown.y -= 0.24 * first
      far.pose(1.52, 0.30, -0.1, 0.1, 0.3, 0.9 * first)
      far.pose(0.62, -0.55, 0.42, 0, -0.35, next)
      near.pose(1.20, 0.55, 0, 0.5, 0, 0.8 * next)
      body += V(0.10, -0.52, 0.56) * next
      crown.y += 0.26 * next
      shut += (0.70 - shut) * max(cock, 0.85 * set)
      shut += (-0.14 - shut) * max(first, next)
      ears += Pair(0.8, 0.8) * max(whipped, max(first, next))
      whip += Pair(0.8, 0.6) * whipped + Pair(0.2, 0.75) * first + Pair(0.75, 0.2) * next
      let clear = pulse(h, touch + (twice ? 11 : 6), touch + 16, touch + 18, touch + 28)
      both { $0.brake(clear) }
      body.x -= 0.28 * clear
      beat(h - touch - 19, 0.9 * live)
      slash = pulse(h, 0, touch, touch + 1, touch + 8)
      second = next
      mark = V(0, 0.66, 2.22)
    }

    // Too light to hit hard, so it rolls up and lets the whole flight do it.
    // It bounces off its own forehead.
    mutating func ram(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let shiver: Float
      if b.move == .facade {
        shiver = (0.7 * pulse(t, 2, 12, 13, 21) + 0.85 * pulse(t, 26, 36, 37, 45) + pulse(t, 50, 60, 61, 70)) * wait
      } else {
        shiver = pulse(t, 4, 20, 30, 44) * wait
      }
      let back = pulse(t, 34, 52, 60, 80) * wait
      let ready = smooth(t, 58, 80) * wait
      let hurl = pulse(h, 0, touch * 0.8, touch, touch + 6)
      let bonk = pulse(h, touch - 2, touch, touch + 1.5, touch + 6)
      let spring = pulse(h, touch + 1, touch + 8, touch + 11, touch + 24)
      both {
        $0.pose(0.72, 0.10, 0.05, 0.8, -0.2, 0.8 * shiver)
        $0.high(0.5 * ready)
      }
      crown.z += 0.07 * sin(t * 1.3) * shiver
      tread(t - 40, 0.85 * wait, 15)
      keel += V(0, 0.05, -0.12) * back
      body.x += 0.18 * shiver - 0.20 * back - 0.06 * ready
      both { $0.stream(hurl) }
      shut += (0.95 - shut) * max(shiver, max(0.75 * ready, hurl))
      shut += (0.05 - shut) * spring
      squash += 0.07 * shiver - 0.09 * hurl + 0.22 * bonk
      body += (V(0.52, 0, 0) - body) * (0.9 * hurl)
      crown.x += 0.24 * max(0.6 * ready, hurl)
      ears += Pair(1, 1) * max(0.7 * shiver, hurl)
      whip += Pair(0.95, 0.95) * hurl - Pair(0.5, 0.35) * spring
      both { $0.brake(spring) }
      body.x -= 0.62 * spring
      crown.x -= 0.26 * spring
      keel.y += 0.06 * spring
      // A dazed shake of the head once it is clear again.
      crown.z += 0.20 * sin((h - touch - 12) * 0.8) * pulse(h, touch + 11, touch + 14, touch + 22, touch + 30) * live
      beat(h - touch - 14, 0.95 * live)
      bump = pulse(h, 0, touch, touch + 1.5, touch + 10)
      mark = V(0, 0.64, 2.14)
    }

    // It sinks on to its wingtips, shuts the cape, lifts one flap to peek,
    // then it is all teeth.
    mutating func startle(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, 3))
      let hide = smooth(t, 6, 28) * wait
      let peek = pulse(t, 44, 51, 66, 73) * wait
      let boo = pulse(h, 0, 3, 12, 23)
      let shut0 = smooth(t, 6, 28) * live * (1 - smooth(h, 0, 4))
      wrap(shut0)
      plant = shut0
      body = body + (V(0.05, 0, 0) - body) * hide
      both { $0.raise += 0.30 * hide }
      near.cape -= 0.40 * peek
      near.raise += 0.10 * peek
      both { $0.high(boo) }
      shut += (1 - shut) * hide
      shut += (-0.30 - shut) * boo
      crown += V(0.26, 0, 0) * hide + V(-0.16, 0.24, 0.20) * peek + V(-0.24, 0, 0) * boo
      keel += V(0, 0.12, 0) * boo
      body.x -= 0.22 * boo
      squash += 0.07 * hide - 0.13 * boo
      ears += Pair(0.75, 0.75) * hide - Pair(1.0, 0) * peek - Pair(0.9, 0.9) * boo
      cup += Pair(0.6, 0) * peek + Pair(0.3, 0.3) * boo
      whip += Pair(0.35, 0.35) * hide - Pair(0.45, 0.45) * boo
      spread += 0.7 * boo
      let quake = sin(h * 1.5) * boo
      near.flex += 0.35 * quake
      far.flex -= 0.35 * quake
      crown.z += 0.07 * quake
      shut += 0.05 * quake
      beat(h - 20, 0.9 * live)
    }

    // MARK: Voice, breath and air

    // Its best weapon. The whole bat is a bell: ears swung forward to aim,
    // jaw trembling too fast to follow, wings and feelers ringing with it.
    mutating func cry(_ b: BattleBeat, _ live: Float) {
      let t = b.age * 215 / max(215, b.statusDuration)
      let crests: [Float]
      switch b.move.rawValue {
      case "screech": crests = [76, 89]
      case "roar": crests = [78, 98]
      default: crests = [59, 83, 107]
      }
      let start = crests[0], end = crests[crests.count - 1]
      let breath = pulse(t, 6, start - 20, start - 11, start - 1) * live
      let voice = pulse(t, start - 9, start + 1, end + 24, end + 46) * live
      var hit: Float = 0, rock: Float = 0
      for (k, crest) in crests.enumerated() {
        let tone = pulse(t, crest - 6, crest, crest + 3, crest + 18) * live
        hit += tone
        rock += (k % 2 == 0 ? 1 : -1) * tone
      }
      let buzz = sin(t * (b.move == .screech ? 1.9 : 1.5)) * voice
      shut += (0.92 - shut) * breath
      shut += (0.02 - 0.28 * hit - shut) * voice
      shut += 0.055 * buzz
      squash += 0.11 * breath - 0.06 * hit
      gulp += 0.75 * breath
      keel += V(0.05 * rock, 0.05 * voice - 0.05 * breath, -0.10 * breath + 0.09 * hit)
      body += V(-0.18, 0, 0) * breath + V(0.10, 0, 0) * voice + V(0.05, 0.14, 0.12) * rock
      crown += V(0.12, 0, 0) * breath + V(-0.14, 0, 0) * voice + V(0, 0.05, 0.10) * rock
      crown.z += 0.025 * buzz
      ears += Pair(0.75, 0.75) * breath - Pair(0.45, 0.45) * voice + Pair(0.16, -0.16) * buzz
      cup += Pair(0.35, -0.10) * max(0, rock) + Pair(-0.10, 0.35) * max(0, -rock) - Pair(0.15, 0.15) * breath
      both {
        $0.pose(1.42, 0.30, -0.10, 0.5, 0.1, breath)
        $0.pose(1.02, -0.12, -0.30, 0, 0.15, 0.8 * voice)
        $0.flex += 0.16 * buzz + 0.35 * hit
        $0.sail += 0.35 * hit + 0.10 * buzz
      }
      whip += Pair(0.25 + 0.13 * buzz, 0.25 - 0.13 * buzz) * voice + Pair(0.25, 0.25) * hit
      spread += 0.45 * hit + 0.2 * voice
      tread(t - start - 8, 0.45 * voice, 19)
      beat(t - end - 34, 0.9 * live)
    }

    // Curses, lights and moods. No shouting: a slow figure of eight, the
    // wings waving one after the other, the smile nearly closed.
    mutating func bewitch(_ b: BattleBeat, _ live: Float) {
      let t = b.age * 215 / max(215, b.statusDuration)
      let trance = pulse(t, 8, 40, 132, 172) * live
      let send = pulse(t, 62, 78, 92, 118) * live
      let w = (t - 8) * 0.062
      let a = sin(w), c = sin(2 * w)
      keel += V(0.24 * a, 0.09 * c, 0.05 * send) * trance
      body += V(0.05, 0.18 * cos(w), -0.30 * cos(w)) * trance
      near.pose(1.05 + 0.42 * sin(w * 2 - 0.6), -0.05, 0.05, 0.1, 0.45 * cos(w * 2 - 0.6), 0.75 * trance)
      far.pose(1.05 - 0.42 * sin(w * 2 - 0.6), -0.05, 0.05, 0.1, -0.45 * cos(w * 2 - 0.6), 0.75 * trance)
      both { $0.pose(0.86, -0.34, -0.22, 0, 0.45, 0.8 * send) }
      shut += (0.72 - shut) * trance
      shut += (-0.05 - shut) * send
      crown += V(0.10, -0.12 * cos(w), 0.20 * a) * trance + V(-0.14, 0, 0) * send
      ears += Pair(0.30 + 0.3 * a, 0.30 - 0.3 * a) * trance - Pair(0.4, 0.4) * send
      cup += Pair(0.3 * c, -0.3 * c) * trance
      whip += Pair(0.3 + 0.25 * c, 0.3 - 0.25 * c) * trance
      spread += 0.35 * trance
      beat(t - 150, 0.8 * live)
    }

    // Anything thrown from the mouth. It is lighter than what it throws, so
    // the kick carries it backwards and the wings have to win that back.
    mutating func spit(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let heavy = b.move == .solarBeam || b.move == .hyperBeam
      let fire: Float = heavy ? 74 : 45
      let hold = live * (1 - smooth(h, 9, 22))
      let fill = pulse(t, 3, fire - 9, fire - 4, fire + 2) * hold
      let flow = max(smooth(t, fire, fire + 7) * hold, pulse(h, 0, 4, 10, 21) * live)
      let jolt = pulse(t, fire - 1, fire + 3, fire + 5, fire + 20) * hold + pulse(h, 0, 3, 5, 17) * live
      let shake = sin(t * 1.15) * flow
      shut += (0.85 - shut) * fill
      shut += (-0.20 - 0.08 * jolt - shut) * flow
      shut += 0.025 * shake
      gulp += fill
      squash += 0.09 * fill - 0.07 * flow
      both {
        $0.pose(1.50, 0.30, -0.1, 0.2, 0.2, fill)
        $0.brake(0.78 * flow)
        $0.sweep -= 0.22 * jolt
        $0.flex += 0.35 * jolt + 0.07 * shake
        $0.sail += 0.4 * jolt
      }
      body += V(-0.26, 0, 0) * fill + V(0.12 - 0.22 * jolt, 0, 0) * flow
      crown += V(0.16, 0, 0) * fill + V(-0.12, 0, 0.03 * shake) * flow
      keel += V(0, 0.08 * fill - 0.02 * flow, -0.09 * fill - 0.13 * jolt)
      ears += Pair(0.8, 0.8) * flow + Pair(0.2, 0.2) * fill
      whip -= Pair(0.30, 0.22) * jolt
      whip += Pair(0.3, 0.3) * fill
      tread(t - fire - 12, 0.55 * flow, 16)
      beat(h - 20, 0.9 * live)
    }

    // The wings do the throwing: a stagger of quick fans, then one big one.
    mutating func fanning(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (1 - smooth(h, 6, 24))
      let windup = pulse(t, 6, 16, 18, 26) + pulse(t, 28, 36, 37, 44) + 1.0 * pulse(t, 54, 70, 74, 83)
      let throwing = 0.7 * pulse(t, 18, 26, 28, 36) + 0.7 * pulse(t, 37, 44, 46, 60) + pulse(t, 75, 84, 90, 110)
      let up = min(1, windup) * hold, down = min(1, throwing) * hold
      both {
        $0.pose(1.60, 0.46, -0.2, 0.15, 0.1, up)
        $0.pose(0.56, -0.62, -0.10, 0, 0.55, down)
        $0.sail += 0.55 * down
      }
      body += V(-0.26, 0, 0) * up + V(0.24, 0, 0) * down
      keel += V(0, 0.13 * down - 0.05 * up, 0.04 * up - 0.12 * down)
      crown.x -= 0.20 * down
      shut += (0.82 - shut) * max(up, down)
      squash += 0.05 * up - 0.05 * down
      ears += Pair(0.75, 0.75) * down
      whip -= Pair(0.55, 0.65) * down
      spread += 0.3 * down
      tread(t - 104, 0.9 * hold)
    }

    // Drink at a distance: feelers and wings held open, throat working.
    mutating func siphon(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age
      let draw = max(smooth(t, 26, 70), smooth(h, 0, 4)) * live * (1 - smooth(h, 26, 44))
      let gather = pulse(t, 4, 18, 24, 42) * live * (1 - smooth(h, 0, 6))
      shut += (0.88 - shut) * gather
      shut += (-0.20 - shut) * draw
      both {
        $0.pose(0.60, 0.05, 0.05, 0.4, 0, 0.8 * gather)
        $0.pose(0.98, -0.34, -0.20, 0, 0.25, 0.75 * draw)
      }
      body += V(0.16, 0, 0) * gather + V(-0.10, 0, 0) * draw
      crown.x -= 0.16 * draw
      ears += Pair(0.6, 0.6) * gather - Pair(0.35, 0.35) * draw
      spread += 0.4 * draw
      tread(t + h - 60, 0.55 * draw, 21)
      for k in 0..<4 {
        let u = h - 15 - 6.5 * Float(k)
        let swallow = pulse(u, 0, 2.6, 3.6, 8) * live
        shut += 0.72 * swallow
        gulp += pulse(u, 3, 6, 7, 13) * live
        crown.x -= 0.08 * swallow
        ears += Pair(0.3, 0.3) * swallow
      }
      beat(h - 46, 0.9 * live)
    }

    // Two climbing turns with the feelers trailing a spiral, then it shouts
    // at the sky and waits to hear what comes down.
    mutating func forecast(_ t: Float, _ live: Float) {
      let bow = pulse(t, 2, 16, 20, 34) * live
      let lift = pulse(t, 26, 60, 138, 170) * live
      let whirl = pulse(t, 28, 44, 78, 98) * live
      let open = pulse(t, 90, 106, 138, 166) * live
      let shake = sin(t * 1.1) * pulse(t, 94, 103, 126, 142) * live
      body += V(0.30, 0, 0) * bow + V(-0.12, 4 * .pi * smooth(t, 28, 98), 0.36 * whirl) + V(-0.34, 0, 0) * open
      body.x += 0.12 * whirl
      crown += V(-0.26, 0, 0.05 * shake) * open
      keel.y += 0.30 * lift - 0.09 * bow
      both {
        $0.pose(0.70, 0.1, 0.1, 0.6, 0, 0.7 * bow)
        $0.high(open)
        $0.flex += 0.28 * shake
      }
      near.pose(0.72, 0.18, 0.10, 0.2, 0.1, 0.8 * whirl)
      far.pose(1.30, 0.10, 0.05, 0, 0.2, 0.8 * whirl)
      shut += (0.85 - shut) * max(bow, 0.8 * whirl)
      shut += (-0.22 + 0.05 * shake - shut) * open
      ears += Pair(0.6, 0.6) * whirl - Pair(0.3 + 0.2 * shake, 0.3 - 0.2 * shake) * open
      cup += Pair(0.3, 0.3) * open
      whip += Pair(0.55, 0.65) * whirl
      spread += 0.5 * open
      tread(t - 98, 0.3 * open)
      beat(t - 22, live)
      beat(t - 150, 0.9 * live)
    }

    // Asleep it flops on its belly with the wings out like a blanket.
    mutating func doze(_ t: Float, _ live: Float) {
      let down = smooth(t, 10, 40) * (1 - smooth(t, 162, 184)) * live
      let slack = smooth(t, 30, 56) * (1 - smooth(t, 156, 172)) * live
      let yawn = pulse(t, 3, 14, 20, 32) * live
      let thud = pulse(t, 36, 41, 42, 54) * live
      let snore = sin((t - 58) * 0.105) * smooth(t, 54, 72) * slack
      both {
        $0.high(0.6 * pulse(t, 4, 16, 22, 34) * live)
        $0.pose(0.66, 0.16, 0.04, 0.35, 0.10, down)
        $0.raise += 0.05 * snore
        $0.sail += 0.18 * max(0, snore)
      }
      land = down
      body += (V(0.20, 0.10, 0.03) - body) * down
      squash += 0.10 * thud + 0.03 * slack
      crown += V(0.22, 0.10, 0.12) * slack + V(-0.04, 0, 0) * snore - V(0.20, 0, 0) * yawn
      shut += (1 - shut) * down
      shut += (-0.28 - shut) * yawn
      shut -= 0.10 * max(0, snore)
      gulp += 0.65 * max(0, snore)
      ears += Pair(0.9, 0.7) * slack
      ears -= Pair(0.7, 0) * pulse(t, 112, 114, 116, 122) * live
      whip += Pair(0.1, 0.1) * slack
      let wake = pulse(t, 158, 168, 172, 188) * live
      both { $0.high(0.8 * wake) }
      ears -= Pair(0.4, 0.4) * wake
      shut += (0 - shut) * wake
      beat(t - 172, 1.1 * live)
    }

    // Wings shut round it like a stage vampire, weight on the two wingtips.
    // The blow bows the cape in. Then it throws it wide open.
    mutating func guardUp(_ t: Float, _ live: Float) {
      let caped = smooth(t, 10, 36) * (1 - smooth(t, 146, 158)) * live
      let struck = pulse(t, 86, 90, 93, 114) * live
      let fling = pulse(t, 146, 156, 162, 182) * live
      both { $0.high(0.6 * pulse(t, 3, 11, 13, 24) * live) }
      wrap(caped)
      plant = caped
      both { $0.raise += 0.26 * caped - 0.12 * struck }
      body += (V(0.04, 0, 0) - body) * caped
      body.x -= 0.16 * struck
      crown.x += 0.22 * caped + 0.12 * struck
      squash += 0.05 * caped + 0.08 * struck
      shut += (1 - shut) * caped
      ears += Pair(0.55, 0.55) * caped + Pair(0.4, 0.4) * struck
      ears -= Pair(0.5, 0) * pulse(t, 56, 60, 72, 78) * live
      whip += Pair(0.25, 0.25) * caped + Pair(0.3, 0.3) * struck
      both { $0.high(fling) }
      shut += (-0.24 - shut) * fling
      crown.x -= 0.18 * fling
      beat(t - 160, 1.0 * live)
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        // It heard that coming. A flick on to one wingtip, and a snicker.
        let slip = pulse(b.age, 44, 66, 88, 130)
        near.pose(1.62, 0.10, 0, 0, 0.2, slip)
        far.pose(0.34, 0.05, 0.05, 0.5, 0, slip)
        body += V(-0.05, 0.10, 0.92) * slip
        crown += V(0, 0, -0.34) * slip
        whip += Pair(0.6, 0.2) * slip
        ears += Pair(-0.3, 0.5) * slip
        shut += (0.8 - shut) * slip
        for k in 0..<3 {
          let ha = pulse(b.age, 90 + 7 * Float(k), 93 + 7 * Float(k), 94 + 7 * Float(k), 97 + 7 * Float(k))
          shut -= 0.8 * ha
          crown.x -= 0.09 * ha
        }
        beat(b.age - 106, 0.9)
        return
      }
      let h = b.impact
      let flinch = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 2.5, 5, 14)
      let reel = pulse(h, 4, 12, 14, 30)
      // Before the blow: ears up, small, ready to be anywhere else.
      both {
        $0.raise += 0.12 * flinch
        $0.fold += 0.35 * flinch
        // The body goes first. Hands, skin and feelers are left behind it.
        $0.pose(0.94, -0.55, -0.12, 0.2, 0.2, max(hit, 0.55 * shove))
        $0.sail -= 0.5 * hit + 0.2 * shove
        $0.flex -= 0.3 * hit
      }
      ears += Pair(-0.2, 0.25) * flinch + Pair(0.9, 0.9) * max(hit, 0.7 * shove) + Pair(0.2, 0.7) * reel
      near.pose(1.32, 0.05, -0.1, 0, 0.3, reel)
      far.pose(0.36, 0.20, 0.1, 0.5, -0.1, reel)
      body += V(0.06, 0.12, 0) * flinch + V(-0.46, 0.18, 0.12) * hit + V(-0.04, 0.42, 0.46) * reel
      body.x -= 0.22 * shove
      crown += V(0.05, -0.08, 0.10) * flinch + V(-0.24, 0.06, -0.14) * hit + V(0.10, -0.16, -0.26) * reel
      keel += V(0, -0.10, 0) * reel
      shut += (0.66 - shut) * flinch
      shut += (0.85 - shut) * (0.7 * shove)
      shut += (-0.24 - shut) * hit
      shut += (0.40 - shut) * reel
      squash += 0.17 * hit - 0.06 * reel + 0.05 * shove
      whip += Pair(-0.55, -0.45) * hit + Pair(0.5, 0.1) * reel
      guard b.knockout else {
        beat(h - 11, 1.0 * live)
        beat(h - 23, 0.85 * live)
        beat(h - 35, 0.7 * live)
        return
      }
      // Two beats that catch nothing, half a turn like a falling leaf, and
      // it is flat on its face. Wings, ears and feelers settle in that order.
      beat(h - 7, 0.6)
      beat(h - 15, 0.35)
      let fall = smooth(h, 9, 25)
      let slump = smooth(h, 21, 35)
      let bounce = pulse(h, 25, 29, 30, 37)
      land = smooth(h, 13, 25)
      ascend = 0.57 * smooth(h, 33, 78)
      body += (V(0.92, 0.50, 0.10) - body) * fall
      body.x -= 0.12 * bounce
      keel.y += 0.05 * bounce
      crown += (V(-0.22, 0.20, 0.16) - crown) * fall
      crown.x += 0.14 * slump
      near.pose(1.45, 0.20, 0, 0, 0.35, 0.8 * pulse(h, 10, 18, 20, 29))
      far.pose(1.30, 0.20, 0, 0, 0.35, 0.8 * pulse(h, 10, 18, 22, 31))
      near.pose(0.46, 0.30, 0, 0.25, -0.15, slump)
      far.pose(0.52, 0.06, 0, 0.12, -0.15, smooth(h, 23, 38))
      both {
        $0.raise += 0.16 * bounce
        $0.flex += 0.25 * bounce
      }
      shut += (0.28 - shut) * fall
      shut += (0.42 - shut) * slump
      shut -= 0.18 * pulse(h, 38, 43, 47, 58)
      squash += (0.02 - squash) * fall + 0.13 * bounce
      ears += (Pair(0.75, 1.0) - ears) * slump
      ears -= Pair(0.45, 0) * pulse(h, 40, 42, 43, 49)  // one last twitch
      whip += (Pair(0.25, 0.10) - whip) * slump
    }

    // A corkscrew up, a corkscrew down, and a chittering laugh in between.
    mutating func triumph(_ t: Float, _ live: Float) {
      let dip = pulse(t, 0, 6, 8, 14) * live
      let loop = pulse(t, 7, 13, 27, 35) * live
      let show = pulse(t, 28, 37, 60, 74) * live
      keel.y += (0.38 * pulse(t, 8, 20, 26, 44) - 0.10 * dip + 0.10 * show) * live
      body.x += 0.26 * dip - 0.20 * show
      body.z += 4 * .pi * smooth(t, 8, 33)  // never unwound
      both {
        $0.pose(0.60, 0.15, 0.1, 0.6, -0.2, 0.8 * dip)
        $0.pose(0.84, 0.32, 0.05, 0.65, -0.1, loop)
        $0.pose(1.18, 0.02, -0.1, 0, 0.2, 0.8 * show)
      }
      squash += 0.08 * dip - 0.05 * loop
      shut += (0.95 - shut) * max(dip, loop)
      shut += (-0.20 - shut) * show
      ears += Pair(0.9, 0.9) * loop - Pair(0.35, 0.35) * show
      whip += Pair(0.7, 0.7) * loop
      spread += 0.5 * show
      for k in 0..<6 {
        let s = 35 + 4.6 * Float(k)
        let ha = pulse(t, s, s + 1.8, s + 2.2, s + 4.6) * live
        let side: Float = k % 2 == 0 ? 1 : -1
        shut += 0.70 * ha
        crown += V(0.09, 0, 0.13 * side) * ha
        body.z += 0.10 * side * ha
        ears += Pair(0.35, 0.35) * ha + Pair(side, -side) * (0.2 * ha)
        keel.y += 0.025 * ha
      }
      for k in 0..<3 { beat(t - 34 - 13 * Float(k), 0.8 * live) }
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
    case .steelWing: return 5 + late(4, 34, 104, 218)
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
          "cut", "scratch", "pound", "fury cutter", "false swipe", "knock off", "faint attack off":
          p.chomp(b, touch(b), live)
        case "leech life": p.chomp(b, touch(b), live, sip: true)
        case "fly", "sky attack": p.chomp(b, touch(b), live, dive: true)
        case "wing attack", "aerial ace", "steel wing": p.rake(b, touch(b), live)
        case "astonish": p.startle(b, live)
        case "gust", "twister", "air cutter", "whirlwind", "razor wind": p.fanning(b, live)
        case "absorb", "mega drain", "giga drain": p.siphon(b, live)
        case "rain dance", "sunny day", "hail", "sandstorm": p.forecast(b.age, live)
        case "rest", "recover", "roost": p.doze(b.age, live)
        case "protect", "detect", "endure", "safeguard", "mist", "light screen", "reflect",
          "defense curl", "harden", "substitute": p.guardUp(b.age, live)
        case "supersonic", "screech", "roar", "growl", "howl", "leer": p.cry(b, live)
        default:
          if b.status { p.bewitch(b, live) }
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
    guard joints.count == 38, joints[0].name == "Zubat", joints[3].name == "Jaw",
      joints[7].name == "LArm", joints[16].name == "LWeb", joints[21].name == "RFang", joints[37].name == "RFeeler4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let ally = species == event.ally.species
    let near: Float = ally ? -1 : 1
    let yaw: Float = ally ? 2.215 : -0.927
    let (p, stage) = perform(event, ally, 0)
    let trail = [Float(3), 7, 12].map { lag -> Still in
      let (q, s) = perform(event, ally, lag)
      return still(q, s, yaw, near, joints[0].pivot)
    }
    return solve(joints, p, stage, near, still(p, stage, yaw, near, joints[0].pivot), trail)
  }

  private static func about(_ pivot: V, _ scale: V) -> M {
    var a = M(diagonal: SIMD4(scale, 1))
    a.columns.3 = SIMD4(pivot - pivot * scale, 1)
    return a
  }
  private static func rigid(_ q: Q, _ pivot: V, at: V) -> M {
    var a = M(q)
    a.columns.3 = SIMD4(at - q.act(pivot), 1)
    return a
  }

  private static func solve(
    _ j: [RescueJoint], _ p: Bat, _ stage: Pose, _ near: Float, _ now: Still, _ trail: [Still]
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near), level = Q(angle: 0, axis: V(0, 1, 0))
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }

    // Everything loose reads the real path of the body, stage travel and
    // all, seen from the actor's own frame before the stage turns it.
    let frame = turn(stage.tilt, stage.yaw)
    let flow = trail.indices.map { i -> V in
      let from = i == 0 ? now : trail[i - 1]
      return frame.inverse.act(from.root - trail[i].root) / [3, 4, 5][i]
    }
    let wake = trail.map { frame.inverse * $0.spin }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, limit: Float) -> Q {
      let a = q.act(normalize(rest))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return Q(from: a, to: normalize(a - push)) * q
    }

    // Body, neck and mouth.
    let body = turn(p.body * mirror)
    let squash = max(-0.17, min(0.24, p.squash))
    let shut = max(-0.34, min(1, p.shut))
    let swell = 1 + 0.075 * max(0, min(1.2, p.gulp))
    let root = j[0].pivot + p.keel * V(near, 1, 1)
    m[0] = rigid(body, .zero, at: root) * about(.zero, V(1 + 0.46 * squash, 1 - squash, 1 + 0.46 * squash))
      * rigid(level, .zero, at: -j[0].pivot)
    m[1] = m[0] * about(j[1].pivot, V(swell, 1 + 0.4 * (swell - 1), swell))
    // The upper half of the face opens with the lower.
    let hinge = simd_clamp(p.crown + V(shut > 0 ? 0.14 * shut : 0.55 * shut, 0, 0), V(-0.5, -0.5, -0.42), V(0.42, 0.5, 0.42))
    m[2] = m[0] * rigid(turn(hinge * mirror), j[2].pivot, at: j[2].pivot)
    m[3] = m[2] * rigid(turn(shut > 0 ? -1.30 * shut : -1.1 * shut, 0.05 * p.skew * near), j[3].pivot, at: j[3].pivot)

    let air = body.inverse.act(flow[0])
    for (first, s) in [(4, Float(1)), (21, Float(-1))] {
      // Lower fangs lean in as the mouth shuts and stand inside the lip.
      m[first] = m[3] * rigid(turn(0.30 * max(0, shut)), j[first].pivot, at: j[first].pivot)
      let mine = s == near
      let lay = max(-0.7, min(1.25, (mine ? p.ears.x : p.ears.y) + max(-0.3, min(0.5, air.z * 5))))
      let cup = max(-0.7, min(0.7, mine ? p.cup.x : p.cup.y))
      let ear = turn(-0.62 * lay, s * 0.75 * cup, -s * (0.16 * lay + max(-0.2, min(0.2, air.y * 2.5))))
      m[first + 1] = m[2] * rigid(ear, j[first + 1].pivot, at: j[first + 1].pivot)
      m[first + 2] = m[first + 1] * rigid(turn(-0.34 * lay, s * 0.2 * cup, -s * max(-0.35, min(0.35, 0.12 * lay + air.y * 5))),
        j[first + 2].pivot, at: j[first + 2].pivot)
    }

    // Lying down, the wings go by the ground and not by the back.
    let prone = min(1, max(0, p.land))
    let heading = turn(0, p.body.y * near)
    let sling = simd_slerp(body, heading, prone)

    func sail(_ first: Int, _ s: Float, _ hoist: Q) {
      let w = s == near ? p.near : p.far
      let raise = max(-0.1, min(1.75, w.raise)), out = max(0, min(1.2, raise))
      let cape = max(0, min(1, w.cape)), lap = w.lap * cape
      let fold = max(0, min(1, w.fold)), flex = max(-1, min(1, w.flex))
      let sweep = max(-0.75, min(0.75, w.sweep))
      func step(_ i: Int, _ q: Q, _ local: Q) -> Q {
        let next = q * local
        m[i] = rigid(next, j[i].pivot, at: point(j[i].parent, j[i].pivot))
        return next
      }
      var q = step(first, hoist * sling, turn(w.twist, s * (0.26 * out + 0.6 * sweep - (0.36 - 0.05 * lap) * cape),
        s * (0.86 * raise - 0.05 * cape)))
      q = step(first + 1, q, turn(0, s * (0.10 * out + 0.4 * sweep - (0.35 - 0.05 * lap) * cape), s * (0.34 * raise - 0.12 * cape)))
      q = step(first + 2, q, turn(0, s * (-(0.50 - 0.16 * lap) * cape), s * (0.10 * raise + 0.22 * flex)))
      let hand = q
      let reach = V(0, -0.72, -0.69)
      q = step(first + 3, q, turn(0.15 * fold, -s * 0.28 * cape, s * 0.20 * flex))
      q = step(first + 4, q, turn(0.08 * fold, 0, s * 0.24 * flex))
      q = step(first + 5, drag(q, reach, flow[0], 1.4, limit: 0.12), turn(0.05 * fold, 0, s * 0.28 * flex))
      q = step(first + 6, drag(q, reach, flow[1], 2, limit: 0.16), turn(0, 0, s * 0.32 * flex))
      q = step(first + 7, hand, turn(0.13 * fold, 0, s * 0.20 * flex))
      let mid = drag(q, V(s * 0.3, -0.4, -0.85), flow[0], 1, limit: 0.05)
      _ = step(first + 8, mid, turn(0.03 * fold, 0, s * 0.15 * flex))
      // The panel between the two fingers rides on both and fills with air.
      let puff = max(-1, min(1, w.sail)) * 0.05 - 0.03 * cape
      let normal = V(s * 0.96, 0.27, 0.04)
      let weights: [(Int, Float)] = [(first + 7, 0.40), (first + 4, 0.32), (first + 5, 0.28)]
      var web = M(columns: (.zero, .zero, .zero, .zero))
      for (i, k) in weights { web += k * m[i] }
      web.columns.3 += SIMD4(hand.act(normal) * puff, 0)
      m[first + 9] = web
    }
    let wings: [(Int, Float)] = [(7, 1), (24, -1)]
    for (first, s) in wings { sail(first, s, level) }

    // Meet the target exactly, whatever frame the result arrived on.
    var shift = V.zero
    func meet() {
      shift = .zero
      func strike(_ tip: V, _ weight: Float) {
        shift += (p.mark - (now.root + frame.act(tip - root))) * weight
      }
      if p.fangs > 0 {
        // Between the points of all four teeth.
        let upper = (point(2, V(43, 878, 116) / 768) + point(2, V(-43, 878, 116) / 768)) / 2
        let lower = (point(4, V(74, 829, 82) / 768) + point(21, V(-74, 829, 82) / 768)) / 2
        strike(upper * 0.7 + lower * 0.3, p.fangs)
      }
      if p.bump > 0 { strike(point(2, V(0, 1000, 120) / 768), p.bump) }
      let left = (13, V(372, 40, -140) / 768), right = (30, V(-372, 40, -140) / 768)
      if p.slash > 0 {
        let tip = near > 0 ? left : right
        strike(point(tip.0, tip.1), p.slash * (1 - p.second))
      }
      if p.second > 0 {
        let tip = near > 0 ? right : left
        strike(point(tip.0, tip.1), p.second)
      }
      if p.plant > 0 {
        // Both wingtips share the weight. The body hangs where that puts it.
        var low: Float = 9
        for (i, v) in sails where i == 13 || i == 30 { low = min(low, frame.act(point(i, v / 768)).y + stage.lift) }
        shift.y += (0.004 - low) * p.plant
      }
    }
    meet()

    // A wing that would cut the turf swings up from its own shoulder, so
    // the body never hops to save a fingertip.
    var hoist = [level, level]
    func settle(_ rise: Float) {
      for _ in 0..<4 {
        var moved = false
        for (n, (first, s)) in wings.enumerated() {
          var low: Float = 0.012, worst = V.zero
          for (i, v) in sails where i >= first && i <= first + 9 {
            let q = frame.act(point(i, v / 768)), y = q.y + rise
            if y < low { (low, worst) = (y, q) }
          }
          guard low < 0.011 else { continue }
          var arm = worst - frame.act(point(0, j[first].pivot))
          arm.y = 0
          let span = max(0.30, length(arm))
          let axis = frame.inverse.act(normalize(cross(arm / max(0.001, length(arm)), V(0, 1, 0))))
          hoist[n] = Q(angle: min(0.4, (0.012 - low) / span), axis: axis) * hoist[n]
          sail(first, s, hoist[n])
          moved = true
        }
        guard moved else { break }
        if p.land <= 0 { meet() }
      }
    }

    // Fliers are only kept out of the ground. A bat that lies down has the
    // lowest part of its trunk exactly on it.
    var low = Float.greatestFiniteMagnitude
    for (i, v) in trunk { low = min(low, frame.act(point(i, v / 768)).y) }
    let lift = max(0, stage.lift)
    func ground() {
      let y = low + lift + shift.y
      let clear = max(0, 0.012 - y)
      shift.y += clear + (0.004 - y - clear) * prone
    }
    ground()
    settle(lift + shift.y)
    if p.land <= 0 { ground() }

    // Feelers. Each link follows an older turn of the body than the one
    // before it, and none of them goes through the floor.
    for (first, s) in [(17, Float(1)), (34, Float(-1))] {
      let whip = s == near ? p.whip.x : p.whip.y
      let old = [simd_slerp(body, wake[0], 0.35), simd_slerp(body, wake[0], 0.9), simd_slerp(wake[0], wake[1], 0.9),
        simd_slerp(wake[1], wake[2], 0.8)]
      let rest = normalize(j[first + 3].pivot - j[first].pivot)
      var raised: Float = 0
      for _ in 0..<5 {
        var prior = body
        for k in 0..<4 {
          let bend = turn((0.50 + 0.10 * Float(k)) * whip * (1 - 0.6 * prone), s * 0.22 * p.spread, s * 0.16 * p.spread)
          var q = simd_slerp(old[k], heading, 0.7 * prone) * bend
          q = drag(q, rest, flow[min(2, k)], 1.0 + 0.45 * Float(k), limit: 0.20 + 0.10 * Float(k))
          // Whip, not chain: no link may turn far from the one above it.
          if k > 0 {
            let off = (prior.inverse * q).normalized, angle = abs(off.angle) > .pi ? 2 * .pi - abs(off.angle) : abs(off.angle)
            q = simd_slerp(prior, q, 0.62 * min(1, 0.36 / max(0.36, angle)))
          }
          prior = q
          let a = q.act(rest)
          let side = cross(a, frame.inverse.act(V(0, 1, 0)))
          q = Q(angle: raised, axis: normalize(side + V(0.0001, 0, 0))) * q
          m[first + k] = rigid(q, j[first + k].pivot, at: point(k == 0 ? 1 : first + k - 1, j[first + k].pivot))
        }
        var deep: Float = 0
        let tip = j[first + 3].pivot + rest * 0.16
        for (i, v) in [(first + 1, j[first + 2].pivot), (first + 2, j[first + 3].pivot), (first + 3, tip)] {
          deep = max(deep, 0.018 - frame.act(point(i, v)).y - lift - shift.y)
        }
        guard deep > 0.001 else { break }
        raised += min(0.5, deep / 0.5)
      }
    }

    shift.y += p.ascend
    var space = matrix_identity_float4x4
    space.columns.3 = SIMD4(frame.inverse.act(shift), 1)
    for i in m.indices { m[i] = space * m[i] }
    return m
  }

  // Lowest reachable points of the trunk and of both wings, in packed units.
  private static let trunk: [(Int, V)] = [
    (1, V(0, 534, -160)), (1, V(0, 585, -245)), (1, V(0, 560, -60)), (1, V(110, 620, -60)), (1, V(-110, 620, -60)),
    (0, V(0, 720, -278)), (1, V(0, 660, 30)), (3, V(0, 760, 68)), (3, V(80, 772, 58)), (3, V(-80, 772, 58)),
    (2, V(0, 925, 154)), (2, V(0, 1045, 0)), (2, V(130, 960, 40)), (2, V(-130, 960, 40)),
  ]
  private static let sails: [(Int, V)] = [
    (9, V(258, 735, 500)), (26, V(-258, 735, 500)), (11, V(260, 455, 392)), (28, V(-260, 455, 392)),
    (12, V(308, 208, 190)), (29, V(-308, 208, 190)), (13, V(360, 66, -45)), (30, V(-360, 66, -45)),
    (13, V(381, 5, -208)), (30, V(-381, 5, -208)), (15, V(514, 552, -256)), (32, V(-514, 552, -256)),
    (15, V(470, 448, -190)), (32, V(-470, 448, -190)), (16, V(420, 307, -145)), (33, V(-420, 307, -145)),
  ]
}
