import simd

// Regular #359, Emerald actor 376, on the 49 joint bind from skin359.
// Body choreography is in attack-lane coordinates (+X camera side, +Z
// opponent) and mirrors between the two sides. The scythe does not: it
// grows from the right temple, so its strokes are written in model space.
// Absol is a sentinel. It holds still, moves once, and holds still again.
enum AbsolRig {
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
    // Body travel from the mark, and the prints it leaves behind. Near
    // front, far front, near rear, far rear. Paw y is clearance.
    var track = V.zero
    var paw = Array(repeating: V.zero, count: 4)
    var heading: Float = 0
    var shift = V(0, -0.024, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0.01, 0, 0)
    var ribs = V(-0.025, -0.03, 0)
    var throat = V(-0.03, -0.02, 0)
    var face = V(0.045, 0.05, 0)
    // The scythe stroke. Pitch, yaw and roll of the skull, never mirrored.
    // Positive yaw brings the blade forward, positive roll fells it.
    var sickle = V.zero
    var tail = V(-0.06, 0, 0)
    var flick = V.zero
    var bristle: Float = 0
    var gust: Float = 0
    var beard: Float = 0
    var fall: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 547)
      // Slow draw, held at the top. The rib cage does the work and the
      // chin gives a little against it.
      let cycle = Float(tick % 137) / 137
      let breath = smooth(cycle, 0, 0.38) * (1 - smooth(cycle, 0.50, 0.96))
      let calm = 0.35 + 0.65 * quiet
      shift.y += 0.013 * breath * calm
      ribs.x -= 0.031 * breath * calm
      throat.x += 0.021 * breath * calm
      bristle = 0.10 * breath * calm

      // It feels something beyond the clearing. The head comes up and
      // round to the horizon, then a gust arrives through the coat.
      let omen = pulse(t, 58, 97, 171, 193) * quiet
      let sense = pulse(t, 83, 118, 160, 187) * quiet
      gust = pulse(t, 98, 121, 150, 211) * quiet + 0.38 * pulse(t, 330, 352, 366, 409) * quiet
      throat += V(-0.15, -0.13, 0) * omen
      ribs.x -= 0.045 * omen
      face += V(-0.12, -0.47, 0.03) * omen + V(-0.05, -0.05, -0.045) * sense
      tail += V(0.20, 0, 0) * sense
      // Eyes back on the opponent, quicker than they left.
      let lock = pulse(t, 184, 197, 216, 262) * quiet
      face += V(0.10, 0.05, 0) * lock
      throat.x += 0.07 * lock

      // One placed step. The paw hangs before it chooses its ground.
      let poise = pulse(t, 288, 309, 338, 352) * quiet
      let step = pulse(t, 334, 352, 430, 451) * quiet
      let home = arc(phase(t, 430, 451)) * quiet
      paw[0] = V(0, 0.155 * poise + 0.05 * home, 0.035 * poise + 0.085 * step)
      shift += V(-0.030, 0.004, -0.012) * poise + V(-0.006, -0.007, 0.032) * step
      ribs += V(-0.025, 0.02, -0.035) * poise + V(0.025, -0.02, 0) * step
      throat.x += 0.09 * step
      face += V(0.03, 0.06, 0.02) * poise + V(-0.05, -0.05, 0) * step

      // The blade behind swings across like a held guard, once each way.
      tail.y += quiet * (0.29 * pulse(t, 236, 268, 292, 322) - 0.34 * pulse(t, 298, 328, 386, 424))
      flick.y += quiet * (0.10 * pulse(t, 262, 272, 274, 291) - 0.12 * pulse(t, 320, 331, 333, 350))
      // Toss the long lock clear of the eye.
      let toss = pulse(t, 470, 481, 484, 502) * quiet
      let shake = pulse(t, 460, 468, 470, 479) * quiet
      face += V(0.09, -0.08, -0.06) * shake + V(-0.17, 0.13, 0.12) * toss
      throat.x += 0.05 * shake - 0.06 * toss
    }

    mutating func coil(_ w: Float) {
      shift += V(-0.012, -0.098, -0.075) * w
      hips += V(-0.06, 0.05, 0) * w
      ribs += V(0.14, -0.06, -0.03) * w
      throat.x += 0.20 * w
      face.x -= 0.11 * w
      bristle += 0.45 * w
      tail += V(0.24, -0.12, 0) * w
    }

    // A cat's bound. The hocks drive first and the back opens like a
    // spring, the forepaws reach and land in turn, then the haunches
    // swing under the chest. Every paw leaves and lands on its own beat.
    mutating func bound(to end: V, _ u: Float, height: Float, stride: Float) {
      guard u > 0 else { return }
      let fly = arc(u)
      let blend = smooth(u, 0, 1)
      track += (end - track) * blend
      track.y += height * fly
      for i in 0..<4 {
        let fore = i < 2
        let lead: Float = i.isMultiple(of: 2) ? 1 : -1
        let delay: Float = fore ? 0.035 - 0.035 * lead : 0.165 + 0.03 * lead
        let a = phase(u, delay, delay + (fore ? 0.80 : 0.79))
        let swing = arc(a)
        paw[i] += (end - paw[i]) * smooth(a, 0, 1)
        paw[i].y += (height + (fore ? 0.16 : 0.10) * abs(stride)) * swing
        paw[i].z += ((fore ? 0.21 : -0.16) * stride + 0.045 * lead) * swing * (1 - 0.6 * a)
      }
      let power = min(1, abs(stride)) * (stride < 0 ? -1 : 1)
      let open = pulse(u, 0.02, 0.24, 0.36, 0.62) * power
      let fold = pulse(u, 0.50, 0.74, 0.80, 1) * power
      hips.x += -0.17 * open + 0.23 * fold
      ribs.x += -0.25 * open + 0.09 * fold
      throat.x += 0.10 * open - 0.13 * fold
      face.x += 0.14 * open - 0.12 * fold
      tail.x += -0.30 * open + 0.27 * fold
    }

    // Everything that touches. The two strokes of the scythe carry most of
    // them; teeth, shoulder and forepaw have their own approaches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let bite = b.move == .bite
      let slip = b.move == .quickAttack || b.move == .pursuit
      let dive = b.move == .aerialAce
      let paws = b.move == .rockSmash || b.move == .strength || b.move == .pound
      let ram = b.move == .tackle || b.move == .headbutt || b.move == .facade
      let rising = b.move == .cut || b.move == .furyCutter
      var delay: Float = 4
      switch b.move {
      case .headbutt: delay = 6
      case .facade, .furyCutter, .pursuit: delay = 7
      case .rockSmash: delay = 8
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 3, delay + 13))
      let release = delay + 5
      let spring = phase(h, release, 30)
      let land = pulse(h, 26, 31, 32, 37)

      if bite {
        // Low and level, then a short upward snap under the guard.
        let creep = phase(t, 40, 88)
        let ready = smooth(t, 60, 100) * before
        let wrench = pulse(h, 5, 10, 11, 18)
        coil(pulse(t, 5, 32, 40, 58) * before)
        bound(to: V(-0.07, 0, 0.58), creep, height: 0.10, stride: 0.70)
        bound(to: V(0.02, 0, 1.17), drive, height: 0.085, stride: 0.65)
        shift += V(0, -0.075, -0.02) * ready + V(0, -0.02, 0.09) * strike
        ribs += V(0.13, 0, 0) * ready + V(-0.02, -0.12, 0) * strike + V(-0.06, 0.15, 0) * wrench
        throat.x += 0.27 * ready + 0.10 * strike - 0.22 * wrench
        face += V(-0.19, 0.05, 0) * ready + V(-0.20, -0.06, -0.10) * strike
        face += V(0.10, 0.38, 0.27) * wrench
        bristle += 0.7 * ready + 0.8 * strike
        tail += V(0.30, -0.24, 0) * ready + V(0.12, 0.42, 0) * wrench
      } else if slip {
        // No announcement. Vanish off the line, be somewhere else, strike.
        let quick = b.move == .quickAttack
        let first = quick ? phase(t, 72, 101) : phase(t, 34, 70)
        let second = quick ? phase(t, 104, 133) : phase(t, 82, 116)
        coil(pulse(t, quick ? 52 : 8, quick ? 66 : 28, quick ? 72 : 34, quick ? 86 : 50) * before)
        bound(to: V(-0.43, 0, 0.45), first, height: 0.10, stride: 1.05)
        bound(to: V(0.26, 0, 0.86), second, height: 0.11, stride: 1.05)
        bound(to: V(0.05, 0, 1.22), drive, height: 0.06, stride: 0.75)
        let lean = arc(first) - arc(second)
        hips.z += 0.13 * lean
        ribs += V(0.06, -0.24, 0.17) * lean
        face.y += 0.22 * lean
        let ready = smooth(t, quick ? 118 : 100, quick ? 138 : 122) * before
        shift.y -= 0.055 * ready
        throat.x += 0.18 * ready
        sickle += V(0.05, -0.30, -0.18) * ready + V(0.30, 0.72, 0.42) * strike
        ribs += V(0.10, 0, 0) * ready + V(0.12, -0.10, 0) * strike
        bristle += 0.4 * ready + 0.6 * strike
        tail += V(0.18, 0.30, 0) * ready + V(-0.10, -0.55, 0) * strike
      } else if ram || paws {
        let run = phase(t, 96, 170)
        let hold = smooth(t, 104, 172) * before
        coil(pulse(t, 10, 66, 92, 116) * before)
        // Paw the turf once before it goes.
        let scrape = pulse(t, 28, 40, 43, 58) * before
        paw[0] += V(0, 0.09, 0.09) * scrape
        bound(to: V(0, 0, 0.90), run, height: 0.24, stride: 1.05)
        bound(to: V(0.03, 0, ram ? 1.12 : 0.98), drive, height: 0.07, stride: 0.5)
        if ram {
          // Brow down, blade laid back along the neck, shoulder through.
          shift += V(0, -0.055, 0) * hold + V(0, -0.02, 0.10) * strike
          ribs += V(0.08, 0.10, 0) * hold + V(0.11, -0.16, -0.10) * strike
          throat.x += 0.27 * hold + 0.30 * strike
          face.x += 0.16 * hold + 0.24 * strike
          sickle += V(0, -0.20, -0.12) * hold + V(0, -0.10, -0.10) * strike
        } else {
          // Rear over the hocks and bring one clawed forepaw down.
          let rear = smooth(t, 150, 190) * before
          let heave = max(rear, pulse(h, 0, 1, delay * 0.45, delay))
          shift += V(0, 0.02, -0.12) * heave + V(0, -0.05, 0.10) * strike
          hips.x += -0.44 * heave + 0.08 * strike
          ribs += V(-0.62, 0.05, 0) * heave + V(0.20, -0.16, -0.08) * strike
          throat.x += -0.24 * heave + 0.20 * strike
          face.x += 0.14 * heave + 0.12 * strike
          paw[0] += V(0.02, 0.60, 0.10) * heave + V(-0.03, 0.05, 0.16) * strike
          paw[1] += V(0, 0.36, -0.01) * heave
        }
        bristle += 0.5 * hold + 0.7 * strike
        tail.x += 0.32 * hold - 0.38 * strike
      } else {
        // The scythe. Draw the blade back past the far shoulder and carry
        // it there through one long leap. Nothing else moves while it
        // waits, then skull, ribs and tail all travel through the cut.
        let start: Float = dive ? 88 : 98
        let run = phase(t, start, 171)
        let draw = smooth(t, 14, 62) * before
        let hold = smooth(t, start + 8, 174) * before
        coil((0.42 * smooth(t, 18, 72) * (1 - smooth(t, start, start + 26))
          + 0.72 * pulse(t, start - 20, start - 3, start, start + 20)) * before)
        bound(to: V(-0.10, 0, 0.91), run, height: dive ? 0.62 : 0.34, stride: 1.12)
        bound(to: V(0.07, 0, 1.20), drive, height: 0.05, stride: 0.55)
        shift += V(0, -0.075, -0.03) * hold + V(0, -0.045, 0.085) * strike
        hips.y += 0.09 * hold - 0.17 * strike
        let through = smooth(h, 1, delay + 2) * (1 - smooth(h, delay + 5, delay + 17))
        if rising {
          // Edge low beside the forepaw, then an upward reaping stroke.
          ribs += V(0.13, 0.09, 0) * draw + V(-0.17, -0.12, 0) * strike
          throat.x += 0.42 * draw - 0.22 * strike
          face.x += 0.08 * draw - 0.10 * strike
          sickle += V(0.28, 0.66, 0.74) * draw * (1 - through) + V(-0.30, -0.30, -0.42) * through
          tail += V(0.42, 0.30, 0) * hold + V(-0.38, -0.52, 0) * through
        } else {
          ribs += V(-0.04, 0.14, 0) * draw + V(0.24, -0.18, 0) * strike
          throat.x += -0.10 * draw + 0.46 * strike
          face.x += -0.10 * draw + 0.16 * strike
          sickle += V(-0.20, -0.52, -0.50) * draw * (1 - through) + V(0.50, 1.02, 0.92) * through
          tail += V(-0.16, 0.44, 0) * hold + V(0.44, -0.70, 0) * through
        }
        // The tip of the tail closes the stroke a beat behind the horn.
        flick.y -= 0.24 * pulse(h, 2, delay + 3, delay + 5, delay + 14)
        bristle += 0.35 * draw + 0.8 * strike
      }
      bound(to: .zero, spring, height: 0.27, stride: -0.80)
      coil(0.62 * land)
      let settle = pulse(h, 24, 31, 32, 38)
      throat.x -= 0.09 * settle
      // No hit, no hold. Walk the approach back before the clock runs out.
      let abort = b.missed ? phase(b.age, 97, 144) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        bound(to: .zero, abort, height: 0.13, stride: -0.6)
        face.y += 0.26 * arc(abort)
      }
    }

    // Weather and foresight. It does not make the storm, it names it: chin
    // to the sky with one forepaw off the ground, then a stamp and a bow
    // that lays the blade along the lane.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let h = b.impact
      let end: Float = b.status ? 160 : 196
      let gather = pulse(a, 8, 52, 84, 104) * w
      let raise = pulse(a, 30, 78, end - 22, end) * w * (1 - smooth(h, 0, 5))
      let stamp = max(pulse(a, end - 14, end, end + 6, end + 28) * w * (h < 0 ? 1 : 0),
        pulse(h, 0, 5, 12, 30))
      shift += V(-0.03, 0.006, -0.065) * raise + V(0, -0.05, 0.045) * stamp
      hips.x += -0.035 * raise + 0.05 * stamp
      ribs += V(-0.13, 0, -0.03) * raise + V(0.12, 0, 0) * stamp
      throat.x += -0.28 * raise + 0.27 * stamp + 0.05 * gather
      face.x += -0.50 * raise + 0.15 * stamp
      sickle.z += -0.16 * raise + 0.22 * stamp
      sickle.y += 0.26 * stamp
      paw[0] += V(0, 0.20, 0.04) * raise * smooth(a, 44, 74)
      paw[0].z += 0.05 * stamp
      gust += 0.85 * raise
      bristle += 0.6 * raise + 0.75 * stamp
      tail += V(0.34, 0, 0) * raise + V(-0.18, 0, 0) * stamp
      flick.x += 0.10 * raise - 0.14 * stamp
    }

    // Still water. Square up, bow until the stone on the brow faces the
    // ground, let the coat rise by itself, and lift the head again.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      let bow = pulse(a, 10, 58, end - 92, end - 40) * w
      let rise = pulse(a, 62, 112, end - 70, end - 20) * w
      let awake = pulse(a, end - 62, end - 36, end - 26, end - 6) * w
      shift += V(0, -0.045, -0.02) * bow + V(0, 0.022, 0) * awake
      ribs.x += 0.07 * bow - 0.07 * awake
      throat.x += 0.34 * bow - 0.13 * awake
      face.x += 0.30 * bow - 0.10 * awake
      face.y -= 0.05 * bow
      bristle += 0.95 * rise
      gust += 0.40 * rise
      tail += V(0.40, 0, 0) * rise + V(-0.10, 0, 0) * bow
    }

    // Beams, bolts and stares. Forepaws spread, weight back against the
    // load, then the skull drives forward along the line and locks.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let stare = b.move == .leer
      let load = pulse(a, 8, 46, 62, 92) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      coil(0.8 * load)
      paw[0].x += 0.03 * max(load, out)
      paw[1].x -= 0.03 * max(load, out)
      sickle += V(-0.04, -0.27, -0.16) * load
      face.x -= 0.10 * load
      shift += V(0, -0.055, 0.055) * out
      ribs.x += 0.09 * out
      throat.x += (stare ? 0.33 : 0.21) * out
      face.x += (stare ? -0.06 : -0.13) * out
      face.y -= 0.05 * out
      sickle += V(0.03, 0.12, 0.09) * out
      bristle += 0.95 * out
      gust -= 0.5 * out * (stare ? 0.2 : 1)
      tail += V(0.42, 0, 0) * out
      // A voice shakes from the ribs up; a stare does not move at all.
      if b.move == .growl || b.move == .roar || b.move == .screech {
        let rasp = sin(a * 0.67) * out
        ribs.x += 0.012 * rasp
        face += V(0.018, 0.009, 0) * rasp
      }
    }

    // Lie down facing the opponent with the chin across one wrist.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let front = pulse(b.age, 14, 52, end - 48, end - 12) * w
      let lie = pulse(b.age, 24, 74, end - 62, end - 16) * w
      let sleep = pulse(b.age, 64, 100, end - 84, end - 52) * w
      let snore = sin(b.age * 0.070) * sleep
      shift += V(0, -0.40 * lie - 0.025 * front + 0.007 * snore, 0)
      hips.x += 0.10 * (front - lie)
      ribs.x += 0.16 * (front - lie) - 0.02 * snore
      throat.x += 0.16 * lie + 0.84 * sleep
      face += V(0.02 - 0.02 * snore, 0.20, 0) * sleep
      tail += V(-0.40, 0.45, 0) * lie
      beard = max(beard, 0.62 * lie + 0.38 * sleep)
      fall = max(fall, lie)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // One light sidestep, blade tilted out of the way, eyes following.
        let hop = phase(b.age, 49, 84), back = phase(b.age, 97, 138)
        let slip = pulse(b.age, 49, 85, 96, 138)
        track = moved
        track.y = 0.10 * (arc(hop) + arc(back))
        let far = V(moved.x < 0 ? -0.52 : 0.52, 0, 0)
        for i in 0..<4 {
          let late: Float = [0, 0.13, 0.05, 0.18][i]
          let u = phase(hop, late, late + 0.8), v = phase(back, 0.18 - late, 0.98 - late)
          paw[i] = far * (smooth(u, 0, 1) - smooth(v, 0, 1))
          paw[i].y = 0.15 * (arc(u) + arc(v))
        }
        hips.z += 0.08 * (arc(hop) - arc(back)) * (moved.x < 0 ? 1 : -1)
        ribs += V(0.02, 0.12, 0) * slip
        throat.x -= 0.07 * slip
        face += V(0.05, -0.32, 0.07) * slip
        tail.y += 0.45 * slip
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
      let gatherUp = pulse(t, 11, 18, 21, 31) * ease
      // It does not flinch early. Chin in, horn between it and the blow.
      shift += V(0, -0.038, -0.04) * brace + V(-0.03, -0.055, -0.055) * blow
      shift.y -= 0.04 * press + 0.07 * gatherUp
      hips += V(0.02, 0.05, 0) * brace + V(0.11, 0.16, -0.07) * blow
      ribs += V(0.05, -0.05, 0) * brace + V(-0.21, -0.24, 0.16) * blow + V(0.13, 0.05, -0.05) * gatherUp
      ribs += V(-0.07, 0.06, 0) * press
      throat += V(0.13, 0, 0) * brace + V(-0.36, 0.22, 0) * toss + V(0.27, -0.06, 0) * gatherUp
      face += V(-0.03, 0.02, 0) * brace + V(-0.31, 0.42, 0.33) * toss
      face += V(0.13, -0.14, -0.10) * gatherUp + V(0.12, -0.14, 0.09) * press
      sickle += V(0, 0.16, 0.05) * brace
      bristle += 0.5 * brace + 0.7 * blow
      beard += 0.24 * toss
      gust -= 0.6 * press
      tail += V(0.16, 0, 0) * brace + V(-0.34, 0.5, 0) * toss + V(0.22, -0.26, 0) * gatherUp
      track = moved
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Skid back to those
        // prints, hold them, then walk home one diagonal at a time.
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
          paw[i].y = ((fore ? 0.13 : 0.06) * arc(u) + 0.075 * arc(v)) * hop
        }
        let air = max(0, lift - 0.17) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.035 * arc(out) * hop + air
        for i in 0..<4 { paw[i].y += air }
        if b.knockout { track += (mark - track) * smooth(h, contact - 4, contact + 6) }
      }
      if b.knockout { faint(t) }
    }

    // The near knee goes and is caught. The head stays up longest, looks
    // for the opponent once, then the whole frame settles and the blade
    // comes to rest against the ground.
    mutating func faint(_ t: Float) {
      let buckle = pulse(t, 5, 11, 13, 19)
      let knees = smooth(t, 11, 24)
      let rump = smooth(t, 16, 30)
      let chin = smooth(t, 20, 33)
      let brush = smooth(t, 22, 39)
      shift += V(0.03, -0.10, 0.02) * buckle
      ribs += V(0.13, 0, 0.12) * buckle
      shift += (V(0.03, -0.20 * knees - 0.243 * rump, 0.02) - shift) * knees
      hips += (V(0.20 * (knees - rump), 0.06, 0.10 * rump) - hips) * knees
      ribs += (V(0.26 * (knees - rump) + 0.01, 0.02, 0.05 * rump) - ribs) * knees
      throat += (V(-0.12, 0.10, 0) - throat) * knees * (1 - chin)
      throat += (V(0.96, 0.16, 0) - throat) * chin
      face += (V(-0.05, 0.05, 0) - face) * knees * (1 - chin)
      face += (V(0.16, 0.28, 0) - face) * chin
      sickle += (V(0, 0.04, 0.17) * chin - sickle) * knees
      beard += (rump - beard) * knees
      bristle += (-0.15 - bristle) * knees
      gust *= 1 - knees
      tail += (V(-0.62, 0.34, 0) - tail) * brush
      flick += (V(0.02, 0.05, 0) * pulse(t, 34, 38, 39, 45) - flick) * brush
      fall = max(fall, 0.35 * knees + 0.65 * rump)
    }

    // Beside a beaten opponent it is already looking elsewhere. For the
    // trainer it rears once, blade to the sky, and bows as it comes down.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let crouch = pulse(t, 0, 8, 10, 17) * w
        let rear = pulse(t, 9, 23, 36, 49) * w
        let catchUp = pulse(t, 43, 49, 51, 61) * w
        let bow = pulse(t, 48, 57, 63, 78) * w
        coil(crouch)
        shift += V(0, 0.015, -0.155) * rear + V(0, -0.055, 0.01) * catchUp
        hips.x -= 0.68 * rear
        ribs.x += -0.80 * rear + 0.10 * catchUp
        throat.x += -0.36 * rear + 0.26 * bow
        face.x += -0.05 * rear + 0.16 * bow
        sickle += V(0, 0.10, -0.14) * rear + V(0, 0.10, 0.10) * bow
        // Forepaws tuck one after the other and land the same way.
        let near = pulse(t, 9, 21, 37, 50) * w, far = pulse(t, 11, 24, 34, 47) * w
        paw[0] += V(0, 0.66 + 0.06 * sin(t * 0.33), 0.03) * near
        paw[1] += V(0, 0.56 - 0.05 * sin(t * 0.33), 0.09) * far
        gust += 0.8 * rear
        bristle += 0.9 * rear + 0.4 * bow
        beard += 0.12 * rear
        tail += V(0.10, 0.18, 0) * rear + V(0.40, -0.25, 0) * bow
      } else {
        let rise = pulse(t, 2, 18, 44, 66) * w
        let away = pulse(t, 12, 29, 47, 70) * w
        let toss = pulse(t, 18, 26, 28, 39) * w
        let sheath = pulse(t, 6, 15, 17, 28) * w
        shift.y += 0.016 * rise
        ribs.x -= 0.075 * rise
        throat += V(-0.16, -0.05, 0) * rise
        face += V(-0.05, -0.42, 0) * away + V(-0.15, 0.05, 0.13) * toss
        paw[0] += V(0, 0.115, 0.03) * pulse(t, 14, 24, 40, 52) * w
        tail += V(0.14, 0.52, 0) * sheath + V(0.17, -0.30, 0) * away
        flick.y += 0.16 * sheath
        gust += 0.7 * away
        bristle += 0.4 * rise
      }
    }

    // Unfold behind the blade and land in a low bow.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      shift.y -= 0.10 * folded
      throat.x += 0.45 * folded
      face.x += 0.25 * folded
      sickle += V(0, 0.18, 0.20) * folded
      tail += V(-0.4, 0.4, 0) * folded
      for i in 0..<4 {
        paw[i].y += (i < 2 ? 0.15 : 0.11) * folded
        paw[i].z += (i < 2 ? -0.05 : 0.09) * folded
      }
      let land = pulse(t, -5, 1, 2, settle)
      coil(1.05 * land)
      throat.x += 0.12 * land
      let proud = pulse(t, settle - 3, settle + 9, settle + 21, settle + 40)
      throat.x -= 0.13 * proud
      face += V(-0.12, 0.08, 0.10) * pulse(t, settle, settle + 7, settle + 9, settle + 22)
      gust += 0.6 * proud
      bristle += 0.5 * proud
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The
  // coat, lock and tail are driven by the difference between two samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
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
    var busy = pulse(cheer, 0, 9, 60, 78)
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
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.clock = Float(max(0, event.tick))
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Four planted paws only allow the
    // spine a quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.40 * tanh(root.yaw * motion / 0.40)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || (b.move == .faintAttack && !b.missed) {
          // Out of sight underground, so the move owns the whole body.
          out.submerged = true
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.ranged || b.targetsSelf {
          out.stance.track = moved
          for i in 0..<4 { out.stance.paw[i] = moved * (i < 2 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .blizzard, .fireBlast, .sheerCold:
            out.stance.portend(b, weight)
          case _ where b.targetsSelf:
            out.stance.gatherSelf(b, weight)
          default:
            out.stance.project(b, weight)
          }
        } else {
          out.yaw = 0
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 68 : 30
          out.stance.celebrate(b.impact - start, 1 - smooth(cheer, 0, 8), jump: false)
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
      // The finish shot also turns and hops the root. Match it to undo it.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      let spin = 1.38 * (smooth(cheer, 4, 45) - smooth(cheer, 13, 39)) + 0.22 * spring
      out.root.tilt += 0.12 * (crouch - spring)
      out.root.lift += 0.28 * spring
      out.root.yaw -= spin
    }
    out.yaw -= actor * out.stance.heading
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 49, joints[15].name == "Tail", joints[16].name == "Spine1",
      joints[33].name == "Head", joints[41].name == "RShoulder", joints[48].name == "TailTip"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let later = sample(event, hero: hero, lag: 9)
    if now.cast {
      // A shove carries the forepaws. Hop them along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      for i in 0..<2 {
        let v = (now.stance.paw[i] - before.stance.paw[i]) * V(1, 0, 1)
        now.stance.paw[i].y += 0.075 * smooth(length(v), 0.002, 0.016)
      }
    }
    let mirror = V(near, 1, 1)
    let frame: M
    if now.submerged {
      // The burrow owns the body from the plunge to the breach.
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
      let level = unpitch * Q(angle: now.yaw - root.yaw, axis: up)
      frame = transform(
        level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now, late, later, near, frame)
  }

  private static func transform(_ q: Q, _ from: V, _ to: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(to - q.act(from), 1)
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
    let p = now.stance
    let angles = V(1, near, near)
    let mirror = V(near, 1, 1)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    // The neck takes up part of the stroke so the skull never snaps alone.
    let throat = turn(p.throat * angles + p.sickle * V(0.25, 0.38, 0.30))
    let head = turn(p.face * angles + p.sickle)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    attach(0, hips)
    attach(16, simd_slerp(hips, ribs, 0.5))
    attach(17, ribs)
    attach(25, simd_slerp(ribs, throat, 0.45))
    attach(26, throat)
    attach(33, head)

    // Loose hair answers changes of speed, not speed. One sample back for
    // the roots, two for the ends.
    let v0 = (p.track - late.stance.track) / 4
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 17))
    let rush = max(-1, min(1, v0.z * 13))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 4
    let bounce = max(-0.5, min(0.5, -sink * 11))
    let whip = (late.stance.face - p.face) * angles + (late.stance.sickle - p.sickle)
    let flare = max(-0.4, min(1.5, p.bristle))
    let gust = max(-1, min(1.1, p.gust))
    let clock = now.clock
    func flutter(_ i: Float) -> Float {
      // Two unequal ripples running from the throat back over the ruff.
      gust * (0.62 * sin(clock * 0.173 - i * 0.83) + 0.38 * sin(clock * 0.291 - i * 1.31))
    }

    // The breast hair hangs. Undo most of the neck's pitch and never let it
    // swing into the sternum. Lying down, it pools forward over the wrists.
    let pool = min(1, max(0, p.beard))
    let hang = simd_slerp(ribs, throat, 0.42 * (1 - pool))
    let swing = -0.17 * max(0, -surge) - 0.10 * abs(bounce) - 0.09 * flare
    var beard = hang * turn(V(min(0.04, swing * 0.55 - 0.03 * p.throat.x - 0.92 * pool), 0, 0.05 * flutter(0) + 0.10 * whip.y))
    attach(27, beard)
    for i in 1...3 {
      let k = Float(i)
      beard = beard * turn(V(
        min(0.03, swing * 0.40 - 0.17 * pool - 0.045 * max(0, gust) - 0.02 * flutter(k)), 0,
        0.062 * flutter(k) + 0.09 * whip.y))
      attach(27 + i, beard)
    }

    // Nape tufts lift first, side tufts open behind them.
    let nape = simd_slerp(ribs, throat, 0.62)
    let crest = nape * turn(V(0.19 * flare + 0.22 * bounce - 0.11 * rush + 0.08 * flutter(2), 0, 0))
    attach(31, crest)
    attach(32, crest * turn(V(0.16 * flare + 0.26 * bounce + 0.08 * flutter(3), 0, 0.04 * flutter(1))))
    for (k, s) in [(37, Float(1)), (39, Float(-1))] {
      let open = 0.15 * flare + 0.20 * abs(bounce) + 0.05 * max(0, flutter(1.4 + s * near))
      let tuft = simd_slerp(ribs, throat, 0.45) * turn(V(0.10 * bounce - 0.10 * rush, -s * 0.10 * flare, s * open))
      attach(k, tuft)
      attach(k + 1, tuft * turn(V(0.14 * bounce - 0.12 * rush + 0.06 * flutter(2.3 + s * near), -s * 0.08 * flare, s * open)))
    }

    // The long lock beside the cheek. Its outside is free, the inside is
    // the face, so it opens away from the skull and closes against it.
    let plumb = V(-0.24 * (p.face.x + p.sickle.x), 0, -0.24 * (p.face.z * near + p.sickle.z))
    let stream = V(0.22 * max(0, rush) - 0.24 * bounce + 0.55 * whip.x + 0.07 * flutter(0.6), 0,
      0.36 * whip.y + 0.34 * whip.z + 0.09 * abs(gust) + 0.05 * flutter(1.1))
    var lock = head
    for i in 0..<3 {
      let part = (plumb + stream) * [Float(0.24), 0.36, 0.40][i]
      lock = lock * turn(V(max(-0.22, min(0.24, part.x)), 0, max(i == 0 ? 0 : -0.03, min(0.26, part.z))))
      attach(34 + i, lock)
    }

    // A rigid blade on a muscular root. The outer half springs late.
    let tail = p.tail + (late.stance.tail - p.tail) * 0.30
    let wag = (late.stance.tail - p.tail) * 0.34 + p.flick
    let haunch = (late.stance.hips.y - p.hips.y) * 0.4
    let root = hips * turn(V(tail.x + 0.18 * bounce, tail.y + haunch, 0) * angles)
    attach(15, root)
    attach(48, root * turn(V(max(-0.22, min(0.22, wag.x + 0.24 * bounce)),
      max(-0.24, min(0.24, wag.y + haunch)), 0) * angles))

    // Lower the entire frame to the shortest available reach before
    // solving any one leg. No stretched forearms.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * mirror + up * p.track.y
    var feet = [(V, Q, Float)]()
    feet.reserveCapacity(4)
    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let lead = s * near
      let fore = i < 2
      let limb = fore ? (s > 0 ? 19 : 42) : (s > 0 ? 1 : 8)
      let foot = limb + (fore ? 2 : 3)
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        let glide = min(0.5, max(-0.5, excursion.z))
        attach(limb - 1, ribs * turn(V(-0.30 * glide - 0.25 * max(0, p.paw[i].y), 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        base.x + s * (fore ? 0.004 + 0.07 * p.fall : 0.008 + 0.10 * p.fall),
        base.y, base.z + (fore ? 0.030 * lead : -0.022 - 0.040 * lead))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      ankle.z += p.fall * (fore ? 0.16 : 0.25)
      // A lifted paw hangs from the wrist and flattens before it lands.
      let trail = ankle.z - base.z
      let pitch = min(2.5 * height, max(-1.4 * height, min(1.05, 1.9 * height)
        - 1.3 * trail * smooth(height, 0, 0.1)))
      let toe = turn(V(pitch, 0.05 * s - now.yaw * (1 - smooth(height, 0, 0.1)), 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let c = fore ? 0 : length(base - j[limb + 2].pivot)
      let total = a + b + c - 0.004
      let flat = (ankle - socket - center) * V(1, 0, 1)
      let span = min(length(flat), total * 0.88)
      if height > 0 || length(flat) > total * 0.97 {
        ankle -= flat * (1 - span / max(length(flat), 0.00001))
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.97)
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, toe, pitch))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let a = s > 0 ? 19 : 42
      let k = s > 0 ? 1 : 8
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) -> Q {
        let u = j[end].pivot - j[link].pivot
        let q = Q(from: normalize(u), to: normalize(target - start))
        m[link] = transform(q, j[link].pivot, start)
        return q
      }
      let (wrist, hand, fold) = feet[i]
      let arm = point(m[a - 1], j[a].pivot)
      let upper = length(j[a + 1].pivot - j[a].pivot)
      let lower = length(j[a + 2].pivot - j[a + 1].pivot)
      let elbow = hinge(
        arm, wrist - center, upper, lower, V(s * (0.02 + 0.5 * p.fall), 0, -1),
        floor: 0.10 - center.y)
      _ = aim(a, a + 1, arm, elbow)
      _ = aim(a + 1, a + 2, elbow, wrist - center)
      attach(a + 2, hand)
      for n in 3...5 { attach(a + n, hand * turn(V(-0.34 * fold, 0, 0))) }

      // Digitigrade hind leg. A virtual hip-to-hock link shortens with
      // compression from its length at the bind; the stifle opens forward
      // of it and leaves the metatarsal to point down to the ball.
      let (heel, foot, toe) = feet[i + 2]
      let hip = point(m[0], j[k].pivot)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let cannon = length(j[k + 3].pivot - j[k + 2].pivot)
      let d = length(heel - center - hip)
      let stand = length(j[k + 3].pivot - j[k].pivot)
      let bent = length(j[k + 2].pivot - j[k].pivot) + 0.74 * (d - stand)
      let virtual = min(thigh + shin - 0.002, max(d - cannon + 0.004, max(cannon - d + 0.004, max(0.09, bent))))
      let hock = hinge(hip, heel - center, virtual, cannon, V(s * 0.05, 0, -1))
      let bend = cross(hock - hip, right) + right * (s * (0.02 + 0.13 * p.fall))
      let knee = hinge(hip, hock, thigh, shin, bend)
      _ = aim(k, k + 1, hip, knee)
      _ = aim(k + 1, k + 2, knee, hock)
      _ = aim(k + 2, k + 3, hock, heel - center)
      attach(k + 3, foot)
      for n in 4...6 { attach(k + n, foot * turn(V(-0.34 * toe, 0, 0))) }
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
