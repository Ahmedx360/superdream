import simd

// Regular #63 (cartridge species 63, pack 63) on the fifty-seven joint
// skeleton that skin63 builds. Written in attack-lane coordinates (+X camera
// side, +Z opponent) and mirrored between the sides.
// Abra is asleep and stays asleep. It sits on its tail with its feet out,
// and whatever happens in the battle is something it dreams: it never takes
// a step, it is somewhere else. Distances are crossed by blinking out of the
// air and back into it, so nothing walks and nothing can slide.
enum AbraRig {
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

  // A whole turn taken off between two samples is no movement at all.
  private static func unwound(_ d: Float) -> Float { abs(d) > 4.9 ? remainder(d, 2 * .pi) : d }

  private static func arc(_ u: Float) -> Float { 4 * u * (1 - u) }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Frames between the HP write and the moment the strike arrives.
  private static func delay(_ move: BattleBeat.Move) -> Float {
    switch move {
    case .headbutt, .aerialAce, .spark, .vitalThrow: return 6
    case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick, .poisonSting: return 7
    case .rockSmash, .bide: return 8
    case .falseSwipe, .dragonClaw, .faintAttack: return 5
    case .scratch, .cut: return 3
    default: return 4
    }
  }

  // Limb directions in the chest frame, +X outward. The palm is a normal.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0
    var curl: Float = 0.2
    var spread: Float = 0

