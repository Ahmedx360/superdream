import simd

// Regular #332 (cartridge species 345, pack actor 345) on the supplied 41
// joint skeleton with the skin repaired by skin332. Written in attack-lane
// coordinates (+X camera side, +Z opponent) and mirrored between the sides.
// Cacturne is a scarecrow that decided to follow you. It holds dead still for
// too long, turns in notches like a rusted hinge, walks on two stilts, and
// when it hits, the whole stiff arm comes round with the thorns in front.
// Only the leaf hat and the forearms are ever loose.
enum CacturneRig {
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

  // A joint that has not been oiled: `n` equal jerks with a rest after each.
  private static func notch(_ t: Float, _ start: Float, _ gap: Float, _ n: Int) -> Float {
    var x: Float = 0
    for k in 0..<n {
      let a = start + gap * Float(k)
      x += smooth(t, a, a + 5) + 0.22 * pulse(t, a + 2, a + 5, a + 5, a + 11)
    }
    return x / Float(n)
  }

  // Limb directions in the chest frame, +X outward. The thorns grow on the
  // face opposite the palm.
  private struct Arm {
    var upper, fore, palm: V
    var wrist: Float = 0

    // Elbows off the body, hands low. A gunfighter with no gun.
    static let ready = Arm(upper: V(0.86, -0.44, 0.14), fore: V(0.55, -0.70, 0.44), palm: V(-0.6, -0.6, -0.1), wrist: 0.12)
    static let hung = Arm(upper: V(1.00, -0.02, 0.02), fore: V(0.22, -0.96, 0.10), palm: V(-0.95, -0.2, 0), wrist: 0.10)
    static let staked = Arm(upper: V(0.99, 0.05, 0), fore: V(0.99, 0.02, 0.03), palm: V(0, -1, 0))
    static let cocked = Arm(upper: V(0.82, 0.10, -0.56), fore: V(0.64, 0.22, -0.74), palm: V(0.25, -0.75, -0.4), wrist: -0.12)
    static let swept = Arm(upper: V(0.10, -0.02, 0.99), fore: V(-0.40, -0.05, 0.92), palm: V(0.62, -0.62, 0.3), wrist: 0.06)
    static let raised = Arm(upper: V(0.52, 0.85, -0.10), fore: V(0.24, 0.96, -0.10), palm: V(-0.95, 0.2, -0.2), wrist: -0.10)
    static let chopped = Arm(upper: V(0.16, -0.18, 0.97), fore: V(-0.04, -0.40, 0.92), palm: V(-0.92, -0.35, 0), wrist: 0.10)
    static let aimed = Arm(upper: V(0.15, 0.02, 0.98), fore: V(0.00, 0.05, 1.00), palm: V(-0.35, -0.94, 0))
    static let braced = Arm(upper: V(0.52, -0.54, 0.54), fore: V(-0.82, 0.12, 0.56), palm: V(-0.5, -0.5, -0.6), wrist: 0.1)
    static let crossed = Arm(upper: V(0.34, -0.22, 0.91), fore: V(-0.70, 0.60, 0.40), palm: V(-0.4, -0.3, -0.85), wrist: 0.1)
    static let open = Arm(upper: V(0.76, 0.02, 0.62), fore: V(0.52, 0.34, 0.78), palm: V(-0.80, 0.1, 0.45), wrist: -0.2)
    static let sky = Arm(upper: V(0.76, 0.62, 0.12), fore: V(0.40, 0.90, 0.16), palm: V(-0.85, 0.3, 0.3), wrist: -0.15)
    static let trail = Arm(upper: V(0.66, -0.56, -0.48), fore: V(0.54, -0.52, -0.66), palm: V(-0.5, -0.8, 0.2), wrist: -0.1)
    static let fist = Arm(upper: V(0.72, -0.40, -0.56), fore: V(0.18, 0.08, 0.98), palm: V(-0.8, -0.6, 0), wrist: 0.1)
    static let hug = Arm(upper: V(0.42, -0.06, 0.90), fore: V(-0.72, 0.02, 0.68), palm: V(-0.62, -0.1, -0.75), wrist: 0.25)

    mutating func pull(_ b: Arm, _ w: Float) {
      upper += (b.upper - upper) * w
      fore += (b.fore - fore) * w
      palm += (b.palm - palm) * w
      wrist += (b.wrist - wrist) * w
    }
  }

  private struct Stance {
    // Body travel from the mark and the prints it leaves. Near, then far.
    var track = V.zero
    var foot = [V.zero, V.zero]
    // Pitch of each sole, toe up positive, for kicks and scrapes.
    var toe: [Float] = [0, 0]
    var shift = V(0, -0.018, 0)
    // World pitch, turn and bank of each mass, not deltas from a parent.
    var hips = V(0, 0.10, 0)
    var ribs = V(0.07, 0.16, 0)
    var face = V(0.10, 0.04, 0)
    var arm = [Arm.ready, Arm.ready]
    // The whole post tips on the edge of its soles: pitch, unused, bank.
    var lean = V.zero
    // Full turns, only ever taken in the air.
    var spin: Float = 0
    // Pleats swell, the row of holes widens, the front brim lifts.
    var puff: Float = 0
    var grin: Float = 0
    var brim: Float = 0
    // Hat off the skull, all corners out, and wind across it.
    var pop: Float = 0
    var flare: Float = 0
    var tip = V.zero
    var gust = V.zero
    var phase: Float = 0

    init(_ tick: Int, _ quiet: Float) {
      let t = Float(tick % 727)
      phase = Float(tick % 7270)
      let calm = 0.3 + 0.7 * quiet
      arm[1].upper += V(0.06, 0.20, -0.10)
      arm[1].fore += V(0.16, 0.24, -0.22)
      // Plants do not pant. One long swell, held, then let down.
      let cycle = Float(tick % 164) / 164
      let breath = smooth(cycle, 0, 0.40) * (1 - smooth(cycle, 0.58, 0.96))
      puff += 0.7 * breath * calm
      ribs.x -= 0.022 * breath * calm
      shift.y += 0.005 * breath * calm
      for i in 0..<2 { arm[i].upper.y += 0.045 * breath * calm }

      // Desert wind reaches the hat and nothing else.
      let blow = pulse(t, 22, 58, 92, 150) + 0.7 * pulse(t, 330, 352, 372, 420) + pulse(t, 600, 626, 664, 716)
      gust += V(0.75, 0, -0.55) * blow

      // It was looking at the opponent. Now it is looking at you.
      let look = (notch(t, 118, 15, 3) - notch(t, 214, 9, 2)) * quiet
      face += V(0.02, 0.62, 0.17) * look
      ribs.y += 0.08 * look
      brim += 0.8 * pulse(t, 166, 172, 206, 220) * quiet
      grin += 0.75 * pulse(t, 168, 188, 208, 226) * quiet

      // The far forearm loses its grip on the pole and swings to a stop.
      let slip = pulse(t, 250, 258, 318, 330) * quiet
      let u = max(0, t - 256)
      let swing = cos(u * 0.19) * exp(-u * 0.045) * slip
      arm[1].pull(.hung, slip)
      arm[1].fore += V(0.55, 0, 0.18) * swing
      ribs.z += 0.045 * slip
      face += V(0.06, -0.14, -0.12) * slip
      let snap = pulse(t, 322, 330, 332, 344) * quiet
      arm[1].fore.y += 0.35 * snap
      ribs.z -= 0.03 * snap

      // Shifts its posts, one and the other, and is a little nearer after.
      let creep = smooth(t, 446, 460) - smooth(t, 562, 578)
      let close = smooth(t, 468, 480) - smooth(t, 584, 598)
      let hop = [arc(phase(t, 446, 460)) + arc(phase(t, 562, 578)), arc(phase(t, 468, 480)) + arc(phase(t, 584, 598))]
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        foot[i].y += 0.045 * hop[i] * quiet
        hips.z += 0.050 * s * hop[i] * quiet
        ribs.z += 0.060 * s * hop[i] * quiet
        shift.x -= 0.035 * s * hop[i] * quiet
      }
      shift.z += 0.022 * (creep + close) * quiet
      ribs.x += 0.035 * (creep + close) * quiet
      // Then the head goes over sideways, further than it should.
      let crook = (notch(t, 494, 13, 3) - smooth(t, 544, 556)) * quiet
      face += V(0.05, -0.06, -0.42) * crook
      ribs.x += 0.05 * crook
      brim += 0.5 * crook
      grin += 0.35 * crook
    }

