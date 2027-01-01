import simd

// Regular #300, Emerald actor 315, on the 42 joint bind from skin300.
// Written in attack-lane coordinates (+X toward the camera, +Z toward the
// opponent) and mirrored for the other side of the field. Skitty is a kitten
// with a toy tied to it. It chases its own tail until it is dizzy, bats at
// things that are not there, bonks with its forehead, stands up to slap and
// swings the bag at anything that holds still.
enum SkittyRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)
  // The bag hangs so far back that the export stands ahead of its mark.
  private static let middle = V(0, 0, 0.36)
  private static let home = V(0, 0, -0.18)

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

  private struct Stance {
    // Body travel from the mark and the prints it leaves: near front, far
    // front, near rear, far rear. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var spun = Array(repeating: Float.zero, count: 4)
    // Turn on the spot and head over heels, both about the belly.
    var whirl: Float = 0
    var flip: Float = 0
    // Tipped over on to a flank, all in one piece.
    var topple: Float = 0
    var shift = V.zero
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V.zero
    var ribs = V.zero
    var throat = V.zero
    var face = V(0.02, 0.05, 0)
    // Lift and swing of the string, and the bag's air.
    var tail = V.zero
    // A deliberate crack of the string, felt along its whole length at once.
    var lash: Float = 0
    var air: Float = 0
    var ears = SIMD2<Float>.zero
    var fold: Float = 0
    var squash: Float = 0
    var ring: Float = 0
    // Legs carried by the body instead of standing on the grass.
    var limp: Float = 0
    var sit: Float = 0

    // `calm` counts the ticks from now to where a move leaves pure idling.
    init(_ tick: Int, _ quiet: Float, calm: Int = 0) {
      let t = Float(tick % 907)
      let cycle = Float(tick % 97) / 97
      let breath = smooth(cycle, 0, 0.42) * (1 - smooth(cycle, 0.5, 0.95))
      let ease = 0.3 + 0.7 * quiet
      shift.y += 0.006 * breath * ease
      ribs.x -= 0.022 * breath * ease
      face.x += 0.014 * breath * ease
      air += 0.10 * breath * ease

      // The bag never hangs quite still. It leans, stops and leans back.
      let lean = pulse(t, 6, 50, 84, 132) - pulse(t, 470, 520, 548, 600)
        + pulse(t, 742, 790, 812, 868) - pulse(t, 846, 880, 884, 907)
      tail += V(0.04 * breath, 0.20 * lean, 0) * ease

      // An ear hears it first. Something pink is following me.
      let hear = (pulse(t, 70, 75, 78, 86) + pulse(t, 90, 94, 97, 105)) * quiet
      ears += SIMD2(0.45 * hear, 0.10 * hear)
      let spy = pulse(t, 98, 116, 146, 160) * quiet
      let twitch = (pulse(t, 122, 126, 128, 135) - pulse(t, 134, 138, 140, 147)) * quiet
      tail.y += 0.42 * twitch - 0.30 * spy
      ribs.y += 0.22 * spy
      throat.y += 0.52 * spy
      face += V(0.02, 1.02, 0.12) * spy
      ears += SIMD2(0.25, 0.25) * spy
      crouch(0.8 * pulse(t, 144, 156, 160, 172) * quiet)

      // Twice round after it, one diagonal pair of paws at a time.
      chase(smooth(t, 160, 346), from: smooth(Float(max(0, tick + calm) % 907), 160, 346), turns: 2, quiet)
      let dash = pulse(t, 160, 184, 318, 348) * quiet
      ribs.y += 0.30 * dash
      throat.y += 0.60 * dash
      face += V(0.06, 0.92, 0.14) * dash
      tail += V(0, -0.72, 0) * dash
      fold += 0.35 * dash

      // Now the field goes round instead.
      let dizzy = pulse(t, 344, 356, 398, 446) * quiet
      let reel = (t - 344) * 0.125
      sway(dizzy, reel)
      let clear = pulse(t, 446, 451, 458, 468) * quiet
      face.z += 0.26 * sin((t - 446) * 1.05) * clear
      ribs.z += 0.05 * sin((t - 446) * 1.05 - 0.7) * clear
      ring += clear

      // A moth. The whole head follows it, then a paw does, then the kitten.
      let moth = pulse(t, 560, 584, 704, 722) * quiet
      let fx = sin((t - 560) * 0.071), fy = sin((t - 560) * 0.113 + 0.6)
      throat += V(-0.10, 0.10 * fx, 0) * moth
      face += V(-0.24 + 0.12 * fy, 0.36 * fx, 0.14 * fx) * moth
      ears += SIMD2(0.22 + 0.10 * fx, 0.22 - 0.10 * fx) * moth
      let ready = pulse(t, 612, 626, 664, 676) * quiet
      let bat = pulse(t, 628, 633, 634, 641) + pulse(t, 646, 651, 652, 660)
      paw[0] += (V(0.03, 0.15, 0.13) + V(-0.05, 0.13, 0.13) * bat) * ready
      shift += V(-0.030, -0.006, -0.030) * ready
      ribs += V(-0.16, 0, -0.05) * ready
      crouch(pulse(t, 676, 686, 689, 695) * quiet)
      let leap = phase(t, 690, 716) 
      spring(leap, height: 0.26 * quiet, quiet)
      ribs.x -= 0.30 * arc(leap) * quiet
      hips.x -= 0.20 * arc(leap) * quiet
      crouch(0.9 * pulse(t, 713, 719, 720, 730) * quiet)
      // The heavy bag carries past the rising rump once, then settles.
      tail.x += 0.045 * pulse(t, 725, 732, 733, 742) * quiet
      // Missed. Is it under here?
      let search = pulse(t, 728, 740, 768, 784) * quiet
      throat.x += 0.22 * search
      face += V(0.30, 0.34 * sin((t - 728) * 0.13), 0) * search
    }

    mutating func crouch(_ w: Float) {
      shift += V(0, -0.075, -0.03) * w
      hips.x -= 0.05 * w
      ribs.x += 0.10 * w
      face.x -= 0.10 * w
      fold += 0.25 * w
      squash += 0.7 * w
    }

    // Straight up off all four, legs dangling.
    mutating func spring(_ u: Float, height: Float, _ w: Float = 1) {
      guard u > 0, u < 1 else { return }
      let fly = arc(u)
      track.y += height * fly
      for i in 0..<4 {
        paw[i].y += (height + (i < 2 ? 0.03 : 0.01) * w) * fly
        paw[i].z += (i < 2 ? 0.05 : -0.05) * fly * w
      }
      squash -= 0.6 * pulse(u, 0, 0.12, 0.3, 0.6) * w
      ears += SIMD2(0.2, 0.2) * pulse(u, 0.4, 0.7, 0.8, 1) * w
    }

    // Pivot in place on real footfalls. Each paw keeps its print until its
    // own turn comes round.
    mutating func chase(_ u: Float, from: Float, turns: Int, _ w: Float) {
      guard u > 0, u < 1, w > 0 else { return }
      let n = Float(turns * 12)
      let s = u * n
      let unit = 2 * Float.pi * Float(turns) / n
      // A move can start or end in the middle of this. Swing round by the
      // short way, on a skip, rather than cut.
      let angle = (from * n * unit).remainder(dividingBy: 2 * .pi) + (u - from) * n * unit
      whirl += angle * w
      let skip = 0.07 * arc(w) * min(1, abs(angle))
      track.y += skip
      func stair(_ x: Float) -> Float {
        let base = x.rounded(.down)
        return base + smooth(x - base, 0, 0.5)
      }
      for i in 0..<4 {
        let late: Float = i == 0 || i == 3 ? 0 : 1
        let x = (s - late) / 2
        let at = min(n, max(0, 2 * stair(x))) * unit - s * unit
        let f = x - x.rounded(.down)
        let rest = V((i.isMultiple(of: 2) ? 1 : -1) * 0.115, 0, i < 2 ? 0.145 : -0.145)
        paw[i] += (Q(angle: at, axis: up).act(rest) - rest) * w
        paw[i].y += skip
        if x > 0 { paw[i].y += 0.055 * arc(min(1, 2 * f)) * w }
        spun[i] += at * w
      }
      shift.y += 0.012 * abs(sin(.pi * s)) * w
    }

    // Seeing stars: the head draws a circle the hips are late for.
    mutating func sway(_ w: Float, _ a: Float) {
      shift += V(0.034 * sin(a - 0.8), -0.020, 0.016 * cos(a - 0.8)) * w
      hips.z -= 0.07 * sin(a - 0.8) * w
      ribs.z -= 0.10 * sin(a - 0.4) * w
      throat += V(0.10 * cos(a), 0, -0.13 * sin(a)) * w
      face += V(0.15 * cos(a) + 0.05, 0.10 * sin(a), -0.24 * sin(a)) * w
      tail.y += 0.34 * sin(a - 1.4) * w
      fold += 0.45 * w
      for i in 0..<4 {
        paw[i].x += (i.isMultiple(of: 2) ? 0.030 : -0.030) * w
        paw[i].z += (i < 2 ? 0.022 : -0.018) * w
      }
    }

    // Plop. Rump on the grass, hind feet out in front like a toy.
    mutating func perch(_ w: Float) {
      sit = max(sit, w)
      shift += V(0, -0.150, 0.030) * w
      hips.x -= 0.62 * w
      ribs.x -= 0.46 * w
      throat.x -= 0.05 * w
      tail += V(0.10, 0.28, 0) * w
    }

    // Upright on the hind legs with the belly to the foe and paws up.
    mutating func rear(_ w: Float) {
      shift += V(0, -0.030, -0.035) * w
      hips.x -= 1.02 * w
      ribs.x -= 1.16 * w
      throat.x -= 0.42 * w
      face.x -= 0.02 * w
      tail += V(0.12, 0, 0) * w
    }

    // Short legs, so it does not run. It bounces, fore pair then hind pair,
    // rocking about its middle with the ears a beat behind.
    mutating func hop(to end: V, _ u: Float, height: Float, stride: Float = 1) {
      guard u > 0 else { return }
      let fly = arc(u)
      let way: Float = stride < 0 ? -1 : 1
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<4 {
        let fore = (i < 2) == (way > 0)
        let lead: Float = i.isMultiple(of: 2) ? 0.02 : 0
        let a = phase(u, (fore ? 0 : 0.13) + lead, (fore ? 0.84 : 0.97) + lead)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + 0.045) * arc(a)
        paw[i].z += (i < 2 ? 0.05 : -0.07) * stride * arc(a) * (1 - 0.5 * a)
      }
      let rise = pulse(u, 0, 0.2, 0.34, 0.58), dive = pulse(u, 0.46, 0.76, 0.84, 1)
      hips.x += (-0.24 * rise + 0.20 * dive) * stride
      ribs.x += (-0.26 * rise + 0.17 * dive) * stride
      throat.x += (0.09 * rise - 0.09 * dive) * stride
      face.x += (0.12 * rise - 0.10 * dive) * stride
      squash += 0.55 * pulse(u, 0.86, 1, 1, 1.01) - 0.45 * rise
      fold += 0.30 * rise * way
    }

    // Several hops along one line. Prints land on the marks in between.
    mutating func bounce(to end: V, _ u: Float, hops: Int, height: Float, stride: Float = 1) {
      guard u > 0 else { return }
      let from = track
      let n = Float(hops)
      let k = min(n - 1, (u * n).rounded(.down))
      let a = from + (end - from) * (k / n)
      if k > 0 {
        track = a
        for i in 0..<4 { paw[i] += a - from }
      }
      hop(to: from + (end - from) * ((k + 1) / n), u * n - k, height: height, stride: stride)
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let bite = b.move == .bite || b.move == .astonish || b.move == .peck
      var slaps = false, swings = false
      switch b.move {
      case .scratch, .cut, .pound, .rockSmash, .strength, .falseSwipe, .karateChop, .armThrust, .fakeOut,
        .doubleKick, .lowKick, .focusPunch, .dragonClaw, .leafBlade, .brickBreak, .knockOff, .skyUppercut:
        slaps = true
      case .quickAttack, .pursuit, .furyCutter, .aerialAce, .wingAttack, .rapidSpin, .flail, .steelWing, .counter:
        swings = true
      default: break
      }
      var delay: Float = 4
      switch b.move {
      case .headbutt, .vitalThrow: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 2, delay + 11))
      let back = phase(h, delay + (slaps ? 13 : swings ? 12 : 4), swings ? 34 : 32)
      let land = pulse(h, 28, 32, 33, 38)

      if bite {
        // Tiptoe, tiptoe, then a nip with the whole face behind it.
        let creep = phase(t, 42, 92)
        let ready = smooth(t, 60, 100) * before
        let tug = pulse(h, 5, 9, 10, 17)
        crouch(0.9 * pulse(t, 5, 28, 40, 56) * before)
        bounce(to: V(-0.04, 0, 0.72), creep, hops: 3, height: 0.05, stride: 0.5)
        hop(to: V(0, 0, 1.10), drive, height: 0.10, stride: 0.8)
        crouch(0.8 * ready)
        throat += V(-0.12, 0, 0) * ready + V(0.20, 0, 0) * strike
        face += V(-0.16, 0.10, 0.10) * ready + V(0.12, -0.05, -0.12) * strike + V(-0.12, 0.30, 0.30) * tug
        shift.z += 0.05 * strike
        tail += V(0.10, 0.40 * sin(t * 0.24), 0) * ready + V(0.1, -0.4, 0) * tug
        ears += SIMD2(0.3, 0.3) * ready
      } else if swings {
        // In past the guard, then a hop and it has turned its back on them,
        // peeping over a shoulder with the bag held high. Down it comes.
        let quick = b.move == .quickAttack
        let run = quick ? phase(t, 66, 108) : phase(t, 38, 92)
        crouch(pulse(t, quick ? 38 : 8, quick ? 54 : 28, quick ? 62 : 34, quick ? 74 : 48) * before)
        bounce(to: V(0.05, 0, 0.55), run, hops: quick ? 2 : 3, height: 0.13, stride: 1.1)
        let about = quick ? phase(t, 110, 128) : phase(t, 96, 116)
        let home = phase(h, delay + 11, delay + 29)
        let kept = h < 0 ? wait : 1
        whirl -= .pi * (smooth(about, 0, 1) * kept + smooth(home, 0, 1))
        let skip = max(arc(about) * kept, arc(home))
        track.y += 0.15 * skip
        for i in 0..<4 { paw[i].y += 0.18 * skip }
        let cocked = smooth(about, 0.4, 1) * before
        crouch(0.5 * cocked)
        ribs.y -= 0.28 * cocked
        throat.y -= 0.34 * cocked
        face += V(-0.06, -0.72, -0.14) * cocked
        lash += 0.30 * cocked
        air += 0.4 * cocked
        ears += SIMD2(0.3, 0.1) * cocked
        let flung = pulse(h, 0, delay, delay + 4, delay + 13)
        let echo = pulse(h, delay + 4, delay + 8, delay + 9, delay + 16)
        lash -= 0.98 * flung - 0.12 * echo
        hips.x += 0.20 * flung
        shift += V(0, 0.02, -0.05) * flung
        paw[2].y += 0.05 * flung
        paw[3].y += 0.05 * flung
        ribs.y -= 0.16 * flung
        throat.y -= 0.20 * flung
        face += V(-0.04, -0.72, -0.18) * flung
        air -= 0.8 * pulse(h, delay - 1, delay + 1, delay + 2, delay + 9)
        ring += strike
        fold += 0.3 * flung
      } else if slaps {
        // Hop up, stand on two legs and paddle at them with both paws,
        // chin tucked away from anything that might come back.
        let run = phase(t, 98, 160)
        crouch(0.9 * pulse(t, 14, 60, 90, 108) * before)
        let still = pulse(t, 36, 50, 82, 98) * before
        tail.y += 0.34 * sin((t - 36) * 0.21) * still
        bounce(to: V(0, 0, 1.22), run, hops: 2, height: 0.20)
        hop(to: V(0, 0, 1.44), drive, height: 0.03, stride: 0.2)
        let tall = smooth(t, 150, 184) * before
        let stand = max(tall, pulse(h, 0, 1, delay + 9, delay + 17))
        rear(stand)
        let one = pulse(h, 0, delay, delay + 1, delay + 5)
        let two = pulse(h, delay + 2, delay + 5, delay + 6, delay + 10)
        let three = pulse(h, delay + 7, delay + 10, delay + 11, delay + 16)
        let blows = one + three
        paw[0] += V(-0.02, 0.62, 0.06) * stand + V(-0.05, 0.10, -0.12) * tall + V(-0.05, -0.07, 0.32) * blows
        paw[1] += V(0.02, 0.58, 0.06) * stand + V(0.03, 0.02, -0.06) * tall + V(0.05, -0.05, 0.32) * two
        ribs.y += (0.20 * tall - 0.26 * blows + 0.26 * two) * stand
        ribs.x += 0.12 * (blows + two)
        throat.x += 0.10 * stand
        face += V(-0.12, -0.10, 0.12) * tall + V(0.04, 0.24, 0.20) * blows + V(0.04, -0.24, -0.20) * two
        fold += 0.7 * min(1, blows + two)
        tail += V(0.20, 0.30 * sin(t * 0.16), 0) * tall + V(0.1, 0.30, 0) * blows - V(-0.1, 0.30, 0) * two
        ring += 0.6 * (blows + two)
      } else {
        // The pounce. Rump up, bag wagging faster and faster. Everything
        // stops. Two bounces and the forehead does the rest.
        let heavy = b.move == .doubleEdge || b.move == .bodySlam || b.move == .facade || b.move == .outrage
        let run = phase(t, 104, 170)
        let stalk = pulse(t, 14, 48, 94, 107) * before
        let wag = pulse(t, 38, 58, 84, 93) * before * sin(0.26 * (t - 38) + 0.0026 * (t - 38) * (t - 38))
        crouch(0.9 * stalk)
        shift += V(0.026 * wag, 0.015, 0) * stalk
        hips += V(0.20, 0.16 * wag, 0.09 * wag) * stalk
        ribs.x += 0.10 * stalk
        face.x -= 0.10 * stalk
        for i in 2..<4 { paw[i].y += 0.03 * max(0, i == 2 ? wag : -wag) }
        for i in 0..<2 { paw[i].z += 0.05 * stalk }
        tail += V(0.16, -0.62 * wag, 0) * stalk
        ears += SIMD2(0.25, 0.25) * stalk
        let hold = smooth(t, 112, 172) * before
        bounce(to: V(0, 0, 0.92), run, hops: 2, height: heavy ? 0.30 : 0.24, stride: 1.1)
        hop(to: V(0, 0, heavy ? 1.12 : 1.08), drive, height: 0.16, stride: 0.7)
        crouch(0.8 * hold)
        throat.x += -0.14 * hold + 0.24 * strike
        face.x += -0.06 * hold + 0.30 * strike
        ribs.x += 0.12 * strike
        shift += V(0, 0.01, 0.05) * strike
        fold += 0.35 * hold + 0.35 * strike
        tail += V(0.10, 0, 0) * hold + V(-0.40, 0, 0) * strike
        squash += 1.1 * pulse(h, delay - 1, delay + 1, delay + 2, delay + 8)
        ring += strike
        // Ow. That was my head.
        let ow = pulse(h, 27, 30, 33, 38) * (heavy ? 1.3 : 0.8)
        face.z += 0.22 * sin((h - 26) * 0.95) * ow
      }
      hop(to: .zero, back, height: slaps ? 0.22 : 0.26, stride: -0.8)
      crouch(0.9 * land)
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bounce(to: .zero, abort, hops: 2, height: 0.10, stride: -0.6)
        face += V(0.05, -0.30, 0.12) * arc(abort)
      }
    }

    // Weather and spirit are a skipping dance round the field's middle,
    // paired paws, bag held up like a lantern, one leap at the top of it.
    mutating func dance(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let last: Float = b.status ? 176 : 200
      let show = pulse(a, 6, 34, last - 24, last) * w * (1 - smooth(h, 0, 5))
      let steps = pulse(a, 14, 26, 84, 94) * w
      let beat = sin((a - 14) * .pi / 11)
      for i in 0..<4 {
        let mine = max(0, (i == 0 || i == 3 ? 1 : -1) * beat)
        paw[i].y += (i < 2 ? 0.13 : 0.07) * mine * steps
      }
      shift += V(-0.020 * beat, 0.018 * abs(beat), 0) * steps
      ribs.z -= 0.08 * beat * steps
      face += V(-0.12, 0.08 * beat, 0.18 * beat) * steps
      crouch(pulse(a, 88, 97, 98, 106) * w)
      if w > 0.98 && h < 0 {
        let u = phase(a, 102, 138)
        spring(u, height: 0.34)
        if u > 0 && u < 1 { whirl += 2 * .pi * smooth(u, 0.05, 0.95) }
      }
      crouch(pulse(a, 135, 140, 141, 152) * w)
      let bow = max(pulse(a, 146, 160, last - 18, last) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 12, 30))
      face += V(-0.24, 0.06, 0.12) * bow
      throat.x -= 0.10 * bow
      tail += V(0.34, 0.24 * beat * steps, 0) * show
      air += 0.7 * show
      ears += SIMD2(0.2, 0.2) * show
      ring += 0.6 * steps
    }

    // Sitting like a dropped toy, it shuts the world out and puffs up.
    mutating func compose(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let down = pulse(a, 8, 30, end - 46, end - 14) * w
      let dip = pulse(a, 38, 62, 84, 104) * w
      let rise = pulse(a, 96, 122, end - 58, end - 36) * w
      perch(down)
      squash += 0.8 * pulse(a, 24, 30, 31, 40) * w
      face += V(0.22 * dip - 0.16 * rise, 0, 0)
      throat.x += 0.10 * dip - 0.08 * rise
      ears += SIMD2(0.3, 0.3) * rise - SIMD2(0.2, 0.2) * dip
      fold += 0.3 * dip
      air += 1.0 * rise
      tail += V(0.34 * rise, 0, 0)
      ring += 0.5 * pulse(a, 100, 108, 116, 128) * w
    }

    // Charm is a tilt of the head, one paw off the ground and a slow wave.
    mutating func charm(_ b: BattleBeat, _ w: Float) {
      let out = max(pulse(b.age, 20, 46, 150, 190), min(1, max(0, b.force))) * w
      let side = sin((b.age - 20) * 0.085)
      let wave = 0.5 - 0.5 * cos((b.age - 40) * 0.20)
      perch(out)
      face += V(-0.10, 0.10 * side, 0.30 * side) * out
      throat.z += 0.08 * side * out
      paw[0] += V(0.05, 0.24 + 0.09 * wave, 0.20) * out
      tail += V(0.20, 0.36 * side, 0) * out
      ears += SIMD2(0.24 + 0.14 * side, 0.24 - 0.14 * side) * out
      air += 0.5 * out
    }

    // A voice or a bolt. The bag swells as it breathes in, then the front
    // paws come off the grass and slap down on the note.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = [.growl, .roar, .screech, .howl, .supersonic, .taunt, .yawn, .healBell].contains(b.move)
      let load = pulse(a, 8, 46, 62, 88) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      if voice {
        let bob = sin(a * 0.19)
        shift += V(0, 0.010 * abs(bob) - 0.012, -0.020) * out
        shift.y -= 0.030 * load
        ribs.x += -0.18 * out + 0.10 * load
        throat.x += -0.16 * out + 0.12 * load
        face += V(-0.20 + 0.05 * bob, 0, 0.14 * sin(a * 0.095)) * out + V(0.10, 0, 0) * load
        paw[0].z += 0.04 * out
        paw[1].z += 0.04 * out
        ears += SIMD2(0.18, 0.18) * out
        air += 0.9 * load - 0.35 * out
        tail += V(0.24, 0.30 * sin(a * 0.095), 0) * out
        squash += 0.4 * load - 0.35 * out
        ring += 0.25 * out
        return
      }
      crouch(0.9 * load)
      let hold = b.status ? 0 : pulse(a, 30, 84, 214, 250) * w * (1 - smooth(b.impact, 0, 4))
      let lift = max(hold, b.status ? 0.55 * out : 0)
      hips.x -= 0.18 * lift
      ribs.x -= 0.34 * lift
      throat.x += 0.10 * lift
      face.x += 0.06 * lift
      shift.z -= 0.03 * lift
      paw[0] += V(0.01, 0.17, 0.04) * lift
      paw[1] += V(-0.01, 0.15, 0.03) * lift
      tail += V(0.42 * max(lift, load), 0, 0)
      air += 1.1 * max(load, hold)
      ribs.x += 0.12 * shot
      face.x -= 0.10 * shot
      shift += V(0, -0.045, 0.05) * shot
      tail.x -= 0.30 * shot
      air -= 0.5 * shot
      squash += 0.8 * pulse(b.impact, 2, 5, 6, 14)
      fold += 0.5 * out
      ring += shot
    }

    // Sinks, rolls over on to a flank and sleeps there with its chin tucked,
    // breathing through the bag. One hind leg runs in a dream.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let down = pulse(b.age, 10, 34, end - 34, end - 8) * w
      let roll = pulse(b.age, 32, 62, end - 58, end - 24) * w
      let sleep = pulse(b.age, 60, 92, end - 74, end - 54) * w
      let purr = 0.5 - 0.5 * cos((b.age - 60) * 0.075)
      crouch(1.1 * down * (1 - roll))
      topple = roll
      limp = max(limp, smooth(roll, 0, 0.35))
      ribs.x += 0.10 * roll
      throat.x += 0.20 * roll
      face += V(0.20 * roll + 0.03 * purr * sleep, 0, 0)
      for i in 0..<4 {
        paw[i].y += 0.045 * roll
        paw[i].z += (i < 2 ? -0.03 : 0.05) * roll
      }
      paw[2].z += 0.04 * sin(b.age * 0.52) * pulse(b.age, 104, 112, 124, 134) * sleep
      tail += V(-0.20, 0.10, 0) * roll
      fold += 0.35 * sleep
      air += (0.8 * purr - 0.3) * sleep
      squash += 0.35 * purr * sleep
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Startled straight up into the air, and it happens to come down
        // somewhere else.
        let out = phase(b.age, 47, 84), home = phase(b.age, 97, 138)
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        track = moved
        track.y = 0.30 * arc(out) + 0.12 * arc(home)
        for i in 0..<4 {
          let late: Float = [0, 0.10, 0.04, 0.14][i]
          let v = phase(home, 0.14 - late, 0.98 - late)
          let u = phase(out, late * 0.5, 0.92 + late * 0.5)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.31 * arc(u) + 0.15 * arc(v)
          paw[i].x += (i.isMultiple(of: 2) ? 0.05 : -0.05) * arc(u)
          paw[i].z += (i < 2 ? 0.05 : -0.05) * arc(u)
        }
        let puff = pulse(b.age, 46, 54, 74, 92)
        hips.x += 0.14 * puff
        ribs.x -= 0.14 * puff
        face += V(-0.14, 0, 0) * puff + V(0, 0.34, 0.10) * pulse(b.age, 80, 90, 98, 120)
        tail += V(0.36, 0, 0) * puff
        air += 1.1 * puff
        ears += SIMD2(0.4, 0.4) * puff
        ring += puff
        crouch(0.7 * pulse(b.age, 82, 88, 90, 98))
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow: delay = 6
      case .bite, .thunderShock, .peck: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 4))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 3, 5, 14) * ease
      let toss = pulse(t, 1, 6, 9, 21) * ease
      let shake = pulse(t, 17, 20, 25, 31) * ease * (b.knockout ? 0 : 1)
      // Shrinks into itself, ears down, bag over its head like an umbrella.
      crouch(0.85 * brace)
      face += V(0.10, 0, 0) * brace
      tail += V(0.55, 0, 0) * brace
      fold += 0.5 * brace + 0.8 * blow + 0.5 * press
      shift += V(-0.02, -0.035, -0.04) * blow
      shift.y -= 0.035 * press
      squash += 0.9 * blow + 0.4 * press
      hips += V(-0.10, 0.12, -0.06) * blow
      ribs += V(-0.26, -0.18, 0.14) * blow + V(0.06, 0.04, 0) * press
      throat += V(-0.26, 0.10, 0) * toss
      face += V(-0.24, 0.30, 0.34) * toss + V(0.10, -0.14, 0.12) * press
      face.z += 0.24 * sin(t * 1.05) * shake
      ribs.z += 0.06 * sin(t * 1.05 - 0.8) * shake
      ring += blow + shake
      tail += V(-0.30, 0.5, 0) * toss
      air -= 0.6 * blow
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Bounce back to those
        // prints, hold them, then come home in one hop.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side)
        let hop = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 22, 36)
        for i in 0..<4 {
          let fore = i < 2
          let u = phase(out, fore ? 0 : 0.14, fore ? 0.84 : 1)
          let v = phase(home, fore ? 0.12 : 0, fore ? 1 : 0.86)
          paw[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = ((fore ? 0.13 : 0.08) * arc(u) + 0.10 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = (0.06 * arc(out) + 0.06 * arc(home)) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { swoon(t) }
    }

    // One full circle of stars, then over it goes like a toy, legs out
    // stiff. They drop a moment later and the bag lets out its air last.
    mutating func swoon(_ t: Float) {
      let stars = pulse(t, 5, 9, 16, 24)
      sway(1.1 * stars, (t - 5) * 0.42)
      let fall = smooth(t, 17, 27)
      let tip = fall * fall * (1 + 0.05 * pulse(t, 26, 28, 28, 32)) - 0.05 * pulse(t, 27, 30, 30, 35)
      let settle = smooth(t, 28, 40)
      let clear = smooth(t, 12, 22)
      hips *= 1 - clear
      ribs *= 1 - clear
      throat *= 1 - clear
      face *= 1 - clear
      shift *= 1 - clear
      topple = tip
      limp = max(limp, smooth(t, 16, 22))
      hips.x += 0.05 * settle
      ribs.x += 0.08 * settle
      throat.x += 0.10 * settle
      face += V(0.12, 0.10, 0) * settle
      tail += (V(-0.25 * fall - 0.20 * settle, 0.10 * settle, 0) - tail) * clear
      fold += (0.55 * settle - fold) * clear
      air += (0.6 * fall - 1.5 * settle - air) * clear
      squash += 0.8 * pulse(t, 25, 27, 28, 34)
      ring *= 1 - settle
      for i in 0..<4 {
        let kick: Float = i < 2 ? 1 : -1
        paw[i] = (V(0, 0.035, 0.07 * kick) * (1 - settle) + V(i.isMultiple(of: 2) ? -0.05 : 0, 0.01, 0.025 * kick) * settle) * clear + paw[i] * (1 - clear)
      }
    }

    // Over a beaten opponent, two delighted bounces. For the trainer it
    // turns head over heels and lands sitting, one paw in the air.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        crouch(1.2 * pulse(t, 0, 8, 10, 16) * w)
        let u = phase(t, 12, 42)
        spring(u, height: 0.64)
        if u > 0 && u < 1 { flip += 2 * .pi * smooth(u, 0.08, 0.92) }
        let ball = pulse(u, 0.02, 0.2, 0.74, 0.98)
        limp = max(limp, ball)
        lash += 1.30 * pulse(u, 0.02, 0.24, 0.58, 0.9)
        throat.x += 0.20 * ball
        crouch(1.1 * pulse(t, 39, 43, 44, 52) * w)
        let pose = smooth(t, 46, 62) * w
        let wave = 0.5 - 0.5 * cos((t - 58) * 0.36)
        perch(pose)
        face += V(-0.10, 0.06, 0.24) * pose
        paw[0] += V(0.05, 0.24 + 0.09 * wave, 0.20) * pose
        tail += V(0.26, 0.30 * sin((t - 50) * 0.20), 0) * pose
        ears += SIMD2(0.3, 0.3) * pose
        air += 0.8 * pose
        ring += pulse(t, 38, 43, 50, 66)
      } else {
        for start: Float in [6, 32] {
          crouch(0.9 * pulse(t, start - 6, start, start + 1, start + 5) * w)
          let u = phase(t, start, start + 22)
          if w > 0.98 {
            spring(u, height: 0.24)
            face.z += (start < 10 ? 0.20 : -0.20) * arc(u)
            ribs.y += (start < 10 ? 0.24 : -0.24) * arc(u)
          }
        }
        crouch(0.8 * pulse(t, 52, 55, 56, 64) * w)
        tail += V(0.20, 0.44 * sin(t * 0.24), 0) * pulse(t, 2, 12, 52, 66) * w
        ears += SIMD2(0.25, 0.25) * pulse(t, 2, 12, 52, 66) * w
      }
    }

    // Out of the light curled round its bag, down with a bump, then a
    // shake that starts at the nose and ends at the pins.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -17, 0)
      ribs.x += 0.16 * folded
      face.x += 0.26 * folded
      tail += V(0.62, 0, 0) * folded
      limp = max(limp, folded)
      for i in 0..<4 {
        paw[i].y += 0.05 * folded
        paw[i].z += (i < 2 ? -0.05 : 0.05) * folded
      }
      crouch(1.4 * pulse(t, -4, 1, 2, settle))
      let shake = pulse(t, settle + 2, settle + 6, settle + 13, settle + 21)
      face.z += 0.26 * sin((t - settle) * 1.0) * shake
      ribs.z += 0.06 * sin((t - settle) * 1.0 - 0.8) * shake
      tail.y += 0.30 * sin((t - settle) * 1.0 - 1.6) * shake
      ring += pulse(t, -2, 2, 6, settle + 12)
      let glad = pulse(t, settle + 20, settle + 28, settle + 40, settle + 56)
      face += V(-0.12, 0.08, 0.16) * glad
      ears += SIMD2(0.3, 0.3) * glad
      tail += V(0.16, 0, 0) * glad
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // The performance as it stood some frames ago. String, bag, pins and ears
  // are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var owned = false
    var cast = false
    var clock: Float = 0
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
    var calm = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      // Idling resumes early enough for the lagging samples to catch up.
      let done = min(rest, 1 - smooth(b.impact, last - 19, last - 7))
      busy = max(busy, smooth(b.age, 0, 20) * hold * done)
      calm = Int(b.age < 24 ? -b.age : b.impact >= 0 ? last - b.impact : (b.missed ? 144 : end) - b.age)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        fadeLift = smooth(b.impact, 31, 44)
      } else if b.knockout {
        busy = max(busy, smooth(b.impact, 24, 34) * (1 - smooth(b.impact, 78, 90)))
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy, calm: calm))
    // Moves own the prints, so keep the idle paw apart until they are done.
    let idle = out.stance.paw
    out.stance.paw = Array(repeating: .zero, count: 4)
    out.root = root
    out.clock = Float(max(0, event.tick))
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Four planted paws allow the spine
    // a quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.40 * tanh(root.yaw * motion / 0.40)
    if let b = shot {
      if b.side == actor {
        switch b.move {
        case .dig, .rollout, .dive, .fly:
          // The move throws the whole body about. Just ball up inside it.
          out.owned = true
          out.yaw = 0
          let ball = smooth(b.age, 24, 60) * weight
          out.stance.crouch(0.6 * ball)
          out.stance.throat.x += 0.25 * ball
          out.stance.face.x += 0.30 * ball
          out.stance.tail += V(0.55, 0, 0) * ball
        case .faintAttack where !b.missed:
          // The move carries the body into its shadow and out behind.
          out.owned = true
          out.yaw = 0
        case .rest: out.stance.rest(b, weight)
        case _ where b.ranged || b.targetsSelf:
          out.stance.track = moved
          for i in 0..<4 { out.stance.paw[i] = moved * (b.targetsSelf ? 1 : i < 2 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .dragonDance, .swordsDance:
            out.stance.dance(b, weight)
          case .howl, .healBell: out.stance.project(b, weight)
          case .attract: out.stance.charm(b, weight)
          case _ where b.targetsSelf: out.stance.compose(b, weight)
          default: out.stance.project(b, weight)
          }
        default:
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          out.stance.celebrate(b.impact - (b.move == .absorb ? 68 : 30), 1 - smooth(cheer, 0, 8), jump: false)
        }
      } else {
        out.stance.defend(b, weight, moved, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime - 79 : Float(event.foeThrow ?? 80) - 57) - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 9 : 14) }
    }
    if cheer > 0 {
      out.stance.celebrate(cheer, 1, jump: true)
      // The finish shot also turns and hops the root. Match it to undo it,
      // but keep its quarter turn to the camera for the closing pose.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * smooth(cheer, 4, 45) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
      out.stance.whirl += 1.38 * smooth(cheer, 14, 40)
    }
    for i in 0..<4 { out.stance.paw[i] += idle[i] }
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 42, joints[4].name == "Head", joints[14].name == "Bag3",
      joints[19].name == "LEar", joints[30].name == "LFore", joints[41].name == "RHindPaw"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 9)
    if now.cast {
      // A shove carries the paws. Hop them along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      for i in 0..<4 {
        let v = (now.stance.paw[i] - before.stance.paw[i]) * V(1, 0, 1)
        now.stance.paw[i].y = max(now.stance.paw[i].y, 0.06 * smooth(length(v), 0.002, 0.016))
      }
    }
    let mirror = V(near, 1, 1)
    let frame: M
    if now.owned {
      // Same seat and heading as standing, so letting go is seamless.
      frame = transform(Q(angle: near * now.stance.whirl, axis: up), middle, middle + home)
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * mirror * V(1, 0, 1)
      let forward = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(forward.y, -forward.x)), 0, dot(root.position, forward))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw + near * now.stance.whirl - root.yaw, axis: up)
      // Spin about the belly, not about the mark.
      let turned = level.act(middle)
      let still = unpitch.act(Q(angle: now.yaw - root.yaw, axis: up).act(middle + home))
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))) + still - turned)
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V, _ size: V = V(1, 1, 1)) -> M {
    var m = M(q) * M(diagonal: SIMD4(size, 1))
    let p = m * SIMD4(from, 1)
    m.columns.3 = SIMD4(to - V(p.x, p.y, p.z), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, q = late.stance, r = later.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    // Tipping and tumbling carry every mass, so they go in front of all.
    let whole = turn(V(p.flip, 0, 1.30 * p.topple) * angles)
    let hips = whole * turn(p.hips * angles)
    let ribs = whole * turn(p.ribs * angles)
    let throat = whole * turn((p.throat + 0.5 * p.ribs) * angles)
    let head = whole * turn((p.throat + p.face) * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot), size)
    }

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - q.track) / 4, v1 = (q.track - r.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 15))
    let rush = max(-1, min(1, v0.z * 11))
    let sink = v0.y + (p.shift.y - q.shift.y) / 4
    let bounce = max(-0.6, min(0.6, -sink * 11))
    let whip = (q.face + q.throat - p.face - p.throat) * angles
    let spin = near * max(-0.6, min(0.6, (q.whirl - p.whirl).remainder(dividingBy: 2 * .pi) * 0.6))

    // Plush. What it loses in height it gains round the middle.
    let give = max(-0.7, min(1.3, p.squash))
    let plump = V(1 + 0.055 * give, 1 - 0.085 * give, 1 + 0.045 * give)
    attach(0, hips, plump)
    attach(1, simd_slerp(hips, ribs, 0.5), plump)
    attach(2, ribs, plump)
    attach(3, simd_slerp(ribs, throat, 0.55))
    attach(4, head, V(1 + 0.040 * give, 1 - 0.055 * give, 1 + 0.028 * give))

    // Big soft ears on a big soft head. The base leads, the tip trails and
    // the tufts are last. Folding lays them out and back.
    for (k, s) in [(18, Float(1)), (24, Float(-1))] {
      let mine = s == near
      let ear = mine ? p.ears.x : p.ears.y
      let was = mine ? q.ears.x : q.ears.y
      attach(k, head * turn(V(0.10 * bounce, 0, s * (0.05 * give + 0.16 * bounce))), V(repeating: 1 + 0.035 * max(0, give)))
      let fold = max(-0.2, min(1.2, p.fold))
      // Lying on a flank, the ear underneath is pressed up to the skull.
      let pinned = p.topple * (s == near ? 0 : 1)
      let raise = max(-0.62, min(0.50, 0.34 * ear - 0.46 * fold - 0.42 * bounce + 0.32 * s * whip.z)) + 0.62 * pinned
      let back = max(-0.4, min(0.7, 0.34 * fold + 0.26 * max(0, rush) + s * (0.45 * whip.y + 0.5 * spin)))
      let base = head * turn(V(0.26 * whip.x - 0.30 * back, s * 0.30 * back, s * raise))
      attach(k + 1, base)
      let tip = base * turn(V(0.34 * whip.x - 0.12 * bounce - 0.24 * back, 0, s * (0.62 * raise + 0.35 * (was - ear) - 0.18 * bounce)))
      attach(k + 2, tip)
      let splay = 0.30 * abs(bounce) + 0.10 * ear - 0.20 * fold
      attach(k + 3, tip * turn(V(0.15 * whip.x, 0, s * (splay + 0.3 * (was - ear)))))
      attach(k + 4, tip * turn(V(0.20 * whip.x, 0, s * 0.3 * (was - ear))))
      attach(k + 5, tip * turn(V(0.15 * whip.x, 0, s * (0.3 * (was - ear) - splay))))
    }

    // Six links of string read successively older poses, so a gesture runs
    // out along it and arrives at the bag last.
    func mixed(_ f: (Stance) -> Float, _ u: Float) -> Float {
      u < 0.5 ? f(p) + (f(q) - f(p)) * 2 * u : f(q) + (f(r) - f(q)) * (2 * u - 1)
    }
    let lift: [Float] = [0.10, 0.15, 0.17, 0.19, 0.20, 0.19]
    let swing: [Float] = [0.24, 0.22, 0.18, 0.14, 0.12, 0.10]
    var link = simd_slerp(hips, whole, min(1, 0.80 * p.sit + 0.35))
    for i in 0..<6 {
      let u = Float(i) / 6
      let x = mixed({ $0.tail.x }, u), y = mixed({ $0.tail.y }, u)
      let lash = 0.05 + 0.022 * Float(i)
      link = link * turn(V((x + p.lash) * lift[i] + lash * bounce - 0.045 * surge,
        y * swing[i] + near * spin * lash * 1.5, 0) * angles)
      attach(5 + i, link)
    }
    // The bag is heavy enough to right itself and light enough to be late.
    let wide = max(-1, min(1.3, 0.6 * p.air + 0.4 * q.air))
    let jolt = abs(bounce)
    func skin(_ w: Float) -> V {
      let x = 1 + (wide > 0 ? 0.15 : 0.24) * wide * w + 0.10 * jolt * w
      return V(x, 1 + 0.03 * wide - 0.13 * jolt, wide > 0 ? x : 1 + 0.42 * wide * w)
    }
    let hang = (r.tail.y - q.tail.y) * 0.30, nod = (r.tail.x - q.tail.x) * 0.25
    let knot = link * turn(V(0.16 * bounce + nod, hang, 0.6 * hang) * angles)
    attach(11, knot)
    let low = knot * turn(V(0.14 * bounce + 0.6 * nod - 0.05 * surge, 0, 0.5 * hang + 0.10 * near * spin) * angles)
    attach(12, low, skin(0.6))
    let mid = low * turn(V(0.18 * bounce + 0.6 * nod - 0.09 * surge, 0, 0.7 * hang + 0.16 * near * spin) * angles)
    attach(13, mid, skin(1))
    let high = mid * turn(V(0.16 * bounce + 0.5 * nod - 0.09 * surge, 0, 0.7 * hang + 0.16 * near * spin) * angles)
    attach(14, high, skin(0.7))
    // Pins on springs: a decaying jangle after every jolt.
    let jangle = max(0, min(1.3, p.ring))
    for i in 0..<3 {
      let a = now.clock * 0.92 + Float(i) * 2.1
      let s: Float = i == 0 ? 0 : i == 1 ? 1 : -1
      attach(15 + i, high * turn(V(
        0.34 * bounce + 0.13 * jangle * sin(a), 0,
        s * 0.10 * jolt * 2 + 0.13 * jangle * sin(a * 1.13 + 0.8) + 0.5 * near * hang + 0.22 * spin)))
    }

    // A toppled body rests on its flank, a tumbling one turns about its
    // belly. Keep the hips' pivot where that needs it.
    let yaw = Q(angle: -now.yaw, axis: up)
    let pivot = j[0].pivot
    var center = p.shift * mirror + up * p.track.y
    if p.flip != 0 {
      let belly = V(0, 0.42, 0.36) - pivot
      center += belly - whole.act(belly)
    }
    if p.topple != 0 {
      let edge = V(-near * 0.125, 0.02, 0) - V(0, pivot.y, 0)
      center += edge - whole.act(edge) + up * (0.075 * p.topple)
    }

    // Four stubs. Each is a soft column from hip to paw that bows when it is
    // short and thins when it is long.
    var prints = [(V, Q, Float)]()
    for i in 0..<4 {
      let fore = i < 2
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let limb = (s > 0 ? 30 : 36) + (fore ? 0 : 3)
      let base = j[limb + 2].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      let height = max(0, p.paw[i].y)
      var ankle = base + excursion * mirror * V(1, 0, 1)
      if !fore {
        // Sitting, the hind feet slide out to the front, soles up.
        ankle += V(s * 0.035, 0.030, 0.20) * p.sit
      } else { ankle += V(-s * 0.016, 0, -0.01) * p.sit }
      ankle = yaw.act(ankle)
      ankle.y = base.y + height + (fore ? 0 : 0.030 * p.sit)
      let step = smooth(height, 0, 0.08)
      let reach = ankle.z - base.z
      let droop = min(0.9, 2.4 * height) * (fore ? 1 : 0.8) - max(-0.3, min(0.6, reach)) * 1.6 * step
      var toe = turn(V(droop - (fore ? 0 : 1.05 * p.sit), near * p.spun[i] - now.yaw * (1 - step), 0))
      if p.limp > 0 {
        // Dangling from the body rather than standing under it.
        let trunk = m[j[limb].parent]
        let hung = point(trunk, base + V(p.paw[i].x * near, p.paw[i].y - p.track.y * (p.topple > 0 ? 0 : 1), p.paw[i].z)) + center
        ankle += (hung - ankle) * p.limp
        toe = simd_slerp(toe, (fore ? ribs : hips), p.limp)
      }
      // A paw in the air follows its own leg.
      prints.append((ankle, toe, smooth(height, 0.05, 0.19) * (fore ? 1 : 0.5) * (1 - p.limp)))
      // Never stretch a leg past what plush will bear: sink instead.
      let rest = j[limb].pivot.y - base.y
      let socket = point(m[j[limb].parent], j[limb].pivot)
      if height < 0.02 && p.limp < 0.5 {
        let flat = length((ankle - socket - center) * V(1, 0, 1))
        let most = 1.55 * rest
        let cap = ankle.y - socket.y + sqrt(max(0.0004, most * most - flat * flat))
        let slack = center.y - cap
        center.y -= 0.5 * (slack + sqrt(slack * slack + 0.00001))
      }
    }
    for i in 0..<4 {
      let (ankle, toe, loose) = prints[i]
      let fore = i < 2
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let limb = (s > 0 ? 30 : 36) + (fore ? 0 : 3)
      let socket = point(m[j[limb].parent], j[limb].pivot)
      var foot = ankle - center
      let gap = foot - socket
      let u = j[limb].pivot.y - j[limb + 1].pivot.y
      let v = length(j[limb + 1].pivot - j[limb + 2].pivot)
      let span = u + v
      let most = 1.75 * span
      if length(gap) > most { foot = socket + gap * (most / length(gap)) }
      let d = max(0.02, length(foot - socket))
      let line = (foot - socket) / d
      // The knee pops forward in front, the hock backward behind.
      let trunk = fore ? ribs : hips
      let pole = trunk.act(V(s * 0.35, 0, fore ? -1 : 1))
      var side = pole - line * dot(line, pole)
      side /= max(0.001, length(side))
      let short = max(0, 1 - d / span)
      let knee = socket + line * (d * u / span) + side * (span * 0.42 * sqrt(short * (2 - short)) * 0.8)
      func column(_ i: Int, _ a: V, _ b: V, _ long: Float, _ start: V) -> Q {
        let stretch = max(0.45, length(b - a) / long)
        let thin = 1 / sqrt(max(0.72, min(1.6, stretch)))
        let e = (b - a) / max(0.001, length(b - a))
        // Aim from the way the trunk already points it, so nothing twists.
        let hung = trunk.act(-up)
        let q = Q(from: hung, to: e) * trunk
        m[i] = transform(q, start, a, V(thin, stretch, thin))
        return q
      }
      _ = column(limb, socket, knee, u, j[limb].pivot)
      let shin = column(limb + 1, knee, foot, v, j[limb + 1].pivot)
      m[limb + 2] = transform(simd_slerp(toe, shin * turn(V(-0.35, 0, 0)), loose), j[limb + 2].pivot, foot)
    }

    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
