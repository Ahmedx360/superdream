import simd

// Regular 333 (BPEE 358). A round bird that floats more than it flies. The
// supplied sculpt is caught mid-song with one cloud up and the other down,
// so every wing angle here is absolute and the bind's own angle is removed.
// Joint order comes from skin333. +X is the bird's left, +Z leaves the bill.
enum SwabluRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private typealias Span = SIMD4<Float>  // shoulder, elbow, wrist, last puff

  private static func turn(_ pitch: Float, _ yaw: Float = 0, _ roll: Float = 0) -> Q {
    Q(angle: yaw, axis: V(0, 1, 0)) * Q(angle: pitch, axis: V(1, 0, 0))
      * Q(angle: roll, axis: V(0, 0, 1))
  }
  private static func turn(_ v: V) -> Q { turn(v.x, v.y, v.z) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // MARK: Wings

  private struct Cloud {
    var rise = Span(0.10, 0.17, 0.24, 0.30)
    var sweep = Span(0.36, 0.44, 0.53, 0.62)
    var twist: Float = 0
    var fluff: Float = 0
    var hug: Float = 0  // draws the buried socket round to the chest

    mutating func pose(_ up: Span, _ aft: Span, _ roll: Float, _ weight: Float) {
      rise += (up - rise) * weight
      sweep += (aft - sweep) * weight
      twist += (roll - twist) * weight
      hug *= 1 - weight
    }
    // The shoulder leads and each puff arrives about two frames later. A
    // slow, loaded lift is followed by a quick push against the air.
    mutating func beat(_ t: Float, _ power: Float) {
      func stroke(_ lag: Float) -> Float {
        let u = t - lag
        return pulse(u, 0, 11, 12, 19) - 0.72 * pulse(u, 12, 19, 21, 34)
      }
      let s = Span(stroke(0), stroke(2), stroke(4.2), stroke(6.6)) * power
      rise += Span(0.52, 0.71, 0.82, 0.90) * s
      sweep += Span(0.05, 0.02, -0.07, -0.15) * s
      twist += 0.30 * (stroke(5) - stroke(0)) * power
    }
    mutating func raise(_ w: Float) {
      pose(Span(0.63, 0.88, 1.07, 1.22), Span(0.30, 0.31, 0.29, 0.24), -0.14, w)
    }
    mutating func stream(_ w: Float) {
      pose(Span(0.10, 0.11, 0.15, 0.20), Span(0.86, 1.08, 1.21, 1.31), 0.12, w)
    }
    mutating func brake(_ w: Float) {
      pose(Span(0.40, 0.53, 0.60, 0.66), Span(-0.08, -0.25, -0.44, -0.62), -0.38, w)
    }
    mutating func wrap(_ w: Float) {
      pose(Span(-0.04, -0.02, 0.02, 0.08), Span(-0.68, -1.38, -2.02, -2.58), 0, w)
      hug += (1 - hug) * w
    }
    // Lying down, the thick middle puff has to clear the belly line.
    mutating func spill(_ w: Float) {
      pose(Span(0.31, 0.12, -0.18, -0.38), Span(0.16, 0.27, 0.43, 0.62), 0.05, w)
    }
    // Pillows down both flanks, with the face left out to snore.
    mutating func nest(_ w: Float) {
      pose(Span(0.30, 0.22, 0.10, 0.02), Span(0.83, 1.30, 1.62, 1.86), 0, w)
    }
    mutating func drape(_ w: Float) {
      pose(Span(-0.17, -0.30, -0.24, -0.13), Span(0.21, 0.33, 0.49, 0.67), 0.13, w)
    }
  }

  // MARK: Performance

  // Pitch, yaw and roll. Positive yaw and roll open toward the camera side,
  // which is the bind right for the partner and the bind left for a foe.
  private struct Bird {
    var keel = V(0, 0.21, -0.13)  // x toward the camera side
    var body = V(0.02, 0.10, 0)
    var face = V.zero
    var near = Cloud(), far = Cloud()
    var gape: Float = 0.06
    var crest: Float = 0  // positive lays it back
    var splay: Float = 0
    var fan: Float = 0
    var tail = V.zero
    var kick = SIMD2<Float>(0.16, -0.05)  // camera side, far side
    var tuck: Float = 0
    var squash: Float = 0
    var smile: Float = 0
    var land: Float = 0
    var ascend: Float = 0  // the stage lifts a fainted bird out
    var bill: Float = 0  // weight of the contact solve, by the striking part
    var buffet: Float = 0
    var second: Float = 0
    var bump: Float = 0
    var mark = V(0, 0.60, 2.19)

    mutating func both(_ edit: (inout Cloud) -> Void) {
      edit(&near)
      edit(&far)
    }
    mutating func beat(_ t: Float, _ power: Float, lag: Float = 1.4) {
      near.beat(t, power)
      far.beat(t - lag, power * 0.94)
      keel.y += (0.105 * pulse(t, 13, 25, 28, 54) - 0.046 * pulse(t, 1, 10, 12, 18)) * power
      body.x += (0.09 * pulse(t, 1, 10, 13, 21) - 0.08 * pulse(t, 15, 23, 26, 44)) * power
      squash -= 0.035 * pulse(t, 14, 20, 22, 33) * power
    }

    // Treading air. The tail of one flap runs on under the start of the
    // next, so the loop has no seam wherever the result interrupts it.
    mutating func tread(_ t: Float, _ period: Float, _ power: Float) {
      guard t > 0, power > 0 else { return }
      let u = t.truncatingRemainder(dividingBy: period)
      for k in 0..<3 where t >= u + Float(k) * period {
        beat(u + Float(k) * period, power)
      }
    }

    // Two flaps buy a long, sinking float. Between them it looks about,
    // tidies its bill with a wing and tries out a couple of notes.
    init(_ tick: Float, _ hero: Bool, _ quiet: Float) {
      let clock = tick + (hero ? 0 : 97)
      let t = clock.truncatingRemainder(dividingBy: 226)
      for (start, power) in [(3, 1), (32, 0.72), (117, 0.88), (147, 0.61)] as [(Float, Float)] {
        beat(t - start, power)
      }
      keel.y -= 0.055 * (pulse(t, 74, 112, 117, 134) + smooth(t, 186, 219))
      keel.y -= 0.055 * (1 - smooth(t, 0, 15))
      let drift = sin(clock * 0.0193), sway = cos(clock * 0.0271)
      keel += V(0.045 * drift, 0, 0.032 * sway)
      body += V(0, 0.07 * sway, -0.075 * drift)
      near.rise += Span(0.02, 0.04, 0.07, 0.10) * drift
      far.rise -= Span(0.02, 0.04, 0.07, 0.10) * drift
      crest = 0.05 * sway
      kick += SIMD2(0.09, -0.07) * drift

      let m = clock.truncatingRemainder(dividingBy: 678)
      let look = pulse(m, 66, 77, 104, 118) - 0.8 * pulse(m, 251, 263, 282, 297)
      let cock = pulse(m, 78, 84, 99, 107)
      face += V(0.05 * cock, 0.24 * look, 0.22 * cock) * quiet
      body += V(0, 0.16 * look, 0.09 * cock) * quiet
      let notes = (pulse(m, 302, 307, 310, 317) + 0.7 * pulse(m, 318, 322, 324, 330)
        + pulse(m, 331, 337, 344, 354)) * quiet
      gape += 0.82 * notes
      face.x -= 0.20 * notes
      squash -= 0.045 * notes
      smile += notes
      crest += 0.16 * notes
      preen(m - 420, quiet)
    }

    // The near cloud comes round like a duster. Three short rubs move the
    // cheek, not the shoulder, then the bird shakes its whole coat out.
    mutating func preen(_ t: Float, _ weight: Float) {
      let hold = pulse(t, 0, 23, 71, 92) * weight
      let rub = sin((t - 23) * 0.39) * pulse(t, 20, 27, 62, 71) * weight
      near.pose(Span(0.05, 0.14, 0.24, 0.30), Span(-0.37, -0.88, -1.39, -1.78), 0.1, hold)
      near.rise += Span(0.03, 0.08, 0.13, 0.16) * rub
      body += V(0.05, 0.13, 0.10) * hold
      face += V(0.14, 0.24, -0.13) * hold + V(-0.09, 0.035, 0.07) * rub
      smile += hold
      crest += 0.14 * hold
      let shake = pulse(t, 91, 98, 106, 119) * weight
      let flutter = sin((t - 91) * 0.76) * shake
      body.z += 0.10 * flutter
      face.z -= 0.13 * flutter
      both { $0.fluff += 0.12 * shake }
      near.rise += Span(0.05, 0.08, 0.11, 0.14) * flutter
      far.rise -= Span(0.05, 0.08, 0.11, 0.14) * flutter
      squash += 0.05 * shake
    }

    mutating func emerge(_ t: Float, _ hero: Bool) {
      // Packed as a ball of cotton, burst open, sink, then catch the air.
      let packed = 1 - smooth(t, -9, 5)
      let pop = pulse(t, -5, 7, 9, 23)
      both {
        $0.wrap(packed)
        $0.fluff += 0.17 * pop - 0.08 * packed
        $0.raise(pop)
      }
      tuck += packed
      face.x += 0.22 * packed - 0.24 * pop
      gape += 0.9 * pop
      smile += pop
      splay += 0.4 * pop
      squash += 0.09 * packed - 0.08 * pop
      keel.y += 0.07 * pop
      // The partner's clock stops soon after the burst. A foe has time to
      // drop a little and catch itself.
      guard !hero else { return }
      keel.y -= 0.12 * pulse(t, 14, 27, 29, 43)
      beat(t - 17, 1)
    }

    // MARK: Contact moves

    // A peck and a dive share the straight, closed bill. The clouds trail
    // on the way in and are thrown forward to stop the little body.
    mutating func spear(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let fly = b.move == .fly
      let coil = pulse(t, 2, 21, 27, 41) * wait
      let set = smooth(t, fly ? 78 : 47, fly ? 104 : 73) * wait
      let go = pulse(h, 0, touch * 0.8, touch + 1, touch + 7)
      let jab = pulse(h, touch - 2, touch, touch + 2, touch + 7)
      let stop = pulse(h, touch + 1, touch + 6, touch + 9, touch + 19)
      keel += V(0, -0.09, -0.07) * coil
      body += V(0.17, 0.10, 0.06) * coil + V(-0.10, 0, -0.04) * set
      squash += 0.09 * coil - 0.10 * go + 0.16 * jab
      face += V(-0.20, 0, 0) * coil + V(0.05, 0.10 * sin(t * 0.105), 0.10 * sin(t * 0.105)) * set
      both {
        $0.pose(Span(0.36, 0.55, 0.69, 0.78), Span(0.55, 0.72, 0.84, 0.92), -0.2, coil)
        $0.raise(0.42 * set)
      }
      // Tread air while the cartridge makes up its mind.
      tread(fly ? t - 24 : t - 30, 25, wait * (fly ? 0.78 : 0.6))
      both { $0.stream(go) }
      body.x += (0.30 - body.x) * go
      body.y -= body.y * go
      body.z -= body.z * go
      face += (V(0.10, 0, 0) - face) * go
      face.x += 0.17 * jab
      gape += (0 - gape) * max(go, 0.7 * wait)
      crest += 0.25 * go - 0.14 * set
      tuck += 0.75 * go
      both { $0.brake(stop) }
      body.x -= 0.34 * stop
      face.x += 0.18 * stop
      gape += 0.46 * stop
      fan += 0.6 * stop
      kick += SIMD2(0.62, 0.48) * stop
      beat(h - touch - 15, 0.74 * live)
      bill = pulse(h, 0, touch, touch + 2, touch + 11)
      mark = V(0, 0.57, fly ? 2.17 : 2.24)
    }

    // Swinging a pillow: the shoulder arrives, the puffs are still behind
    // it, then all of that cotton lands on the target and squashes flat.
    mutating func cuff(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let ace = b.move == .aerialAce
      let first = pulse(h, 0, touch, touch + 1, touch + 9)
      let whip = 0.7 * pulse(h, 0, touch * 0.5, touch * 0.5, touch)
      let next: Float = b.move == .wingAttack ? pulse(h, touch, touch + 7, touch + 8, touch + 17) : 0
      let cock = pulse(t, 3, 27, 31, 48) * wait
      let set = smooth(t, 46, 76) * wait
      tread(t - 40, 27, 0.6 * set)
      body += V(0.13, -0.16, -0.12) * cock + V(-0.05, -0.17, 0.12) * set
      squash += 0.08 * cock
      near.pose(Span(0.42, 0.62, 0.77, 0.91), Span(0.62, 0.84, 1.02, 1.17), -0.24, max(cock, 0.66 * set))
      near.pose(Span(0.39, 0.45, 0.46, 0.44), Span(0.22, 0.58, 0.91, 1.16), -0.16, whip)
      far.pose(Span(0.23, 0.28, 0.34, 0.43), Span(0.71, 0.88, 1.03, 1.16), 0, whip)
      near.pose(Span(0.09, 0.06, 0.02, -0.02), Span(-0.36, -0.63, -0.83, -0.95), 0.31, first)
      near.fluff -= 0.12 * first
      body += V(0.10, -0.34, -0.21) * first
      face += V(0.04, 0.30, 0.10) * first
      gape += 0.42 * (first + next) - 0.05 * wait
      far.pose(Span(0.17, 0.10, 0.03, -0.03), Span(-0.33, -0.60, -0.81, -0.94), 0.31, next)
      far.fluff -= 0.12 * next
      body += V(0.06, 0.45, 0.24) * next
      face.y -= 0.32 * next
      let clear = pulse(h, touch + (next > 0 ? 9 : 4), touch + 13, touch + 15, touch + 25)
      near.brake(clear)
      far.brake(clear * 0.84)
      body.x -= 0.23 * clear
      kick += SIMD2(0.45, 0.61) * clear
      crest += 0.21 * whip
      fan += 0.45 * (first + clear)
      tuck += 0.5 * wait * set + 0.6 * first
      beat(h - touch - 17, 0.6 * live)
      buffet = pulse(h, 0, touch, touch + 1, touch + 8)
      second = next
      mark = V(0, ace ? 0.66 : 0.60, 2.21)
    }

    // Round body first. Puff the chest, throw both clouds back and bounce
    // off the target like a ball. Facade braces three times beforehand.
    mutating func bowl(_ b: BattleBeat, _ touch: Float, _ live: Float) {
      let t = b.performanceAge, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, touch))
      let hurl = pulse(h, 0, touch * 0.8, touch, touch + 7)
      let squeeze: Float, ready: Float
      if b.move == .facade {
        squeeze = (0.7 * pulse(t, 2, 12, 13, 20) + 0.85 * pulse(t, 26, 36, 37, 44)
          + pulse(t, 50, 60, 61, 69)) * wait
        ready = smooth(t, 62, 78) * wait
      } else {
        squeeze = pulse(t, 5, 34, 58, 81) * wait
        ready = smooth(t, 58, 91) * wait
      }
      both {
        $0.wrap(0.72 * squeeze)
        $0.fluff += 0.07 * ready - 0.05 * squeeze
        $0.raise(0.5 * ready)
      }
      tread(t - 70, 23, 0.5 * ready)
      squash += 0.12 * squeeze - 0.05 * ready
      body.x += 0.18 * squeeze - 0.12 * ready
      face.x += 0.17 * squeeze
      crest += 0.35 * squeeze
      keel.y -= 0.10 * squeeze
      let bonk = pulse(h, touch - 2, touch, touch + 2, touch + 6)
      both { $0.stream(hurl) }
      body += (V(-0.14, 0, 0) - body) * (0.8 * hurl)
      face.x -= 0.10 * hurl
      squash += 0.22 * bonk - 0.08 * hurl
      let spring = pulse(h, touch + 2, touch + 8, touch + 10, touch + 21)
      both { $0.brake(spring) }
      body.x -= 0.31 * spring
      kick += SIMD2(0.7, 0.52) * spring
      gape += 0.5 * spring + 0.35 * bonk
      tuck += hurl
      beat(h - touch - 15, 0.77 * live)
      bump = pulse(h, 0, touch, touch + 2, touch + 10)
      mark = V(0, 0.52, 2.15)
    }

    // Creep in behind both wings, then open them all at once.
    mutating func startle(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = max(0, b.impact)
      let wait = live * (1 - smooth(h, 0, 3))
      let hide = smooth(t, 6, 33) * wait
      let peek = pulse(t, 44, 53, 66, 74) * wait
      let boo = pulse(h, 0, 3, 11, 21)
      let fling = pulse(h, 0, 7, 12, 24)
      both {
        // Hold the curtain a little open. It has seven ticks to clear.
        $0.wrap(0.72 * smooth(t, 6, 33) * live * (1 - 0.35 * peek) * (1 - smooth(h, 0, 7)))
        $0.raise(fling)
        $0.fluff += 0.20 * boo - 0.05 * hide
      }
      near.sweep += Span(0, 0.12, 0.28, 0.34) * peek
      body += V(0.14, -0.08, 0) * hide + V(-0.24, -0.10, 0) * boo
      face += V(0.17, 0, 0) * hide + V(-0.14, 0.15, 0.20) * peek + V(-0.19, 0, 0) * boo
      keel.y += -0.10 * hide + 0.16 * boo
      squash += 0.09 * hide - 0.15 * boo
      gape += (1 - gape) * boo
      splay += 0.75 * boo
      crest += 0.38 * hide - 0.35 * boo
      fan += boo
      kick += SIMD2(0.5, 0.5) * boo
      tuck += 0.6 * hide
      let quake = sin(h * 1.25) * boo
      near.rise += Span(0, 0.04, 0.08, 0.12) * quake
      far.rise -= Span(0, 0.04, 0.08, 0.12) * quake
      beat(h - 21, 0.6 * live)
    }

    // MARK: Voice, weather and cotton

    // Sound leaves on BattleBeat's three crests, at 59, 83 and 107. Each
    // note has its own shape, and the clouds conduct from side to side.
    mutating func sing(_ b: BattleBeat, _ live: Float) {
      let t = b.age * 215 / max(215, b.statusDuration)
      let breath = pulse(t, 8, 43, 48, 60) * live
      let voice = pulse(t, 46, 59, 129, 158) * live
      let one = pulse(t, 51, 60, 67, 78) * live
      let two = pulse(t, 76, 84, 90, 101) * live
      let three = pulse(t, 100, 109, 130, 151) * live
      let trill = sin((t - 107) * 0.62) * pulse(t, 111, 117, 128, 141) * live
      let song = one + 0.82 * two + 1.12 * three
      squash += 0.12 * breath - 0.10 * song
      body += V(0.10, 0, 0) * breath + V(-0.20, 0, 0) * song + V(0, 0.13, 0.17) * (one - two)
      face += V(0.13, 0, 0) * breath + V(-0.24, 0, 0) * song + V(0, 0.10, 0.17) * (one - two)
      gape += -0.05 * breath + 0.80 * song + 0.11 * trill
      smile += voice
      crest += 0.26 * breath - 0.12 * song + 0.10 * trill
      splay += 0.33 * voice
      keel.y += 0.05 * song - 0.06 * breath
      both {
        $0.pose(Span(0.02, -0.02, 0.05, 0.10), Span(-0.13, -0.45, -0.86, -1.20), 0, breath)
        $0.pose(Span(0.21, 0.31, 0.41, 0.52), Span(0.07, 0.03, -0.05, -0.13), 0, voice)
        $0.fluff += 0.09 * voice
      }
      let baton = one - two
      near.rise += Span(0.27, 0.34, 0.39, 0.43) * baton
      far.rise -= Span(0.19, 0.27, 0.33, 0.37) * baton
      both { $0.rise += Span(0.24, 0.31, 0.36, 0.40) * three + Span(0, 0.03, 0.06, 0.10) * trill }
      fan += 0.5 * voice
      kick += SIMD2(0.2 * baton, -0.2 * baton)
      beat(t - 157, 0.7 * live)
    }

    // One deep breath swells the body before the bill opens. The clouds
    // spread as air brakes so the little bird is not blown off its mark.
    mutating func breathe(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let sun = b.move == .solarBeam || b.move == .hyperBeam
      let hold = live * (1 - smooth(h, 9, 22))
      let shove = pulse(h, 0, 4, 6, 18) * live
      let blast = pulse(h, 0, 4, sun ? 14 : 10, 24) * live
      let fill: Float, flow: Float, jolt: Float
      if sun {
        // MoveHelios only looses the light on the result. Until then hold
        // it between the raised clouds, swelling on its two late catches.
        let sip = pulse(b.age, 91, 117, 119, 138) + pulse(b.age, 151, 169, 171, 188)
        fill = smooth(b.age, 3, 49) * (0.84 + 0.16 * sip) * live * (1 - smooth(h, 0, 5))
        flow = blast
        jolt = shove
      } else {
        fill = pulse(t, 3, 40, 43, 52) * hold
        flow = max(smooth(t, 46, 56) * hold, blast)
        jolt = pulse(t, 45, 50, 52, 68) * hold + shove
      }
      let shake = sin(t * 0.83) * flow
      squash += 0.05 * fill - 0.06 * flow
      both {
        $0.fluff += 0.16 * fill
        if sun { $0.raise(fill) } else { $0.stream(0.55 * fill) }
        $0.brake(flow * 0.86)
        $0.rise -= Span(0.12, 0.17, 0.19, 0.16) * flow
        $0.sweep += Span(0.09, 0.17, 0.25, 0.31) * jolt
      }
      near.rise += Span(0, 0.015, 0.03, 0.05) * shake
      far.rise -= Span(0, 0.015, 0.03, 0.05) * shake
      body += V(sun ? -0.30 : -0.17, 0, 0) * fill + V(0.13 - 0.12 * jolt, 0, 0) * flow
      face += V(sun ? -0.25 : -0.14, 0, 0) * fill + V(0.07, 0.012 * shake, 0) * flow
      keel += V(0, 0.07 * fill - 0.03 * flow, -0.05 * fill - 0.06 * jolt)
      gape += -0.05 * fill + 0.93 * flow
      crest += 0.36 * flow
      fan += 0.7 * flow
      kick += SIMD2(0.35, 0.28) * flow
      beat(h - 20, 0.7 * live)
    }

    // Two scoops of air, matched to the sails in MoveGale.
    mutating func gust(_ b: BattleBeat, _ live: Float) {
      let h = max(0, b.impact), t = b.age + h
      let hold = live * (1 - smooth(h, 6, 24))
      let up = (pulse(t, 19, 43, 45, 57) + 0.7 * pulse(t, 60, 73, 75, 85)) * hold
      let down = (pulse(t, 46, 59, 61, 75) + 0.8 * pulse(t, 76, 87, 90, 109)) * hold
      both {
        $0.raise(up)
        $0.pose(Span(-0.03, -0.12, -0.12, -0.05), Span(-0.30, -0.66, -0.94, -1.13), 0.42, down)
      }
      body += V(-0.17, 0, 0) * up + V(0.24, 0, 0) * down
      face.x += 0.13 * up - 0.16 * down
      squash += 0.05 * up - 0.06 * down
      gape += 0.5 * down
      fan += 0.6 * down
      kick -= SIMD2(0.4, 0.5) * down
      tread(t - 104, 26, 0.7 * hold)
    }

    // Shake the rain out of its own clouds, or part them for the sun.
    mutating func forecast(_ t: Float, _ live: Float, rain: Bool) {
      let bow = pulse(t, 2, 24, 28, 44) * live
      let lift = pulse(t, 30, 55, 139, 171) * live
      let spin = 2 * Float.pi * smooth(t, 41, 94)
      let whirl = pulse(t, 38, 52, 80, 99) * live
      let shake = sin(t * 0.68) * pulse(t, 92, 104, 132, 150) * live
      let open = pulse(t, 91, 113, 141, 172) * live
      body += V(0.24, 0, 0) * bow + V(0, spin, 0.19 * whirl) + V(-0.21, 0, 0) * open
      face += V(-0.24, 0, 0) * open + V(0.10, 0.24, 0) * whirl
      keel.y += 0.24 * lift - 0.10 * bow
      both {
        $0.stream(0.4 * bow)
        $0.pose(Span(0.27, 0.32, 0.31, 0.25), Span(0.17, 0.31, 0.52, 0.74), 0, whirl)
        if rain { $0.raise(open) }
        else { $0.pose(Span(0.40, 0.50, 0.54, 0.56), Span(0.02, -0.02, -0.05, -0.08), -0.2, open) }
        $0.fluff += (rain ? 0.15 : 0.10) * open
      }
      near.rise += Span(0.08, 0.13, 0.17, 0.22) * (rain ? shake : 0.3 * shake)
      far.rise -= Span(0.08, 0.13, 0.17, 0.22) * (rain ? shake : 0.3 * shake)
      body.z += 0.07 * shake
      gape += 0.75 * open
      smile += open
      crest -= 0.15 * open
      splay += 0.4 * open
      fan += 0.7 * open
      squash += 0.08 * bow - 0.05 * open
      beat(t - 151, 0.8 * live)
    }

    // The whole bird goes inside its wings. Rest settles to the grass and
    // breathes there. Protect stays up and gives when the guard is struck.
    mutating func cocoon(_ t: Float, _ live: Float, asleep: Bool) {
      if asleep {
        let down = smooth(t, 12, 51) * (1 - smooth(t, 166, 189)) * live
        let snore = sin((t - 62) * 0.113) * smooth(t, 55, 71) * down
        let yawn = pulse(t, 6, 19, 27, 40) * live
        gape += 0.85 * yawn
        face.x -= 0.21 * yawn
        both {
          $0.raise(0.35 * yawn)
          $0.nest(down * (1 - 0.35 * yawn))
          $0.fluff += (0.06 + 0.045 * snore) * down
        }
        land = smooth(t, 23, 53) * (1 - smooth(t, 168, 183)) * live
        tuck += down
        body += (V(0.10, 0.14, 0) - body) * down
        face += V(0.25, 0, 0.17) * down
        squash += (0.09 - 0.045 * snore) * down
        crest += 0.44 * down
        gape += 0.10 * max(0, snore)
        beat(t - 176, live)
        return
      }
      let close = smooth(t, 12, 39) * (1 - smooth(t, 146, 177)) * live
      let bump = pulse(t, 86, 94, 96, 117) * live
      let bloom = pulse(t, 158, 178, 182, 206) * live
      both {
        $0.fluff += 0.13 * close - 0.09 * bump
        $0.wrap(close)
        $0.sweep += Span(0.05, 0.09, 0.05, 0) * bump
        $0.raise(0.6 * bloom)
      }
      body += V(0.09, 0, 0) * close - V(0.14, 0, 0) * bump
      face.x += 0.19 * close - 0.13 * bloom
      squash += 0.08 * close + 0.07 * bump
      crest += 0.34 * close + 0.15 * bump
      tuck += close
      gape += 0.7 * bloom
      smile += bloom
    }

    // MARK: Defence, faint and triumph

    mutating func defend(_ b: BattleBeat, _ live: Float) {
      if b.missed {
        let slip = pulse(b.age, 44, 78, 92, 138)
        near.pose(Span(0.52, 0.74, 0.86, 0.95), Span(0.25, 0.27, 0.32, 0.4), 0, slip)
        far.drape(0.6 * slip)
        body += V(0, 0, 0.33) * slip
        face += V(0, 0.18, -0.18) * slip
        smile += slip
        gape += 0.5 * pulse(b.age, 86, 96, 112, 129)
        return
      }
      let h = b.impact
      let flinch = smooth(b.performanceAge, 25, 88) * live * (1 - smooth(h, 0, 4))
      let shove = min(1, b.pressure) * live * (1 - smooth(h, 0, 6))
      let hit = pulse(h, 0, 3, 6, 15)
      let tumble = pulse(h, 3, 11, 14, 25)
      // Cotton takes the first of it: thin and flat, then twice the size.
      both {
        $0.pose(Span(0.07, 0.13, 0.20, 0.26), Span(-0.12, -0.52, -0.94, -1.29), 0, 0.62 * flinch)
        $0.pose(Span(0.33, 0.47, 0.62, 0.77), Span(-0.12, -0.36, -0.66, -0.96), 0.2, max(hit, 0.8 * shove))
        $0.fluff += 0.16 * tumble - 0.13 * hit
      }
      near.pose(Span(0.58, 0.79, 0.91, 0.98), Span(0.07, 0.12, 0.19, 0.29), 0, tumble)
      far.pose(Span(-0.11, -0.21, -0.17, -0.06), Span(0.02, 0.11, 0.26, 0.43), 0, tumble)
      body += V(0.06, -0.07, 0) * flinch + V(-0.27, 0.16, 0.11) * hit + V(-0.10, 0.24, 0.43) * tumble
      body.x -= 0.15 * shove
      face += V(0.15, 0, 0) * flinch + V(-0.25, 0.10, -0.15) * hit + V(0.10, -0.20, -0.29) * tumble
      face += V(0.21, 0.24, 0) * shove
      squash += 0.17 * hit - 0.09 * tumble + 0.05 * shove
      gape += 0.95 * hit + 0.25 * tumble
      crest += 0.30 * flinch - 0.35 * hit + 0.3 * shove
      splay += 0.5 * hit
      kick += SIMD2(0.65, 0.31) * hit + SIMD2(-0.35, 0.5) * tumble
      fan += 0.7 * hit
      guard b.knockout else {
        beat(h - 12, 0.7 * live)
        beat(h - 25, 0.55 * live)
        return
      }
      // The flap for height finds no strength. It sinks, touches belly
      // first and rolls onto its bill as the clouds slump out flat.
      beat(h - 9, 0.42)
      let fall = smooth(h, 8, 23)
      let slump = smooth(h, 18, 33)
      let bounce = pulse(h, 21, 25, 26, 32)
      land = smooth(h, 11, 23)
      ascend = 0.57 * smooth(h, 33, 78)
      keel.y += 0.06 * bounce
      body += (V(0.27, 0.26, 0.10) - body) * fall
      body += V(0.15, 0.05, -0.05) * slump
      face += (V(0.13, 0.05, 0.08) - face) * fall
      near.spill(fall)
      far.spill(fall)
      far.rise += Span(0.12, 0.06, 0, 0) * fall
      both { $0.fluff += 0.07 * bounce - 0.06 * slump }
      gape += (0.22 - gape) * fall
      squash += (0.10 - squash) * fall + 0.05 * bounce
      crest += (-0.40 - crest) * slump
      splay += 0.5 * slump
      fan *= 1 - fall
      kick += (SIMD2(-0.32, -0.56) - kick) * fall
    }

    // Pirouette, land the last beat of it with both clouds high, wave to
    // the trainer with the near one and sing two notes.
    mutating func triumph(_ t: Float, _ live: Float) {
      let dip = pulse(t, 0, 8, 10, 18) * live
      let whirl = pulse(t, 9, 17, 27, 36) * live
      let high = pulse(t, 26, 35, 58, 72) * live
      let wave = sin((t - 36) * 0.58) * pulse(t, 35, 41, 56, 65) * live
      let note = (pulse(t, 33, 38, 41, 47) + pulse(t, 48, 53, 58, 66)) * live
      keel.y += 0.23 * pulse(t, 9, 25, 47, 72) * live - 0.10 * dip
      body += V(0.16, -0.17, 0) * dip
      body.y += 2 * .pi * smooth(t, 10, 33)  // never unwound
      body += V(-0.16, 0.08, 0.10) * high
      face += V(-0.13, 0, 0) * high + V(-0.17, 0, 0.08) * note
      both {
        $0.stream(0.4 * dip)
        $0.pose(Span(0.24, 0.27, 0.25, 0.19), Span(0.24, 0.42, 0.63, 0.86), 0, whirl)
        $0.fluff += 0.13 * high
      }
      near.raise(high)
      far.pose(Span(0.31, 0.43, 0.53, 0.61), Span(0.13, 0.10, 0.06, 0.02), 0, high)
      near.rise += Span(0.03, 0.12, 0.23, 0.33) * wave
      body.z += 0.05 * wave
      squash += 0.10 * dip - 0.07 * high
      gape += 0.86 * note + 0.12 * high
      smile += high
      splay += 0.36 * high
      fan += 0.8 * high
      kick += SIMD2(0.35, -0.25) * high
      beat(t - 41, 0.6 * live * (1 - smooth(t, 66, 79)))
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

  private static func perform(_ event: Encounter, _ ally: Bool, _ lag: Float) -> (Bird, Pose) {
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
    var p = Bird(Float(event.tick) - lag, ally, 1 - busy)
    if let b = beat {
      if b.side == actor {
        switch b.move.rawValue {
        case "peck", "fly", "pursuit", "fury attack", "drill peck": p.spear(b, touch(b), live)
        case "aerial ace", "wing attack", "steel wing", "pound", "scratch", "cut":
          p.cuff(b, touch(b), live)
        case "astonish": p.startle(b, live)
        case "gust", "twister": p.gust(b, live)
        case "rain dance", "sunny day", "dragon dance", "hail", "sandstorm":
          p.forecast(b.age, live, rain: b.move != .sunnyDay)
        case "rest", "recover", "refresh", "roost": p.cocoon(b.age, live, asleep: true)
        case "protect", "safeguard", "mist", "light screen", "reflect", "defense curl", "harden":
          p.cocoon(b.age, live, asleep: false)
        default:
          if b.status { p.sing(b, live) }
          else if b.ranged { p.breathe(b, live) }
          else { p.bowl(b, touch(b), live) }
        }
        if b.knockout { p.triumph(b.impact - 24, (1 - smooth(b.impact, 78, 90)) * (1 - smooth(cheer, 0, 6))) }
      } else if !b.targetsSelf {
        p.defend(b, live)
      }
    } else if event.inBattle {
      if ally, event.sending { p.emerge(event.throwTime - 62 - lag, true) }
      if !ally, let t = event.foeThrow, t >= 32 { p.emerge(Float(t) - 52 - lag, false) }
    }
    if cheer > 0 { p.triumph(cheer, 1) }
    if !ally, event.inBattle, event.finish?.won == false {
      // Hold the field for as long as the message box is open.
      let proud = beat.map { smooth($0.impact, 84, 104) } ?? 1
      let t = (Float(event.tick) - lag).truncatingRemainder(dividingBy: 196)
      p.triumph(t - 71, 0.8 * proud)
      p.both { $0.fluff += 0.05 * proud }
      p.face.x -= 0.07 * proud
    }
    return (p, stage)
  }

  // MARK: Solve

  private struct Still {  // where the bird was a moment ago
    var root = V.zero
    var spin = Q(angle: 0, axis: V(0, 1, 0))
  }

  private static func still(_ p: Bird, _ s: Pose, _ yaw: Float, _ near: Float, _ pivot: V) -> Still {
    let q = turn(s.tilt, s.yaw)
    let along = V(dot(s.position, SIMD2(cos(yaw), -sin(yaw))), s.lift,
      dot(s.position, SIMD2(sin(yaw), cos(yaw))))
    let mirror = V(near, 1, 1)
    return Still(root: along + q.act(pivot + p.keel * mirror),
      spin: q * turn(p.body * V(1, near, near)))
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter) -> [simd_float4x4] {
    guard joints.count == 32, joints[0].name == "Swablu", joints[10].name == "LShoulder",
      joints[21].name == "RShoulder", joints[31].name == "RCheek"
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

  private static func solve(
    _ j: [RescueJoint], _ p: Bird, _ stage: Pose, _ near: Float, _ now: Still, _ trail: [Still]
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let mirror = V(1, near, near)
    func point(_ i: Int, _ v: V) -> V {
      let q = m[i] * SIMD4(v, 1)
      return V(q.x, q.y, q.z)
    }
    // Absolute rotations, parent-carried pivots. A joint cannot drift off
    // its socket however far the chain above it bends.
    func put(_ i: Int, _ q: Q, scale: V = V(repeating: 1), offset: V = .zero) {
      let pivot = j[i].pivot
      let anchor = (i == 0 ? pivot + p.keel * V(near, 1, 1) : point(j[i].parent, pivot)) + offset
      var local = M(q)
      local.columns.0 *= scale.x
      local.columns.1 *= scale.y
      local.columns.2 *= scale.z
      local.columns.3 = SIMD4(anchor - q.act(pivot * scale), 1)
      m[i] = local
    }

    // Everything soft reads the real path of the body, stage travel and
    // all. `wake` is the old attitude, `flow` the air going past, both seen
    // from the actor's own frame before the stage turns it.
    let frame = turn(stage.tilt, stage.yaw)
    let flow = trail.indices.map { i -> V in
      let from = i == 0 ? now : trail[i - 1]
      return frame.inverse.act(from.root - trail[i].root) / (i == 0 ? 3 : 4)
    }
    let wake = trail.map { frame.inverse * $0.spin }
    func drag(_ q: Q, _ rest: V, _ air: V, _ gain: Float, limit: Float = 0.85) -> Q {
      let a = q.act(normalize(rest))
      var push = air * gain
      push *= min(1, limit / max(0.001, length(push)))
      return simd_quatf(from: a, to: normalize(a - push)) * q
    }

    let body = turn(p.body * mirror)
    let squash = max(-0.17, min(0.24, p.squash))
    let shape = V(1 + 0.46 * squash, 1 - squash, 1 + 0.46 * squash)
    put(0, body, scale: shape)
    // The mask is painted on the egg. Slide it round the same centre, and
    // hand the rest of a big look to the body above.
    let look = simd_clamp(p.face, V(-0.42, -0.42, -0.34), V(0.42, 0.42, 0.34))
    let face = body * turn(look * mirror)
    put(1, face, scale: shape)
    let gape = max(0, min(1.08, p.gape))
    let shut = 1 - gape
    put(2, face * turn(0.11 * shut))
    put(3, face * turn(-0.66 * shut))
    put(4, face * turn(-0.23 * shut),
      scale: V(1 - 0.22 * max(0, shut), 1 - 0.74 * max(0, shut), 1 - 0.07 * max(0, shut)),
      offset: face.act(V(0, 1, -6) / 768 * shut))
    let smile = min(1, max(0, p.smile))
    for i in [20, 31] {
      put(i, face, scale: V(repeating: 1 + 0.05 * smile), offset: face.act(V(0, 0.011, 0.004) * smile))
    }

    let droop = body * turn(p.tail * mirror)
    let fan = max(0, p.fan)
    let tail = drag(droop, V(0, -0.25, -1), flow[0], 2.1)
    let tip = drag(simd_slerp(tail, wake[0] * turn(p.tail * mirror), 0.45), V(0, -0.35, -1), flow[1], 3.1)
    put(5, tail)
    put(6, tail * turn(0.05 * fan, -0.14 * fan))
    put(7, tip * turn(0.10 * fan, -0.20 * fan))
    put(8, tail * turn(-0.05 * fan, 0.17 * fan))
    put(9, tip * turn(-0.08 * fan, 0.27 * fan))

    for (first, s) in [(10, Float(1)), (21, Float(-1))] {
      let wing = s == near ? p.near : p.far
      // Take out how this cloud was sculpted: 0.33 up on the left, level
      // on the right, and each at its own rake.
      let bind = s > 0 ? turn(0, 0.66) * turn(0, 0, 0.30) : turn(0, -0.47) * turn(0, 0, -0.02)
      for k in 0..<4 {
        let part = Float(k + 1) * 0.25
        var q = turn(0, s * wing.sweep[k]) * turn(0, 0, s * wing.rise[k]) * turn(wing.twist * part)
        q = body * q * bind.inverse
        if k > 0 { q = drag(q, bind.act(V(s, 0, 0)), flow[k > 1 ? 1 : 0], 0.55 * Float(k)) }
        let hug = k == 0 ? body.act(V(-s * 0.075, 0.01, 0.12) * wing.hug) : .zero
        put(first + k, q, scale: V(repeating: 1 + wing.fluff * (k == 0 ? 0.35 : 1)), offset: hug)
      }

      // Two feathers on one quill. The root goes with the head, the arch
      // is still where the head was, and the filament where it was before.
      let lead = 0.06 * s * near
      let part = -s * 0.22 * p.splay
      let up = V(0, 1, 0)
      let lay = turn(-0.34 * (p.crest + lead), 0, part)
      let then = wake[0] * turn(look * mirror), before = wake[1] * turn(look * mirror)
      put(first + 4, face)
      put(first + 5, drag(face * lay, up, flow[0], 0.8, limit: 0.22))
      put(first + 6, drag(simd_slerp(face, then, 0.5) * lay * lay, up, flow[0], 1.8, limit: 0.42))
      put(first + 7, drag(simd_slerp(face, before, 0.6) * lay * lay * lay, up, flow[1], 2.8, limit: 0.62))

      // The sculpt runs in mid-air. Slide both ankles round the belly to a
      // matched pair, then let them swing.
      let foot = first + 8
      let out = j[foot].pivot - j[0].pivot
      let home = V(s * 0.103, -0.214, 0.062)
      let level = simd_quatf(from: normalize(out), to: normalize(home))
      let kick = s == near ? p.kick.x : p.kick.y
      let tuck = min(1, max(0, p.tuck))
      let ankle = body * turn(-0.42 * kick + 0.10 * tuck) * level
      let socket = m[0] * SIMD4(j[0].pivot + level.act(out) * (1 - 0.17 * tuck), 1)
      let hang = drag(ankle * turn(0.5 * tuck), V(0, -1, 0), flow[0], 1.7)
      put(foot, hang, offset: V(socket.x, socket.y, socket.z) - point(0, j[foot].pivot))
      put(foot + 1, drag(ankle * turn(0.95 * tuck), V(0, -1, 0), flow[1], 2.4))
    }

    // Meet the target exactly, whatever frame the result arrived on.
    var shift = V.zero
    let reach = { (tip: V, weight: Float) in
      let at = now.root + frame.act(tip - (j[0].pivot + p.keel * V(near, 1, 1)))
      shift += (p.mark - at) * weight
    }
    if p.bill > 0 { reach(point(2, V(-4, 349, 412) / 768), p.bill) }
    if p.bump > 0 { reach(point(0, V(-14, 214, 322) / 768), p.bump) }
    let left = (12, V(700, 470, -90) / 768), right = (23, V(-700, 250, -90) / 768)
    if p.buffet > 0 {
      let hand = near > 0 ? left : right
      reach(point(hand.0, hand.1), p.buffet)
    }
    if p.second > 0 {
      let hand = near > 0 ? right : left
      reach(point(hand.0, hand.1), p.second * (1 - p.buffet))
    }

    // Weight on the grass. Flying parts are only kept out of it. A landing
    // sets the lowest curve of the belly or a cloud exactly on it.
    var low = j.surface.low(m, up: frame.inverse.act(V(0, 1, 0)))
    low += max(0, stage.lift) + shift.y - p.ascend
    let clear = max(0, 0.015 - low)
    shift.y += clear + (-low - clear) * min(1, p.land)
    var space = matrix_identity_float4x4
    space.columns.3 = SIMD4(frame.inverse.act(shift), 1)
    for i in m.indices { m[i] = space * m[i] }
    return m
  }
}