    private func phase(_ t: Float, _ a: Float, _ b: Float) -> Float { CacturneRig.phase(t, a, b) }

    mutating func arms(_ pose: Arm, _ w: Float) {
      arm[0].pull(pose, w)
      arm[1].pull(pose, w)
    }

    // Sinks on bent stilts, hat down over the eyes.
    mutating func crouch(_ w: Float) {
      shift += V(0, -0.075, -0.020) * w
      hips.x += 0.06 * w
      ribs.x += 0.22 * w
      face.x += 0.05 * w
      brim -= 0.3 * w
    }

    // Straight-legged, one post at a time. The body rocks right over the
    // foot that is down, and the arms ride along like a hung coat.
    mutating func stalk(to end: V, _ u: Float, lift: Float = 0.085, first: Int = 1) {
      guard u > 0 else { return }
      let start = track
      let going = end - start
      let count = max(2, min(6, Int((length(going) / 0.27).rounded(.up))))
      let n = Float(count)
      track += going * (0.35 * smooth(u, 0.02, 0.98) + 0.65 * u)
      let from = foot
      var roll: Float = 0
      for i in 0..<2 {
        for k in 0..<count where (k % 2 == 0) == (i == first) {
          let a = phase(u, Float(k) / n, min(1, (Float(k) + 1.06) / n))
          guard a > 0 else { continue }
          let mark = start + going * min(1, Float(k + 1) / max(1, n - 1))
          let last = k < 2 ? from[i] : start + going * min(1, Float(k - 1) / max(1, n - 1))
          // Lifts, swings, then drops the last of the way.
          foot[i] = last + (mark - last) * smooth(a, 0.08, 0.88)
          foot[i].y += lift * smooth(a, 0, 0.35) * (1 - smooth(a, 0.72, 1))
          roll += (i == 0 ? 1 : -1) * arc(a)
          track.y += 0.016 * arc(a)
        }
      }
      shift.x -= 0.060 * roll
      hips += V(0, 0.10 * roll, 0.085 * roll)
      ribs += V(0, -0.10 * roll, 0.055 * roll)
      face.z -= 0.09 * roll
      arm[0].fore.z -= 0.22 * roll
      arm[1].fore.z += 0.22 * roll
    }

    // Both posts off the ground.
    mutating func vault(to end: V, _ u: Float, height: Float) {
      guard u > 0 else { return }
      let start = track
      track += (end - start) * smooth(u, 0, 1)
      track.y += height * arc(u)
      for i in 0..<2 {
        let a = phase(u, i == 0 ? 0 : 0.10, i == 0 ? 0.90 : 1)
        foot[i] += (end - foot[i]) * smooth(a, 0, 1)
        foot[i].y += (height + 0.03) * arc(a)
      }
    }