    // Asleep: hands hung over the knees, claws just closed.
    static let lap = Arm(upper: V(0.42, -0.78, 0.46), fore: V(0.02, -0.10, 1.0), palm: V(-0.15, -1, 0), wrist: 0.45, curl: 0.35)
    static let drift = Arm(upper: V(0.72, -0.52, 0.46), fore: V(0.34, 0.18, 0.92), palm: V(-0.1, -1, 0.1), wrist: 0.55, curl: 0.28, spread: 0.1)
    static let scratch = Arm(upper: V(0.66, -0.74, 0.12), fore: V(-0.66, -0.40, 0.64), palm: V(-0.4, 0.1, -1), wrist: 0.25, curl: 0.5)
    static let gather = Arm(upper: V(0.70, -0.62, 0.36), fore: V(-0.42, 0.10, 0.90), palm: V(-1, 0.1, 0.1), wrist: 0.10, curl: 0.45, spread: 0.25)
    static let push = Arm(upper: V(0.34, -0.02, 0.94), fore: V(0.04, 0.08, 1.0), palm: V(0, -0.6, 0.9), wrist: -1.05, curl: 0.12, spread: 0.35)
    static let temple = Arm(upper: V(0.84, 0.16, 0.52), fore: V(-0.36, 0.90, 0.16), palm: V(-1, 0, -0.1), wrist: 0.25, curl: 0.40, spread: 0.2)
    static let raise = Arm(upper: V(0.72, 0.62, 0.30), fore: V(0.22, 0.95, 0.20), palm: V(-0.1, 0.5, 0.9), wrist: -0.40, curl: 0.12, spread: 0.35)
    static let wide = Arm(upper: V(0.96, 0.16, 0.20), fore: V(0.82, 0.44, 0.36), palm: V(0, -0.2, 1), wrist: -0.20, curl: 0.12, spread: 0.35)
    static let cocked = Arm(upper: V(0.86, 0.34, -0.38), fore: V(0.26, 0.92, 0.28), palm: V(-0.1, 0, 1), wrist: -0.35, curl: 0.55, spread: 0.3)
    static let raked = Arm(upper: V(0.16, 0.06, 0.98), fore: V(-0.16, -0.04, 0.99), palm: V(-0.4, -1, 0), wrist: 0.25, curl: 0.40, spread: 0.3)
    static let swept = Arm(upper: V(-0.20, -0.36, 0.90), fore: V(-0.80, -0.44, 0.42), palm: V(-0.4, -0.4, -0.8), wrist: 0.35, curl: 0.6, spread: 0.1)
    static let fist = Arm(upper: V(0.70, -0.42, -0.58), fore: V(0.10, 0.12, 0.98), palm: V(-0.6, -0.8, 0), wrist: 0.05, curl: 1.25)
    static let jab = Arm(upper: V(0.12, 0.05, 0.99), fore: V(-0.05, 0.04, 1.0), palm: V(-0.2, -1, 0), wrist: 0, curl: 1.25)
    static let hug = Arm(upper: V(0.62, -0.60, 0.50), fore: V(-0.80, 0.30, 0.52), palm: V(-0.3, -0.3, -0.9), wrist: 0.20, curl: 0.35)
    static let limp = Arm(upper: V(0.42, -0.90, 0.10), fore: V(0.24, -0.95, 0.22), palm: V(-1, 0, -0.1), wrist: 0.35, curl: 0.35)
    static let flung = Arm(upper: V(0.86, 0.22, 0.46), fore: V(0.56, 0.36, 0.76), palm: V(0, -0.9, 0.3), wrist: -0.30, curl: 0.10, spread: 0.3)
    static let trail = Arm(upper: V(0.60, -0.36, -0.72), fore: V(0.40, -0.26, -0.86), palm: V(-0.9, -0.2, 0), wrist: 0.10, curl: 0.30)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
      curl += (b.curl - curl) * w
      spread += (b.spread - spread) * w
    }
  }

  private struct Leg {
    // Ankle from the hips' centre line and the seat's floor, +X outward.
    var at: V
    var toe: Float  // toes down
    var out: Float  // toes outward
    var claw: Float = 0

    static let sit = Leg(at: V(0.325, 0.135, 0.20), toe: 0, out: 0.34)
    static let hang = Leg(at: V(0.235, 0.03, 0.22), toe: 0.52, out: 0.20, claw: 0.20)
    static let tuck = Leg(at: V(0.20, 0.20, 0.25), toe: 0.20, out: 0.10, claw: 0.35)
    static let kick = Leg(at: V(0.13, 0.32, 0.47), toe: -1.15, out: 0.06, claw: -0.15)
    static let stream = Leg(at: V(0.18, 0.08, -0.40), toe: 1.45, out: 0.05, claw: 0.25)
    static let flail = Leg(at: V(0.32, 0.30, 0.38), toe: -0.55, out: 0.35, claw: -0.25)

    mutating func pull(_ b: Leg, _ w: Float) {
      at += (b.at - at) * w
      toe += (b.toe - toe) * w
      out += (b.out - out) * w
      claw += (b.claw - claw) * w
    }
  }

  private struct Stance {
    // Where it is, and how far its seat is off the ground.
    var track = V.zero
    var air: Float = 0
    var seat: Float = 0.285
    var shift = V.zero
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(-0.16, 0.10, 0)
    var ribs = V(0.10, 0.08, 0)
    var face = V(0.26, 0.10, 0.04)
    // The whole figure: spin about its middle, pitch and bank about a point.
    var spin: Float = 0
    var lean = SIMD2<Float>.zero
    var edge = V(0, 0.45, 0)
    var arm = [Arm.lap, Arm.lap]
    var leg = [Leg.sit, Leg.sit]
    // Heading off straight behind (toward the camera) and lift of the first
    // link, then what every further link adds.
    var tail = SIMD2<Float>(0.02, 0)
    var curl = SIMD2<Float>(0.24, 0)
    // Back and out, near ear then far.
    var ear = [SIMD2<Float>(0.06, 0.10), SIMD2<Float>(0.06, 0.10)]
    // Fierce or soft, pressed shut, raised.
    var lid = V(0, 0, 0)
    var jaw: Float = 0
    var breath: Float = 0
    // Out of this world, and the squash of coming back to it.
    var gone: Float = 0
    var pop: Float = 0
    var hops = 0
    // How far the tail has caught up with the swing it was trailing.
    var taut: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 1080)
      // Deep, slow, and the head goes down with every breath let out.
      let b = Float(tick % 180) / 180
      let inhale = smooth(b, 0, 0.40) * (1 - smooth(b, 0.48, 0.94))
      breath = inhale * (0.4 + 0.6 * quiet)
      ribs.x -= 0.045 * breath
      face.x -= 0.075 * breath
      seat += 0.006 * breath
      jaw += 0.10 * smooth(b, 0.44, 0.56) * (1 - smooth(b, 0.72, 0.94)) * quiet
      for i in 0..<2 { arm[i].fore.y += 0.035 * breath }

      // The head slides off to one side, a little at a time, until it wakes
      // itself almost, and is put back.
      let slip = (0.45 * smooth(t, 60, 110) + 0.55 * smooth(t, 176, 262)) * (1 - smooth(t, 274, 292)) * quiet
      face += V(0.10, 0.06, 0.30) * slip
      ribs += V(0.03, 0, 0.09) * slip
      let caught = pulse(t, 274, 284, 288, 322) * quiet
      face += V(-0.15, 0, -0.05) * caught
      ear[0].x -= 0.22 * caught
      ear[1].x -= 0.22 * caught
      lid.z += 0.5 * caught

      // The good part of the dream has no weight in it.
      let rise = smooth(t, 404, 520) * (1 - smooth(t, 668, 744)) * quiet
      let sway = sin((t - 404) * 0.047)
      float(0.20 * rise + 0.016 * sway * rise, rise)
      hips.x += 0.05 * sway * rise
      spin += 0.10 * sin((t - 404) * 0.024) * rise
      face += V(-0.16, 0, 0) * rise
      lid.x -= 0.25 * rise
      let touch = pulse(t, 734, 746, 749, 776) * quiet
      seat -= 0.022 * touch
      ribs.x += 0.07 * touch
      face.x += 0.10 * touch
      curl.y += 0.05 * pulse(t, 730, 742, 744, 764) * quiet

      // Scratches its stomach, three times, with great care.
      let itch = pulse(t, 850, 884, 960, 996) * quiet
      arm[0].pull(.scratch, itch)
      let rub = sin((t - 884) * 0.23) * pulse(t, 884, 894, 944, 956) * quiet
      arm[0].fore += V(0.05, 0.15, 0) * rub
      arm[0].curl += 0.18 * rub
      face += V(-0.05, 0.05, -0.08) * itch
      lid.y += 0.35 * itch

      // Ears stay on duty. One at a time, two flicks each.
      for (at, i) in [(Float(142), 0), (154, 0), (352, 1), (804, 1), (815, 1), (1030, 0)] {
        let flick = pulse(t, at, at + 3, at + 4, at + 11) * quiet
        ear[i] += SIMD2(0.30, 0.16) * flick
      }
      // The tip of the tail keeps its own slow time.
      tail.x += 0.05 * sin(t * (2 * .pi / 360)) * quiet
      curl.x += 0.035 * sin(t * (2 * .pi / 360) - 1.1) * quiet
    }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    mutating func legs(_ pose: Leg, _ w: Float) {
      leg[0].pull(pose, w)
      leg[1].pull(pose, w)
    }

    // Leave the ground. The feet follow late and the tail hangs.
    mutating func float(_ height: Float, _ w: Float) {
      air += height
      legs(.hang, w)
      arms(.drift, 0.75 * w)
      hips.x += 0.10 * w
      tail += SIMD2(-0.06, -0.34) * w
      curl += SIMD2(-0.05, 0.07) * w
    }

    // Folds up like a page and is unfolded elsewhere.
    mutating func blink(_ t: Float, _ out: Float, _ back: Float, to place: V, air height: Float) {
      guard t >= out else { return }
      gone = max(gone, smooth(t, out, out + 5) * (1 - smooth(t, back, back + 6)))
      if t >= out + 5 {
        track = place
        air = height
        hops += 1
      }
      pop += pulse(t, back + 3, back + 7, back + 8, back + 19)
    }

    // A body that weighs nothing still notices being thrown about.
    mutating func bob(_ t: Float, _ w: Float) {
      air += 0.018 * sin(t * 0.085) * w
      hips.x += 0.03 * sin(t * 0.085 - 0.9) * w
    }

    // Everything that touches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      // A miss is the same dream told faster, with nobody at the end of it.
      let t = b.missed ? b.age * 2.25 : b.performanceAge
      let h = b.missed ? (b.age >= 78 ? b.age - 78 : -1) : b.impact
      let delay = AbraRig.delay(b.move)
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let live: Float = h < 0 ? 1 : 1 - snap
      let load = smooth(t, 128, 172) * live
      let strike = snap * (1 - smooth(h, delay + 6, delay + 13))
      let jar = pulse(h, delay, delay + 1.5, delay + 3, delay + 9)
      let gone = h >= delay + 17
      let lost = h < 0 && !b.missed && b.age >= 219

      // Rises out of its seat still sleeping, ears first.
      let stir = pulse(t, 4, 26, 52, 60)
      for i in 0..<2 { ear[i].x -= 0.26 * stir }
      lid.x += 0.5 * smooth(t, 10, 40) * (gone || lost ? 0 : 1)
      if !gone && !lost {
        float(0, smooth(t, 14, 48))
        air = 0.26 * smooth(t, 14, 54)
        bob(t, smooth(t, 14, 54))
        hips.x -= 0.10 * smooth(t, 14, 54)
        ribs.x -= 0.06 * stir
        face.x -= 0.20 * smooth(t, 14, 54)
      }

      // Where it waits, where it lands the blow, and with what.
      enum Tool { case tail, crown, claw, fist, feet, drop }
      let tool: Tool
      switch b.move {
      case .tackle, .headbutt, .quickAttack, .doubleEdge, .facade, .bite, .astonish, .peck, .spark, .outrage, .flail, .aerialAce:
        tool = .crown
      case .scratch, .cut, .furyCutter, .falseSwipe, .knockOff, .pursuit, .dragonClaw, .karateChop, .leafBlade:
        tool = .claw
      case .focusPunch, .rockSmash, .brickBreak, .skyUppercut, .counter, .armThrust, .vitalThrow, .strength, .fakeOut:
        tool = .fist
      case .lowKick, .doubleKick: tool = .feet
      case .stomp, .bodySlam: tool = .drop
      default: tool = .tail
      }
      let stand: Float, hit: Float, high: Float, low: Float
      switch tool {
      case .tail: (stand, hit, high, low) = (0.60, 0.67, 0.34, 0.26)
      case .crown: (stand, hit, high, low) = (0.72, 1.52, 0.42, 0.34)
      case .claw: (stand, hit, high, low) = (0.98, 1.34, 0.34, 0.28)
      case .fist: (stand, hit, high, low) = (0.92, 1.30, 0.30, 0.26)
      case .feet: (stand, hit, high, low) = (0.90, 1.42, 0.30, 0.26)
      case .drop: (stand, hit, high, low) = (1.00, 1.24, 0.98, 0.32)
      }
      if !gone && !lost {
        blink(t, 60, 72, to: V(0.62, 0, 0.42), air: 0.50)
        if t >= 65 && t < 113 { bob(t, 1); face.y -= 0.25; spin += 0.25 * smooth(t, 72, 112) }
        blink(t, 108, 120, to: V(0, 0, stand), air: high)
        if t >= 113 { bob(t, live) }
        if h >= 0 {
          // However early the damage came, it is here by the time it counts.
          track += (V(0, 0, hit) - track) * drive
          air += (low - air) * drive
          self.gone *= 1 - smooth(h, 0, 2)
        }
        tail.x *= 1 - max(load, snap)
        curl.x *= 1 - max(load, snap)

        switch tool {
        case .tail:
          // Winds itself up and lets the heaviest thing it owns go round.
          spin -= 0.95 * load
          spin += .pi * drive + 0.85 * .pi * smooth(h, delay, delay + 13) * snap
          taut = smooth(h, 1, delay) * (1 - smooth(h, delay + 1, delay + 8))
          tail.y += 0.46 * max(load, snap)
          curl.y -= 0.045 * max(load, snap)
          curl.x -= 0.10 * load
          curl.x += 0.10 * smooth(h, delay, delay + 4) * strike - 0.14 * smooth(h, delay, delay + 8)
          arms(.hug, load)
          arms(.wide, snap)
          legs(.tuck, max(load, snap))
          ribs += V(0.12, -0.22, 0) * load
          ribs.y += 0.20 * strike
          face.y += 0.30 * load
        case .crown:
          // Pitches over backwards, thinks about it, and falls the other way.
          lean.x -= 0.42 * load
          lean.x += 1.02 * strike
          hips.x += 0.16 * strike
          ribs.x += 0.20 * strike - 0.14 * load
          face.x += 0.06 * strike - 0.10 * load
          arms(.hug, load)
          arms(.trail, snap)
          legs(.tuck, load)
          legs(.stream, strike)
          tail.y += 0.42 * load - 0.10 * strike
          curl.y += 0.05 * load
          for i in 0..<2 { ear[i].x += 0.60 * max(load, strike) }
          track.z -= 0.26 * smooth(h, delay + 2, delay + 12)
          lean.x -= 0.30 * smooth(h, delay + 3, delay + 14)
        case .claw:
          arm[0].pull(.cocked, load)
          arm[1].pull(.gather, max(load, strike))
          ribs += V(-0.06, 0.55, 0) * load
          hips.y += 0.25 * load
          face.y -= 0.45 * load
          let across = smooth(h, delay - 1, delay + 5)
          arm[0].pull(.raked, snap)
          arm[0].pull(.swept, across)
          ribs += V(0.18, -0.34, 0) * strike + V(0.04, -0.42, 0) * across
          hips.y -= 0.26 * strike
          face.y += 0.30 * strike
          tail.x += 0.50 * load - 0.55 * strike
          curl.x += 0.10 * load - 0.10 * strike
        case .fist:
          let uppercut = b.move == .skyUppercut
          let both = b.move == .strength || b.move == .vitalThrow || b.move == .fakeOut
          let chop = b.move == .brickBreak || b.move == .rockSmash
          for i in 0..<(both ? 2 : 1) {
            arm[i].pull(chop ? .cocked : both ? .gather : .fist, load)
            arm[i].pull(both ? .push : .jab, snap)
            if uppercut { arm[i].upper.y += 0.60 * strike; arm[i].fore.y += 1.1 * strike }
            if chop { arm[i].palm = arm[i].palm + (V(-1, 0, 0) - arm[i].palm) * snap; arm[i].curl *= 1 - 0.9 * snap }
          }
          if !both { arm[1].pull(.gather, max(load, strike)) }
          let coil: Float = both ? 0.10 : 1
          ribs += V(0.02, 0.60 * coil, 0) * load
          hips.y += 0.26 * coil * load
          face.y -= 0.48 * coil * load
          ribs += V(uppercut ? -0.16 : 0.16, -0.50 * coil, 0) * strike
          hips.y -= 0.24 * coil * strike
          face.y += 0.36 * coil * strike
          air += (uppercut ? 0.20 : 0) * strike - (chop ? 0.06 : 0) * strike
          tail.x += 0.45 * coil * (load - strike)
          if both { lean.x -= 0.14 * load; lean.x += 0.16 * strike }
        case .feet:
          // Sits back on nothing and uses both heels.
          lean.x -= 0.24 * load + 0.52 * strike
          legs(.tuck, load)
          legs(.kick, snap)
          leg[1].at.y -= b.move == .doubleKick ? 0.10 * strike : 0
          arms(.gather, load)
          arms(.flung, strike)
          ribs.x += 0.16 * load + 0.24 * strike
          face.x += 0.20 * strike
          tail.y += 0.10 * strike
        case .drop:
          // High above them. The dream lets go.
          lean.x -= 0.10 * load
          legs(.tuck, load)
          legs(.kick, 0.85 * snap)
          for i in 0..<2 { leg[i].at.y -= 0.16 * snap }
          lean.x -= 0.16 * strike
          arms(.hug, load)
          arms(.raise, snap)
          tail.y += 0.90 * strike
          curl.y += 0.06 * strike
          air += 0.18 * arc(phase(h, delay + 2, delay + 16))
        }
        seat += 0.02 * jar
        ribs.x += 0.10 * jar
        face.x += 0.12 * jar
        for i in 0..<2 { ear[i].x += 0.35 * jar }
        lid += V(0.3, 0.8, 0) * strike
        lid.x += 0.4 * load
        jaw += 0.30 * jar
        blink(h, delay + 11, delay + 20, to: .zero, air: 0.20)
        blink(b.missed || h >= 0 ? -1 : b.age, 214, 224, to: .zero, air: 0.20)
      } else {
        // Back where it was. It settles as if it had never been away.
        let u = lost ? b.age - 219 : h - (delay + 17)
        let back: Float = 3
        self.gone = 1 - smooth(u, back, back + 6)
        pop += pulse(u, back + 3, back + 7, back + 8, back + 19)
        hops = 3
        land(u, from: 0.16, over: lost ? 26 : 37 - delay - 17 - 1, start: back)
        if b.missed {
          // Something was supposed to be there.
          let puzzled = pulse(u, 12, 20, 28, 42)
          face += V(-0.18, 0.18, 0.26) * puzzled
          ear[0].x -= 0.25 * puzzled
          ear[1] += SIMD2(0.30, 0.25) * puzzled
          lid.z += 0.6 * puzzled
        }
      }
    }

    // Comes down onto the seat from a small height and gives a little.
    mutating func land(_ u: Float, from height: Float, over span: Float, start: Float = 0) {
      let fall = phase(u, start, start + span * 0.62)
      let left = 1 - fall * fall
      float(height * left, 0)
      let w = smooth(left, 0.05, 0.9)
      legs(.hang, 0.7 * w)
      arms(.drift, 0.8 * w)
      curl.y += 0.05 * w
      let give = pulse(u, start + span * 0.56, start + span * 0.70, start + span * 0.74, start + span + 2)
      seat -= 0.026 * give
      ribs.x += 0.08 * give
      face.x += 0.12 * give
      for i in 0..<2 { arm[i].fore.y -= 0.12 * give; ear[i].x += 0.18 * give }
    }

    // Psychic and everything of the mind. The higher it goes the stiller it
    // gets, until the ears shake.
    mutating func mesmer(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.status ? -1 : b.impact
      let end: Float = b.status ? b.statusDuration - 58 : 216
      let live = 1 - smooth(h, 0, 5)
      let rise = pulse(a, 8, 62, end, end + 34) * w
      let think = pulse(a, 20, 58, end - 4, end + 24) * w * live
      let on = (b.status ? pulse(a, 62, 92, end - 26, end) : smooth(a, 66, 120)) * w * live
      let hit = pulse(h, 0, 4, 13, 30)
      float(0.30 * max(rise, hit), max(rise, hit))
      bob(a, rise)
      arms(.temple, think)
      ribs.x -= 0.12 * think
      face += V(-0.24, -0.08, -0.04) * think
      // The strain is a tremor, not a dance.
      let shake = sin(a * 1.15) * on
      face.z += 0.012 * shake
      hips.z += 0.008 * shake
      for i in 0..<2 {
        ear[i] += SIMD2(0.18 + 0.05 * shake, 0.22) * on
        arm[i].spread += 0.25 * on
        arm[i].curl += 0.05 * shake
      }
      lid += V(0.9, 0.5, 0) * think
      tail.y += 0.30 * on
      curl += SIMD2(-0.03, 0.10) * on
      legs(.tuck, 0.8 * on)
      if b.status {
        // Hands leave the temples and weave it across to the other side.
        let give = pulse(a, 84, 108, end - 30, end - 4) * w
        arm[0].pull(.push, 0.85 * give)
        arm[1].pull(.push, 0.85 * give)
        let wave = (a - 84) * 0.115
        for i in 0..<2 {
          let s: Float = i == 0 ? 0 : .pi
          arm[i].fore += V(0.16 * sin(wave + s), 0.24 * cos(wave + s), 0) * give
        }
        ribs.z += 0.05 * sin(wave) * give
        face.z -= 0.09 * sin(wave - 0.5) * give
      }
      arms(.push, hit)
      ribs.x += 0.26 * hit
      face.x += 0.10 * hit
      shift.z += 0.10 * hit - 0.10 * pulse(h, 3, 9, 14, 32)
      lid += V(0.9, 0.7, 0) * hit
      tail.y += 0.35 * hit
    }

    // Anything sent down the lane, rolled up out of the lap.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      let load = pulse(a, 10, 46, 62, 84) * w
      let on = b.status ? min(1, max(0, b.force)) * w : pulse(a, 64, 86, 204, 250) * w * (b.impact < 0 ? 1 : 0)
      let out = max(on, shot)
      let rise = max(pulse(a, 8, 50, 214, 252) * w, shot)
      float(0.17 * rise, rise)
      bob(a, 0.7 * rise)
      switch b.move {
      case .absorb, .megaDrain, .gigaDrain, .painSplit:
        let gulp = b.move == .absorb ? b.restore * w : pulse(b.impact, 2, 10, 14, 30)
        let pull = max(b.move == .absorb ? b.force * w : out, 0) * (1 - gulp)
        arms(.push, pull)
        let draw = sin(a * 0.16)
        for i in 0..<2 { arm[i].curl += (0.25 + 0.25 * draw) * pull; arm[i].fore.y += 0.06 * draw * pull }
        ribs.x += 0.12 * pull
        jaw += 0.55 * pull
        arms(.hug, gulp)
        breath += 1.6 * gulp
        ribs.x -= 0.24 * gulp
        face.x -= 0.26 * gulp
        lid.x -= 0.7 * gulp
      default:
        arms(.gather, load)
        let knead = sin(a * 0.30) * load
        arm[0].fore += V(0, 0.16, 0.05) * knead
        arm[1].fore -= V(0, 0.16, 0.05) * knead
        ribs += V(0.14, -0.10, 0) * load
        face += V(0.10, 0, 0) * load
        shift.z -= 0.05 * load
        lean.x -= 0.08 * load
        arms(.push, out)
        ribs.x += 0.20 * out
        face.x -= 0.24 * out
        shift.z += 0.06 * out
        // It is pushed back by what it lets go of, and does not mind.
        lean.x -= 0.10 * smooth(b.impact, 0, 6) * shot
        let strain = sin(a * 0.9) * out
        for i in 0..<2 { arm[i].fore.y += 0.012 * strain; ear[i].x += (0.34 + 0.04 * strain) * out }
        lid += V(0.8, 0.5, 0) * out
        tail.y += 0.22 * out
        jaw += (b.move == .flamethrower || b.move == .ember || b.move == .waterGun || b.move == .hydroPump || b.move == .dragonBreath
          || b.move == .fireBlast || b.move == .bulletSeed || b.move == .sludgeBomb ? 0.85 : 0.10) * out
      }
    }

    // Weather, thunder, falling stone: one hand up and a slow turn beneath.
    mutating func summon(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.status ? -1 : b.impact
      let end: Float = b.status ? b.statusDuration - 57 : 200
      let lift = max(pulse(a, 14, 72, end, end + 40) * w, pulse(h, 0, 2, 14, 32))
      let reach = pulse(a, 34, 80, end - 16, end + 4) * w * (1 - smooth(h, 0, 4))
      let drop = max(b.status || h >= 0 ? 0 : 0, pulse(h, 0, 4, 12, 30), b.status ? pulse(a, end - 12, end, end + 8, end + 32) * w : 0)
      float(0.46 * lift, lift)
      bob(a, lift)
      arms(.gather, pulse(a, 8, 30, 38, 60) * w)
      arm[0].pull(.raise, reach)
      arm[0].upper += V(-0.40, 0.35, 0) * reach
      arm[1].pull(.wide, reach)
      // The raised hand stirs, and the rest of it hangs from that hand.
      let at = max(0, a - 48) * 0.105
      arm[0].fore += V(0.24 * cos(at), 0, 0.24 * sin(at)) * reach
      hips += V(0.05 * sin(at), 0, 0.06 * cos(at)) * reach
      ribs += V(-0.18, 0.12, 0.04 * cos(at)) * reach
      face += V(-0.42, 0.10, 0) * reach
      // Once round, exactly, in the time the sky needs.
      spin += 2 * .pi * smooth(a, 56, end - 18) * (a < end + 40 && h < 0 ? 1 : 0)
      curl.x += 0.10 * reach
      tail.y += 0.20 * reach
      for i in 0..<2 { ear[i] += SIMD2(-0.10, 0.12) * reach }
      arms(.push, drop)
      for i in 0..<2 { arm[i].upper.y -= 0.35 * drop; arm[i].fore.y -= 0.45 * drop }
      ribs.x += 0.24 * drop
      face.x += 0.18 * drop
      lid += V(0.6, 0.6, 0) * max(drop, 0.6 * reach)
    }

    // It is above, and then it is not. Three small ones, then the real one.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 214, 246)) * (1 - smooth(h, 0, 2)) * w
      for (i, at) in [Float(44), 78, 112].enumerated() {
        let u = phase(t, at - 24, at)
        let up = (0.16 + 0.07 * Float(i)) * (u < 0.62 ? smooth(u, 0, 0.62) : 1 - pow((u - 0.62) / 0.38, 2)) * ready
        let slam = pulse(t, at - 1, at + 2, at + 4, at + 17) * ready
        air += up
        legs(.tuck, min(1, up * 4))
        arms(.wide, min(1, up * 4))
        thump(slam)
      }
      let hold = smooth(t, 122, 160) * ready
      float(0.66 * hold, hold)
      legs(.tuck, hold)
      arms(.raise, hold)
      bob(t, hold)
      lid += V(0.8, 0.5, 0) * hold
      let u = phase(h, 0, 4)
      if h >= 0 && h < 4 { air += 0.66 * w * (1 - u * u); arms(.raise, 1 - u); legs(.tuck, 1 - u) }
      thump(1.5 * pulse(h, 3, 5, 8, 26))
      let bounce = arc(phase(h, 6, 17))
      air += 0.07 * bounce
    }

    mutating func thump(_ w: Float) {
      seat -= 0.024 * min(1.2, w)
      ribs.x += 0.17 * w
      face.x += 0.20 * w
      legs(.flail, 0.35 * min(1, w))
      for i in 0..<2 { arm[i].fore.y -= 0.20 * min(1, w) }
      for i in 0..<2 { ear[i].x += 0.40 * w }
      curl.y += 0.06 * w
      lid.y += 0.8 * w
      jaw += 0.25 * w
    }

    // Noises, looks and insults, all of them talked in its sleep.
    mutating func unsettle(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.statusDuration
      let out = max(0, min(1, b.force * w))
      switch b.move {
      case .growl, .screech, .roar, .supersonic, .howl, .healBell:
        // One enormous snore. In, in, in, and then the whole room.
        let fill = pulse(a, 10, 60, 66, 82) * w
        breath += 2.0 * fill
        ribs.x -= 0.30 * fill
        face.x -= 0.44 * fill
        jaw += 0.35 * fill
        lean.x -= 0.12 * fill
        edge = V(0, 0, -0.10)
        legs(.flail, 0.22 * fill)
        let saw = sin(a * 0.86) * out
        breath -= 0.7 * out
        ribs.x += 0.16 * out
        face += V(-0.12 + 0.022 * saw, 0, 0) * out
        jaw += (0.80 + 0.10 * saw) * out
        arms(.hug, 0.7 * fill)
        arms(.drift, 0.8 * out)
        for i in 0..<2 { ear[i] += SIMD2(0.40 + 0.09 * saw, 0.25) * out }
        lid.y += 0.9 * out
      case .yawn:
        // Its masterpiece.
        let open = pulse(a, 20, 86, 122, 158) * w
        breath += 1.7 * pulse(a, 14, 92, 118, 158) * w
        jaw += 1.15 * open
        face += V(-0.62, 0, -0.10) * open
        ribs += V(-0.28, 0, 0.05) * open
        arm[0].pull(.raise, open)
        arm[1].pull(.wide, open)
        let stretch = sin(a * 0.5) * pulse(a, 78, 92, 112, 124) * w
        arm[0].fore.x += 0.05 * stretch
        lean.x -= 0.08 * open
        edge = V(0, 0, -0.10)
        legs(.flail, 0.55 * open)
        for i in 0..<2 { ear[i] += SIMD2(0.55, 0.20) * open; leg[i].claw += 0.4 * open }
        lid += V(-0.4, 1.0, 0) * open
        let after = pulse(a, 150, 172, 184, 208) * w
        face.x += 0.30 * after
        // Smacks its lips.
        for at in [Float(162), 172, 182] { jaw += 0.28 * pulse(a, at, at + 3, at + 5, at + 9) * w }
      case .taunt, .leer:
        // Shoos them off with the back of one hand, without waking.
        let on = pulse(a, 14, 44, end - 56, end - 24) * w
        face += V(-0.18, 0.62, 0.16) * on
        ribs.y += 0.20 * on
        arm[0].pull(.drift, on)
        for at in [Float(62), 84, 106, 128] {
          let flick = pulse(a, at, at + 6, at + 8, at + 19) * on
          arm[0].fore += V(0.10, 0.36, -0.20) * flick
          arm[0].wrist -= 1.15 * flick
          arm[0].curl -= 0.2 * flick
        }
        lid.x -= 0.6 * on
        tail.x += 0.25 * on
      case .attract:
        // Hugs somebody who is not there and rocks them.
        let on = pulse(a, 14, 50, end - 56, end - 24) * w
        let rock = sin((a - 30) * 0.095) * on
        arms(.hug, on)
        ribs += V(-0.04, 0, 0.12 * rock)
        hips.z -= 0.04 * rock
        face += V(-0.06, 0, 0.26 * on + 0.10 * rock)
        lid += V(-0.9, 0, 0.5) * on
        curl.x += 0.10 * on + 0.05 * rock
        for i in 0..<2 { ear[i].y += 0.20 * on }
      default:
        // Points without looking, and is right.
        let on = pulse(a, 14, 50, end - 56, end - 24) * w
        float(0.12 * on, on)
        bob(a, on)
        arms(.gather, pulse(a, 14, 40, 52, 74) * w)
        arm[0].pull(.push, max(out, 0.35 * on))
        arm[1].pull(.gather, on)
        ribs += V(0.06, -0.22, 0) * out
        face += V(-0.16, 0.10, 0.18) * on
        let buzz = sin(a * 1.0) * out
        arm[0].spread += 0.25 * out + 0.05 * buzz
        for i in 0..<2 { ear[i] += SIMD2(0.22 + 0.04 * buzz, 0.1) * out }
        lid += V(0.7, 0.5, 0) * out
        tail.y += 0.18 * out
      }
    }

    // Kept to itself.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute, .block, .refresh:
        // Both palms up flat against the air, and nothing moves behind them.
        let lock = pulse(a, 12, 38, end - 54, end - 22) * w
        let ring = pulse(a, 34, 40, 43, 60) * w
        arms(.push, lock)
        for i in 0..<2 {
          arm[i].upper += V(0.26, 0.10, -0.10) * lock
          arm[i].fore += V(-0.14, 0.42, 0) * lock
          ear[i].x += 0.35 * ring + 0.10 * lock
        }
        ribs.x += 0.06 * lock + 0.10 * ring
        face.x -= 0.12 * lock
        shift.z -= 0.03 * ring
        lid += V(0.7, 0.8, 0) * lock
        curl.x += 0.10 * lock
      case .swordsDance, .dragonDance, .bulkUp, .focusEnergy, .mudSport:
        // A slow forward roll in mid-air, the way divers do it.
        let on = pulse(a, 10, 40, end - 62, end - 30) * w
        float(0.52 * on, on)
        edge = V(0, 0.52, 0)
        let u = smooth(a, 48, end - 66)
        lean.x += 2 * .pi * u * (a < end - 30 ? 1 : 0)
        let ball = pulse(u, 0.02, 0.2, 0.75, 0.98)
        legs(.tuck, ball)
        arms(.hug, ball)
        ribs.x += 0.22 * ball
        face.x += 0.16 * ball
        tail.y += 0.55 * ball
        curl.y += 0.13 * ball
        arms(.raise, 0.8 * pulse(a, end - 74, end - 62, end - 50, end - 30) * w)
        lid.x += 0.6 * on
      default:
        // Calm Mind and its cousins. It was doing this anyway, only lower.
        let on = pulse(a, 14, 78, end - 80, end - 24) * w
        float(0.38 * on, on)
        bob(a * 0.7, on)
        legs(.tuck, 0.75 * on)
        let slow = sin((a - 60) * 0.055)
        arms(.gather, 0.55 * pulse(a, 14, 60, 90, 120) * w)
        // Hands float up from the lap, palms open, and part.
        let part = pulse(a, 80, 124, end - 84, end - 50) * w
        arms(.wide, 0.72 * part)
        for i in 0..<2 {
          arm[i].palm += V(0, 1.2, -0.4) * part
          arm[i].fore.y += 0.05 * slow * part
          arm[i].upper.y -= 0.26 * part
          ear[i] += SIMD2(-0.05, 0.14) * on
        }
        ribs.x -= 0.10 * on
        face += V(-0.24 - 0.03 * slow, -0.06, -0.04) * on
        breath += 0.8 * slow * on
        lid.x -= 0.7 * on
        // The tail closes a ring underneath.
        curl += SIMD2(0.22, 0.0) * on
        spin += 0.12 * sin((a - 60) * 0.028) * on
      }
    }

    // Nobody does this better. Folds in half over its own knees, the tail
    // comes round, and one ear stays up.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let down = (0.35 * smooth(b.age, 14, 44) + 0.65 * smooth(b.age, 52, 92)) * (1 - smooth(b.age, end - 54, end - 14)) * w
      let slow = sin((b.age - 70) * 0.060)
      ribs += V(0.36 - 0.05 * slow, 0.05, 0.10) * down
      hips.x += 0.10 * down
      face += V(0.34 - 0.05 * slow, 0.12, 0.34) * down
      arms(.hug, 0.75 * down)
      breath += 1.2 * slow * down
      jaw += 0.22 * max(0, -slow) * down
      tail.x += 0.20 * down
      curl.x += 0.16 * down
      ear[0] += SIMD2(0.40, 0.25) * down
      ear[1] += SIMD2(-0.05, 0) * down
      ear[1] += SIMD2(0.32, 0.12) * pulse(b.age, 124, 128, 129, 138) * w
      lid.x -= 0.6 * down
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ mark: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Was there. Is there. Was not there at the time.
        let aside = V(mark.x < 0 ? -0.62 : 0.62, 0, -0.10)
        let a = b.age
        if a < 102 {
          let alert = pulse(a, 34, 46, 52, 58)
          for i in 0..<2 { ear[i].x -= 0.35 * alert }
          face.x -= 0.10 * alert
          float(0.10 * pulse(a, 40, 52, 120, 121), smooth(a, 40, 52))
          blink(a, 52, 62, to: aside, air: 0.30)
          if a >= 57 { bob(a, 1); face += V(-0.16, 0.30, 0.10) }
          blink(a, 97, 107, to: .zero, air: 0.20)
        } else {
          let u = a - 102
          gone = 1 - smooth(u, 5, 11)
          pop += pulse(u, 8, 12, 13, 24)
          hops = 2
          land(u, from: 0.18, over: 26, start: 5)
        }
        return
      }
      let delay = Self.arrival(b)
      let t = h - delay
      let brace = smooth(b.performanceAge, 60, 120) * weight * (1 - smooth(t, 0, 2))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      // Dreams something is coming. The ears know.
      for i in 0..<2 { ear[i].x -= 0.22 * brace }
      face += V(-0.06, 0, 0.10) * brace
      lid.x -= 0.4 * brace
      arms(.hug, 0.55 * max(brace * 0.6, press))
      ribs.x -= 0.10 * press
      face += V(0.10, 0.28, 0.10) * press
      for i in 0..<2 { ear[i] += SIMD2(0.50, 0.18) * press }
      lid += V(-0.5, 0.9, 0) * press
      if b.status || h < 0 {
        // Pushed about in the air a little, without leaving the seat.
        ribs.z += 0.03 * sin(b.age * 0.35) * press
        return
      }
      guard t >= 0 else { return }

      // Bowled over its own tail: the seat leaves the ground, the feet come
      // up past the ears, and it lands sitting because that is its shape.
      let strong: Float = b.knockout ? 1.15 : 1
      let blow = pulse(t, 0, 2.5, 5, 15)
      let u = phase(t, 0, 13)
      let far = mark * (1 - (1 - u) * (1 - u))
      track = far
      air += (0.15 * strong + max(0, lift - 0.24)) * arc(u)
      let rock = pulse(t, 0, 4, 6, 14) - 0.38 * pulse(t, 13, 17, 18, 25) * (b.knockout ? 1.4 : 1)
      lean.x -= 0.40 * rock * strong
      edge = V(0, 0.18, 0)
      ribs.x -= 0.24 * blow
      ribs.y += 0.22 * blow
      face += V(-0.44, 0.28, 0.16) * pulse(t, 0.5, 3.5, 7, 17)
      face.x += 0.26 * pulse(t, 12, 17, 18, 27)
      arms(.flung, max(blow, 0.7 * arc(u)))
      legs(.flail, max(blow, 0.9 * arc(u)))
      jaw += 0.85 * pulse(t, 0, 2, 6, 14)
      lid += V(-0.7, 1.0, 0) * pulse(t, 0, 2, 12, 24)
      for i in 0..<2 { ear[i] += SIMD2(0.65, 0.25) * pulse(t, 0, 3, 8, 20) }
      tail.y += 0.45 * arc(u)
      curl.y += 0.05 * arc(u)
      let sit = pulse(t, 12, 15, 16, 25)
      seat -= 0.026 * sit
      legs(.flail, 0.30 * sit)
      if b.knockout { faint(t); return }
      // Never walks home.
      if h < 28 {
        blink(h, 23, 30, to: .zero, air: 0)
      } else {
        track = .zero
        gone = 1 - smooth(h, 29, 34)
        pop += pulse(h, 31, 34, 34.5, 38)
        hops = 1
      }
    }

    private static func arrival(_ b: BattleBeat) -> Float {
      switch b.move {
      case .bite, .thunderShock, .peck, .leafBlade: return 4
      case .waterGun, .thunderbolt: return 2
      default: return b.ranged && b.move != .poisonSting ? 0 : b.move == .tackle || b.move == .pound ? 0 : min(8, AbraRig.delay(b.move))
      }
    }

    // Sits a moment longer, and for once does not hold itself up. It tips
    // over sideways all in one piece, and the tail comes down last.
    mutating func faint(_ t: Float) {
      let daze = smooth(t, 14, 22)
      let u = phase(t, 22, 37)
      let over = u * u * (1.5 - 0.5 * u)
      let bounce = arc(phase(t, 37, 44)) + 0.3 * arc(phase(t, 44, 49))
      face += V(0.10, 0, 0.10) * daze
      ribs.z -= 0.10 * pulse(t, 14, 20, 21, 28)
      // Toward the camera, about the outside of the near foot.
      edge = V(0.30, 0, 0)
      lean = SIMD2(lean.x * (1 - smooth(t, 18, 24)), -1.40 * over + 0.09 * bounce)
      let done = smooth(t, 20, 40)
      hips += (V(0.02, 0.10, 0) - hips) * done
      ribs += (V(0.22, 0.06, -0.03) - ribs) * done
      face += (V(0.20, -0.62, -0.06) - face) * done
      face.z += 0.24 * pulse(t, 24, 34, 36, 46) - 0.10 * bounce
      arm[0].pull(.gather, done)
      arm[0].upper += V(-0.30, 0, 0.5) * done
      arm[1].pull(.limp, done)
      arm[1].upper += V(-0.35, 0, 0.45) * done
      arm[1].fore += V(-0.65, 0.2, 0.6) * smooth(t, 28, 46)
      leg[0].pull(.hang, done)
      leg[1].pull(.tuck, done)
      leg[1].at += V(-0.10, 0, 0.05) * done
      for i in 0..<2 { ear[i] = SIMD2(0.24, 0.24) * done - SIMD2(0.35, 0) * pulse(t, 36, 39, 40, 50) }
      tail += (SIMD2(0.05, 0.10) - tail) * done
      curl += (SIMD2(0.06, 0.02) - curl) * done
      lid = V(-0.6, 0.2, 0) * done
      jaw = 0.18 * done
      breath = -0.5 * done
    }

    // Beside a beaten opponent it only smiles and turns over in its sleep.
    mutating func gloat(_ t: Float, _ w: Float) {
      let on = pulse(t, 1, 14, 34, 50) * w
      float(0.24 * on, on)
      bob(t, on)
      spin += 2 * .pi * smooth(t, 3, 46) * (w > 0 ? 1 : 0)
      arms(.wide, 0.55 * on)
      face += V(-0.18, 0, 0.16) * on
      lid += V(-0.9, 0, 0.5) * on
      jaw += 0.18 * on
      curl.x += 0.12 * on
      for i in 0..<2 { ear[i].y += 0.20 * on }
    }

    // For the trainer: out, in again overhead with both hands up, one lazy
    // back somersault, and down into its seat.
    mutating func cheer(_ t: Float) {
      let wake = pulse(t, 0, 7, 9, 14)
      for i in 0..<2 { ear[i].x -= 0.30 * wake }
      seat -= 0.02 * wake
      ribs.x += 0.10 * wake
      let on = pulse(t, 14, 19, 62, 82)
      if t < 70 {
        blink(t, 9, 19, to: .zero, air: 0.72)
        if t >= 14 { bob(t, 1) }
      } else {
        hops = 1
      }
      if t >= 40 { air = 0.72 * (1 - smooth(t, 52, 84)) }
      legs(.hang, on)
      arms(.raise, on)
      let u = smooth(t, 28, 62)
      edge = V(0, 0.52, 0)
      lean.x -= 2 * .pi * u * (t < 63 ? 1 : 0)
      let ball = pulse(u, 0.02, 0.2, 0.7, 0.98)
      legs(.tuck, ball)
      tail.y += 0.50 * ball - 0.20 * on
      curl.y += 0.09 * ball
      face += V(-0.30, 0, 0) * on
      jaw += 0.55 * on
      lid += V(-0.9, 0.3, 0.5) * pulse(t, 14, 20, 86, 100)
      let give = pulse(t, 80, 85, 87, 102)
      seat -= 0.026 * give
      ribs.x += 0.10 * give
      face.x += 0.14 * give
      for i in 0..<2 { ear[i].x += 0.25 * give }
    }

    // Out of the ball and straight into the air, where it was already
    // sleeping, and down to a seat by the time anyone looks.
    mutating func arrive(_ t: Float, ally: Bool) {
      gone = max(gone, 1 - smooth(t, -9, -3))
      pop += pulse(t, -6, -2, -1, 10)
      // The ally shares the ball's lift through throwTime 79. Fold the feet
      // in just before contact and leave four ticks for the ear tips to settle.
      let left = 1 - smooth(t, 0, ally ? 20 : 34)
      float(0.42 * left, smooth(left, 0.02, 0.5))
      spin -= 0.7 * left
      face.x -= 0.20 * left
      let give = ally ? 0.45 * pulse(t, 16, 20, 21, 24) : pulse(t, 28, 33, 35, 54)
      seat -= 0.026 * give
      ribs.x += 0.10 * give
      face.x += 0.18 * give
      for i in 0..<2 { ear[i].x += 0.30 * give; arm[i].fore.y -= 0.14 * give }
      curl.y += 0.05 * give
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. The tail
  // and ears are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var fadeLift: Float = 0
    var submerged = false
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
    var busy = pulse(cheer, 0, 9, 84, 104)
    var fadeLift: Float = 0
    if let b = shot {
      b.apply(&root, actor: actor)
      let stone = b.move == .rockTomb || b.move == .rockThrow
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : stone ? 382 : 264
      let hold = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 35, end - 1)
      let last: Float = b.move == .absorb ? 134 : stone ? (b.move == .rockTomb ? 55 : 43) : 37
      let rest = 1 - smooth(b.impact, last - 10, last)
      weight = hold * rest
      busy = max(busy, smooth(b.age, 0, 20) * weight)
      if b.knockout && b.side != actor {
        busy = max(busy, smooth(b.impact, 0, 6))
        fadeLift = smooth(b.impact, 31, 44)
      }
    }
    var out = Sample(stance: Stance(max(0, event.tick - Int(lag)), 1 - busy))
    out.root = root
    out.fadeLift = fadeLift
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
          let w = smooth(b.age, 16, 44) * weight
          out.stance.arms(.raise, w)
          out.stance.legs(.hang, w)
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .earthquake || b.move == .magnitude {
          out.stance.quake(b, weight)
        } else if b.ranged || b.targetsSelf {
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .thunder, .shockWave, .blizzard, .sheerCold, .rockSlide,
            .twister, .surf, .muddyWater, .waterSpout, .rockTomb:
            out.stance.summon(b, weight)
          case .psychic, .confusion, .futureSight, .hypnosis, .confuseRay, .skillSwap:
            out.stance.mesmer(b, weight)
          case .howl, .healBell:
            out.stance.unsettle(b, weight)
          case _ where b.targetsSelf:
            out.stance.gatherSelf(b, weight)
          case _ where b.status:
            out.stance.unsettle(b, weight)
          default:
            out.stance.project(b, weight)
          }
          // The effects leave from the shared root. Drift with it, but only
          // as far as the seat is clear of the ground.
          let clear = smooth(out.stance.air, 0.01, 0.12)
          out.stance.track += lane(root.position, actor) * weight * clear
        } else {
          out.stance.hunt(b, weight)
        }
        if b.knockout {
          let start: Float = b.move == .absorb ? 74 : 38
          out.stance.gloat(b.impact - start, 1 - smooth(cheer, 0, 8))
        }
      } else {
        var mark = lane(root.position, actor)
        if !b.status, !b.missed, b.impact >= 0 {
          // Where the move's own shove has carried it by touchdown.
          var later = b
          later.contact = (b.contact ?? 0) - b.impact + 16
          var landed = Pose(position: .zero, yaw: 0)
          later.apply(&landed, actor: actor)
          mark = lane(landed.position, actor) * 0.8
        }
        out.stance.defend(b, weight, mark, root.lift)
      }
    } else if event.inBattle && cheer == 0 {
      let t = (hero ? event.throwTime : Float(event.foeThrow ?? 80)) - 57 - lag
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, ally: hero) }
    }
    if cheer > 0 {
      out.stance.cheer(cheer)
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

  // Joints as skin63 lays them out. The right limbs follow nineteen later.
  private static let head = 4, face = 6, tail = 12, limb = 19, leg = 29, far = 19
  // Half the thickness of the tail at each of its links, and at the point.
  private static let girth: [Float] = [0.136, 0.136, 0.134, 0.128, 0.118, 0.105, 0.078, 0.012]

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 57, joints[4].name == "Head", joints[8].name == "LLid", joints[18].name == "Tail7",
      joints[20].name == "LArm", joints[48].name == "RThigh", joints[56].name == "RToeC2"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    let now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 4)
    let frame: M
    if now.submerged {
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let unyaw = Q(angle: -root.yaw, axis: up)
      frame = transform(unpitch * unyaw, .zero, unpitch.act(unyaw.act(-delta) - up * (root.lift * (1 - now.fadeLift))))
    }
    return solve(joints, now.stance, late.stance, near, frame)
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

  // Circle of intersection of the two reach spheres, on the pole's side.
  private static func hinge(_ a: V, _ b: V, _ u: Float, _ v: Float, _ pole: V) -> V {
    let d = max(0.0001, length(b - a))
    let line = (b - a) / d
    let radial = pole - line * dot(line, pole)
    let along = (u * u - v * v + d * d) / (2 * d)
    let radius = sqrt(max(0, u * u - along * along))
    return a + line * along + radial / max(0.0001, length(radial)) * radius
  }

  // Frame of a limb from its direction and the way the palm faces.
  private static func grip(_ dir: V, _ palm: V) -> Q {
    let x = normalize(dir)
    var n = palm - x * dot(palm, x)
    if length_squared(n) < 0.0004 { n = V(x.y, -x.x, 0.01) }
    let y = -normalize(n)
    return Q(simd_float3x3(columns: (x, y, cross(x, y))))
  }

  private static func nearer(_ q: Q) -> Q { q.real < 0 ? Q(vector: -q.vector) : q }

  private static func solve(
    _ j: [RescueJoint], _ p: Stance, _ old: Stance, _ near: Float, _ frame: M
  ) -> [M] {
    let angles = V(1, near, near)
    let none = Q(angle: 0, axis: up)
    // The figure as one piece: spun about its middle, tipped on an edge.
    let place = (p.track + up * p.air) * V(near, 1, 1)
    let whirl = Q(angle: p.spin * near, axis: up)
    let tip = turn(V(p.lean.x, 0, p.lean.y * near))
    let edge = p.edge * V(near, 1, 1)
    let body = transform(whirl, .zero, place) * transform(tip, edge, edge)
    let whole = whirl * tip
    let hips = whole * turn(p.hips * angles)
    let ribs = whole * turn(p.ribs * angles)
    let skull = whole * turn(p.face * angles)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      m[i] = transform(q, pivot, point(m[j[i].parent], pivot))
    }
    func swell(_ i: Int, _ s: V) {
      let c = j[i].pivot
      m[i] = m[i] * transform(none, .zero, c) * M(diagonal: SIMD4(s, 1)) * transform(none, c, .zero)
    }

    // Loose parts answer the air they move through. Coming out of a blink
    // there is no before.
    let same = p.hops == old.hops && old.gone < 0.98
    let v = same ? (p.track + up * p.air + p.shift - old.track - up * old.air - old.shift) / 4 : .zero
    let fall = max(-0.9, min(1.2, -v.y * 14))
    let rush = max(-0.8, min(0.8, v.z * 9))
    let nod = same ? max(-0.6, min(0.6, old.face.x - p.face.x + unwound(old.lean.x - p.lean.x))) : 0
    let roll = same ? max(-0.5, min(0.5, (old.face.z - p.face.z) * near)) : 0
    let swing = same ? max(-1.6, min(1.6, unwound(old.spin - p.spin) + (old.hips.y - p.hips.y) * 0.5)) : 0

    let centre = V(p.shift.x * near, p.seat + p.shift.y, p.shift.z)
    m[0] = transform(hips, j[0].pivot, point(body, centre))
    attach(1, simd_slerp(hips, ribs, 0.5))
    attach(2, simd_slerp(hips, ribs, 0.4))
    attach(3, ribs)
    let breath = max(-1, min(2.4, p.breath))
    swell(2, V(1 + 0.050 * breath, 1 + 0.020 * breath, 1 + 0.085 * breath))
    m[2].columns.3 += SIMD4(hips.act(V(0, 0.004, 0.012) * breath), 0)
    attach(head, skull)
    attach(5, skull * Q(angle: 0.42 * max(0, min(1.2, p.jaw)), axis: right))
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? face : face + 3
      let e = p.ear[i], g = old.ear[i]
      let back = -e.x + 0.40 * nod - 0.22 * max(0, -fall) + 0.18 * max(0, fall) - 0.20 * max(0, rush)
      let base = skull * Q(angle: -s * e.y + 0.3 * roll, axis: forward) * Q(angle: back, axis: right)
      attach(k, base)
      let follow = same ? 0.6 * (e.x - g.x) : 0
      attach(k + 1, base * turn(V(follow + 0.30 * nod - 0.12 * e.x, 0, -s * 0.18 * e.y + 0.4 * roll)))
      // The closed eye is a painted line. Tilt, press and lift the skin.
      let fierce = max(-1, min(1.2, p.lid.x)), press = max(0, min(1.2, p.lid.y))
      let at = j[k + 2].pivot
      let skin = skull * Q(angle: s * 0.17 * fierce, axis: forward)
      m[k + 2] = transform(skin, at, point(m[head], at + V(-s * 0.006 * press, 0.013 * p.lid.z - 0.008 * fierce, 0)))
      swell(k + 2, V(1 - 0.05 * press, 1 - 0.20 * press + 0.10 * max(0, p.lid.z), 1))
    }

    // Arms, in the chest frame. The forearm trails the shoulder by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? limb : limb + far
      let side = V(s, 1, 1)
      var a = p.arm[i]
      let before = same ? old.arm[i] : a
      a.fore += (before.fore - a.fore) * 0.28
      a.palm += (before.palm - a.palm) * 0.25
      a.fore.y += 0.16 * fall
      let restUpper = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restFore = normalize(j[k + 3].pivot - j[k + 2].pivot)
      let upper = normalize(a.upper * side)
      var fore = normalize(a.fore * side)
      let palm = a.palm * side
      // The hands lie on the ground, they do not go into it. Rest the wrist
      // at the height of the heel of the hand.
      let shoulder = point(m[3], j[k + 1].pivot) + ribs.act(upper) * length(j[k + 2].pivot - j[k + 1].pivot)
      let link = length(j[k + 3].pivot - j[k + 2].pivot)
      let flat = abs(p.lean.y) > 0.7
      let least = ((flat ? 0.10 : 0.185) - shoulder.y) / link
      var level = ribs.act(fore)
      if level.y < least {
        let y = min(0.95, least)
        let run = V(level.x, 0, level.z)
        level = run / max(0.0001, length(run)) * sqrt(1 - y * y) + up * y
        fore = ribs.inverse.act(level)
      }
      // The shoulder guard rides up with the arm, and never into the cheek.
      attach(k, ribs * simd_slerp(none, Q(from: restUpper, to: upper), 0.34))
      let plain = Q(from: restUpper, to: upper)
      let twist = grip(fore, palm) * grip(restFore, V(-s * 0.84, -0.54, 0)).inverse
      let bend = Q(from: normalize(plain.act(restFore)), to: fore) * plain
      let share = simd_slerp(none, nearer(bend.inverse * twist), 0.30)
      attach(k + 1, ribs * plain * share)
      attach(k + 2, ribs * nearer(simd_slerp(bend * share, twist, 0.60)))
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - fore, normalize(palm)) * 0.7))
      let wrist = ribs * twist * Q(angle: -s * (a.wrist - lag), axis: forward)
      attach(k + 3, wrist)
      for f in 0..<3 {
        // Three claws in a row. The middle one closes a little ahead.
        let fan = Q(angle: Float(f - 1) * a.spread, axis: right)
        let c = max(-0.2, a.curl) * (f == 1 ? 1.08 : 1)
        attach(k + 4 + 2 * f, wrist * fan * Q(angle: -s * c, axis: forward))
        attach(k + 5 + 2 * f, wrist * fan * Q(angle: -s * 1.9 * c, axis: forward))
      }
    }

    // Legs. Knees up and out, soles down unless they have somewhere to be.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? leg : leg + far
      let q = p.leg[i]
      let before = same ? old.leg[i] : q
      let hip = point(m[0], j[k].pivot)
      let loose = smooth(p.air, 0.02, 0.12)
      let foot = whole * Q(angle: s * q.out, axis: up) * Q(angle: q.toe + (0.5 * (before.toe - q.toe) + 0.20 * fall) * loose, axis: right)
      let claw = q.claw + 0.25 * fall * loose
      var target = point(body, V(q.at.x * s, q.at.y, q.at.z) + centre * V(1, 0, 1))
      // Toes that would go into the ground push the ankle up instead.
      var low: Float = -0.135
      for f in 0..<3 {
        let last = j[k + 4 + 2 * f].pivot
        let reach = last - j[k + 2].pivot + (last - j[k + 3 + 2 * f].pivot) * 1.1
        let sag = foot * Q(angle: 0.7 * (f == 2 ? -claw : claw), axis: right)
        low = min(low, sag.act(reach).y - 0.025)
      }
      target.y = max(target.y, -low)
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.04, min(thigh + shin - 0.002, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let knee = hinge(hip, end, thigh, shin, whole.act(V(s * 0.42, 1, 0.45)))
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(whole * Q(from: normalize(u), to: whole.inverse.act(normalize(stop - start))), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(foot, j[k + 2].pivot, end)
      for f in 0..<3 {
        let bend = f == 2 ? -claw : claw
        attach(k + 3 + 2 * f, foot * Q(angle: 0.6 * bend, axis: right))
        attach(k + 4 + 2 * f, foot * Q(angle: 1.3 * bend, axis: right))
      }
    }

    // The tail. Each link is told where to point, later the further out it
    // is, and lies down on the ground where the ground is in the way.
    var root = point(m[0], j[tail].pivot)
    let squash = p.air < 0.3 ? 1 - smooth(abs(p.lean.y), 0.4, 1.2) * 0.2 : 1
    root.y = max(root.y, girth[0] * squash)
    for k in 0..<7 {
      let u = Float(k)
      let link = k < 6 ? length(j[tail + k + 1].pivot - j[tail + k].pivot) : 0.215
      let trail = swing * min(1.5, 0.22 + 0.21 * u) * (1 - p.taut)
      let yaw = p.tail.x + p.curl.x * u - trail - 0.10 * rush * p.curl.x * u
      let pitch = p.tail.y + p.curl.y * u + fall * (0.10 + 0.05 * u) + nod * 0.05 * u
      var q = whole * Q(angle: -near * yaw, axis: up) * Q(angle: pitch, axis: right)
      let along = q.act(V(0, 0, -1))
      let least = girth[k + 1]
      if root.y + along.y * link < least {
        let sink = max(-1, min(1, (least - root.y) / link))
        var level = V(along.x, 0, along.z)
        level = length(level) > 0.02 ? normalize(level) : whirl.act(V(0, 0, -1))
        q = Q(from: along, to: normalize(level * sqrt(max(0, 1 - sink * sink)) + up * sink)) * q
      }
      m[tail + k] = transform(q, j[tail + k].pivot, root)
      root += q.act(V(0, 0, -1)) * link
    }

    // A blink folds the picture to an upright line. Coming back overshoots.
    var base = frame
    if p.gone > 0 || p.pop > 0 {
      let g = min(1, p.gone)
      let wide = g > 0.985 ? 0 : (1 - g) * (1 + 0.09 * p.pop)
      let tall = g > 0.985 ? 0 : 1 + 0.42 * g * g - 0.07 * p.pop
      let c = V(place.x, max(0, place.y - 0.12), place.z)
      base = frame * transform(none, .zero, c) * M(diagonal: SIMD4(wide, tall, wide, 1)) * transform(none, c, .zero)
    }
    for i in 0..<j.count { m[i] = base * m[i] }
    return m
  }
}
