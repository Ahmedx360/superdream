import simd

// Regular #301, Emerald actor 316, on the 50 joint bind from skin301.
// Written in attack-lane coordinates (+X toward the camera, +Z toward the
// opponent) and mirrored for the other side of the field. Delcatty is vain:
// it washes, kneads and stretches in front of an enemy, wiggles before a
// pounce, slaps with the bloom on its tail and swoons when it loses.
enum DelcattyRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let right = V(1, 0, 0)
  private static let up = V(0, 1, 0)
  private static let forward = V(0, 0, 1)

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
    // A whirl turns everything and is only ever danced off the ground.
    var whirl: Float = 0
    var shift = V(0, -0.030, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.01, 0, 0)
    var ribs = V(-0.02, -0.02, 0)
    var throat = V(-0.03, -0.02, 0)
    var face = V(0.02, 0.05, 0)
    // Lift, swing and curl of the tail, then how far the petals part.
    var tail = V(0, 0, 0)
    var curl: Float = 0
    var bloom: Float = 0
    // Hood points: near and far, up and back. The ruff fluffs, beads ring.
    var ears = SIMD2<Float>.zero
    var fold: Float = 0
    var fluff: Float = 0
    var ring: Float = 0
    var sit: Float = 0
    var fall: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 797)
      let cycle = Float(tick % 121) / 121
      let breath = smooth(cycle, 0, 0.42) * (1 - smooth(cycle, 0.52, 0.97))
      let calm = 0.3 + 0.7 * quiet
      shift.y += 0.010 * breath * calm
      ribs.x -= 0.024 * breath * calm
      throat.x += 0.017 * breath * calm
      fluff = 0.12 * breath * calm

      // The tail is never quite still. Slow S, held at either end, with a
      // bored flick of the bloom after some of the changes of side.
      let side = pulse(t, 20, 74, 120, 178) - pulse(t, 150, 214, 300, 372)
        + pulse(t, 346, 410, 455, 520) - pulse(t, 500, 560, 590, 640) + pulse(t, 690, 740, 760, 797)
      let flick = pulse(t, 88, 93, 95, 106) - pulse(t, 104, 110, 112, 126) + pulse(t, 262, 267, 269, 282)
        + 0.8 * pulse(t, 430, 435, 437, 449)
      tail += V(0.05 * breath, 0.24 * side + 0.30 * flick, 0) * calm
      curl = (0.05 + 0.09 * side) * calm

      // Something behind the hedge. One point of the hood swivels first,
      // then the face goes round with the chin raised, unimpressed.
      let hear = (pulse(t, 44, 49, 52, 60) + pulse(t, 63, 67, 69, 79)) * quiet
      let away = pulse(t, 66, 96, 140, 166) * quiet
      ears += SIMD2(0.30 * hear, 0.08 * hear)
      ribs.y -= 0.07 * away
      throat += V(-0.07, -0.16, 0) * away
      face += V(-0.12, -0.42, 0.06) * away

      // Inspect a paw. It is held out below the ruff, licked four times,
      // then turned over twice with the head tipped to admire the work.
      let wash = pulse(t, 206, 236, 336, 358) * quiet
      let lick = pulse(t, 232, 244, 282, 292) * quiet
      let rub = pulse(t, 284, 294, 326, 338) * quiet
      let lap = 0.5 - 0.5 * cos((t - 236) * 0.52)
      let sweep = 0.5 - 0.5 * cos((t - 288) * 0.34)
      paw[0] += V(-0.03, 0.43, 0.34) * wash
      paw[0] += V(-0.02, 0.05 - 0.03 * lap, -0.04) * lick + V(0.05 - 0.09 * sweep, 0.03 * sweep, 0.03) * rub
      shift += V(-0.045, -0.018, -0.035) * wash
      ribs += V(-0.03, -0.03, -0.06) * wash
      throat += V(0.36, 0.05, 0.03) * wash
      face += V(0.40 - 0.13 * lap, 0.05, 0.06) * lick + V(0.26, 0.14 - 0.12 * sweep, 0.26 - 0.40 * sweep) * rub
      fold += 0.28 * rub * sweep

      // Knead the turf, left and right, with the rump settling behind it.
      let knead = pulse(t, 428, 448, 530, 552) * quiet
      let beat = sin((t - 440) * 0.165)
      paw[0] += V(0, 0.095 * max(0, beat), 0.035 * max(0, beat)) * knead
      paw[1] += V(0, 0.095 * max(0, -beat), 0.035 * max(0, -beat)) * knead
      shift += V(-0.020 * beat, -0.022, -0.02) * knead
      ribs.z -= 0.050 * beat * knead
      face += V(0.08, 0, 0.045 * beat) * knead
      throat.x += 0.06 * knead
      fluff += 0.35 * knead

      // A long bow of a stretch: elbows down, rump up, tail straight, then
      // the weight rolls forward and one hind leg is shaken out.
      let bow = pulse(t, 612, 644, 676, 700) * quiet
      let shake = pulse(t, 700, 712, 728, 742) * quiet
      stretch(bow)
      paw[2] += V(0.02, 0.10, -0.16) * shake
      paw[2].x += 0.016 * sin(t * 1.25) * shake
      shift += V(-0.03, 0, 0.05) * shake
    }

    mutating func stretch(_ w: Float) {
      paw[0].z += 0.15 * w
      paw[1].z += 0.13 * w
      shift += V(0, -0.10, -0.13) * w
      hips.x += 0.30 * w
      ribs.x += 0.34 * w
      throat.x -= 0.30 * w
      face.x -= 0.20 * w
      tail.x += 0.30 * w
      bloom += 0.7 * w
      fold += 0.35 * w
    }

    mutating func crouch(_ w: Float) {
      shift += V(0, -0.115, -0.055) * w
      hips.x -= 0.03 * w
      ribs.x += 0.13 * w
      throat.x += 0.16 * w
      face.x -= 0.14 * w
      fold += 0.30 * w
      fluff += 0.25 * w
    }

    // Haunches under, paws together, tail drawn round the toes.
    mutating func perch(_ w: Float) {
      sit = max(sit, w)
      shift += V(0, -0.33, 0.055) * w
      hips.x -= 0.66 * w
      ribs.x -= 0.40 * w
      throat.x -= 0.02 * w
      tail += V(-0.34, 0.50, 0) * w
      curl += 0.30 * w
    }

    // Collected and springy. The forepaws leave together and land one after
    // the other; the back rounds as the haunches swing under.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      track += (end - track) * smooth(u, 0, 1)
      track.y += height * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = fore ? 0.02 - 0.02 * lead : 0.17 + 0.025 * lead
        let a = phase(u, delay, delay + (fore ? 0.80 : 0.78))
        let swing = arc(a)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + (fore ? 0.19 : 0.12) * abs(stride)) * swing
        paw[i].z += ((fore ? 0.20 : -0.17) * stride + 0.03 * lead) * swing * (1 - 0.6 * a)
      }
      let power = max(-1, min(1, stride))
      let open = pulse(u, 0.02, 0.24, 0.38, 0.62) * power
      let gather = pulse(u, 0.50, 0.74, 0.80, 1) * power
      hips.x += -0.20 * open + 0.22 * gather
      ribs.x += -0.24 * open + 0.10 * gather
      throat.x += 0.10 * open - 0.12 * gather
      face.x += 0.12 * open - 0.12 * gather
      tail.x += -0.36 * open + 0.36 * gather
      fold += 0.45 * open
    }

    // A pirouette. Up off all four paws, legs drawn in, one full turn.
    mutating func pirouette(_ u: Float, height: Float, turns: Float = 1) {
      guard u > 0, u < 1 else { return }
      let air = arc(u)
      whirl += 2 * .pi * turns * smooth(u, 0.04, 0.96)
      track.y += height * air
      let tuck = smooth(u, 0, 0.16) * (1 - smooth(u, 0.80, 1))
      for i in 0..<4 {
        paw[i].y += (height + 0.02) * air + (i < 2 ? 0.13 : 0.08) * tuck
        paw[i].x -= (i.isMultiple(of: 2) ? 0.03 : -0.03) * tuck
        paw[i].z += (i < 2 ? -0.03 : 0.08) * tuck
      }
      tail += V(-0.40, 0.55, 0) * tuck
      bloom += 0.8 * tuck
      ring += tuck
      ears += SIMD2(0.12, 0.12) * tuck
    }

    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let bite = b.move == .bite || b.move == .astonish
      var slaps = false, spins = false
      switch b.move {
      case .scratch, .cut, .pound, .rockSmash, .strength, .falseSwipe, .karateChop, .armThrust,
        .doubleKick, .lowKick, .focusPunch, .dragonClaw, .leafBlade: slaps = true
      case .quickAttack, .pursuit, .furyCutter, .aerialAce, .wingAttack, .rapidSpin, .flail: spins = true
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
      let strike = snap * (1 - smooth(h, delay + 3, delay + 13))
      let spring = phase(h, delay + (slaps ? 9 : 5), 30)
      let land = pulse(h, 26, 31, 32, 37)

      if bite {
        // Belly to the grass, two placed steps, then only the neck moves.
        let creep = phase(t, 40, 88)
        let ready = smooth(t, 54, 96) * before
        let tug = pulse(h, 5, 10, 11, 18)
        crouch(pulse(t, 5, 30, 42, 60) * before)
        bound(to: V(-0.05, 0, 0.56), creep, height: 0.05, stride: 0.55)
        bound(to: V(0.02, 0, 1.13), drive, height: 0.08, stride: 0.6)
        shift += V(0, -0.085, -0.02) * ready + V(0, -0.02, 0.09) * strike
        ribs += V(0.10, 0, 0) * ready + V(-0.02, -0.12, 0) * strike + V(-0.06, 0.14, 0) * tug
        throat.x += 0.22 * ready + 0.16 * strike - 0.22 * tug
        face += V(-0.18, 0.05, 0) * ready + V(-0.20, -0.06, -0.10) * strike + V(0.10, 0.34, 0.27) * tug
        tail += V(0.10, -0.40 * sin(t * 0.21), 0) * ready + V(0.20, 0.42, 0) * tug
        fold += 0.55 * ready + 0.3 * strike
      } else if spins {
        // Straight past the guard, then a turn on the toes and the whole
        // tail comes round behind it with the bloom shut like a fist.
        let quick = b.move == .quickAttack
        let run = quick ? phase(t, 78, 122) : phase(t, 38, 96)
        crouch(pulse(t, quick ? 46 : 8, quick ? 66 : 28, quick ? 76 : 36, quick ? 90 : 52) * before)
        bound(to: V(0.10, 0, 0.92), run, height: 0.17, stride: 1.1)
        let poise = smooth(t, quick ? 118 : 92, quick ? 140 : 116) * before
        crouch(0.35 * poise)
        ribs.y += 0.20 * poise
        face.y -= 0.16 * poise
        tail += V(-0.10, -0.75, 0) * poise
        bloom -= 0.5 * poise
        // Half the turn lands the blow. The other half carries it home.
        let first = smooth(h, 0, delay + 3), second = smooth(h, delay + 5, delay + 17)
        whirl += .pi * (first + second)
        let hop = max(arc(phase(h, 0, delay + 5)), 0.8 * arc(phase(h, delay + 4, delay + 18)))
        track += (V(0.02, 0, 1.18) - track) * snap
        track.y += 0.13 * hop
        for i in 0..<4 {
          paw[i] += (V(0.02, 0, 1.18) - paw[i]) * snap
          paw[i].y += 0.18 * hop
        }
        tail += V(-0.66, 0.55, 0) * strike
        curl -= 0.10 * strike
        hips.x += 0.12 * strike
        throat.y -= 0.35 * strike
        face.y -= 0.30 * strike
        ring += strike
      } else if slaps {
        // Trot in, sit back on the haunches and slap: near paw, far paw.
        let run = phase(t, 96, 168)
        crouch(pulse(t, 12, 60, 92, 112) * before)
        bound(to: V(0, 0, 0.90), run, height: 0.20, stride: 0.95)
        bound(to: V(0.02, 0, 1.04), drive, height: 0.05, stride: 0.4)
        let rear = smooth(t, 148, 186) * before
        let up = max(rear, pulse(h, 0, 1, delay + 5, delay + 13))
        let one = pulse(h, 0, delay, delay + 1, delay + 6)
        let two = pulse(h, delay + 3, delay + 7, delay + 8, delay + 14)
        shift += V(0, -0.05, -0.10) * up
        hips.x -= 0.42 * up
        ribs += V(-0.56, 0.10 * rear, 0) * up + V(0.12, -0.24, 0) * one + V(0.12, 0.26, 0) * two
        throat.x += 0.10 * up
        face += V(0.12, 0.05, 0.08) * up + V(0, 0.14, 0.05) * one + V(0, -0.14, -0.05) * two
        paw[0] += V(0.05, 0.78, 0.24) * up + V(-0.18, -0.10, 0.10) * one
        paw[1] += V(-0.02, 0.58, 0.16) * up + V(0.18, 0.10, 0.18) * two
        paw[0].x += 0.10 * rear
        tail += V(0.12, 0.30 * sin(t * 0.13), 0) * rear + V(0, -0.35, 0) * one + V(0, 0.35, 0) * two
        ring += one + two
        fluff += 0.3 * rear
      } else {
        // The pounce. Chin on the grass, eyes level, rump in the air and
        // wiggling faster and faster. Everything stops. Then it goes.
        let ram = b.move == .headbutt || b.move == .doubleEdge || b.move == .facade || b.move == .outrage
        let run = phase(t, 106, 172)
        let stalk = pulse(t, 14, 56, 98, 112) * before
        let wiggle = pulse(t, 44, 62, 88, 97) * before * sin(0.27 * (t - 44) + 0.0022 * (t - 44) * (t - 44))
        crouch(1.12 * stalk)
        shift += V(0.032 * wiggle, 0.012, 0) * stalk
        hips += V(0.16, 0.13 * wiggle, 0.07 * wiggle) * stalk
        throat.x += 0.08 * stalk
        face.x -= 0.10 * stalk
        paw[2].y += 0.022 * max(0, wiggle)
        paw[3].y += 0.022 * max(0, -wiggle)
        tail += V(0.20, -0.42 * wiggle, 0) * stalk
        let hold = smooth(t, 116, 174) * before
        bound(to: V(0, 0, 0.91), run, height: 0.36, stride: 1.15)
        bound(to: V(0.02, 0, ram ? 1.13 : 1.09), drive, height: 0.09, stride: 0.55)
        shift += V(0, -0.050, 0) * hold + V(0, -0.02, 0.10) * strike
        if ram {
          // Behind the padded hood, points laid back.
          ribs += V(0.08, 0.06, 0) * hold + V(0.13, -0.10, -0.06) * strike
          throat.x += 0.22 * hold + 0.32 * strike
          face.x += 0.18 * hold + 0.34 * strike
          fold += 0.5 * hold - 0.5 * strike
        } else {
          // Both forepaws together, then the chest follows them down.
          let stamp = pulse(h, 0, delay, delay + 3, delay + 11)
          paw[0] += V(0, 0.52, 0.36) * stamp
          paw[1] += V(0, 0.44, 0.36) * stamp
          hips.x -= 0.18 * stamp
          ribs.x += -0.12 * stamp + 0.10 * hold
          throat.x += 0.16 * hold + 0.05 * strike
          face.x -= 0.10 * strike
          tail.x += 0.30 * strike
        }
        ring += strike
        fluff += 0.6 * strike
      }
      bound(to: .zero, spring, height: 0.29, stride: -0.85)
      crouch(0.62 * land)
      // It meant to do that.
      let vain = pulse(h, 27, 33, 34, 38)
      face += V(-0.12, -0.10, 0.05) * vain
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.12, stride: -0.6)
        face += V(-0.10, -0.30, 0) * arc(abort)
        tail.y += 0.4 * arc(abort)
      }
    }

    // Weather is a dance: three pretty steps on the spot with the tail up
    // like a parasol, one pirouette, and a curtsey.
    mutating func dance(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let last: Float = b.status ? 176 : 200
      let show = pulse(a, 6, 34, last - 24, last) * w * (1 - smooth(h, 0, 5))
      let steps = pulse(a, 14, 28, 76, 88) * w
      let beat = sin((a - 14) * .pi / 13)
      paw[0] += V(0, 0.17 * max(0, beat), 0.05 * max(0, beat)) * steps
      paw[1] += V(0, 0.17 * max(0, -beat), 0.05 * max(0, -beat)) * steps
      paw[2].y += 0.05 * max(0, -beat) * steps
      paw[3].y += 0.05 * max(0, beat) * steps
      shift += V(-0.026 * beat, 0.012 * abs(beat), 0) * steps
      ribs.z -= 0.07 * beat * steps
      face += V(-0.10, 0.10 * beat, 0.12 * beat) * steps
      crouch(0.8 * pulse(a, 84, 94, 95, 103) * w)
      if w > 0.98 && h < 0 { pirouette(phase(a, 98, 134), height: 0.24) }
      crouch(0.7 * pulse(a, 131, 136, 137, 147) * w)
      let curtsey = max(pulse(a, 142, 160, last - 20, last) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 12, 30))
      stretch(0.62 * curtsey)
      face.x += 0.30 * curtsey
      tail += V(0.42, 0, 0) * show
      curl += 0.12 * show
      bloom += 1.1 * show
      ring += 0.5 * steps + 0.5 * curtsey
      fluff += 0.4 * show
    }

    // Anything turned inward is done sitting down, with the tail wrapped
    // round the toes and the chin lifted a little higher at each breath.
    mutating func compose(_ b: BattleBeat, _ w: Float) {
      let a = b.age, end = b.statusDuration
      let down = pulse(a, 8, 46, end - 52, end - 14) * w
      let bow = pulse(a, 44, 72, 92, 116) * w
      let rise = pulse(a, 100, 132, end - 64, end - 38) * w
      perch(down)
      throat.x += 0.16 * bow - 0.08 * rise
      face.x += 0.26 * bow - 0.16 * rise
      fluff += 0.9 * rise
      ears += SIMD2(0.16, 0.16) * rise
      fold += 0.25 * bow
      bloom += 0.9 * rise
      ring += 0.5 * pulse(a, 104, 112, 120, 132) * w
    }

    // A voice, a stare or a bolt. The tail arches right over the hood while
    // the power gathers, the petals open, and the release whips it down.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = b.move == .growl || b.move == .roar || b.move == .screech || b.move == .howl || b.move == .supersonic
      let load = pulse(a, 8, 48, 66, 96) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      if voice {
        // Sung rather than snarled. Breast out, head swaying across the
        // note, one forepaw turned up off the grass.
        let sway = sin(a * 0.105)
        shift += V(-0.03, 0.004, -0.03) * out
        ribs.x -= 0.17 * out - 0.10 * load
        throat.x += -0.14 * out + 0.14 * load
        face += V(-0.22, 0.16 * sway, 0.15 * sway) * out + V(0.10, 0, 0) * load
        paw[0] += V(0, 0.17, 0.06) * out
        fluff += 1.0 * out
        bloom += 0.8 * out
        tail += V(0.24, 0.32 * sway, 0) * out
        ears += SIMD2(0.12 + 0.1 * sway, 0.12 - 0.1 * sway) * out
        ring += 0.25 * out
        return
      }
      crouch(0.75 * load)
      let hold = pulse(a, 20, 74, 214, 250) * w * (1 - smooth(b.impact, 0, 5))
      let arch = b.status ? 0.6 * max(load, out) : max(hold, 0)
      tail += V(0.42, 0, 0) * arch
      curl += 0.12 * arch
      bloom += 1.2 * arch + 0.5 * shot
      paw[0].x += 0.035 * max(load, out)
      paw[1].x -= 0.035 * max(load, out)
      shift += V(0, -0.060, 0.060) * out
      ribs.x += 0.10 * out
      throat.x += 0.20 * out
      face.x -= 0.14 * out
      fluff += 0.95 * out
      fold += 0.7 * out - 0.2 * load
      tail.x -= 0.45 * shot
      curl -= 0.12 * shot
      ring += out
    }

    // Loafed: paws folded under the ruff, nose tucked down beside the tail.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let front = pulse(b.age, 12, 48, end - 46, end - 10) * w
      let lie = pulse(b.age, 24, 72, end - 60, end - 14) * w
      let sleep = pulse(b.age, 62, 100, end - 84, end - 50) * w
      let purr = sin(b.age * 0.070) * sleep
      shift += V(0, -0.355 * lie - 0.02 * front + 0.008 * purr, 0)
      hips.x += 0.08 * (front - lie)
      ribs.x += 0.16 * (front - lie) - 0.02 * purr
      throat += V(0.10 * lie + 0.36 * sleep, 0.20 * sleep, 0)
      face += V(0.10 - 0.02 * purr, 0.34, 0.16) * sleep
      tail += V(-1.15, 1.05, 0) * lie
      curl += 0.06 * lie
      fold += 0.35 * sleep
      fluff += 0.35 * sleep + 0.10 * purr
      fall = max(fall, lie)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Not even looking. It hops aside, spine arched, and hops back.
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let slip = pulse(b.age, 49, 85, 96, 138)
        track = moved
        track.y = 0.13 * (arc(hop) + arc(back))
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<4 {
          let late: Float = [0, 0.13, 0.05, 0.18][i]
          let u = phase(hop, late, late + 0.8), v = phase(back, 0.18 - late, 0.98 - late)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.18 * (arc(u) + arc(v))
        }
        hips.x += 0.14 * (arc(hop) + arc(back))
        ribs.x -= 0.10 * (arc(hop) + arc(back))
        hips.z += 0.08 * (arc(hop) - arc(back)) * (moved.x < 0 ? 1 : -1)
        throat.x -= 0.10 * slip
        face += V(-0.16, 0.34, 0.07) * slip
        tail += V(0.25, 0.45, 0) * slip
        bloom += 0.6 * slip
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
      let toss = pulse(t, 1, 7, 9, 20) * ease
      let shake = pulse(t, 17, 20, 25, 31) * ease * (b.knockout ? 0 : 1)
      // Halloween cat: back up, bristling, points flat before the blow.
      shift += V(0, 0.004, -0.035) * brace + V(-0.02, -0.06, -0.05) * blow
      shift.y -= 0.045 * press
      hips += V(0.17, 0.05, 0) * brace + V(0.12, 0.18, -0.08) * blow
      ribs += V(-0.13, -0.05, 0) * brace + V(-0.22, -0.26, 0.16) * blow + V(0.08, 0.05, 0) * press
      throat += V(0.22, 0, 0) * brace + V(-0.36, 0.22, 0) * toss
      face += V(-0.08, 0.02, 0) * brace + V(-0.34, 0.42, 0.33) * toss + V(0.16, -0.18, 0.09) * press
      // Then the whole coat is shaken straight again.
      face += V(0.10, 0, 0.17 * sin(t * 1.15)) * shake
      ribs.z += 0.05 * sin(t * 1.15 - 0.8) * shake
      fold += 0.55 * brace + 0.8 * blow + 0.6 * press
      fluff += 1.0 * brace + 0.7 * blow
      ring += blow + shake
      tail += V(0.34, 0, 0) * brace + V(-0.34, 0.5, 0) * toss
      bloom += 0.6 * brace - 0.5 * blow
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skip back to those
        // prints, hold them, then come home one diagonal at a time.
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
          let first = i == 0 || i == 3
          let u = phase(out, fore ? 0 : 0.18, fore ? 0.8 : 1)
          let v = phase(home, first ? 0 : 0.34, first ? 0.66 : 1)
          paw[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = ((fore ? 0.16 : 0.07) * arc(u) + 0.085 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.045 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { swoon(t) }
    }

    // A proper faint. One limp paw, a sway with the face to the sky, the
    // knees give and it rolls onto a hip, the tail settling last of all.
    mutating func swoon(_ t: Float) {
      let brow = pulse(t, 5, 11, 15, 22)
      let knees = smooth(t, 14, 26)
      let rump = smooth(t, 17, 31)
      let chin = smooth(t, 22, 35)
      let settle = smooth(t, 24, 42)
      let clear = smooth(t, 4, 16)
      paw[0] += V(-0.03, 0.50, 0.32) * brow
      shift += (V(-0.045 * brow, -0.03 - 0.17 * knees - 0.185 * rump, -0.05 * brow + 0.01) - shift) * clear
      hips += (V(-0.10 * brow + 0.16 * (knees - rump), 0.05, 0.34 * rump) - hips) * clear
      ribs += (V(-0.20 * brow + 0.24 * (knees - rump), 0.02, 0.30 * rump - 0.08 * brow) - ribs) * clear
      throat += (V(-0.26 * brow + 0.62 * chin, 0.22 * chin, 0.30 * chin) - throat) * clear
      face += (V(-0.34 * brow + 0.30 * chin, 0.14 * brow + 0.42 * chin, 0.26 * brow + 0.52 * chin) - face) * clear
      tail += (V(0.20 * brow - 1.35 * settle, 0.34 * settle, 0) - tail) * clear
      curl += (0.02 * settle - curl) * clear
      bloom += (0.6 * brow - 0.35 * settle - bloom) * clear
      fold += (0.65 * chin - fold) * clear
      fluff += (-0.1 * settle - fluff) * clear
      ring *= 1 - settle
      for i in 0..<4 { paw[i].x += (i < 2 ? 0.05 : 0.07) * rump }
      fall = max(fall, 0.35 * knees + 0.65 * rump)
    }

    // Over a beaten opponent it washes a paw. For the trainer it springs
    // straight up through a pirouette and lands sitting, tail in flower.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        crouch(pulse(t, 0, 7, 9, 16) * w)
        pirouette(phase(t, 12, 42), height: 0.40)
        crouch(0.75 * pulse(t, 38, 43, 44, 52) * w)
        let pose = smooth(t, 44, 62) * w
        perch(pose)
        throat.x -= 0.10 * pose
        face += V(-0.12, 0.10, 0.16) * pose
        paw[0] += V(0, 0.30, 0.10) * pulse(t, 50, 62, 90, 100) * w
        tail += V(0.62, -0.62, 0) * pose
        curl -= 0.30 * pose
        bloom += 1.2 * pose
        fluff += 0.8 * pose
        ring += pulse(t, 38, 43, 50, 66)
      } else {
        let wash = pulse(t, 6, 20, 46, 60) * w
        let lap = 0.5 - 0.5 * cos((t - 18) * 0.52)
        paw[0] += V(-0.04, 0.46 - 0.03 * lap, 0.31) * wash
        shift += V(-0.045, -0.018, -0.035) * wash
        ribs += V(-0.03, -0.03, -0.06) * wash
        throat.x += 0.36 * wash
        face += V(0.40 - 0.14 * lap, 0.06, 0.08) * wash
        tail += V(0.22, 0.34 * sin(t * 0.12), 0) * pulse(t, 2, 18, 50, 66) * w
        bloom += 0.7 * wash
      }
    }

    // Uncurl in the light, land on tiptoe, toss the points back.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      shift.y -= 0.10 * folded
      ribs.x += 0.12 * folded
      throat.x += 0.40 * folded
      face.x += 0.28 * folded
      tail += V(0.3, 0.6, 0) * folded
      curl += 0.25 * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.16 : 0.12) * folded
        paw[i].z += (i < 2 ? -0.05 : 0.09) * folded
      }
      crouch(1.0 * pulse(t, -5, 1, 2, settle))
      ring += pulse(t, -2, 2, 6, settle + 8)
      let proud = pulse(t, settle - 3, settle + 9, settle + 21, settle + 40)
      throat.x -= 0.12 * proud
      face += V(-0.14, 0.12, 0.13) * pulse(t, settle, settle + 7, settle + 12, settle + 26)
      tail += V(0.22, 0, 0) * proud
      bloom += 1.0 * proud
      fluff += 0.6 * proud
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // The performance as it stood some frames ago. Tail, points, ruff and
  // beads are driven by the difference between samples.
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
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      motion = b.missed ? 1 : (hold + (1 - hold) * smooth(b.impact, 0, 6)) * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        let down = smooth(b.impact, 0, 6)
        busy = max(busy, down)
        motion += (1 - motion) * down
        fadeLift = smooth(b.impact, 31, 44)
      } else if b.knockout {
        busy = max(busy, smooth(b.impact, 24, 34) * (1 - smooth(b.impact, 78, 90)))
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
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
          out.stance.throat.x += 0.35 * ball
          out.stance.face.x += 0.30 * ball
          out.stance.tail += V(0.45, 0.2, 0) * ball
          out.stance.curl += 0.22 * ball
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
          case .howl: out.stance.project(b, weight)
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
    guard joints.count == 50, joints[4].name == "Head", joints[12].name == "Petals",
      joints[14].name == "LHoodRoot", joints[32].name == "RHoodRoot", joints[49].name == "RFoot"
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
      frame = matrix_identity_float4x4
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
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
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

  // Circle of intersection of the two reach spheres. Project the pole into
  // that circle, and slide a deep elbow out around it above the grass.
  private static func hinge(
    _ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V, floor: Float = -.infinity
  ) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    var axis = radial / max(0.0001, length(radial))
    let along = (u * u - v * v + d * d) / (2 * d)
    let center = a + line * along
    let radius = sqrt(max(0, u * u - along * along))
    if center.y + axis.y * radius < floor {
      let vertical = up - line * line.y
      let slope = max(0.0001, length(vertical))
      let high = vertical / slope
      let side = cross(line, high)
      let rise = min(1, max(-1, (floor - center.y) / max(0.0001, radius * slope)))
      axis = high * rise + side * (sqrt(1 - rise * rise) * (side.x * pole.x < 0 ? -1 : 1))
    }
    return center + axis * radius
  }

  private static func solve(
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance, q = late.stance, r = later.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q, _ size: V = V(1, 1, 1)) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot), size)
    }
    attach(0, hips)
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, ribs)
    attach(3, simd_slerp(simd_slerp(ribs, throat, 0.6), head, 0.12))
    attach(4, head)

    // Loose parts answer changes of speed, not speed.
    let v0 = (p.track - q.track) / 4, v1 = (q.track - r.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 17))
    let rush = max(-1, min(1, v0.z * 13))
    let sink = v0.y + (p.shift.y - q.shift.y) / 4
    let bounce = max(-0.55, min(0.55, -sink * 12))
    let whip = (q.face - p.face) * angles
    let spin = near * max(-0.5, min(0.5, (q.whirl - p.whirl) * 0.7))

    // The hood is one heavy fold. It lags the skull a touch, and its points
    // lag the fold and carry the mood: up to listen, flat in a temper.
    let cap = head * turn(V(max(-0.05, min(0.05, 0.30 * whip.x - 0.04 * bounce)), 0.12 * whip.y, 0.14 * whip.z))
    attach(5, cap)
    for (k, s) in [(14, Float(1)), (32, Float(-1))] {
      let mine = s == near
      let ear = mine ? p.ears.x : p.ears.y
      let was = mine ? q.ears.x : q.ears.y
      let raise = max(-0.42, min(0.34, 0.30 * ear - 0.30 * p.fold - 0.34 * bounce + 0.30 * s * whip.z))
      let back = max(-0.30, min(0.50, 0.42 * p.fold + 0.20 * max(0, rush) + s * (0.40 * whip.y + 0.5 * spin) - 0.16 * ear))
      let root = cap * turn(V(0.20 * whip.x, s * 0.40 * back, s * 0.42 * raise))
      attach(k, root)
      let tip = root * turn(V(0.25 * whip.x - 0.10 * bounce, s * 0.55 * back, s * (0.55 * raise + 0.25 * (was - ear))))
      attach(k + 1, tip)
      // Three stiff tufts. They splay on a jolt and close when laid back.
      let splay = 0.30 * abs(bounce) + 0.16 * max(0, p.fluff) - 0.22 * max(0, p.fold)
      attach(k + 2, tip * turn(V(0, s * 0.3 * back, s * (splay + 0.35 * (was - ear)))))
      attach(k + 3, tip * turn(V(0, s * 0.35 * back, s * 0.3 * raise)))
      attach(k + 4, tip * turn(V(0, s * 0.3 * back, s * (0.3 * raise - 0.8 * splay))))
      attach(k + 5, head * turn(V(0.10 * bounce, s * 0.10 * max(0, rush),
        s * max(-0.16, min(0.18, 0.14 * p.fluff - 0.22 * bounce - 0.12 * p.fold)))))
    }

    // The ruff rides the ribs and only borrows a little from the throat.
    let puff = max(-0.1, min(1.4, p.fluff))
    let swell = 1 + 0.055 * puff
    let collar = simd_slerp(ribs, throat, 0.26 * (1 - p.fall)) * turn(V(0.10 * bounce - 0.06 * surge, 0, 0.10 * whip.z))
    attach(13, collar, V(repeating: 1 + 0.03 * puff))
    for (k, s) in [(20, Float(1)), (38, Float(-1))] {
      let flank = collar * turn(V(0.07 * bounce, s * (0.04 * puff) + 0.12 * whip.y, s * (0.05 * puff + 0.06 * bounce)))
      attach(k, flank, V(repeating: swell))
      let end = flank * turn(V(0.13 * bounce - 0.07 * surge, 0.10 * whip.y, 0))
      attach(k + 1, end, V(repeating: swell))
      // Beads on springy pins: a decaying jangle after every jolt.
      let mine: Float = s == near ? 0 : 1.7
      let jangle = max(0, min(1.3, p.ring))
      let a = now.clock * 0.94 + mine
      let sway = 0.55 * (q.ribs - p.ribs) * angles
      for n in 0...1 {
        let f = Float(n)
        attach(k + 2 + n, (n == 0 ? flank : end) * turn(V(
          0.20 * bounce, s * 0.10 * max(0, rush) + sway.y + 0.5 * spin + 0.10 * jangle * sin(a * 1.13 + f * 2.1),
          s * (0.42 * bounce + 0.13 * jangle * sin(a + f * 1.3)) + sway.z)))
      }
    }

    // Five links read successively older poses, so each gesture travels out
    // to the bloom. A curled tail tightens toward the end.
    let trail: [V] = [p.tail, p.tail + (q.tail - p.tail) * 0.55, q.tail, q.tail + (r.tail - q.tail) * 0.5, r.tail]
    let rolls: [Float] = [p.curl, (p.curl + q.curl) / 2, q.curl, (q.curl + r.curl) / 2, r.curl]
    let share: [V] = [V(0.42, 0.34, 0), V(0.24, 0.26, 0), V(0.16, 0.20, 0), V(0.11, 0.17, 0), V(0.07, 0.15, 0)]
    let coil: [Float] = [0.1, 0.6, 1.0, 1.25, 1.3]
    let haunch = (q.hips.y - p.hips.y) * 0.3
    // Sitting tips the rump down. The tail root stays closer to level.
    var link = simd_slerp(hips, Q(angle: 0, axis: up), min(1, 0.85 * p.sit))
    for i in 0..<5 {
      let a = trail[i] * share[i]
      let lash = Float(i + 1) * 0.045
      link = link * turn(V(a.x + coil[i] * rolls[i] + lash * bounce - 0.03 * surge,
        a.y + haunch * share[i].y + (near * spin) * lash * 1.6, 0) * angles)
      attach(6 + i, link)
    }
    let nod = simd_slerp(link, Q(angle: 0, axis: up), 0.12)
    attach(11, nod * turn(V(0.20 * bounce + 0.10 * (r.tail.x - q.tail.x), 0.22 * (r.tail.y - q.tail.y), 0) * angles))
    // Petals part or press together about the heart of the flower.
    let part = max(-0.45, min(1.25, 0.6 * p.bloom + 0.4 * q.bloom))
    attach(12, nod * turn(V(0.26 * bounce, 0.26 * (r.tail.y - q.tail.y), 0) * angles),
      V(1 + 0.62 * part, 1 - 0.10 * max(0, part), 1 + 0.62 * part))

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched forearms.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = (s > 0 ? 25 : 43) + (fore ? 0 : 3)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      // One hind foot, then the other, steps in under a lowering rump.
      let sit = fore ? p.sit : phase(p.sit, lead > 0 ? 0 : 0.4, lead > 0 ? 0.6 : 1)
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        let glide = min(0.5, max(-0.5, excursion.z))
        attach(limb - 1, ribs * turn(V(-0.28 * glide - 0.22 * max(0, p.paw[i].y), 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      // A dainty stance. Front paws nearly touch when it sits.
      let print = V(
        base.x + s * (fore ? -0.012 - 0.045 * sit + 0.055 * p.fall : 0.004 + 0.075 * p.fall + 0.07 * sit),
        base.y,
        base.z + (fore ? 0.026 * lead * (1 - sit) - 0.09 * sit : -0.018 - 0.034 * lead * (1 - sit) + 0.31 * sit))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      let height = max(0, p.paw[i].y) + (fore ? 0 : 0.055 * arc(sit))
      ankle.y = base.y + height
      ankle.z += p.fall * (fore ? 0.10 : 0.20)
      // A lifted paw hangs from the wrist and flattens before it lands.
      let trail = ankle.z - base.z
      let pitch = min(2.5 * height, max(-1.4 * height, min(1.15, 2.1 * height)
        - 1.3 * trail * smooth(height, 0, 0.1)))
      let toe = turn(V(pitch, 0.03 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.003
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.88)
      if height > 0 || length(flat) > total * 0.97 {
        ankle -= flat * (1 - span / max(length(flat), 0.00001))
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, toe))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 25 : 43
      let k = a + 3
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
      }
      let (wrist, hand) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      // Behind a planted arm, underneath a raised one, and never between.
      let reach = normalize(wrist - center - arm)
      let elbow = hinge(
        arm, wrist - center, upper, lower,
        cross(right, reach) + right * (s * (0.05 + 0.5 * p.fall)), floor: 0.085 - center.y)
      aim(a, a + 1, arm, elbow)
      aim(a + 1, a + 2, elbow, wrist - center)
      attach(a + 2, hand)

      // Digitigrade hind leg. A virtual hip-to-hock link shortens with
      // compression from its length at the bind; the stifle opens forward
      // of it and leaves the metatarsal to point down to the ball.
      let (landing, foot) = feet[i + 2]
      var heel = landing
      let hip = point(m[0], j[k].pivot)
      // A tucked foot stays clear of the belly when the rump drops on it.
      let room = 0.33 * (1 - max(p.sit, p.fall))
      let fold = length(heel - center - hip)
      if fold < room, heel.y > j[k + 3].pivot.y {
        let level = length((heel - center - hip) * V(1, 0, 1))
        heel.y = max(j[k + 3].pivot.y, center.y + hip.y - sqrt(max(0, room * room - level * level)))
      }
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let stand = length(j[k + 3].pivot - j[k].pivot)
      let bent = length(j[k + 2].pivot - j[k].pivot) + 0.62 * (d - stand)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.004, max(cannon - d + 0.004, max(0.10, bent))))
      var hock = hinge(
        hip, heel - center, virtual, cannon, V(s * (0.05 + 0.25 * p.fall), 0, -1), floor: 0.080 - center.y)
      // Sitting or lying, the whole metatarsal rests along the grass.
      let down = max(p.sit, p.fall)
      if down > 0 {
        let sole = heel - center
        let drop = 0.10 - heel.y
        let flat = yaw.act(V(s * 0.12, 0, -1))
        let lain = sole + normalize(flat) * sqrt(max(0, cannon * cannon - drop * drop)) + up * drop
        hock = sole + normalize(hock + (lain - hock) * down - sole) * cannon
        let gap = hock - hip
        let far = length(gap), limit = thigh + shin - 0.004
        if far > limit { hock = hinge(hip, sole, limit, cannon, hock - sole, floor: 0.07 - center.y) }
      }
      let bend = cross(hock - hip, right) + right * (s * (0.02 + 0.13 * p.fall + 0.08 * p.sit))
      let knee = hinge(hip, hock, thigh, shin, bend)
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, hock)
      aim(k + 2, k + 3, hock, heel - center)
      attach(k + 3, foot)
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