    // Everything that touches.
    mutating func hunt(_ b: BattleBeat, _ wait: Float) {
      // A miss turns back at 99. Be all the way there by then.
      let t = b.missed ? max(b.performanceAge, b.age * 1.68) : b.performanceAge
      let h = b.missed ? -1 : b.impact
      var delay: Float = 4
      switch b.move {
      case .headbutt, .aerialAce, .doubleEdge, .fakeOut: delay = 6
      case .facade, .furyCutter, .pursuit, .focusPunch, .lowKick: delay = 7
      case .rockSmash: delay = 8
      case .falseSwipe, .strength: delay = 5
      case .scratch, .cut: delay = 3
      default: break
      }
      let snap = smooth(h, 0, delay)
      let drive = phase(h, 0, delay)
      let before = wait * (1 - snap)
      let strike = snap * (1 - smooth(h, delay + 7, delay + 18))
      let home = phase(h, delay + 10, 35)
      let settle = pulse(h, 30, 34, 35, 38)
      let jar = pulse(h, delay, delay + 1.5, delay + 2.5, delay + 8)

      switch b.move {
      case .tackle, .quickAttack, .doubleEdge, .outrage, .rapidSpin, .flail, .rollout, .facade, .bodySlam,
        .stomp:
        // Arms out on the crossbar, winds the whole body up like a spring,
        // and comes round in the air with eight thorns on the rim.
        let quick = b.move == .quickAttack
        let walk = quick ? phase(t, 40, 88) : phase(t, 88, 150)
        let spread = smooth(t, quick ? 14 : 26, quick ? 40 : 70) * before
        let wind = smooth(t, quick ? 80 : 140, quick ? 104 : 182) * before
        crouch(0.7 * pulse(t, 6, 24, quick ? 30 : 66, quick ? 46 : 92) * before)
        stalk(to: V(0, 0, 0.94), walk)
        arms(.staked, max(spread, strike))
        crouch(1.0 * wind)
        hips.y += 0.30 * wind
        ribs.y += 0.80 * wind
        face.y -= 0.55 * wind
        flare += 0.35 * wind
        // Meets the target a third of the way round and lands facing it.
        let whirl = phase(h, 0, delay + 8)
        vault(to: V(0, 0, 1.36), drive, height: 0)
        let air = 0.20 * arc(whirl)
        track.y += air
        for i in 0..<2 { foot[i].y += air }
        spin -= 2 * .pi * (0.45 * whirl + 0.55 * smooth(whirl, 0, 1))
        flare += 1.0 * arc(whirl)
        ribs.y -= 0.50 * strike
        hips.y -= 0.20 * strike
        ribs.x += 0.12 * strike
        // The far arm carries on after the body has stopped.
        arm[1].fore += V(-0.7, 0, 0.6) * pulse(h, delay + 6, delay + 9, delay + 10, delay + 17)
        crouch(0.9 * pulse(h, delay + 7, delay + 9, delay + 10, delay + 17))
        grin += strike
      case .headbutt, .bite, .astonish:
        // Lifts its own hat by leaning back, then the whole roof comes down.
        let walk = phase(t, 86, 154)
        let draw = smooth(t, 128, 174) * before
        crouch(0.6 * pulse(t, 8, 40, 74, 98) * before)
        stalk(to: V(0, 0, 1.12), walk)
        arms(.trail, 0.9 * max(draw, strike))
        ribs.x -= 0.34 * draw
        face.x -= 0.46 * draw
        lean.x -= 0.07 * draw
        brim += 1.1 * draw
        grin += 1.0 * draw
        stalk(to: V(0, 0, 1.44), drive, lift: 0.05, first: 0)
        ribs.x += 0.62 * strike
        face.x += 0.92 * strike
        shift += V(0, -0.040, 0.08) * strike
        flare += 0.9 * jar
        brim += 0.5 * jar
      case .lowKick, .doubleKick:
        // A stilt is also a bat. The straight leg swings from the hip.
        let walk = phase(t, 90, 152)
        let draw = smooth(t, 140, 176) * before
        crouch(0.6 * pulse(t, 10, 44, 78, 100) * before)
        stalk(to: V(0, 0, 1.12), walk)
        arms(.staked, 0.8 * max(draw, strike))
        foot[0] += V(0.05, 0.12, -0.30) * draw
        toe[0] -= 0.45 * draw
        shift += V(-0.12, -0.02, 0) * draw
        hips += V(0.10, 0.25, 0.10) * draw
        track.z += 0.16 * drive * (1 - home)
        let kick = snap * (1 - smooth(h, delay + 5, delay + 14))
        foot[0] += V(-0.10, b.move == .lowKick ? 0.10 : 0.24, 0.40) * kick
        toe[0] += 0.62 * kick
        shift += V(-0.12, -0.02, -0.02) * kick
        hips += V(-0.24, -0.34, 0.06) * kick
        ribs += V(-0.32, 0.22, 0.04) * kick
        face.x += 0.12 * kick
        grin += kick
      case .strength, .vitalThrow, .counter, .bide:
        // Opens like a welcoming gate, and shuts.
        let walk = phase(t, 92, 156)
        let draw = smooth(t, 50, 130) * before
        crouch(0.5 * pulse(t, 8, 40, 76, 100) * before)
        stalk(to: V(0, 0, 1.10), walk)
        arms(.staked, draw)
        ribs.x -= 0.16 * draw
        grin += draw
        brim += 0.7 * draw
        stalk(to: V(0, 0, 1.42), drive, lift: 0.05, first: 0)
        arms(.hug, strike)
        let squeeze = pulse(h, delay, delay + 5, delay + 9, delay + 16)
        ribs.x += 0.16 * strike - 0.40 * squeeze
        lean.x -= 0.10 * squeeze
        for i in 0..<2 { arm[i].fore.x -= 0.3 * squeeze }
        face += V(0.05, 0.10, 0.22) * squeeze
        puff -= 0.8 * squeeze
        grin += strike
      case .focusPunch, .rockSmash, .armThrust, .pound, .knockOff, .brickBreak, .skyUppercut, .shadowPunch:
        // Winds one arm back a notch at a time, then lets the latch go.
        let walk = phase(t, 92, 154)
        let over = b.move == .rockSmash || b.move == .brickBreak || b.move == .knockOff
        let up = b.move == .skyUppercut
        let ratchet = b.move == .focusPunch ? notch(t, 26, 20, 3) * before : smooth(t, 20, 74) * before
        crouch((0.5 * smooth(t, 12, 60) * (1 - smooth(t, 92, 110)) + 0.8 * smooth(t, 148, 178)) * before)
        stalk(to: V(0, 0, 1.08), walk)
        arm[0].pull(over ? .raised : .fist, ratchet)
        arm[1].pull(.braced, 0.8 * ratchet)
        ribs += V(over ? -0.14 : 0, 0.62, 0) * ratchet
        hips.y += 0.14 * ratchet
        face.y -= 0.30 * ratchet
        puff += 0.8 * ratchet
        stalk(to: V(0.02, 0, 1.36), drive, lift: 0.05, first: 0)
        arm[0].pull(over ? .chopped : .aimed, strike)
        // The trunk turns through the blow. The arm still points at them.
        arm[0].upper += V(0.52, 0.10, -0.12) * strike
        arm[0].fore += V(0.62, 0.14, -0.16) * strike
        if up { arm[0].upper.y += 0.55 * strike; arm[0].fore.y += 1.1 * strike }
        arm[1].pull(.trail, strike)
        hips.y -= 0.34 * strike
        ribs += V(up ? -0.10 : over ? 0.34 : 0.18, -0.72, 0) * strike
        face += V(0.06, 0.40, 0) * strike
        shift += V(0, up ? 0.0 : -0.045, 0.08) * strike
        grin += strike
        flare += 0.5 * jar
      default:
        // Needle Arm, and anything with an edge. The arm goes out straight
        // and far behind, stays there while the legs walk up, and comes
        // round flat. The other one follows through from its own side.
        let both = b.move == .aerialAce || b.move == .leafBlade || b.move == .steelWing
        let again = b.move == .furyCutter || b.move == .scratch || b.move == .pursuit
        let gentle = b.move == .falseSwipe
        let walk = phase(t, 84, 160)
        let hold = smooth(t, 16, 66) * before
        crouch(0.5 * pulse(t, 2, 14, 18, 42) * before)
        stalk(to: V(0, 0, 1.04), walk)
        crouch(0.7 * smooth(t, 150, 180) * before)
        arm[0].pull(.cocked, hold)
        arm[1].pull(both ? .cocked : .braced, (both ? 1 : 0.8) * hold)
        hips.y += 0.18 * hold
        ribs += V(0.05, both ? 0 : 0.66, 0.05) * hold
        face += V(0, both ? 0 : -0.42, 0) * hold
        brim += 0.35 * hold
        // Three needles settle along the arm. A shiver, not a sway.
        arm[0].fore.y += 0.05 * (pulse(t, 60, 62, 62, 66) - pulse(t, 66, 68, 68, 73)) * before
        stalk(to: V(0.02, 0, 1.36), drive, lift: 0.05, first: 0)
        arm[0].pull(.swept, strike)
        arm[1].pull(both ? .swept : .trail, strike)
        let far: Float = gentle ? 0.6 : 1
        hips += V(0.05, both ? 0 : -0.36 * far, 0) * strike
        ribs += V(both ? 0.30 : 0.16, both ? 0 : -0.92 * far, both ? 0 : -0.07) * strike
        face += V(0.04, both ? 0 : 0.62 * far, 0) * strike
        shift += V(0, -0.050, 0.08) * strike
        grin += strike
        flare += 0.6 * jar
        if again {
          let cock = pulse(h, 1, delay + 1, delay + 3, delay + 7)
          let answer = pulse(h, delay + 3, delay + 8, delay + 11, delay + 19)
          arm[1].pull(.cocked, 0.9 * cock)
          arm[1].pull(.swept, answer)
          hips.y += 0.44 * answer
          ribs.y += 1.34 * answer
          face.y -= 0.74 * answer
        }
      }
      stalk(to: .zero, home, lift: 0.075, first: 0)
      crouch(0.5 * settle)
      // Nothing there. It stands still for a moment, as if it never moved,
      // turns its head to where they went, and walks home.
      let abort = b.missed ? phase(b.age, 99, 143) : phase(b.age, 211, 263)
      if abort > 0 && h < 0 {
        stalk(to: .zero, abort, first: 0)
        face += V(0.04, 0.42, 0.12) * pulse(abort, 0, 0.18, 0.60, 1)
      }
    }

    // Faint Attack. The stage carries the body into its own shadow and out
    // behind the target, so this only acts and keeps the feet in time.
    mutating func ambush(_ b: BattleBeat) {
      let t = b.age, h = b.missed ? -1 : b.impact - 5
      let live = 1 - smooth(h, -5, -2)
      let look = pulse(t, 6, 26, 44, 62) * live
      let walk = pulse(t, 12, 18, 42, 50) * live
      let step = sin((t - 12) * 0.175)
      foot[0].y += 0.06 * max(0, step) * walk
      foot[1].y += 0.06 * max(0, -step) * walk
      hips.z += 0.07 * step * walk
      ribs.z += 0.04 * step * walk
      // Hands behind its back, admiring the view.
      arms(.trail, look)
      face += V(-0.12, 0.10, 0.16) * look
      let sink = pulse(t, 48, 70, 236, 256) * live
      arms(.sky, sink)
      flare += 1.2 * sink
      let coil = pulse(h, -5, -3, -2, 0)
      let hit = pulse(h, -2, 0, 9, 24)
      arm[0].pull(.cocked, coil)
      arm[1].pull(.cocked, coil)
      ribs.y += 0.7 * coil
      arm[0].pull(.swept, hit)
      arm[1].pull(.trail, hit)
      ribs += V(0.24, -0.80, 0) * hit
      hips.y -= 0.25 * hit
      face += V(0.05, 0.55, -0.10) * hit
      crouch(0.8 * hit)
      flare += 0.9 * pulse(h, -3, 0, 2, 10)
      grin += 1.2 * hit
      let turnBack = arc(phase(h, 20, 30))
      for i in 0..<2 { foot[i].y += 0.04 * turnBack }
    }

