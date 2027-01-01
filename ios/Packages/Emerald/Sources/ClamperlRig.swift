import simd

// National 366, BPEE 373, packed by skin366.mjs. A daydreamer in a castanet.
// The shell is hard, round underneath and rocks on its own curve. One muscle
// at the back does everything: walking, biting, jumping, slamming the door.
// The pearl and its six petals are soft, always a beat late, and duck by
// themselves whenever the lid comes down. Faces swap like cels, never blend.
enum ClamperlRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Quick to go and slow to stop, the way a jet of water pushes.
  private static func jet(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = 1 - min(1, max(0, (t - a) / (b - a)))
    return 1 - u * u * u
  }
  // A bowl set rocking. It starts through the middle and dies out.
  private static func rock(_ t: Float, _ period: Float, _ last: Float) -> Float {
    guard t > 0, t < last else { return 0 }
    let left = 1 - t / last
    return sin(2 * .pi * t / period) * left * left
  }

  // In joint order. nil is the sleeping face painted on the pearl.
  private enum Eyes: Int { case wince, joy, glare, peek }
  private enum Mouth: Int { case open, smile, frown }

  private struct Clam {
    let near: Float            // local X toward the camera
    var center = V.zero    // y is clearance under the shell
    var pitch: Float = 0, yaw: Float = 0, roll: Float = 0
    var gape: Float = 1        // 0 shut, 1 at rest, 1.6 flung back
    var duck: Float = 0        // the soft parts pulled down on purpose
    var lift: Float = 0        // the pearl out of its cushion
    var nod: Float = 0, turn: Float = 0, cock: Float = 0
    var swell: Float = 0       // the pearl, plump or squeezed
    var fold: Float = 0        // petals in around the pearl, or thrown open
    var veil: Float = 0        // the front pair drawn across the face
    var sway = V2.zero         // petals dragged toward +X, +Z
    var crest: Float = 0       // height of a wave going round the petals
    var phase: Float = 0
    var eyes: Eyes?, mouth: Mouth?
    var own: Float = 0         // 1 replaces the stage's travel with center

    init(_ near: Float) {
      self.near = near
      yaw = 0.10 * near
    }

    // The lid coming down, meeting, and being let go again.
    mutating func clap(_ t: Float, _ hard: Float) {
      let shut = pulse(t, -5, 0, 1, 10) * hard
      gape *= 1 - shut
      let jolt = pulse(t, 0, 2, 3, 12) * hard
      swell -= 0.10 * jolt
      sway.y += 0.10 * jolt
    }

    // 720 ticks. It dreams, hears something, claps at it, and dreams on.
    mutating func idle(_ tick: Int, _ w: Float) {
      guard w > 0.001 else { return }
      let t = Float(tick % 720)
      // Breath is drawn faster than it is let out, and the lid rides on it.
      let c = Float(tick % 144)
      let breath = pulse(c, 0, 46, 58, 138)
      let late = pulse(c, 10, 60, 68, 144)
      gape += w * (0.055 * breath - 0.02)
      swell += w * 0.035 * breath
      lift += w * 0.016 * late
      fold += w * (0.05 - 0.13 * late)
      // Now and then a swell that is not there goes round the ring.
      crest += w * 0.16 * (pulse(t, 30, 52, 96, 118) + pulse(t, 590, 612, 676, 700))
      phase = t * 0.105

      // Something moved. One look with wide eyes, out toward the noise, back.
      let wake = pulse(t, 158, 164, 292, 300)
      let look = pulse(t, 170, 180, 214, 226), back = pulse(t, 220, 234, 270, 288)
      turn += w * near * (0.55 * look - 0.42 * back)
      nod -= w * 0.09 * wake
      lift += w * 0.045 * pulse(t, 156, 163, 168, 184) + w * 0.018 * wake
      fold -= w * 0.16 * pulse(t, 156, 162, 176, 214)
      cock += w * near * 0.16 * pulse(t, 238, 247, 264, 280)
      let blink = (t >= 216 && t < 221) || (t >= 256 && t < 260) || (t >= 264 && t < 268)
      if w > 0.6, t >= 161, t < 296, !blink { eyes = .peek }

      // Two claps to scare it off, each knocking the bowl back on its curve.
      gape += w * (0.22 * pulse(t, 312, 326, 331, 338) + 0.16 * pulse(t, 344, 351, 354, 359))
      if w > 0.6 { clap(t - 337, 0.93 * w); clap(t - 358, 0.80 * w) }
      pitch += w * (0.085 * rock(t - 337, 21, 21) + 0.095 * rock(t - 358, 34, 92))
      if w > 0.6, t >= 326, t < 392 { eyes = t < 366 ? .glare : .joy }
      if w > 0.6, t >= 366, t < 404 { mouth = .smile }
      cock -= w * near * 0.13 * pulse(t, 364, 374, 390, 408)

      // The lid sinks with its head, the petals tuck it in. Then a start.
      let doze = pulse(t, 430, 522, 556, 562)
      gape -= w * 0.36 * doze
      nod += w * 0.27 * doze
      cock += w * near * 0.20 * doze
      fold += w * 0.13 * doze
      veil += w * 0.35 * doze
      pitch += w * 0.030 * doze
      let start = pulse(t, 556, 561, 564, 584)
      gape += w * 0.16 * start
      lift += w * 0.05 * start
      fold -= w * 0.20 * start
      if w > 0.6, t >= 558, t < 582 { eyes = .peek; mouth = .open }
    }

    // Falls shut out of the ball, rocks, looks through the crack, opens.
    mutating func emerge(_ t: Float, _ land: Float) {
      let after = t - land
      let crack = smooth(after, 11, 17), wide = smooth(after, 25, 34)
      gape = 0.0 + 0.27 * crack + 0.73 * wide + 0.22 * pulse(after, 28, 34, 35, 44)
      gape += 0.05 * pulse(after, 0, 1, 2, 5)
      pitch += -0.30 * (1 - smooth(t, land - 12, land)) + 0.20 * rock(after, 25, 40)
      roll += near * (0.22 * (1 - smooth(t, land - 14, land)) - 0.09 * rock(after + 4, 19, 34))
      turn += near * 0.38 * pulse(after, 13, 17, 21, 27)
      lift += 0.06 * pulse(after, 27, 33, 35, 46)
      fold += 0.24 * (1 - wide) - 0.34 * pulse(after, 28, 34, 36, 47)
      if after >= 11 && after < 27 { eyes = .peek }
      if after >= 27 && after < 42 { eyes = .joy; mouth = .smile }
    }

    // Rocks back with the lid flung wide, claps itself across the field in
    // two jets, hangs in front of the target with the door open, and shuts it.
    mutating func clamp(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, 5)
      let ready = w * (1 - hit)
      let after = h - 3
      let stay = hit * (1 - smooth(after, 15, 31)), spring = arc(after, 15, 31)
      let hop = arc(t, 40, 60), leap = arc(t, 66, 90)
      let load = pulse(t, 6, 26, 34, 42), gather = pulse(t, 57, 62, 64, 71)
      let hang = smooth(t, 74, 92) * ready
      let tremble = sin(t * 0.43) * hang * (1 - smooth(t, 205, 240))
      own = max(own, w)
      center.z += (-0.20 * load + 0.30 * jet(t, 39, 60) + 0.34 * jet(t, 65, 90)) * ready + 1.40 * stay
      center.y += (0.13 * hop + 0.24 * leap) * ready + 0.30 * stay * (1 - smooth(after, 3, 9)) + 0.26 * spring
      center.x += near * 0.10 * spring
      pitch += (-0.30 * load + 0.16 * hop - 0.16 * leap - 0.13 * hang) * ready + 0.022 * tremble
      gape += (0.42 * load + 0.40 * gather + 0.55 * smooth(t, 72, 88)) * ready + 0.05 * tremble
      if b.contact == nil { clap(t - 41, 0.92 * w); clap(t - 66, 0.95 * w) }

      // Teeth or not, it holds on and worries at what it has got.
      gape *= 1 - 0.80 * pulse(after, -2, 2, 13, 19)
      let tug = pulse(after, 2, 5, 6, 9) - pulse(after, 6, 9, 10, 13) + 0.7 * pulse(after, 10, 13, 14, 17)
      pitch += 0.34 * stay - 0.42 * spring
      yaw += 0.26 * tug
      roll += 0.20 * tug - near * 0.16 * spring
      gape += 0.45 * pulse(after, 13, 18, 21, 30)
      pitch += 0.15 * rock(after - 31, 22, 28)
      duck += 0.4 * stay
      sway.y -= 0.22 * (hop + leap) * ready - 0.24 * spring
      if hang > 0.4 || (after >= -3 && after < 15) || load > 0.3 { eyes = .glare }
      if load > 0.3 || hang > 0.4 { mouth = .frown }
      if after >= 15 && after < 34 && !b.knockout { eyes = .joy; mouth = .smile }
      if b.missed { overshoot(b) }
    }

    // Door shut, head down, everything thrown at once.
    mutating func ram(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.impact
      let hit = b.missed ? 0 : smooth(b.contact ?? 0, 0, 4)
      let ready = w * (1 - hit)
      let after = h - 3
      let stay = hit * (1 - smooth(after, 1, 19)), spring = arc(after, 1, 19)
      let load = pulse(t, 4, 30, 40, 50), rush = smooth(t, 47, 80) * ready
      let skim = arc(t, 46, 64) + 0.6 * arc(t, 64, 80)
      let spin = b.move == .rapidSpin || b.move == .rollout || b.move == .flameWheel
      let wobble = sin(t * 0.36) * rush * (1 - smooth(t, 205, 240))
      own = max(own, w)
      center.z += -0.30 * load * ready + 0.52 * rush + 1.36 * stay
      center.y += 0.15 * skim * ready + 0.10 * stay + 0.34 * spring
      center.x += near * 0.13 * spring
      pitch += -0.40 * load * ready + 0.30 * rush + 0.02 * wobble + 0.52 * stay - 0.62 * spring
      roll += near * (0.10 * load * ready - 0.25 * spring) + 0.03 * wobble
      gape += 0.40 * pulse(t, 6, 24, 34, 41) * ready
      gape *= 1 - 0.97 * smooth(t, 36, 43) * w * (1 - smooth(after, 13, 24))
      gape += 0.18 * pulse(after, 18, 25, 26, 36)
      if spin {
        // Whole turns only, so it can stop the way it was facing.
        func turns(_ t: Float) -> Float { 2 * smooth(t, 44, 118) + (b.missed ? 0 : 2 * smooth(t, 118, 230)) }
        var spun = turns(t)
        if let c = b.contact, !b.missed {
          let met = turns(b.age - c)
          spun = met + (ceilf(met) + 1 - met) * jet(c, 0, 26)
        }
        yaw += near * 2 * .pi * spun
      }
      pitch += 0.17 * rock(after - 19, 24, 42)
      roll += near * 0.09 * rock(after - 17, 19, 38)
      swell -= 0.12 * pulse(after, 0, 2, 4, 14)
      if load > 0.2 { eyes = .glare; mouth = .frown }
      if after >= 13 && after < 38 && !b.knockout { eyes = after < 24 ? .wince : nil }
      if b.missed { overshoot(b) }
    }

    // It meant to land on somebody. It skids by, spins, and looks back.
    private mutating func overshoot(_ b: BattleBeat) {
      let slip = pulse(b.age, 60, 86, 96, 138)
      center.z += 0.62 * slip
      center.x -= near * 0.28 * slip
      roll -= near * 0.20 * pulse(b.age, 62, 76, 82, 100)
      yaw += near * 0.60 * pulse(b.age, 78, 98, 108, 138)
      gape += 0.25 * pulse(b.age, 86, 96, 116, 132)
      if b.age >= 86 && b.age < 128 { eyes = .peek; mouth = .open }
    }

    // The stage has its own way through water. Ride it with the door shut,
    // and throw it open on the far side.
    mutating func ride(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 4, 22, 30, 42) * w
      let shut = smooth(t, 30, 42) * w * (1 - smooth(h, 14, 26))
      let run = shut * (1 - smooth(h, 0, 6))
      gape += 0.40 * load
      gape *= 1 - 0.96 * shut
      pitch += -0.20 * load + 0.14 * run
      roll += 0.10 * sin(t * 0.13) * run
      gape += 0.30 * pulse(h, 22, 29, 30, 37)
      swell -= 0.10 * pulse(h, 0, 2, 4, 13)
      if load > 0.2 { eyes = .glare }
      if h >= 16 && h < 34 { eyes = .joy; mouth = .smile }
    }

    // One long sip with the lid sinking over it, then the lid is thrown back
    // out of the way and the whole breath goes. The bowl takes the recoil.
    mutating func spray(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let early = b.move == .waterGun || b.move == .hydroPump || b.move == .iceBeam || b.move == .ember
        || b.move == .hydroCannon
      let hold = w * (1 - smooth(h, 0, 6))
      let sip = pulse(t, 4, 38, 46, 56) * hold
      let pour = smooth(t, 47, early ? 57 : 82) * hold
      let burst = pulse(h, 0, 3, 10, 21), spent = pulse(h, 15, 23, 26, 37)
      let out = max(pour, burst)
      let shake = sin((t + max(0, h)) * 0.91) * out
      let sweep = b.move == .blizzard || b.move == .surf || b.move == .muddyWater
        ? sin((t - 60) * 0.052) * pour : 0
      own = max(own, w)
      gape += -0.42 * sip + 0.40 * out - 0.34 * spent + 0.035 * shake
      pitch += -0.09 * sip - 0.085 * pour - 0.17 * burst + 0.012 * shake + 0.11 * rock(h - 20, 23, 30)
      center.z -= 0.03 * pour + 0.09 * burst
      swell += 0.17 * sip - 0.05 * pour - 0.11 * burst - 0.05 * spent
      lift += -0.03 * sip + 0.055 * out - 0.02 * spent
      nod += -0.20 * sip + 0.13 * pour + 0.22 * burst + 0.20 * spent
      turn += 0.30 * sweep
      yaw += 0.10 * sweep
      fold += 0.20 * sip - 0.36 * out + 0.10 * spent
      sway.y -= 0.16 * out - 0.03 * shake
      if sip > 0.25 { eyes = nil; mouth = nil }
      if out > 0.25 { eyes = .glare; mouth = .open }
      if spent > 0.3 { eyes = .wince; mouth = nil }
    }

    // Sound is its own instrument. The lid chatters, and each stroke is
    // seen: down fast, up slow, with the petals jumping to it.
    mutating func rattle(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let raise = pulse(t, 8, 30, 40, 54) * w
      let play = pulse(t, 44, 58, 176, 198) * w * (1 - smooth(h, 8, 20))
      let beat: Float = b.move == .supersonic || b.move == .screech ? 9 : 15
      let c = (t / beat - floorf(t / beat))
      let stroke = c < 0.3 ? smooth(c, 0, 0.3) : 1 - smooth(c, 0.36, 1)
      own = max(own, w)
      gape += 0.28 * raise - play * (0.10 + 0.70 * stroke)
      pitch += -0.13 * raise + play * (0.05 * stroke - 0.05)
      roll += 0.045 * play * sin(.pi * t / beat)
      center.z += 0.13 * play
      crest += 0.12 * play
      phase = t * 0.30
      swell -= 0.05 * play * stroke
      cock += near * 0.18 * play * sin(.pi * (t / beat) * 0.5)
      if raise > 0.3 { mouth = .open }
      if play > 0.3 { eyes = b.move == .screech ? .glare : .joy }
    }

    // Asking the sky for something. The pearl rises out of its cushion and
    // turns its face up, the petals open under it and a wave goes round.
    mutating func call(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 5, 34, 42, 62) * w
      let out = pulse(t, 44, 78, 172, 206) * w * (1 - smooth(h, 8, 24))
      let send = pulse(h, 0, 5, 7, 20)
      let charm = b.move == .attract || b.move == .confuseRay || b.move == .hypnosis
      own = max(own, w)
      gape += -0.36 * load + 0.34 * out + 0.12 * send
      duck += 0.35 * load
      lift += 0.115 * out + 0.03 * send
      nod += 0.22 * load - (charm ? 0.06 : 0.40) * out + 0.30 * send
      fold += 0.20 * load - 0.42 * out
      crest += 0.20 * out
      phase = t * 0.125
      pitch += 0.05 * load - 0.10 * out + 0.10 * send
      turn += 0.30 * out * sin((t - 60) * 0.062)
      cock += near * (charm ? 0.26 : 0.08) * out * cos((t - 60) * 0.062)
      if out > 0.3 { eyes = charm ? (t > 108 && t < 122 ? .joy : .peek) : nil; mouth = charm ? .smile : .open }
      if send > 0.3 { eyes = .glare; mouth = .open }
    }

    // The door. It bounces once in its frame and that is all you get, until
    // a crack opens and an eye looks out to see whether you have gone.
    mutating func shelter(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let end: Float = b.move == .protect ? 146 : 158
      let gasp = pulse(t, 2, 12, 15, 21) * w
      let shut = smooth(t, 14, 21) * (1 - smooth(t, end, end + 28)) * w
      let peep = pulse(t, end - 40, end - 32, end - 10, end - 5) * w
      let ring = t - 84
      own = max(own, w)
      gape += 0.22 * gasp + 0.12 * pulse(t, end + 16, end + 30, end + 32, end + 48) * w
      gape = gape * (1 - shut) + 0.055 * pulse(t, 21, 23, 24, 28) * w + 0.24 * peep
      center.y += 0.05 * arc(t, 12, 25) * w
      pitch += w * (0.10 * rock(t - 25, 22, 46) - 0.055 * rock(ring, 15, 34))
      roll += w * near * 0.05 * rock(ring + 2, 11, 30)
      turn += near * w * (0.5 * pulse(t, end - 34, end - 28, end - 24, end - 18)
        - 0.4 * pulse(t, end - 23, end - 18, end - 13, end - 7))
      lift += 0.05 * peep
      if gasp > 0.3 || peep > 0.15 { eyes = .peek }
      if gasp > 0.3 { mouth = .open }
    }

    // Lid half down, petals round it like a quilt, and slow even breaths.
    mutating func slumber(_ b: BattleBeat, _ w: Float) {
      let t = b.age
      let yawn = pulse(t, 8, 34, 48, 64) * w, sleep = pulse(t, 56, 92, 166, 196) * w
      let snore = sin((t - 92) * 0.105) * sleep
      own = max(own, w)
      gape += 0.30 * yawn - 0.40 * sleep + 0.055 * snore
      lift += 0.045 * yawn
      nod += -0.32 * yawn + 0.24 * sleep
      cock += near * 0.24 * sleep
      swell += 0.08 * yawn + 0.05 * snore
      fold += -0.24 * yawn + 0.17 * sleep - 0.04 * snore
      veil += 0.45 * sleep
      pitch += -0.05 * yawn + 0.04 * sleep
      if yawn > 0.25 { mouth = .open }
      if (b.move == .recover || b.move == .refresh) && t > 170 && t < 200 { eyes = .joy; mouth = .smile }
    }

    // Straight up, shut, and straight down with everything it weighs.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      let fall = smooth(h, 0, 4) * smooth(h, 0, 4)
      let crouch = pulse(t, 3, 20, 24, 34) * w
      let up = smooth(t, 25, 62) * w * (1 - fall)
      own = max(own, w)
      center.y += 0.60 * up + 0.012 * sin(t * 0.37) * up + 0.15 * arc(h, 4, 14) + 0.04 * arc(h, 14, 20)
      gape += 0.40 * crouch
      gape *= 1 - 0.98 * smooth(t, 27, 34) * w * (1 - smooth(h, 17, 29))
      pitch += -0.12 * crouch - 0.16 * up + 0.13 * rock(h - 4, 18, 32)
      roll += near * (0.12 * up + 0.10 * rock(h - 7, 15, 28))
      swell -= 0.14 * pulse(h, 3, 5, 7, 18)
      if crouch > 0.2 || up > 0 { eyes = .glare }
    }

    mutating func defend(_ b: BattleBeat, _ w: Float) {
      let t = b.age, h = b.impact
      if b.missed {
        // Slams shut, and the jet of it carries the shell aside.
        let slip = pulse(t, 46, 78, 96, 138)
        gape *= 1 - 0.92 * pulse(t, 40, 47, 74, 92)
        roll -= near * 0.34 * slip
        pitch += 0.10 * rock(t - 80, 24, 50)
        if t >= 86 && t < 126 { eyes = .joy; mouth = .smile }
        return
      }
      let brace = smooth(b.performanceAge, 54, 128) * w * (1 - smooth(h, 0, 3))
      let squash = b.pressure * w
      let tremble = sin((t + max(0, h)) * 0.71) * max(squash, 0.20 * brace)
      gape -= 0.26 * brace + 0.24 * squash
      fold += 0.24 * brace + 0.16 * squash
      veil += 0.5 * brace + 0.3 * squash
      duck += 0.28 * brace
      nod += 0.10 * brace
      center.z -= 0.05 * squash
      pitch += -0.05 * brace - 0.11 * squash + 0.016 * tremble
      roll += 0.022 * tremble
      gape += 0.03 * tremble
      if brace > 0.4 { eyes = .peek; mouth = .frown }
      if squash > 0.3 { eyes = .wince; mouth = .frown }
      guard h >= 0 else { return }

      let late: Float
      switch b.move {
      case .bite, .earthquake: late = 4
      case .magnitude, .iceBeam: late = 3
      case .headbutt, .strength, .blizzard: late = 5
      case .facade, .poisonSting, .doubleKick: late = 7
      default: late = 0
      }
      // Over on its back curve with the lid thrown up and the pearl knocked
      // out of its seat, then the lid claps down and it rocks to a stop.
      let a = h - late
      let over = pulse(a, 0, 5, 7, 17)
      pitch += -0.52 * over + 0.24 * rock(a - 15, 21, 27)
      yaw -= near * 0.26 * over
      roll += near * (0.24 * over - 0.13 * rock(a - 14, 17, 26))
      gape += 0.46 * pulse(a, 0, 4, 6, 13)
      gape *= 1 - 0.86 * pulse(a, 9, 14, 17, 28)
      lift += 0.09 * pulse(a, 0, 4, 6, 12)
      swell += -0.20 * pulse(a, 0, 1, 2, 7) + 0.10 * pulse(a, 4, 7, 8, 13)
      nod -= 0.24 * over
      cock += near * 0.32 * over
      fold -= 0.46 * pulse(a, 0, 3, 7, 16)
      sway.y -= 0.24 * over - 0.18 * pulse(a, 13, 17, 19, 28)
      if a >= -0.5 && a < 24 { eyes = .wince; mouth = a < 14 ? .open : .frown }
      if b.knockout { faint(a) }
    }

    // Tipped too far this time. It keels over on to the edge of the bowl, the
    // muscle lets go of the lid and the pearl lolls out over the lip.
    mutating func faint(_ h: Float) {
      let limp = smooth(h, 10, 20)
      let keel = smooth(h, 12, 29), sag = pulse(h, 27, 33, 34, 42)
      own = max(own, limp * (1 - smooth(h, 50, 60)))
      center.y += 0.16 * arc(h, 8, 25) * limp + 0.03 * arc(h, 29, 36)
      center.z += (-0.34 * keel - center.z) * limp
      center.x += (near * 0.06 * keel - center.x) * limp
      pitch += (0.20 * keel - 0.07 * sag - pitch) * limp
      yaw += (near * 0.24 - yaw) * limp
      roll += (-near * (0.60 * keel - 0.11 * sag) - roll) * limp
      let flop = smooth(h, 22, 33)
      gape += (1.30 - 0.52 * flop + 0.12 * arc(h, 33, 41) - gape) * limp
      duck *= 1 - limp
      lift += (0.045 * smooth(h, 24, 36) - lift) * limp
      nod += (0.30 * smooth(h, 24, 38) - nod) * limp
      cock += (near * (0.52 * smooth(h, 22, 35) - 0.10 * arc(h, 35, 44)) - cock) * limp
      turn += (near * 0.18 * keel - turn) * limp
      fold += (-0.30 * smooth(h, 20, 34) - 0.06 * sag - fold) * limp
      sway += (V2(near * 0.24 * smooth(h, 20, 34), 0.10 * keel) - sway) * limp
      veil *= 1 - limp
      swell += (-0.05 * sag - swell) * limp
      eyes = h < 36 ? .wince : nil
      mouth = h < 26 ? .open : .frown
    }

    // A flamenco of its own: clap, clap, up and round on the third, and a
    // small bow to finish.
    mutating func triumph(_ t: Float, _ staged: Bool) {
      let fly = arc(t, 14, 38)
      gape += 0.26 * pulse(t, 0, 3, 5, 10)
      clap(t - 7, 0.95)
      clap(t - 13, 0.95)
      gape += 0.42 * pulse(t, 17, 23, 30, 37)
      clap(t - 39, 0.80)
      center.y += (staged ? 0.04 : 0.32) * fly
      yaw += near * 2 * .pi * smooth(t, 13, 39)
      pitch += -0.14 * fly + 0.11 * rock(t - 39, 19, 26)
      roll += 0.10 * rock(t - 37, 15, 30)
      fold -= 0.42 * pulse(t, 14, 22, 30, 40)
      lift += 0.09 * pulse(t, 15, 23, 32, 41)
      crest += 0.20 * pulse(t, 40, 47, 64, 76)
      phase = t * 0.34
      cock += 0.24 * near * (pulse(t, 43, 48, 51, 56) - pulse(t, 53, 58, 61, 67))
      nod += 0.18 * pulse(t, 64, 69, 71, 79)
      clap(t - 52, 0.55)
      clap(t - 62, 0.55)
      if t >= 3 && t < 77 { eyes = .joy; mouth = t > 13 && t < 42 ? .open : .smile }
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 373, joints.count == 27, joints[1].name == "Lid", joints[3].name == "Pearl",
      joints[4].name == "LFront", joints[16].name == "LWince", joints[26].name == "Frown"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = event.ally.species == species
    let side: Float = hero ? 1 : -1
    let beat = event.inBattle ? event.shot : nil
    let finish = event.inBattle ? event.finish : nil
    let cheer: Float = hero ? finish?.cheer ?? 0 : 0
    var clam = Clam(-side)
    var stage = Pose(position: .zero, yaw: 0)
    var busy = pulse(cheer, 0, 4, 70, 81)
    var act: ((inout Clam) -> Void)?
    if let b = beat {
      b.apply(&stage, actor: side)
      let attack = b.side == side
      let end: Float = b.status ? b.statusDuration
        : b.move == .rockTomb || b.move == .rockThrow ? 382 : b.move == .absorb ? 426 : 264
      let w = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 38, end - 1)
      if attack || !b.targetsSelf {
        busy = max(busy, smooth(b.age, 0, 16) * w * (1 - smooth(b.impact, 23, 37)))
        busy = max(busy, smooth(b.impact, 0, 3) * (1 - smooth(b.impact, 23, 37)))
      }
      if attack {
        act = { c in
          switch b.move {
          case .earthquake, .magnitude: c.quake(b, w)
          case .protect, .defenseCurl, .harden, .substitute, .bide: c.shelter(b, w)
          case .rest, .recover, .yawn, .amnesia, .refresh: c.slumber(b, w)
          case .supersonic, .screech, .growl, .taunt, .swordsDance, .dragonDance, .sonicBoom, .roar, .howl:
            c.rattle(b, w)
          case .dive, .waterfall, .dig, .fly: c.ride(b, w)
          case .waterGun, .hydroPump, .waterPulse, .waterSpout, .muddyWater, .hydroCannon, .surf,
               .iceBeam, .blizzard, .ember, .flamethrower, .dragonBreath, .hyperBeam, .solarBeam,
               .toxic, .sludgeBomb, .bulletSeed, .poisonSting, .mudSlap, .sandAttack, .stringShot,
               .shadowBall, .weatherBall, .swift:
            c.spray(b, w)
          case .tackle, .headbutt, .facade, .strength, .doubleEdge, .rapidSpin, .rollout, .flameWheel,
               .quickAttack, .pound, .flail, .focusPunch, .outrage, .pursuit, .falseSwipe, .spark, .bodySlam, .stomp:
            c.ram(b, w)
          default:
            if b.ranged { c.call(b, w) } else { c.clamp(b, w) }
          }
        }
      } else if !b.targetsSelf {
        act = { c in c.defend(b, w) }
        if b.knockout { busy = max(busy, smooth(b.impact, 0, 3)) }
      }
    }
    // Idle first, so that whatever happens has the last word on the face.
    let party = beat.map { $0.side == side && $0.knockout && cheer == 0
      ? ($0.impact - ($0.move == .absorb ? 80 : 38)) * 1.55 : -1 } ?? -1
    if party > 0 { busy = max(busy, pulse(party, 0, 4, 70, 81)) }
    var entering: Float = -1
    if beat == nil && event.inBattle && cheer == 0 {
      entering = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if entering >= 0 && entering < 78 { busy = 1 - smooth(entering, 62, 77) }
    }
    clam.idle(event.tick, 1 - busy)
    act?(&clam)
    if party > 0 { clam.triumph(party, false) }
    if entering >= 0 && entering < 78 { clam.emerge(entering, hero ? 27 : 25) }
    if cheer > 0 {
      // MoveFinish turns the partner to its trainer and springs it up.
      clam.triumph(cheer, true)
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (crouch - spring)
    } else if !hero, let finish, !finish.won {
      let proud = beat.map { smooth($0.impact, 86, 108) } ?? 1
      clam.lift += 0.03 * proud
      clam.nod -= 0.12 * proud
      if proud > 0.5 { clam.eyes = .joy; clam.mouth = .smile }
    }
    return solve(joints, clam, stage)
  }

  private static func about(_ p: V, _ q: Q, _ shift: V = .zero, _ scale: V = V(1, 1, 1)) -> M {
    var m = M(q)
    m.columns.0 *= scale.x
    m.columns.1 *= scale.y
    m.columns.2 *= scale.z
    let moved = m * SIMD4(p, 0)
    m.columns.3 = SIMD4(p + shift - V(moved.x, moved.y, moved.z), 1)
    return m
  }
  private static func soft(_ v: Float, _ limit: Float) -> Float { limit * tanh(v / limit) }

  private static func solve(_ joints: [RescueJoint], _ s: Clam, _ stage: Pose) -> [M] {
    // Fifty degrees from rest to shut. Coming home the beak rides up a little,
    // so that the two lips meet all the way round.
    let gape = min(1.62, max(0, s.gape))
    let close = 1 - gape
    let hinge = about(joints[1].pivot, Q(angle: close * (close > 0 ? 0.872 : 0.72), axis: x),
                      V(0, 0.0325, -0.010) * max(0, close))

    let turn = Q(angle: s.yaw, axis: y) * Q(angle: s.pitch + 0.55 * stage.tilt * (1 - s.own), axis: x)
      * Q(angle: s.roll, axis: z)
    let down = turn.inverse.act(-y)
    var reach = joints.surface.reach(0...0, from: .zero, toward: down)
    for sample in joints.surface[1] {
      let p = hinge * SIMD4(sample.point, 1)
      reach = max(reach, dot(V(p.x, p.y, p.z), down))
    }

    // Field pitches a finished pose about the turf. Undo that lever, and for
    // a move with its own path the borrowed footwork and yaw as well.
    let along = V2(0.8, -0.6) * -s.near
    let travel = V(dot(stage.position, V2(along.y, -along.x)), stage.lift, dot(stage.position, along))
    // A round shell cannot tip without rolling along the ground.
    let bow = Q(angle: s.yaw, axis: y).act(V(-soft(s.roll, 0.5), 0, soft(s.pitch, 0.5))) * 0.56
    var center = s.center + bow
    center.y = max(0, s.center.y) + reach
    let heading = Q(angle: -stage.yaw * s.own, axis: y)
    let level = Q(angle: -stage.tilt, axis: x)
    var root = M(level * heading * turn)
    root.columns.3 = SIMD4(level.act(heading.act(center - travel * s.own)), 1)

    var out = Array(repeating: root, count: joints.count)
    out[1] = root * hinge

    // Nobody has to remember to keep the pearl out of the door.
    let forced = 1 - smooth(gape, 0.10, 0.80)
    let duck = min(1, max(forced, s.duck))
    let size = 1 - 0.20 * forced - 0.05 * (duck - forced)
    out[2] = root * about(joints[2].pivot, Q(angle: 0, axis: y),
                          V(0, -0.052 * duck, 0.006 * forced), V(size, size, size))

    // The pearl turns about its own middle and is squeezed against its seat.
    let seat = joints[3].pivot
    let middle = seat + V(0, 91.5 / 768, 0)
    let puff = max(-0.24, min(0.20, s.swell))
    let free = 1 - 0.75 * forced
    let look = Q(angle: soft(s.turn, 0.9) * (1 - 0.35 * forced), axis: y) * Q(angle: soft(s.nod, 0.7) * free, axis: x)
      * Q(angle: -soft(s.cock, 0.6) * free, axis: z)
    let lift = min(0.15, max(-0.04, s.lift)) * free
    // It rolls in the cushion, so leaning over also carries it over.
    let lean = V(0.05 * soft(s.cock, 0.6), 0, 0.05 * soft(s.nod, 0.7)) * free
    let squeeze = about(seat, Q(angle: 0, axis: y), V(0, lift, 0) + lean,
                        V(1 + 0.45 * puff, 1 + (puff < 0 ? 1 : 0.6) * puff, 1 + 0.45 * puff))
    out[3] = out[2] * squeeze * about(middle, look)

    for k in 0..<6 {
      let i = 4 + 2 * k, p = joints[i].pivot
      let away = simd_normalize(V(p.x, 0, p.z - seat.z))
      // Front, side, back on each side, taken in order round the ring.
      let place = atan2f(away.x, away.z)
      let wave = s.crest * sin(s.phase - place)
      let front: Float = k < 2 ? 1 : 0
      let fold = max(-0.62, min(0.34, s.fold)) * (1 - 0.4 * forced) + 0.13 * forced
      var bend = away * (-(fold + wave) + 0.6 * max(0, s.lift)) + V(s.sway.x, 0, s.sway.y) * free
      // Drawn across, the front pair slides past the pearl and not into it.
      bend += V(p.x > 0 ? -0.36 : 0.36, 0, 0.10) * (s.veil * front * free)
      let amount = simd_length(bend)
      let hang = amount > 1e-5 ? simd_cross(y, bend / amount) : x
      let whole = min(0.8, amount)
      out[i] = out[2] * about(p, Q(angle: whole * 0.62, axis: hang), .zero,
                              V(1, 1 + 0.22 * max(-0.4, min(0.4, wave)), 1))
      out[i + 1] = out[i] * about(joints[i + 1].pivot, Q(angle: whole * 0.55, axis: hang))
    }

    // Spare faces wait 24 units inside the pearl. Lift one just clear of it.
    func show(_ i: Int) {
      let p = joints[i].pivot
      out[i] = out[3] * about(p, Q(angle: 0, axis: y), simd_normalize(p - middle) * ((i > 23 ? 26.6 : 25.8) / 768))
    }
    for i in 16..<27 { out[i] = out[3] }
    if let e = s.eyes { show(16 + 2 * e.rawValue); show(17 + 2 * e.rawValue) }
    if let m = s.mouth { show(24 + m.rawValue) }
    return out
  }
}
