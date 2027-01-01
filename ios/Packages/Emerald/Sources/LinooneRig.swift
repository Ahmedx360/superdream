import simd

// Regular #264, Emerald actor 289, on the 38 joint bind from skin264.
// Written in attack-lane coordinates (+X camera side, +Z opponent) and
// mirrored between the two sides, so the near paw always leads.
// Linoone only knows one line: the straight one. Long back wound like a
// spring, belly in the grass, then flat out. It never curves. It stops
// dead, sits up like a post to look, and lines up again.
enum LinooneRig {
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
    // Extra curl of the claws, near front then far front.
    var rake: [Float] = [0, 0]
    var shift = V(0, -0.050, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(-0.03, 0.01, 0)
    var ribs = V(0.03, -0.03, 0)
    var throat = V(-0.05, -0.02, 0)
    var face = V(0.05, 0.03, 0)
    var jaw: Float = 0
    // Root of the tail, and how much of a hook the outer links add.
    var tail = V(-0.05, 0, 0)
    var hook: Float = 0.07
    var ears: Float = 0  // laid back
    var flick: Float = 0  // near ear alone
    var ruff: Float = 0
    var fall: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 563)
      // Quick shallow breath, twice as fast as the big animals.
      let cycle = Float(tick % 79) / 79
      let breath = smooth(cycle, 0, 0.42) * (1 - smooth(cycle, 0.48, 0.97))
      let calm = 0.4 + 0.6 * quiet
      shift.y += 0.008 * breath * calm
      ribs.x -= 0.022 * breath * calm
      throat.x += 0.016 * breath * calm
      ruff += 0.10 * breath * calm

      // Reads the wind along the ground. Three sips, a pause, two more.
      let low = pulse(t, 40, 62, 128, 146) * quiet
      var sip: Float = 0
      for at in [Float(64), 74, 84, 106, 115] { sip += arc(phase(t, at, at + 8)) }
      sip *= quiet
      shift += V(0, -0.012, 0.020) * low
      throat += V(0.20, 0.08, 0) * low
      face += V(0.05 - 0.075 * sip, 0.06, 0) * low
      jaw += 0.02 * sip
      ears += 0.2 * low
      flick += quiet * (pulse(t, 22, 25, 26, 33) + 0.7 * pulse(t, 134, 137, 138, 146) + pulse(t, 498, 501, 502, 511))

      // Up on its haunches to see over the grass. Stops like a post, turns
      // the head in two clean jumps and drops again.
      let post = pulse(t, 176, 199, 292, 314) * quiet
      let look = pulse(t, 212, 218, 240, 246) - 0.8 * pulse(t, 252, 258, 280, 288)
      sit(0.92 * post, paws: pulse(t, 184, 205, 288, 306) * quiet)
      face += V(-0.03, -0.42, 0.05) * look * quiet
      throat.y -= 0.12 * look * quiet
      let land = pulse(t, 306, 316, 318, 334) * quiet
      shift.y -= 0.035 * land
      throat.x += 0.08 * land