    // Moves the ground: all the weight goes up on one post and comes down.
    mutating func quake(_ b: BattleBeat, _ w: Float) {
      let t = b.performanceAge, h = b.missed ? -1 : b.impact
      let ready = (1 - smooth(t, 215, 259)) * (1 - smooth(h, 0, 4))
      for (i, at) in [Float(30), 60, 92].enumerated() {
        let k = i % 2
        let side: Float = k == 0 ? 1 : -1
        let power = (0.65 + 0.18 * Float(i)) * ready * w
        let lift = pulse(t, at - 22, at - 9, at - 6, at) * power
        let slam = pulse(t, at - 2, at + 1, at + 4, at + 19) * power
        foot[k].y += 0.20 * lift
        shift += V(-0.10 * side * lift, -0.060 * slam, 0)
        hips.z += 0.13 * side * lift
        ribs.z += 0.05 * side * lift
        arm[k].pull(.raised, 0.8 * lift)
        arm[1 - k].pull(.staked, 0.8 * lift)
        arms(.hung, 0.55 * slam)
        flare += 0.8 * slam
        pop += 0.35 * slam
      }
      let hold = smooth(t, 104, 126) * ready * w
      crouch(0.8 * hold)
      arms(.staked, hold)
      let jump = arc(phase(h, -1, 4)) * w, land = pulse(h, 3, 6, 14, 31) * w
      foot[0].y += 0.13 * jump
      foot[1].y += 0.13 * jump
      track.y += 0.13 * jump
      crouch(1.0 * land)
      arms(.chopped, land)
      ribs.x += 0.35 * land
      flare += 1.1 * jump + 0.5 * land
    }

    // Weather and anything that comes out of the sky. It stands on its
    // pole and conducts, one arm up, the other out along the horizon.
    mutating func portend(_ b: BattleBeat, _ w: Float) {
      let a = b.age, h = b.impact
      let end: Float = b.status ? b.statusDuration - 57 : 194
      let load = pulse(a, 8, 38, 50, 74) * w
      let raise = pulse(a, 44, 82, end - 16, end) * w * (1 - smooth(h, 0, 5))
      let drop = max(pulse(a, end - 10, end, end + 10, end + 34) * w * (h < 0 ? 1 : 0), pulse(h, 0, 5, 13, 32))
      crouch(0.7 * load)
      arms(.trail, 0.8 * load)
      // The arms change places in notches while the wind gets up.
      let turn = notch(a, 92, 24, 2) * raise
      arm[0].pull(.sky, raise * (1 - turn))
      arm[0].pull(.staked, raise * turn)
      arm[1].pull(.staked, raise * (1 - turn))
      arm[1].pull(.sky, raise * turn)
      ribs += V(-0.16, 0.20 - 0.50 * turn, 0.09 - 0.18 * turn) * raise
      face += V(-0.42, 0, 0) * raise
      brim += 0.9 * raise
      flare += 0.55 * raise
      gust += V(0.9, 0, -0.5) * raise
      grin += 0.7 * raise
      arms(.chopped, drop)
      ribs.x += 0.30 * drop
      crouch(0.7 * drop)
      flare += 0.5 * drop
    }

    // Holds itself.
    mutating func gatherSelf(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let end = b.status ? b.statusDuration : 214
      switch b.move {
      case .protect, .harden, .defenseCurl, .lightScreen, .reflect, .substitute, .block:
        // Shuts. Two rows of thorns to the front and the hat clamped down.
        let lock = pulse(a, 10, 34, end - 54, end - 24) * w
        let slam = pulse(a, 28, 34, 36, 48) * w
        crouch(1.0 * lock)
        arms(.crossed, lock)
        ribs.x += 0.05 * lock + 0.05 * slam
        face.x += 0.22 * lock
        puff += 1.1 * lock
        flare += 0.5 * slam - 0.10 * lock
        for i in 0..<2 {
          let bump = pulse(a, 92 + 22 * Float(i), 95 + 22 * Float(i), 97 + 22 * Float(i), 108 + 22 * Float(i))
          ribs.x -= 0.05 * bump * w
          flare += 0.25 * bump * w
        }
      case .swordsDance, .dragonDance, .bulkUp, .focusEnergy, .howl:
        // A dance for a thing with one joint per arm: each beat a new
        // straight-armed shape, stamped into the ground.
        let up = pulse(a, 10, 26, end - 54, end - 26) * w
        let beat: Float = 21
        arms(.staked, up)
        for k in 0..<6 {
          let at = 30 + beat * Float(k)
          let on = pulse(a, at - 5, at, at + beat - 6, at + beat) * up
          let i = k % 2, side: Float = i == 0 ? 1 : -1
          arm[i].pull(k == 5 ? .raised : .sky, on)
          arm[1 - i].pull(k == 5 ? .raised : .hung, on)
          hips.z += 0.075 * side * on
          ribs += V(k == 5 ? -0.12 : 0, 0.30 * side * (k == 5 ? 0 : 1), -0.12 * side * (k == 5 ? 0 : 1)) * on
          face += V(k == 5 ? -0.24 : 0, -0.16 * side, 0.20 * side * (k == 5 ? 0 : 1)) * on
          foot[i].y += 0.085 * arc(phase(a, at - 11, at)) * up
          let stamp = pulse(a, at - 1, at + 1, at + 2, at + 9) * up
          shift.y -= 0.035 * stamp
          flare += 0.55 * stamp
        }
        grin += up
      default:
        // Growth, and sitting still on purpose. Roots down, arms open to
        // the light, every pleat filling.
        let still = pulse(a, 12, 58, end - 64, end - 16) * w
        let drink = pulse(a, 54, 96, 100, 124) + pulse(a, 112, end - 92, end - 82, end - 50)
        arms(.sky, 0.55 * still)
        arm[1].upper.y += 0.10 * still
        face += V(-0.36, 0, 0) * still
        ribs.x -= 0.10 * still
        puff += (0.8 + 1.1 * drink) * still
        shift.y += 0.015 * drink * still - 0.02 * still
        flare += 0.35 * drink * still
        brim += 0.7 * still
        for i in 0..<2 { arm[i].fore.y += 0.16 * drink * still }
      }
    }

    // Anything sent down the lane.
    mutating func project(_ b: BattleBeat, _ w: Float) {
      let a = b.age
      let load = pulse(a, 8, 44, 60, 88) * w
      let shot = b.status || b.impact < 0 ? 0 : 1 - smooth(b.impact, 9, 28)
      let held = b.status ? min(1, max(0, b.force)) : pulse(a, 66, 94, 196, 250) * (b.impact < 0 ? 1 : 0)
      let out = max(held * w * (1 - 0.7 * load), shot)
      switch b.move {
      case .absorb, .megaDrain, .gigaDrain:
        // Reaches for it with both arms, then draws it in along them. The
        // pleats fill from the feet and the hat opens as it swallows.
        let pull = b.move == .absorb ? b.force * w : out
        let gulp = b.move == .absorb ? b.restore * w : smooth(b.impact, 2, 10) * (1 - smooth(b.impact, 14, 30))
        crouch(0.6 * load)
        arms(.trail, 0.7 * load)
        arms(.open, pull)
        ribs.x += 0.14 * pull
        face += V(-0.10, 0, 0.10) * pull
        brim += 0.8 * pull
        grin += 0.9 * pull
        for i in 0..<2 {
          arm[i].fore += V(-0.55, 0.30, -0.45) * gulp
          arm[i].upper.y -= 0.35 * gulp
        }
        puff += 0.5 * pull + 1.5 * gulp
        ribs.x -= 0.34 * gulp
        face.x -= 0.34 * gulp
        flare += 0.8 * gulp
        shift.y += 0.012 * gulp
      case .solarBeam, .hyperBeam, .frenzyPlant, .hydroCannon, .blastBurn:
        // A plant at noon. Everything it has opens upward, then both arms
        // drop level and the soles dig in.
        let drinkEnd: Float = 104
        let sun = pulse(a, 18, 62, drinkEnd, drinkEnd + 34) * w * (1 - smooth(b.impact, 0, 4))
        let fire = max(pulse(a, drinkEnd + 8, drinkEnd + 36, 200, 250) * (b.impact < 0 ? 1 : 0) * w, shot)
        arms(.sky, sun)
        ribs.x -= 0.20 * sun
        face.x -= 0.44 * sun
        flare += 1.1 * sun
        brim += 0.9 * sun
        puff += 1.4 * sun
        arms(.aimed, fire)
        crouch(0.8 * fire)
        ribs.x += 0.05 * fire
        for i in 0..<2 { arm[i].upper.y += 0.32 * fire; arm[i].fore.y += 0.30 * fire }
        lean.x -= 0.035 * shot
        let kick = sin(a * 0.9) * fire
        for i in 0..<2 { arm[i].fore.y += 0.020 * kick }
        flare += 0.5 * fire
        gust.z -= 1.2 * fire
        grin += fire
      case .mudSlap, .sandAttack:
        // Drags one sole back through the sand and flicks it up the lane.
        let drag = pulse(a, 26, 52, 58, 68) * w
        let flick = pulse(a, 58, 68, 74, 92) * w
        foot[0].z -= 0.17 * drag
        foot[0].y += 0.010 * drag
        toe[0] -= 0.10 * drag
        foot[0] += V(-0.02, 0.15, 0.22) * flick
        toe[0] += 0.55 * flick
        shift += V(-0.10, -0.03, 0) * max(drag, flick)
        hips += V(-0.12 * flick, 0.18 * drag - 0.20 * flick, 0.05 * drag)
        ribs += V(0.16 * drag - 0.22 * flick, 0.20 * drag, 0)
        arms(.staked, 0.8 * max(drag, flick))
        arms(.trail, 0.5 * out)
        grin += max(flick, out)
      case .leer, .growl, .screech, .roar, .taunt, .attract, .flash, .confuseRay, .hypnosis, .yawn, .supersonic,
        .thunderWave, .shadowBall:
        // Does nothing at all, then its head falls to one side and the brim
        // comes up off two lamps.
        let crook = notch(a, 44, 12, 3) * (b.status ? 1 - smooth(a, b.statusDuration - 60, b.statusDuration - 30) : out) * w
        let loud = b.move == .growl || b.move == .screech || b.move == .roar || b.move == .supersonic
        crouch(0.45 * crook)
        ribs += V(0.16, -0.10, 0.04) * crook
        face += V(-0.12, 0.06, 0.50) * crook
        arms(.hung, 0.9 * crook)
        brim += 1.5 * crook
        flare += 0.25 * crook
        grin += 1.0 * crook
        shift.z += 0.050 * out
        if loud {
          let rasp = sin(a * 0.71) * out
          arms(.staked, 0.8 * out)
          face += V(-0.10, 0, 0.022 * rasp - 0.30) * out
          grin += (0.5 + 0.25 * rasp) * out
          flare += (0.5 + 0.10 * rasp) * out
          puff += 0.6 * load - 0.6 * out
        }
      default:
        // Bullet Seed, Poison Sting, Pin Missile: levels one arm along the
        // lane, steadies it on the other, and the thorns do the rest.
        crouch(0.5 * load)
        arm[0].pull(.cocked, 0.8 * load)
        ribs.y += 0.40 * load
        arm[0].pull(.aimed, out)
        arm[0].upper += V(0.34, 0.16, 0) * out
        arm[0].fore += V(0.46, 0.14, 0) * out
        arm[1].pull(.braced, 0.95 * out)
        hips.y -= 0.12 * out
        ribs += V(0.04, -0.52, 0) * out
        face += V(0.08, 0.34, 0.14) * out
        crouch(0.5 * out)
        brim += 0.5 * out
        grin += 0.7 * out
        // Five kicks, each a hard edge and a slow return.
        for k in 0..<5 {
          let at = 100 + 15 * Float(k)
          let kick = pulse(a, at - 1, at + 1, at + 1, at + 11) * out
          arm[0].fore += V(0.05, 0.13, 0) * kick
          arm[0].upper.y += 0.05 * kick
          ribs += V(-0.030, 0.045, 0) * kick
          flare += 0.18 * kick
        }
      }
    }