      // Sets its feet for the start, one hind paw after the other, and the
      // haunches settle left and right over them.
      let set = pulse(t, 372, 394, 474, 496) * quiet
      wind(0.55 * set)
      let first = phase(t, 380, 394), second = phase(t, 398, 412)
      let undo = phase(t, 474, 486), redo = phase(t, 486, 498)
      paw[2] += V(0, 0.045 * (arc(first) + arc(undo)), -0.085 * (smooth(first, 0, 1) - smooth(undo, 0, 1))) * quiet
      paw[3] += V(0, 0.045 * (arc(second) + arc(redo)), -0.055 * (smooth(second, 0, 1) - smooth(redo, 0, 1))) * quiet
      // Load the planted hind paw before its mate lifts. The long brush
      // counters the turn through the same hip lag as the wiggle.
      let brace = (pulse(t, 393, 403, 406, 416) - pulse(t, 375, 384, 388, 397)) * quiet
      shift.x += 0.018 * brace
      hips.y += 0.030 * brace
      let wiggle = (pulse(t, 418, 425, 426, 434) - pulse(t, 427, 434, 435, 443) + pulse(t, 436, 443, 444, 453)) * quiet
      shift.x += 0.020 * wiggle
      hips += V(0, 0.07, 0.075) * wiggle
      tail.y -= 0.16 * wiggle
      // The tail sweeps the ground behind it now and then, never in time.
      tail.y += quiet * (0.20 * pulse(t, 146, 168, 172, 200) - 0.16 * pulse(t, 330, 352, 356, 384)
        + 0.18 * pulse(t, 516, 532, 536, 558))
    }

    // Wound up: chest on the ground, back humped over the hocks.
    mutating func wind(_ w: Float) {
      shift += V(0, -0.075, -0.080) * w
      hips.x -= 0.10 * w
      ribs.x += 0.20 * w
      throat.x += 0.01 * w
      face.x -= 0.10 * w
      ears += 0.7 * w
      tail.x += 0.16 * w
      ruff += 0.35 * w
    }

    // Upright on the hind feet, forepaws hanging, tail out flat as a prop.
    mutating func sit(_ w: Float, paws: Float) {
      shift += V(0, 0.050, -0.165) * w
      hips.x -= 1.02 * w
      ribs.x -= 1.30 * w
      throat.x -= 0.74 * w
      face.x -= 0.02 * w
      tail.x += 0.72 * w
      hook += 0.13 * w
      ears -= 0.35 * w
      paw[0] += V(-0.035, 0.560, -0.020) * paws
      paw[1] += V(0.035, 0.535, -0.045) * paws
    }

    // A straight run in whole strides. Hind feet drive, the back opens and
    // the forepaws reach; they plant, the back humps and the hind feet
    // swing through beneath it. Every print stays put until its own turn.
    mutating func run(to end: V, _ u: Float, strides: Int = 1, lift: Float = 0.07, power: Float = 1) {
      guard u > 0 else { return }
      let n = Float(strides)
      let ahead = end.z >= track.z
      let ease = strides == 1 ? smooth(u, 0, 1) : 0.45 * smooth(u, 0, 1) + 0.55 * u
      let from = track
      track += (end - from) * ease
      let clock = u * n
      var open: Float = 0, fold: Float = 0, fly: Float = 0
      for k in 0..<strides {
        let f = min(1, max(0, clock - Float(k)))
        open += pulse(f, 0.02, 0.26, 0.36, 0.58)
        fold += pulse(f, 0.46, 0.68, 0.76, 1)
        fly += arc(phase(f, 0.12, 0.62))
      }
      track.y += lift * 0.8 * fly
      for i in 0..<4 {
        let fore = (i < 2) == ahead
        let trail: Float = i.isMultiple(of: 2) ? 0 : 0.055
        let start: Float = (fore ? 0 : 0.34) + trail
        var gone: Float = 0, swing: Float = 0
        for k in 0..<strides {
          let a = phase(clock - Float(k), start, start + 0.56)
          gone += smooth(a, 0, 1)
          swing += arc(a)
        }
        paw[i] += (end - paw[i]) * (gone / n)
        paw[i].y += (lift + 0.055) * swing
        paw[i].z += (ahead ? 1 : -1) * 0.045 * swing
      }
      let p = power * (ahead ? 1 : -0.6)
      hips.x += (0.13 * open - 0.34 * fold) * p
      ribs.x += (-0.15 * open + 0.30 * fold) * p
      throat.x += (0.10 * open - 0.12 * fold) * p
      face.x += (0.04 * open - 0.14 * fold) * p
      shift.y += (0.055 * fold - 0.012 * open) * power
      tail.x += (-0.10 * open + 0.30 * fold) * p
      hook += (-0.05 * open + 0.06 * fold) * power
      ears += 0.8 * max(open, fold) * power
    }

    // Everything that touches. All of it starts from the same blocks and
    // the same dead straight run; teeth, claws and skull finish it.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      let t = b.performanceAge
      let h = b.missed ? -1 : b.impact
      let quick = b.move == .quickAttack || b.move == .pursuit || b.move == .aerialAce || b.move == .faintAttack
      let bite = b.move == .bite || b.move == .astonish || b.move == .knockOff
      let slam = b.move == .rockSmash || b.move == .strength || b.move == .brickBreak || b.move == .pound
        || b.move == .focusPunch || b.move == .armThrust || b.move == .counter
      let claws = b.move == .scratch || b.move == .cut || b.move == .furyCutter || b.move == .falseSwipe
        || b.move == .dragonClaw || b.move == .fakeOut
      var delay: Float = 4
      switch b.move {
      case .headbutt, .aerialAce, .doubleEdge: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash: delay = 8
      case .falseSwipe, .strength: delay = 5
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 4, delay + 14))
      let spring = phase(h, delay + 7, 32)
      let land = pulse(h, 27, 31, 32, 37)

      // On the blocks. One hind foot digs a hold, then nothing moves.
      let go: Float = quick ? (b.move == .pursuit ? 62 : 84) : 104
      let there: Float = quick ? go + 38 : 168
      let blocks = pulse(t, 8, quick ? 34 : 46, go - 2, go + 9) * before
      let dig = pulse(t, 22, 30, 32, 40) + pulse(t, 38, 46, 48, 56)
      wind(1.05 * blocks)
      paw[2] += V(0, 0.075, -0.075) * dig * before
      let shiver = sin(t * 1.35) * pulse(t, go - 34, go - 14, go - 5, go) * before
      hips.z += 0.012 * shiver
      tail.y += 0.03 * shiver

      let mark: Float = slam ? 0.66 : bite ? 0.62 : claws ? 0.60 : 0.50
      run(to: V(0, 0, mark), phase(t, go, there), strides: quick ? 1 : 2, lift: quick ? 0.055 : 0.075, power: quick ? 1.25 : 1)
      let hold = smooth(t, there - 22, there + 4) * before

      if bite {
        // Belly down, neck drawn in, then all of it at once like a snake.
        run(to: V(0, 0, 0.90), drive, lift: 0.045, power: 0.7)
        let tug = pulse(h, delay + 1, delay + 4, delay + 5, delay + 9) - 0.8 * pulse(h, delay + 6, delay + 9, delay + 10, delay + 15)
        wind(0.8 * hold)
        throat.x += -0.24 * hold + 0.10 * strike
        face.x += 0.12 * hold - 0.16 * strike
        jaw += 0.12 * hold + 0.42 * pulse(h, -1, 1, delay - 1, delay + 1)
        ribs.x -= 0.10 * strike
        shift.z += 0.07 * strike
        face += V(0, 0.34, 0.34) * tug
        throat.y += 0.16 * tug
        ruff += 0.6 * hold + 0.8 * strike
      } else if claws {
        // Rears out of the last stride and rakes, near paw then far, the
        // shoulders rolling through each one.
        run(to: V(0.01, 0, 0.80), drive, lift: 0.045, power: 0.4)
        let rising = b.move == .cut || b.move == .furyCutter
        let one = pulse(h, delay - 2, delay + 1, delay + 4, delay + 13)
        let two = pulse(h, delay + 2, delay + 6, delay + 8, delay + 16)
        let rear = max(0.92 * hold, pulse(h, -1, 1, delay + 5, delay + 17))
        hips.x -= 0.50 * rear
        ribs.x -= 0.76 * rear
        throat.x -= 0.26 * rear
        face.x += 0.16 * rear
        shift += V(0, 0.030, -0.050) * rear + V(0, 0, 0.09) * strike
        tail.x += 0.32 * rear
        let high: Float = rising ? 0.26 : 0.84
        paw[0] += V(0.05, high, 0.05) * hold
        paw[1] += V(0, 0.44, 0.04) * rear
        rake[0] -= 0.55 * hold
        paw[0] += V(-0.10, rising ? 0.80 : 0.44, 0.36) * one * rear
        rake[0] += 0.75 * one
        paw[1] += V(0.10, rising ? 0.34 : 0.10, 0.34) * two * rear
        rake[1] += 0.75 * two
        ribs += V(0.12, 0.20, 0.10) * hold + V(0.10, -0.42, -0.13) * one + V(0.10, 0.50, 0.14) * two
        face.y += 0.26 * one - 0.30 * two
        jaw += 0.20 * strike
        ruff += 0.5 * hold + 0.6 * strike
      } else if slam {
        // Stands to its full height and falls on both forepaws.
        run(to: V(0, 0, 0.84), drive, lift: 0.02, power: 0)
        let up = max(smooth(t, there - 6, there + 24) * before, pulse(h, -1, 0, delay * 0.15, delay))
        let down = smooth(h, delay * 0.15, delay) * (1 - smooth(h, delay + 7, delay + 16))
        sit(0.90 * up, paws: 0)
        for i in 0..<2 {
          paw[i] += V(0, 0.86, 0.06) * up + V(0, 0.11, 0.17) * down
          rake[i] += -0.5 * up + 0.5 * down
        }
        throat.x += 0.14 * up
        ribs.x += 0.20 * down
        hips.x += 0.10 * down
        throat.x += 0.16 * down
        shift += V(0, -0.06, 0.10) * down
        ruff += 0.6 * up + 0.6 * down
        jaw += 0.24 * down
      } else {
        // The arrow. Chin on the line, ears flat, tail straight behind; the
        // nose drops at the last step so the brow lands, and the whole back
        // concertinas into it.
        run(to: V(0, 0, 0.80), drive, lift: 0.04, power: 0.5)
        let crush = pulse(h, delay - 1, delay + 1, delay + 2, delay + 9)
        shift += V(0, -0.045, 0) * hold + V(0, -0.02, 0.10) * strike
        ribs.x += 0.05 * hold + 0.10 * strike
        throat.x += 0.10 * hold + 0.24 * strike
        face.x += 0.06 * hold + 0.30 * strike
        hips.x -= 0.26 * crush
        ribs.x += 0.16 * crush
        shift.y += 0.055 * crush
        tail.x += 0.42 * crush - 0.10 * hold
        hook += 0.16 * crush
        ears += 0.6 * hold + strike
        ruff += -0.2 * hold + 1.0 * crush
      }

      // Bounces straight back down its own line and skids onto the mark.
      run(to: .zero, spring, strides: 2, lift: 0.08, power: 0.9)
      wind(0.7 * land)
      let settle = pulse(h, 25, 31, 33, 38)
      shift.z += 0.02 * settle
      ruff += 0.4 * settle
      // No hit, no hold. It cannot turn at speed, so it overruns, brakes
      // with all four feet and hops back the way it came.
      let abort = b.missed ? phase(b.age, 100, 143) : phase(b.age, 211, 263)
      if b.missed {
        let brake = pulse(b.age, 72, 84, 92, 104)
        shift += V(0, -0.05, -0.08) * brake
        hips.x -= 0.16 * brake
        throat.x -= 0.10 * brake
        ears += 0.5 * brake
      }
      if abort > 0 && h < 0 {
        run(to: .zero, abort, strides: 2, lift: 0.06, power: 0.7)
      }
    }

    // Sand and mud. Digs like the badger it nearly is: forepaws in turn,
    // flinging it forward off the claws.
    mutating func scrabble(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end: Float = b.status ? b.statusDuration - 30 : 200
      let work = pulse(a, 14, 40, end - 34, end) * w
      wind(0.55 * work)
      throat.x += 0.20 * work
      face.x -= 0.06 * work
      let beat = max(0, a - 30) / 17
      for i in 0..<2 {
        let u = (beat + 0.5 * Float(i)).truncatingRemainder(dividingBy: 1)
        // Long pull along the ground, quick high return.
        let pull = 1 - 2 * smooth(u, 0, 0.60) + 2 * smooth(u, 0.60, 1)
        let clear = arc(phase(u, 0.60, 1))
        paw[i] += V(0, 0.004 + 0.13 * clear, 0.02 - 0.085 * pull) * work
        rake[i] += (0.40 * clear - 0.15) * work
        ribs.y += (i == 0 ? 0.05 : -0.05) * pull * work
        ribs.z += (i == 0 ? 0.035 : -0.035) * clear * work
      }
      tail.y += 0.10 * sin(beat * 2 * .pi) * work
      ears += 0.4 * work
    }

    // The burrow. Two strokes at the lip, then nose first like an otter.
    // The move owns the body from the plunge to the breach.
    mutating func burrow(_ b: BattleBeat, _ w: Float) {
      let a = b.performanceAge
      let work = pulse(a, 1, 9, 30, 42) * w
      shift += V(0, -0.055, 0) * work
      ribs.x += 0.20 * work
      throat.x += 0.26 * work
      for i in 0..<2 {
        let at: Float = i == 0 ? 2 : 9
        for k in 0..<3 {
          let u = phase(a, at + 13 * Float(k), at + 13 * Float(k) + 12)
          paw[i] += V(0, 0.12 * arc(phase(u, 0, 0.5)), 0.10 * arc(u)) * w
          rake[i] += 0.5 * arc(phase(u, 0.3, 1)) * w
        }
      }
      let dive = smooth(a, 28, 44) * w
      ears += dive
      hook -= 0.05 * dive
      tail.x -= 0.15 * dive
      let breach = pulse(b.impact, 0, 3, 10, 22)
      ribs.x -= 0.24 * breach
      throat.x -= 0.16 * breach
      jaw += 0.35 * breach
      for i in 0..<2 { paw[i] += V(0, 0.20, 0.12) * breach; rake[i] -= 0.4 * breach }
    }

    // Self-willed moves. It sits up and drums on its own belly, two and
    // two, then drops into the blocks again with the fur up.
    mutating func gather(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      let still = b.move == .calmMind || b.move == .meditate || b.move == .recover || b.move == .amnesia
        || b.move == .protect || b.move == .lightScreen || b.move == .reflect
      let up = pulse(a, 14, 44, end - 58, end - 32) * w
      wind(0.6 * pulse(a, 2, 12, 16, 30) * w)
      sit(0.95 * up, paws: up)
      if still {
        // Paws together, chin down, breath held.
        paw[0].x -= 0.06 * up
        paw[1].x += 0.06 * up
        face.x += 0.30 * up
      } else {
        let span = max(1, end - 62 - 50)
        let beat = min(4, max(0, (a - 50) / span * 4))
        let k = beat.truncatingRemainder(dividingBy: 1)
        let first = arc(phase(k, 0.02, 0.40)), second = arc(phase(k, 0.34, 0.72))
        for (i, tap) in [first, second].enumerated() {
          paw[i] += V(0, -0.02, 0.15) * tap * up
          rake[i] -= 0.4 * tap * up
        }
        let thump = max(pulse(k, 0.32, 0.40, 0.42, 0.56), pulse(k, 0.64, 0.72, 0.74, 0.92)) * up * (beat < 4 ? 1 : 0)
        ribs.x -= 0.035 * thump
        shift.y -= 0.010 * thump
        throat.x += 0.05 * thump
        face.x -= 0.14 * up
      }
      let drop = pulse(a, end - 40, end - 28, end - 24, end - 6) * w
      wind(0.8 * drop)
      ruff += 0.7 * up + 0.8 * drop
      tail.x += 0.10 * drop
    }

    // Weather. Up on the haunches with its nose in the wind, then down flat
    // as it breaks.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? 160 : 196
      let raise = pulse(a, 24, 58, end - 18, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 8, end + 32) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      wind(0.6 * pulse(a, 4, 16, 22, 38) * w)
      sit(0.90 * raise, paws: raise)
      face.x -= 0.34 * raise
      var sip: Float = 0
      for at in [Float(72), 82, 92, 116, 126] { sip += arc(phase(a, at, at + 8)) }
      face.x -= 0.06 * sip * raise
      ears += 0.35 * raise + 0.7 * drop
      ruff += 0.6 * raise + 0.9 * drop
      wind(0.9 * drop)
      tail.x += 0.22 * drop
    }

    // Beams, bolts, voice and stares. Claws in, weight back, then the long
    // neck shoots out along the line with the mouth open.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let voice = b.move == .growl || b.move == .roar || b.move == .screech || b.move == .supersonic
        || b.move == .howl
      let stare = b.move == .leer || b.move == .taunt || b.move == .attract || b.move == .hypnosis
        || b.move == .confuseRay || b.move == .thunderWave
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status ? 0 : pulse(b.impact, 0, 3, 9, 28)
      let out = max(min(1, max(0, b.force)) * w * (1 - 0.7 * load), shot)
      wind(0.9 * load)
      throat.x -= 0.18 * load
      face.x += 0.14 * load
      paw[0] += V(0.03, 0, 0.02) * max(load, out)
      paw[1] += V(-0.03, 0, -0.01) * max(load, out)
      shift += V(0, -0.050, 0.050) * out
      ribs.x += (stare ? 0.13 : -0.05) * out
      throat.x += (stare ? 0.16 : voice ? -0.20 : 0.02) * out
      face.x += (stare ? -0.14 : -0.12) * out
      if stare {
        // Tilts the head one way, then the other. Nothing else moves.
        let cock = pulse(a, 84, 94, 112, 120) - pulse(a, 116, 126, 146, 156)
        face.z += 0.24 * cock * w
        ears += 0.2 * out
      } else {
        jaw += (voice ? 0.46 : 0.36) * out
        let rasp = sin(a * 0.93) * out
        jaw += 0.035 * rasp
        ribs.x += 0.007 * rasp
        ears += 0.9 * out
      }
      ruff += 1.0 * out
      tail.x += 0.22 * out
      hook += 0.10 * out
    }

    // Treads the grass flat, folds up, chin along one wrist, tail let down
    // to one side.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let lie = pulse(b.age, 20, 66, end - 62, end - 16) * w
      let sleep = pulse(b.age, 60, 92, end - 80, end - 52) * w
      let knead = pulse(b.age, 6, 12, 26, 32) * w
      paw[0].y += 0.07 * arc(phase(b.age, 6, 18)) * knead
      paw[1].y += 0.07 * arc(phase(b.age, 17, 30)) * knead
      let snore = sin(b.age * 0.088) * sleep
      shift += V(0, -0.185 + 0.006 * snore, -0.01) * lie
      hips.x += 0.03 * lie
      ribs += V(0.02 - 0.018 * snore, 0.14, 0) * lie
      throat += V(0.13, 0.32, 0) * lie
      face += V(0.09 + 0.012 * snore, 0.30, 0.10) * sleep
      hips.y -= 0.12 * lie
      tail += V(-0.42, 0.62, 0) * lie
      hook -= 0.11 * lie
      ears += 0.5 * sleep
      fall = max(fall, lie)
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // One light sidestep, eyes following what went past.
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
        let side: Float = moved.x < 0 ? 1 : -1
        hips.z += 0.10 * (arc(hop) - arc(back)) * side
        // The front goes first and the long back whips over after it.
        let head = smooth(b.age, 49, 66) - smooth(b.age, 97, 114)
        let rump = smooth(b.age, 60, 84) - smooth(b.age, 110, 134)
        ribs.y -= 0.34 * (head - rump) * side
        hips.y -= 0.20 * (head - rump) * side
        shift.y += 0.030 * (arc(hop) + arc(back))
        throat.x -= 0.06 * slip
        face += V(0.04, 0.26 * side, 0.05) * slip
        tail.y += 0.42 * (head - rump) * side
        ears += 0.6 * slip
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
      // Flattens before it lands: belly down, ears down. The blow then runs
      // the length of the back, skull first and tail last.
      let lash = pulse(t, 4, 10, 13, 25) * ease
      wind(0.75 * brace)
      shift += V(-0.02, -0.035, -0.055) * blow
      shift.y -= 0.045 * press + 0.050 * gatherUp
      ribs += V(-0.20, -0.20, 0.15) * blow + V(0.13, 0.06, -0.05) * gatherUp + V(0.06, 0.05, 0) * press
      hips += V(-0.16, 0.16, -0.10) * blow + V(0.05, -0.12, 0.05) * lash
      throat += V(-0.30, 0.20, 0) * toss + V(0.16, -0.06, 0) * gatherUp + V(0.06, -0.10, 0) * press
      face += V(-0.24, 0.40, 0.32) * toss + V(0.12, -0.16, -0.13) * gatherUp + V(0.08, -0.12, 0.08) * press
      jaw += 0.42 * blow
      ears += 0.8 * blow + 0.7 * press
      ruff += 0.7 * blow - 0.3 * press
      tail += V(0.30, 0.30, 0) * blow + V(-0.14, -0.46, 0) * lash
      hook += 0.20 * lash
      // Until it is hit it only leans against the pressure. The paws are
      // locked, so the lean has to stay inside their reach.
      let lean = 0.08 / max(0.08, length(moved))
      track = moved * (b.status || h < 0 ? lean : lean + (1 - lean) * smooth(h, 0, 4))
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

    // Its legs just stop. Elbows slide out, the chest lands, the chin
    // bounces once and the tail comes down last, link by link.
    mutating func faint(_ t: Float) {
      let front = smooth(t, 7, 17)
      let rear = smooth(t, 13, 25)
      let chin = smooth(t, 12, 21)
      let bounce = arc(phase(t, 21, 28)) * (t < 28 ? 1 : 0)
      let limp = smooth(t, 18, 38)
      shift += (V(0.01, -0.105 * front - 0.105 * rear, 0.01) - shift) * front
      hips += (V(0.14 * (front - rear) + 0.015, 0.05, 0.05 * rear) - hips) * front
      ribs += (V(0.17 * (front - rear) + 0.015, 0.03, 0.04 * rear) - ribs) * front
      throat += (V(-0.10, 0.06, 0) - throat) * front * (1 - chin)
      throat += (V(0.115 - 0.05 * bounce, 0.14, 0.03) - throat) * chin
      face += (V(0.10 - 0.12 * bounce, 0.26, 0.10) - face) * chin
      jaw += (0.10 - jaw) * chin
      ears += (0.75 - ears) * front
      ruff += (-0.3 - ruff) * front
      tail += (V(-0.46, 0.22, 0) - tail) * limp
      hook += (-0.05 - hook) * limp
      for i in 0..<2 { rake[i] *= 1 - front }
      fall = max(fall, 0.45 * front + 0.55 * rear)
    }

    // Beside a beaten foe: up on the haunches, one look down, one look
    // round. For the trainer: a pounce on the spot, upright, both paws out.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let crouch = pulse(t, 0, 7, 9, 16) * w
        let up = pulse(t, 9, 22, 58, 74) * w
        let hop = arc(phase(t, 12, 26)) * w
        wind(1.1 * crouch)
        sit(1.02 * up, paws: up)
        track.y += 0.13 * hop
        for i in 0..<4 { paw[i].y += 0.13 * hop }
        // Boxes the air, near, far, near.
        for (at, i) in [(Float(26), 0), (35, 1), (44, 0)] {
          let jab = pulse(t, at, at + 4, at + 5, at + 11) * w
          paw[i] += V(0, 0.17, 0.17) * jab
          rake[i] -= 0.5 * jab
          ribs.y += (i == 0 ? -0.15 : 0.15) * jab
          jaw += 0.12 * jab
        }
        face.x -= 0.16 * up
        jaw += 0.30 * pulse(t, 20, 28, 48, 60) * w
        ruff += 0.9 * up
        tail.y += 0.24 * sin(t * 0.36) * up
      } else {
        let up = pulse(t, 4, 24, 44, 62) * w
        let down = pulse(t, 10, 17, 23, 28) * w
        let away = pulse(t, 27, 32, 42, 50) * w
        sit(0.85 * up, paws: up)
        face += V(0.30, 0.04, 0) * down + V(-0.06, -0.46, 0.06) * away
        flick += pulse(t, 34, 37, 38, 45) * w
        ruff += 0.5 * up
      }
    }

    // Out of the ball already running. Lands front feet first, back humped,
    // skids, and pops its head up.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let folded = 1 - smooth(t, -19, 0)
      hips.x -= 0.36 * folded
      ribs.x += 0.34 * folded
      throat.x += 0.10 * folded
      tail.x += 0.10 * folded
      ears += folded
      for i in 0..<4 {
        paw[i].y += 0.11 * folded
        paw[i].z += (i < 2 ? -0.07 : 0.12) * folded
      }
      let land = pulse(t, -5, 1, 2, settle)
      wind(1.0 * land)
      let alert = pulse(t, settle - 3, settle + 6, settle + 22, settle + 38)
      ribs.x -= 0.10 * alert
      throat.x -= 0.18 * alert
      face += V(0.05, -0.16, 0.06) * pulse(t, settle + 4, settle + 9, settle + 18, settle + 24)
      ears -= 0.3 * alert
      flick += pulse(t, settle + 12, settle + 15, settle + 16, settle + 23)
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The
  // ears, ruff and tail are driven by the difference between two samples.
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
    // long back a quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.40 * tanh(root.yaw * motion / 0.40)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig {
          out.submerged = true
          out.stance.burrow(b, weight)
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .sandAttack || b.move == .mudSlap || b.move == .mudSport {
          out.yaw = 0
          out.stance.scrabble(b, weight)
        } else if b.ranged || b.targetsSelf {
          // The shared shove becomes a lean over four locked paws.
          let lean = length(moved)
          out.stance.track = moved * (0.08 / max(0.08, lean))
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .blizzard, .fireBlast, .sheerCold:
            out.stance.portend(b, weight)
          case _ where b.targetsSelf:
            out.stance.gather(b, weight)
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
    return out
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 38, joints[7].name == "Tail1", joints[11].name == "Spine1",
      joints[11].parent == 0, joints[20].name == "Head", joints[32].name == "RShoulder"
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
    let throat = turn(p.throat * angles)
    let head = turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }
    // Three links share the bend of the back, so it bows instead of
    // breaking at the waist.
    attach(0, hips)
    attach(11, simd_slerp(hips, ribs, 0.42))
    attach(12, ribs)
    attach(19, simd_slerp(ribs, throat, 0.70))
    attach(20, simd_slerp(throat, head, 0.86))
    attach(21, simd_slerp(throat, head, 0.86) * turn(V(min(0.55, max(0, p.jaw)), 0, 0)))

    // Loose fur answers changes of speed, not speed.
    let v0 = (p.track - late.stance.track) / 4
    let v1 = (late.stance.track - later.stance.track) / 5
    let surge = max(-1, min(1, (v0.z - v1.z) * 17))
    let rush = max(-1, min(1, v0.z * 13))
    let sink = v0.y + (p.shift.y - late.stance.shift.y) / 4
    let bounce = max(-0.5, min(0.5, -sink * 11))
    let whip = (late.stance.face - p.face) * angles

    // Ears lie back along the skull, one can go alone.
    for (i, s) in [(22, Float(1)), (23, Float(-1))] {
      let pin = min(1.1, max(-0.4, p.ears)) + (s == near ? p.flick : 0.15 * p.flick)
      attach(i, m[20].rotation * turn(V(-0.62 * pin + 0.30 * bounce + 0.30 * whip.x, 0, -s * 0.16 * pin)))
    }
    // The dark sweeps of the mask and the pale ruff beneath them. Both are
    // rooted on the neck and may only open outward.
    let nape = simd_slerp(ribs, throat, 0.70)
    let flare = max(-0.35, min(1.6, p.ruff))
    for (i, s) in [(24, Float(1)), (28, Float(-1))] {
      let open = max(-0.05, 0.15 * flare - 0.10 * max(0, rush) + 0.16 * max(0, -surge) + 0.5 * s * whip.y)
      let flop = 0.20 * bounce + 0.10 * flare
      let sweep = nape * turn(V(flop, -s * open, 0))
      attach(i, sweep)
      attach(i + 1, sweep * turn(V(0.8 * flop, -s * (open + 0.05 * flare), 0)))
      let lower = nape * turn(V(0.7 * flop - 0.04 * flare, -s * 0.9 * open, 0))
      attach(i + 2, lower)
      attach(i + 3, lower * turn(V(0.7 * flop, -s * open, 0)))
    }

    // The tail is a third of the animal. Its root follows the hips, every
    // link after that is further behind them.
    let lag1 = late.stance, lag2 = later.stance
    let sway = V((lag1.tail.x - p.tail.x) + (lag1.hips.x - p.hips.x), (lag1.tail.y - p.tail.y) + (lag1.hips.y - p.hips.y), 0)
    let drag = V((lag2.tail.x - lag1.tail.x) + (lag2.hips.x - lag1.hips.x), (lag2.tail.y - lag1.tail.y) + (lag2.hips.y - lag1.hips.y), 0)
    func bent(_ a: V) -> Q {
      turn(V(max(-0.42, min(0.42, a.x)), max(-0.30, min(0.30, a.y)), 0) * angles)
    }
    let haul = 0.26 * bounce - 0.06 * surge
    // If the brush would be driven into the ground it bends up along its
    // whole length instead, the way a real one drags.
    func brush(_ rise: Float) -> [Q] {
      let one = hips * bent(V(0.55 * p.tail.x + 0.3 * haul + 0.4 * rise, 0.42 * p.tail.y, 0))
      let two = one * bent(V(0.30 * p.tail.x + 0.5 * p.hook + 0.24 * sway.x + haul + rise,
        0.26 * p.tail.y + 0.22 * sway.y, 0))
      let three = two * bent(V(0.15 * p.tail.x + 0.8 * p.hook + 0.30 * sway.x + 0.26 * drag.x + haul + rise,
        0.20 * p.tail.y + 0.26 * sway.y + 0.26 * drag.y, 0))
      let four = three * bent(V(p.hook + 0.20 * sway.x + 0.42 * drag.x + haul + rise,
        0.12 * p.tail.y + 0.18 * sway.y + 0.40 * drag.y, 0))
      return [one, two, three, four]
    }
    func clearance() -> Float {
      var low = point(m[10], V(0, 0.60, -1.24)).y
      for i in 8...10 { low = min(low, point(m[i], j[i].pivot).y - 0.135) }
      return low + p.shift.y + p.track.y
    }
    var rise: Float = 0
    for _ in 0..<4 {
      for (i, q) in brush(rise).enumerated() { attach(7 + i, q) }
      rise += max(0, 0.015 - clearance()) * 1.1
    }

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
      let limb = fore ? (s > 0 ? 14 : 33) : (s > 0 ? 1 : 4)
      let foot = limb + 2
      let base = j[foot].pivot
      let excursion = p.paw[i] - p.track * V(1, 0, 1)
      if fore {
        // The blade slides on the ribs and buys the forepaw some reach.
        let glide = min(0.45, max(-0.45, excursion.z))
        attach(limb - 1, ribs * turn(V(-0.75 * glide - 0.25 * min(0.6, max(0, p.paw[i].y)), 0, 0)))
      }
      let socket = point(m[j[limb].parent], j[limb].pivot)
      let print = V(
        base.x + s * (fore ? 0.006 + 0.105 * p.fall : 0.012 + 0.050 * p.fall),
        base.y, base.z + (fore ? 0.022 * lead : -0.014 - 0.030 * lead))
      let rest = print * V(1, 0, 1) + excursion * mirror * V(1, 0, 1)
      var ankle = yaw.act(rest)
      let height = max(0, p.paw[i].y)
      ankle.y = base.y + height
      ankle.z += p.fall * (fore ? 0.10 : 0.13)
      let air = smooth(height, 0, 0.12)
      // A lifted paw hangs from the wrist and flattens before it lands.
      let trail = ankle.z - base.z
      let pitch = min(2.0 * height, max(-1.2 * height, min(0.95, 1.9 * height) - 1.1 * trail * air))
        + (fore ? p.rake[i] * air : 0)
      let toe = turn(V(pitch - 0.10 * p.fall, 0.05 * s - now.yaw * (1 - air) + 0.35 * s * p.fall, 0))
      let a = length(j[limb + 1].pivot - j[limb].pivot)
      let b = length(j[limb + 2].pivot - j[limb + 1].pivot)
      let total = a + b - 0.004
      let flat = (ankle - socket - center) * V(1, 0, 1)
      if !fore && height > 0 {
        // Never let a flying hind foot stream out behind the rump.
        let back = ankle.z - socket.z - center.z
        ankle.z += air * max(0, -0.13 - back)
      }
      if height > 0 {
        // In the air the body leads and the paw may fall short.
        let d = ankle - socket - center
        let far = length(d)
        if far > total * 0.985 { ankle -= d * (air * (1 - total * 0.985 / far)) }
      }
      let run = min(length((ankle - socket - center) * V(1, 0, 1)), total * 0.985)
      if length(flat) > total * 0.985 && height <= 0 {
        ankle -= flat * (1 - total * 0.985 / length(flat))
      }
      let cap = ankle.y - socket.y + sqrt(total * total - run * run)
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, toe))
    }

    // The belly and the chin stop at the grass.
    var low: Float = .infinity
    for (i, spot) in [(0, V(0, 0.215, 0.05)), (12, V(0, 0.225, 0.42)), (20, V(0, 0.395, 1.02))] {
      low = min(low, point(m[i], spot).y)
    }
    center.y += max(0, 0.004 - low - center.y)

    // Hocks rest on the ground and hold the haunches up. Swinging them out
    // sideways to clear it instead would make them spin as it sits.
    for _ in 0..<5 {
      var sunk: Float = 0
      for i in 2..<4 {
        let s: Float = i == 2 ? near : -near
        let k = s > 0 ? 1 : 4
        let socket = point(m[j[k].parent], j[k].pivot)
        let a = length(j[k + 1].pivot - j[k].pivot)
        let b = length(j[k + 2].pivot - j[k + 1].pivot)
        let gap = feet[i].0 - center - socket
        let d = min(a + b - 0.0005, max(abs(a - b) + 0.004, length(gap)))
        let end = socket + gap * (d / max(0.0001, length(gap)))
        let hock = hinge(socket, end, a, b, V(s * 0.06, 0, -1))
        sunk = max(sunk, 0.150 - hock.y - center.y)
      }
      center.y += sunk * (1 - p.fall)
    }

    for i in 0..<4 {
      let s: Float = i.isMultiple(of: 2) ? near : -near
      let fore = i < 2
      let k = fore ? (s > 0 ? 14 : 33) : (s > 0 ? 1 : 4)
      func aim(_ link: Int, _ end: Int, _ start: V, _ target: V) {
        let u = j[end].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(target - start)), j[link].pivot, start)
      }
      let (ankle, foot) = feet[i]
      let socket = point(m[j[k].parent], j[k].pivot)
      let a = length(j[k + 1].pivot - j[k].pivot)
      let b = length(j[k + 2].pivot - j[k + 1].pivot)
      let target = ankle - center
      let gap = target - socket
      let d = min(a + b - 0.0005, max(abs(a - b) + 0.004, length(gap)))
      let end = socket + gap * (d / max(0.0001, length(gap)))
      // Elbows and hocks both fold backward, and out once it is lying down.
      let bend = hinge(socket, end, a, b, V(s * (0.06 + (fore ? 1.1 : 0.15) * p.fall), 0, -1), 
        floor: (fore ? 0.09 : 0.175 - 1.2 * (1 - smooth(p.fall, 0, 0.55))) - center.y)
      aim(k, k + 1, socket, bend)
      aim(k + 1, k + 2, bend, end)
      attach(k + 2, foot)
      if fore {
        let curl = max(0, p.rake[i]) * 0.5
        attach(k + 3, foot * turn(V(curl, 0, 0)))
        attach(k + 4, foot * turn(V(curl, 0, 0)))
      }
    }
    var base = frame
    base.columns.3 += frame * SIMD4(center, 0)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}

private extension simd_float4x4 {
  var rotation: simd_quatf { simd_quatf(self) }
}