    // Sleeps the way it works: on its feet, arms over the bar, hat down.
    mutating func rest(_ b: BattleBeat, _ w: Float) {
      let end = b.statusDuration
      let hang = pulse(b.age, 14, 44, end - 40, end - 10) * w
      let sleep = pulse(b.age, 46, 86, end - 70, end - 46) * w
      let slow = sin((b.age - 46) * 0.062)
      arms(.hung, hang)
      ribs.x += 0.10 * hang
      face += V(0.46, 0.05, 0.20) * sleep
      ribs += V(0.12 - 0.035 * slow, 0, 0.05) * sleep
      shift.y -= 0.022 * sleep
      puff += (0.5 + 0.9 * slow) * sleep
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : 0.7
        arm[i].fore.x += 0.10 * sin((b.age - 60) * 0.062 * s + Float(i)) * sleep
      }
      // Starts to topple. Catches itself without waking.
      let nod = pulse(b.age, 116, 132, 134, 143) * w
      lean.x += 0.085 * nod
      let jerk = pulse(b.age, 134, 140, 142, 156) * w
      face.x -= 0.25 * jerk
      flare += 0.6 * jerk
    }

    mutating func defend(_ b: BattleBeat, _ weight: Float, _ moved: V, _ lift: Float) {
      if b.targetsSelf { return }
      let h = b.impact
      if b.missed {
        // Lets itself fall sideways out of the way, stiff as a board, and
        // walks back underneath itself.
        let out = phase(b.age, 47, 84), back = phase(b.age, 97, 140)
        let slip = pulse(b.age, 47, 76, 100, 134)
        track = moved
        track.y = 0
        let s: Float = moved.x < 0 ? -1 : 1
        for i in 0..<2 {
          let lead = (i == 0) == (s > 0)
          let u = lead ? phase(out, 0, 0.60) : phase(out, 0.36, 1)
          let v = lead ? phase(back, 0.36, 1) : phase(back, 0, 0.60)
          foot[i] = V(s * 0.50, 0, 0) * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = 0.10 * (arc(u) + arc(v))
        }
        hips.z -= 0.10 * s * (arc(out) - arc(back))
        ribs += V(0, 0.10, -0.40 * s) * slip
        face += V(0.05, -0.24, 0.16 * s) * slip
        arm[s > 0 ? 0 : 1].pull(.hung, 0.8 * slip)
        arm[s > 0 ? 1 : 0].pull(.raised, 0.9 * slip)
        shift.y -= 0.030 * slip
        gust.x += 1.2 * s * (arc(back) - arc(out))
        grin += pulse(b.age, 82, 90, 104, 126)
        return
      }
      var delay: Float = 0
      switch b.move {
      case .spark, .headbutt, .vitalThrow, .aerialAce: delay = 6
      case .bite, .thunderShock, .peck, .leafBlade: delay = 4
      case .facade, .poisonSting, .focusPunch, .lowKick, .pursuit, .furyCutter: delay = 7
      case .rockSmash, .bide: delay = 8
      case .falseSwipe, .dragonClaw, .faintAttack: delay = 5
      case .scratch, .cut: delay = 3
      case .waterGun, .thunderbolt: delay = 2
      default: break
      }
      let t = h - delay
      let brace = smooth(b.performanceAge, 40, 108) * weight * (1 - smooth(t, 0, 3))
      let press = b.pressure * weight * (1 - smooth(h, 1, 25))
      let ease = 1 - smooth(h, 29, 37)
      let blow = pulse(t, 0, 2.5, 6, 16) * ease
      // It does not guard. It stops moving and waits to be hit.
      arms(.hung, 0.75 * brace * (1 - press))
      ribs.x -= 0.03 * brace
      face += V(0.10, 0, 0.10) * brace
      arms(.crossed, 0.65 * press)
      ribs.x += 0.10 * press
      gust += V(0, 0, -1.4) * press
      flare += 0.4 * press
      // A post struck high rocks back on its heels and forward on its toes.
      // The arms and the hat are the only parts that know how to flail.
      let rock = b.knockout ? 0 : -0.20 * pulse(t, 0, 4, 7, 15) + 0.075 * pulse(t, 11, 17, 18, 25)
        - 0.028 * pulse(t, 22, 26, 27, 32)
      lean.x += rock * ease
      ribs += V(-0.14, 0.42, 0.06) * blow
      face += V(-0.30, 0.34, 0.22) * pulse(t, 1, 5, 9, 20) * ease
      let fling = pulse(t, 0, 4, 8, 20) * ease
      arm[0].pull(.staked, blow)
      arm[1].pull(.staked, blow)
      arm[0].fore += V(-0.3, 0.9, 0.5) * fling
      arm[1].fore += V(-0.3, -0.8, 0.6) * fling
      let after = pulse(t, 12, 17, 21, 31) * ease
      arm[0].fore += V(0, -0.5, 0) * after
      arm[1].fore += V(0, 0.35, 0) * after
      puff -= 1.0 * blow
      flare += 1.0 * pulse(t, 0, 3, 6, 18) * ease
      pop += 1.0 * pulse(t, 1, 6, 8, 17) * ease
      tip += V(-0.10, 0, 0.16) * pulse(t, 2, 7, 10, 20) * ease
      track = moved
      track.y = 0
      if !b.status && h >= 0 {
        // Sample the move's own shove at touchdown. Stagger back to those
        // prints, stand on them, then walk home one foot at a time.
        let contact = min(20, delay + 14)
        var sample = b
        sample.contact = (b.contact ?? 0) - h + contact
        var landed = Pose(position: .zero, yaw: 0)
        sample.apply(&landed, actor: -b.side)
        let mark = lane(landed.position, -b.side) * 0.8
        let step = min(1, length(mark) * 4)
        let out = phase(h, delay + 1, contact), home = b.knockout ? 0 : phase(h, 21, 37)
        track = mark * (smooth(out, 0, 1) - smooth(home, 0, 1))
        for i in 0..<2 {
          let u = phase(out, i == 0 ? 0.30 : 0, i == 0 ? 1 : 0.66)
          let v = phase(home, i == 0 ? 0 : 0.42, i == 0 ? 0.58 : 1)
          foot[i] = mark * (smooth(u, 0, 1) - smooth(v, 0, 1))
          foot[i].y = (0.060 * arc(u) + 0.060 * arc(v)) * step
        }
        // Only a real throw takes it off the ground.
        let air = max(0, lift - 0.24) * (b.knockout ? 1 - smooth(h, 22, 31) : 1)
        track.y = 0.015 * arc(out) * step + air
        for i in 0..<2 { foot[i].y += air }
      }
      if b.knockout { faint(t) }
    }

    // It does not crumple. It rocks once, stands there a moment longer than
    // it should, and goes over backwards in one piece with its arms out.
    mutating func faint(_ t: Float) {
      lean.x -= 0.16 * pulse(t, 0, 4, 6, 12)
      lean.x += 0.10 * pulse(t, 8, 13, 14, 20)
      let stiff = smooth(t, 6, 13)
      arms(.staked, stiff)
      let u = phase(t, 17, 33)
      let fall = u * u * (0.45 + 0.55 * u * u)
      let bounce = arc(phase(t, 33, 40)) + 0.3 * arc(phase(t, 40, 45))
      lean.x -= 1.50 * fall - 0.075 * bounce
      hips += (V.zero - hips) * stiff
      ribs += (V(-0.03, 0, 0) - ribs) * stiff
      face += (V(0.10, 0.05, 0) - face) * stiff
      face.y += 0.12 * pulse(t, 13, 15, 16, 19)
      shift += (V(0, 0.02, 0) - shift) * stiff
      // The arms land last and give up at the elbow.
      let flop = smooth(t, 34, 42)
      let near = Arm(upper: V(0.97, 0.20, -0.10), fore: V(0.60, 0.80, -0.08), palm: V(0.5, -0.8, 0.1), wrist: 0.05)
      let far = Arm(upper: V(0.98, -0.12, -0.10), fore: V(0.80, -0.60, -0.10), palm: V(-0.4, -0.9, 0.1), wrist: 0.05)
      arm[0].pull(near, flop)
      arm[1].pull(far, flop)
      arm[0].upper.z += 0.5 * arc(u) + 0.35 * bounce
      arm[1].upper.z += 0.5 * arc(u) + 0.35 * bounce
      toe[0] += 0.10 * bounce
      // The hat floats down after it and settles over the face.
      flare = flare * (1 - stiff) + 1.0 * pulse(t, 22, 31, 33, 46)
      pop += 1.0 * pulse(t, 27, 34, 36, 47)
      tip.x += 0.10 * smooth(t, 36, 48)
      puff -= 0.8 * smooth(t, 33, 44)
      grin -= 0.6 * stiff
    }

    // Beside a beaten opponent it tips its hat. For the trainer it dances
    // the way scarecrows do when nobody is in the field.
    mutating func celebrate(_ t: Float, _ w: Float, jump: Bool) {
      if jump {
        let up = pulse(t, 4, 12, 66, 82) * w
        arms(.staked, up)
        for k in 0..<4 {
          let at = 10 + 14 * Float(k)
          let on = pulse(t, at - 3, at + 2, at + 10, at + 15) * w
          let i = k % 2, side: Float = i == 0 ? 1 : -1
          // One elbow snaps up, the other hangs. A hop to change over.
          arm[i].upper += V(0, 0.10, 0) * on
          arm[i].fore += V(-0.75, 1.05, 0.05) * on
          arm[1 - i].fore += V(-0.75, -1.0, 0.05) * on
          arm[i].palm += V(-0.8, 0.8, 0) * on
          arm[1 - i].palm += V(-0.9, 0.6, 0) * on
          ribs += V(0, 0.10 * side, -0.11 * side) * on
          face += V(-0.06, 0, 0.26 * side) * on
          hips.z += 0.07 * side * on
          let hop = arc(phase(t, at - 5, at + 5)) * w
          track.y += 0.075 * hop
          foot[0].y += 0.075 * hop
          foot[1].y += 0.075 * hop
          foot[i] += V(side * 0.12, 0.10, 0.06) * pulse(t, at - 2, at + 2, at + 6, at + 11) * w
          shift.x -= side * 0.05 * on
          let land = pulse(t, at + 4, at + 6, at + 7, at + 13) * w
          shift.y -= 0.030 * land
          flare += 0.7 * hop + 0.3 * land
          pop += 0.5 * hop
        }
        face.x -= 0.10 * up
        brim += 0.8 * up
        grin += 1.1 * up
      } else {
        let reach = pulse(t, 6, 18, 44, 58) * w
        let bow = pulse(t, 22, 32, 40, 54) * w
        // Knuckles to the front of the brim, a small dip, and back.
        let brimward = Arm(upper: V(0.62, 0.12, 0.78), fore: V(-0.42, 0.80, 0.30), palm: V(-0.5, -0.3, -0.8), wrist: 0.1)
        arm[0].pull(brimward, reach)
        ribs += V(0.16, -0.08, 0) * bow
        face += V(0.26, 0.05, 0.08) * bow
        tip.x += 0.16 * bow
        brim += 0.9 * pulse(t, 46, 56, 74, 88) * w
        grin += 0.9 * pulse(t, 40, 54, 74, 88) * w
        face.y += 0.12 * pulse(t, 50, 56, 74, 88) * w
      }
    }

    // Dropped into the ground like a stake. It quivers. The hat follows.
    mutating func arrive(_ t: Float, _ settle: Float) {
      let air = 1 - smooth(t, -16, 0)
      arms(.staked, max(air, pulse(t, -4, 0, settle + 14, settle + 30)))
      let since = max(0, t)
      let quiver = sin(since * 0.62) * exp(-since * 0.085) * smooth(t, 0, 2) * (1 - smooth(t, 34, 46))
      lean.z += 0.085 * quiver
      face.z -= 0.16 * quiver
      let land = pulse(t, -2, 2, 4, 15)
      crouch(0.7 * land)
      for i in 0..<2 {
        let s: Float = i == 0 ? 1 : -1
        arm[i].fore.y += (0.35 * s * quiver - 0.75 * land)
      }
      flare += 1.2 * pulse(t, -20, -8, 6, 30)
      pop += 1.3 * pulse(t, -8, 0, 6, 24)
      // Then the lamps come on.
      let wake = pulse(t, settle + 18, settle + 24, settle + 40, settle + 60)
      brim += 1.2 * wake
      grin += 1.0 * wake
      face += V(-0.05, 0, 0.14) * wake
    }
  }

  private static func lane(_ p: SIMD2<Float>, _ actor: Float) -> V {
    let f = SIMD2<Float>(0.8, -0.6) * actor
    return V(-actor * dot(p, SIMD2(f.y, -f.x)), 0, dot(p, f))
  }

  // Everything the performance depends on, sampled some frames ago. Hat and
  // forearms are driven by the difference between samples.
  private struct Sample {
    var stance: Stance
    var root = Pose(position: .zero, yaw: 0)
    var yaw: Float = 0
    var fadeLift: Float = 0
    var submerged = false
    var cast = false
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
    var busy = pulse(cheer, 0, 9, 62, 80)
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
    out.fadeLift = fadeLift
    let moved = lane(root.position, actor) * motion
    // Shared casts can spin a round body. Two planted feet allow the hips a
    // quarter of that, so ease every borrowed turn into a limit.
    out.yaw = 0.45 * tanh(root.yaw * motion / 0.45)
    if let b = shot {
      if b.side == actor {
        if b.move == .dig || b.move == .dive || b.move == .fly {
          // The move owns the whole body while it is out of sight.
          out.submerged = true
          out.stance.arms(.raised, smooth(b.age, 16, 44) * weight)
          out.stance.flare += 0.8 * smooth(b.age, 16, 44) * weight
        } else if b.move == .faintAttack && !b.missed {
          out.submerged = true
          out.stance.ambush(b)
        } else if b.move == .rest {
          out.stance.rest(b, weight)
        } else if b.move == .earthquake || b.move == .magnitude {
          out.yaw = 0
          out.stance.quake(b, weight)
        } else if b.ranged || b.targetsSelf {
          // Shared casts lean the body well past two short stilts. Take what
          // the hips can give with both soles down.
          let give = moved * (0.13 * tanh(length(moved) / 0.13) / max(0.0001, length(moved)))
          out.stance.track = give
          for i in 0..<2 { out.stance.foot[i] = give * (i == 0 ? 0.8 : 0) }
          out.cast = true
          switch b.move {
          case .rainDance, .sunnyDay, .hail, .sandstorm, .futureSight, .thunder, .shockWave,
            .psychic, .blizzard, .sheerCold, .rockSlide, .twister, .surf, .muddyWater, .waterSpout:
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
      if hero ? event.sending : (event.foeThrow ?? 0) >= 32 { out.stance.arrive(t, hero ? 10 : 14) }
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
    guard joints.count == 41, joints[3].name == "LFoot", joints[10].name == "LArm",
      joints[15].name == "HairA1", joints[40].name == "RHand"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }

    let hero = species == event.ally.species
    let near: Float = hero ? -1 : 1
    var now = sample(event, hero: hero, lag: 0)
    let late = sample(event, hero: hero, lag: 3)
    let later = sample(event, hero: hero, lag: 8)
    if now.cast {
      // A shove carries the leading foot. Step it along, never skate.
      let before = sample(event, hero: hero, lag: 1)
      let v = (now.stance.foot[0] - before.stance.foot[0]) * V(1, 0, 1)
      now.stance.foot[0].y += 0.05 * smooth(length(v), 0.002, 0.016)
    }
    let frame: M
    if now.submerged {
      frame = matrix_identity_float4x4
    } else {
      // Field tilts about ground zero after skinning. Undo that and solve
      // on a level floor. A dissolve keeps its own lift and scale.
      let root = now.root
      let track = now.stance.track * V(near, 0, 1)
      let ahead = SIMD2<Float>(0.8, -0.6) * -near
      let delta = V(dot(root.position, SIMD2(ahead.y, -ahead.x)), 0, dot(root.position, ahead))
      let unpitch = Q(angle: -root.tilt, axis: right)
      let offset = Q(angle: -root.yaw, axis: up).act(track - delta)
      let level = unpitch * Q(angle: now.yaw + near * now.stance.spin - root.yaw, axis: up)
      frame = transform(level, .zero, unpitch.act(offset - up * (root.lift * (1 - now.fadeLift))))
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
    _ j: [RescueJoint], _ now: Sample, _ late: Sample, _ later: Sample, _ near: Float, _ frame: M
  ) -> [M] {
    let p = now.stance
    let angles = V(1, near, near)
    let hips = turn(p.hips * angles)
    let ribs = turn(p.ribs * angles)
    let head = turn(p.face * angles)
    let none = Q(angle: 0, axis: up)
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func attach(_ i: Int, _ q: Q) {
      let pivot = j[i].pivot
      let parent = j[i].parent
      m[i] = transform(q, pivot, parent < 0 ? pivot : point(m[parent], pivot))
    }

    // Loose parts answer the air they move through and the jolts under them.
    let v0 = (p.track + p.shift - late.stance.track - late.stance.shift) / 3
    let v1 = (late.stance.track + late.stance.shift - later.stance.track - later.stance.shift) / 5
    let fall = max(-0.8, min(1.3, -v0.y * 16))
    let jolt = max(-0.8, min(0.8, (v0.y - v1.y) * 11))
    let twist = max(-0.9, min(0.9, ((late.stance.face.y - p.face.y) + (late.stance.spin - p.spin) * 0.35) * near))
    let nod = max(-0.6, min(0.6, late.stance.face.x + late.stance.lean.x - p.face.x - p.lean.x))
    let roll = max(-0.6, min(0.6, (late.stance.face.z + late.stance.lean.z - p.face.z - p.lean.z) * near))

    attach(0, hips)
    attach(7, simd_slerp(hips, ribs, 0.42))
    attach(8, ribs)
    // Pleats: wider all round, no taller. Limbs ride the surface unscaled.
    func swell(_ i: Int, _ amount: Float) {
      let c = j[i].pivot
      var s = matrix_identity_float4x4
      s.columns.0.x = 1 + amount
      s.columns.2.z = 1 + amount * 1.25
      m[i] = m[i] * transform(none, .zero, c) * s * transform(none, c, .zero)
    }
    let puff = max(-1.2, min(2.4, p.puff + 0.3 * (later.stance.puff - p.puff)))
    attach(13, simd_slerp(ribs, head, 0.48))
    attach(14, head)

    // The hat: a cap that tips and hops, four corners of three joints each,
    // and a stiff star that arrives late.
    let hop = max(0, p.pop) * 0.050 + max(0, fall) * 0.012
    let cap = head * turn(V(p.tip.x + 0.10 * nod, near * p.tip.y + 0.12 * twist, near * p.tip.z + 0.10 * roll))
    attach(15, cap)
    m[15].columns.3 += SIMD4(head.act(V(0, hop, 0)), 0)
    attach(16, cap * turn(V(0.45 * nod - 0.10 * jolt, 0, 0.45 * roll)))
    let drift = head.inverse.act(V(near * p.gust.x, 0, p.gust.z) - V(near * v0.x, 0, v0.z) * 13)
    for (n, (first, out)) in [(17, V(0, 0, 1)), (20, V(0, 0, -1)), (23, V(1, 0, 0)), (26, V(-1, 0, 0))].enumerated() {
      let lee = dot(out, drift)
      let wind = min(1.4, length(drift))
      // Air runs along the hem: each corner lifts after its neighbour.
      let beat = Float([0, 2, 1, 3][n]) * 1.35
      let flap = wind * (0.10 * sin(p.phase * 0.135 - beat) + 0.055 * sin(p.phase * 0.29 - beat * 1.7))
      let tilt = -out.z * nod * 0.55 + out.x * roll * 0.55
      var rise = 0.34 * p.flare + 0.17 * max(0, lee) + 0.30 * fall - 0.10 * jolt + flap + tilt
      if n == 0 { rise += 0.30 * p.brim }
      // Flat on its back, the rear corner folds up under the skull.
      if n == 1 { rise += 1.1 * smooth(-p.lean.x, 0.55, 1.35) }
      // The hem may brush the skull. It may not go through it.
      rise = rise < 0 ? -0.10 * tanh(-rise / 0.10) : 1.05 * tanh(rise / 1.05)
      let hinge = cross(out, up)
      var q = cap
      for k in 0..<3 {
        let share: [Float] = [0.42, 0.62, 0.80]
        let drag = twist * (0.16 + 0.12 * Float(k))
        q = q * Q(angle: rise * share[k], axis: hinge) * Q(angle: drag, axis: up)
        attach(first + k, q)
      }
    }

    // The mouth is a row of holes. They stretch toward a grin, corners last.
    let grin = max(-0.7, min(1.5, p.grin))
    attach(29, head)
    for (k, c) in [(30, Float(0)), (31, 1), (32, 2), (33, 3), (34, 1), (35, 2), (36, 3)] {
      let s: Float = k > 33 ? -1 : k == 30 ? 0 : 1
      attach(k, head * turn(V(0, 0, s * 0.10 * grin)))
      m[k].columns.3 += SIMD4(head.act(V(s * 0.0035 * c, 0.0040 * (c - 1.6), 0) * grin), 0)
      let pivot = j[k].pivot
      var wide = matrix_identity_float4x4
      wide.columns.0.x = 1 + 0.10 * grin
      wide.columns.1.y = 1 + (0.26 - 0.03 * c) * grin
      m[k] = m[k] * transform(none, .zero, pivot) * wide * transform(none, pivot, .zero)
    }

    // Lower the whole frame to the shorter available reach before solving
    // either leg. No stretched stilts.
    let yaw = Q(angle: -now.yaw, axis: up)
    var center = p.shift * V(near, 1, 1) + up * p.track.y
    var feet = [(V, Q)]()
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 4
      let base = j[k + 2].pivot
      let excursion = p.foot[i] - p.track * V(1, 0, 1)
      let print = V(base.x - s * 0.045, 0, base.z + (i == 0 ? 0.045 : -0.045))
      var ankle = yaw.act(print + excursion * V(near, 0, 1))
      let height = max(0, p.foot[i].y)
      // The cut of the sole is slanted. Roll the ankle until it lies flat,
      // less so in the air where the leg swings as one stick.
      let flat = 0.33 * (1 - 0.35 * smooth(height, 0, 0.12))
      let stand = Q(angle: 0.10 * s - now.yaw * (1 - smooth(height, 0, 0.1)), axis: up)
        * Q(angle: -p.toe[i] + min(0.35, 0.9 * height), axis: right) * Q(angle: -s * flat, axis: forward)
      let low = -j.surface.reach(
        (k + 2)...(k + 2), from: base, toward: stand.inverse.act(-up), or: base.y)
      ankle.y = height - low
      let socket = point(m[0], j[k].pivot)
      let total = length(j[k + 1].pivot - j[k].pivot) + length(base - j[k + 1].pivot) - 0.002
      let away = (ankle - socket - center) * V(1, 0, 1)
      if length(away) > total * 0.90 { ankle -= away * (1 - total * 0.90 / length(away)) }
      let run = length((ankle - socket - center) * V(1, 0, 1))
      let cap = ankle.y - socket.y + sqrt(max(0, total * total - run * run))
      let slack = center.y - cap
      center.y -= 0.5 * (slack + sqrt(slack * slack + 0.000004))
      feet.append((ankle, stand))
    }

    // Arms, in the chest frame. The forearm trails the shoulder by a sample.
    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 9 : 37
      let side = V(s, 1, 1)
      var a = p.arm[i]
      let before = late.stance.arm[i]
      a.fore += (before.fore - a.fore) * 0.30
      a.palm += (before.palm - a.palm) * 0.25
      // Loose in the elbow when the ground jumps or the trunk whips round.
      let whip = max(-0.7, min(0.7, (late.stance.ribs.y - p.ribs.y) * (i == 0 ? 1 : -1)))
      a.fore += V(0, -0.30 * jolt + 0.25 * fall, 0.30 * whip)
      let restUpper = normalize(j[k + 2].pivot - j[k + 1].pivot)
      let restFore = normalize(j[k + 3].pivot - j[k + 2].pivot)
      let upper = normalize(a.upper * side)
      let fore = normalize(a.fore * side)
      let palm = a.palm * side
      attach(k, ribs * simd_slerp(none, Q(from: restUpper, to: upper), 0.22))
      let plain = Q(from: restUpper, to: upper)
      let roll = grip(fore, palm) * grip(restFore, V(0, -1, 0)).inverse
      let bend = Q(from: normalize(plain.act(restFore)), to: fore) * plain
      // Carry some of the forearm's roll into the upper arm.
      let share = simd_slerp(none, nearer(bend.inverse * roll), 0.42)
      attach(k + 1, ribs * plain * share)
      attach(k + 2, ribs * nearer(simd_slerp(bend * share, roll, 0.60)))
      let lag = max(-0.5, min(0.5, dot(normalize(before.fore * side) - fore, normalize(palm)) * 0.7))
      attach(k + 3, ribs * roll * Q(angle: -s * (a.wrist - lag), axis: forward))
    }

    for i in 0...1 {
      let s: Float = i == 0 ? near : -near
      let k = s > 0 ? 1 : 4
      let (ankle, stand) = feet[i]
      let hip = point(m[0], j[k].pivot)
      let target = ankle - center
      let thigh = length(j[k + 1].pivot - j[k].pivot)
      let shin = length(j[k + 2].pivot - j[k + 1].pivot)
      let span = target - hip
      let d = max(abs(thigh - shin) + 0.05, min(thigh + shin - 0.001, length(span)))
      let end = hip + span / max(0.0001, length(span)) * d
      let knee = hinge(hip, end, thigh, shin, V(s * 0.35, 0, 1))
      func aim(_ link: Int, _ next: Int, _ start: V, _ stop: V) {
        let u = j[next].pivot - j[link].pivot
        m[link] = transform(Q(from: normalize(u), to: normalize(stop - start)), j[link].pivot, start)
      }
      aim(k, k + 1, hip, knee)
      aim(k + 1, k + 2, knee, end)
      m[k + 2] = transform(stand, j[k + 2].pivot, target)
    }
    swell(8, 0.026 * puff)
    swell(7, 0.034 * puff)
    swell(0, 0.022 * puff)

    // Tip the finished figure on the edge of its soles.
    var base = frame
    if length_squared(p.lean) > 0 {
      let print = (p.foot[0] + p.foot[1]) * 0.5 - p.track
      let edge = V(
        near * print.x + (p.lean.z * near < 0 ? 0.42 : -0.42) * smooth(abs(p.lean.z), 0, 0.02), max(0, p.track.y),
        print.z + (p.lean.x < 0 ? -0.236 : 0.236) * smooth(abs(p.lean.x), 0, 0.02))
      base = frame * transform(turn(p.lean * angles), edge, edge)
    }
    base = base * transform(none, .zero, center)
    for i in m.indices { m[i] = base * m[i] }
    return m
  }
}
