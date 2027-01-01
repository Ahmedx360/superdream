import simd

// Regular #120. A star with no face, so the whole creature has to speak:
// five arms that curl and a stone that beats. It walks on two points and
// throws itself like a blade. Feet are solved from the hide, never keyed.
// The arms sample the same performance a few ticks back and trail it.
enum StaryuRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)
  private static let full = 2 * Float.pi
  private static let fifth = 2 * Float.pi / 5
  private static let hub = V(0, 524, -60) / 768
  // Crown, arm, foot, foot, arm. The first arm and foot are on +X.
  private static let spokes: [Float] = [90, 18, -54, -126, 162].map { $0 * .pi / 180 }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  // Fast off the mark, then friction.
  private static func coast(_ t: Float, _ span: Float) -> Float {
    let u = 1 - min(1, max(0, t / span))
    return 1 - u * u * u
  }
  // Carry a spin on round to the next rest instead of winding it back.
  // Five arms make a rest every fifth of a turn, if the strap may move.
  private static func home(_ angle: Float, _ w: Float) -> Float {
    angle + (ceilf(angle / full - 0.02) * full - angle) * w
  }
  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  // Lean from upright towards (toward the camera side, forward).
  private static func bow(_ v: V2) -> Q {
    let r = length(v)
    return r < 1e-5 ? Q(angle: 0, axis: up) : Q(angle: r, axis: V(v.y, 0, -v.x) / r)
  }

  private struct Arm {
    // Out is up for an arm and away from the other foot for a leg. The
    // crown nods to the camera side. Curl brings the tip forward. Hook is
    // more of the same curl, gathered in the last two links.
    var out: Float = 0
    var curl: Float = 0
    var hook: Float = 0
    mutating func pose(_ w: Float, _ o: Float, _ c: Float, _ h: Float = 0) {
      out += (o - out) * w
      curl += (c - curl) * w
      hook += (h - hook) * w
    }
  }

  private struct Star {
    // Positive X, turn and wheel are authored for the camera side.
    var shift = V.zero
    var lean = V2.zero
    var turn: Float = 0
    var dive: Float = 0  // Core down flat is a quarter turn, on its back is minus.
    var wheel: Float = 0
    var crown = Arm()
    var arm = [Arm(), Arm()]  // camera side, far side
    var leg = [Arm(), Arm()]
    var beat: Float = 0
    var plant: Float = 1

    mutating func arms(_ w: Float, _ o: Float, _ c: Float, _ h: Float = 0) {
      arm[0].pose(w, o, c, h)
      arm[1].pose(w, o, c, h)
    }
    mutating func legs(_ w: Float, _ o: Float, _ c: Float, _ h: Float = 0) {
      leg[0].pose(w, o, c, h)
      leg[1].pose(w, o, c, h)
    }
    mutating func all(_ w: Float, _ o: Float, _ c: Float, _ h: Float = 0) {
      crown.pose(w, 0, c, h)
      arms(w, o, c, h)
      legs(w, o, c, h)
    }
    // Weight goes into the feet by splaying them, and the arms sag late.
    mutating func crouch(_ w: Float) {
      leg[0].out += 0.42 * w
      leg[1].out += 0.42 * w
      leg[0].hook += 0.2 * w
      leg[1].hook += 0.2 * w
      arm[0].out -= 0.3 * w
      arm[1].out -= 0.3 * w
      crown.curl += 0.22 * w
      lean.y += 0.07 * w
    }

    // The stone answers the stars: two flashes, a third, and a long wait.
    static func lamp(_ frame: Int) -> Float {
      let t = Float(frame % 208)
      return pulse(t, 6, 13, 16, 34) + 0.72 * pulse(t, 28, 35, 38, 60) + 0.4 * pulse(t, 104, 113, 118, 146)
    }

    // One foot carries it while the other lets go. Nothing repeats inside
    // eleven seconds, and each piece ends on both feet. `mark` is the
    // frame where this rest was, or will be, interrupted.
    mutating func idle(_ frame: Int, _ quiet: Float, _ mark: Int) {
      let t = Float(frame % 660)
      let sigh = Float(frame % 132)
      let breath = pulse(sigh, 0, 46, 55, 124)
      arm[0].out = 0.03 + 0.11 * breath
      arm[1].out = 0.02 + 0.1 * pulse(sigh, 8, 52, 60, 131)
      arm[0].curl = 0.13 - 0.07 * breath
      arm[1].curl = 0.13 - 0.06 * breath
      crown.curl = 0.09 - 0.12 * breath
      crown.out = 0.03
      leg[0].out = -0.02 - 0.03 * breath
      leg[1].out = -0.02 - 0.03 * breath
      beat = Star.lamp(frame) * quiet

      // Shift to the far foot, peel the near one and set it down again.
      let a = pulse(t, 66, 88, 104, 126) * quiet
      let b = pulse(t, 122, 143, 160, 184) * quiet
      lean.x += -0.13 * a + 0.15 * b
      leg[0].pose(a, 0.2, 0.42, 0.25)
      leg[1].pose(b, 0.24, 0.46, 0.28)
      arm[0].out += 0.34 * a - 0.22 * b
      arm[1].out += 0.38 * b - 0.2 * a
      crown.out += 0.3 * a - 0.34 * b
      turn += -0.12 * a + 0.15 * b

      // Feel the air with the crown. It goes over one way, then the other,
      // and the tip is always the last to know.
      let sniff = pulse(t, 214, 238, 262, 282) * quiet
      let again = pulse(t, 266, 294, 318, 346) * quiet
      crown.out += 0.62 * sniff - 0.55 * again
      crown.curl += 0.4 * sniff + 0.52 * again
      crown.hook += 0.5 * sniff + 0.62 * again
      turn += 0.2 * sniff - 0.24 * again
      arm[0].curl += 0.22 * again
      arm[1].curl += 0.26 * sniff

      // Stretch every arm open to the tide, hold, and let go in order.
      let open = pulse(t, 384, 414, 436, 462) * quiet
      crown.pose(pulse(t, 388, 418, 430, 456) * quiet, 0, -0.5, -0.1)
      arm[0].pose(open, 0.2, -0.5, -0.12)
      arm[1].pose(pulse(t, 384, 414, 444, 470) * quiet, 0.2, -0.5, -0.12)
      lean.y -= 0.075 * open
      beat += 0.7 * pulse(t, 398, 412, 418, 446) * quiet

      // Skip once round on the spot. It leaves off one foot, lands on two.
      let load = pulse(t, 506, 521, 523, 531) * quiet
      let hop = arc(t, 526, 554) * quiet
      let land = pulse(t, 551, 556, 559, 578) * quiet
      crouch(0.8 * load + 0.9 * land)
      turn += 0.36 * load
      shift.y += 0.2 * hop
      // Cut off part way, go home by whichever way round is shorter.
      let cut = Float(((mark % 660) + 660) % 660)
      turn -= full * (smooth(t, 525, 556) - (quiet < 1 ? smooth(cut, 525, 556).rounded() : 0)) * quiet
      arms(0.8 * hop, 0.42, 0.1)
      legs(0.7 * hop, -0.24, 0.1)
      plant = 1 - smooth(hop, 0, 0.2)
    }

    // Out of the ball edge-on like a skimmed stone, then up on its points.
    mutating func emerge(_ t: Float, _ end: Float) {
      let fly = 1 - smooth(t, end - 17, end - 7)
      dive = 1.2 * fly
      wheel = -2 * full * (1 - coast(t, end - 6))
      shift.y = 0.34 * pulse(t, 0, 6, end - 17, end - 7)
      all(fly, 0.05, -0.3, -0.12)
      crouch(pulse(t, end - 9, end - 5, end - 4, end))
      beat = pulse(t, end - 14, end - 7, end - 5, end)
      plant = 1 - fly
    }

    // Tackle and everything that hits with the body. Coil down on two
    // feet, spring, tip the edge at the foe, and only bite on the result.
    mutating func fling(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let live = weight * (1 - smooth(h, 0, 5))
      let heavy: Bool
      switch b.move {
      case .doubleEdge, .headbutt, .facade, .strength, .waterfall, .outrage, .dive: heavy = true
      default: heavy = false
      }
      let back = pulse(t, 14, 58, 84, 107) * live
      let coil = pulse(t, 60, 88, 95, 112) * live
      let fly = smooth(t, 103, 142) * live
      // Wind up against the throw. Each arm that comes over is a blade.
      wheel += 0.62 * back + 0.3 * coil
      let turns: Float = b.missed ? 1 : heavy ? 2 : 3
      let thrown = smooth(t, 98, 182) * 0.86 + 0.14 * smooth(h, 0, 5)
      // A miss still has to come round to the feet before it can stand.
      wheel -= turns * full * (thrown + (1 - thrown) * (1 - weight))
      let hit = pulse(h, 0, 3, 6, 15)
      let away = arc(h, 7, 30)
      let land = pulse(h, 27, 31, 33, 45)
      dive += (heavy ? 0.42 : 0.86) * fly + (heavy ? 0.2 : 0.72) * hit
      lean += V2(-0.05, -0.2) * back
      dive -= 0.34 * away
      wheel -= full * smooth(h, 6, 30)
      crouch(coil + 0.9 * land)
      shift.y += 0.1 * fly + 0.12 * hit
      shift.z -= 0.05 * back
      arm[0].pose(back, 0.1, 0.1, 0.2)
      arm[1].pose(back, 0.34, 0.55, 0.3)
      all(fly, 0, -0.26, -0.16)
      all(hit, heavy ? 0 : 0.12, heavy ? 0.72 : 0.5, 0.3)
      all(away, 0.12, -0.34, -0.2)
      beat += 0.4 * back + coil + 1.1 * hit
      plant = 1 - max(fly, hit, smooth(h, 4, 9) * (1 - smooth(h, 26, 31)))
    }

    // Rapid Spin lies out flat and lets every arm have its turn.
    mutating func gyre(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let load = pulse(t, 2, 21, 25, 38) * weight
      let flat = smooth(t, 26, 48) * weight * (1 - smooth(h, 17, 31))
      let brake = pulse(h, 27, 32, 34, 46)
      wheel += 0.8 * load
      let run = max(0, min(t, 210) - 28)
      let rate: Float = b.move == .rollout ? 0.26 : 0.44
      wheel -= home(rate * run * min(1, run / 30) + 0.4 * max(0, min(h, 18)),
        max(smooth(h, 12, 32), 1 - weight))
      crouch(0.9 * load + 0.8 * brake)
      if b.move == .rollout {
        // Up on edge and rolling along its points toward the foe.
        turn += 1.25 * flat
        all(flat, 0.1, 0.12, 0.25)
      } else {
        dive += 1.38 * flat
        shift.y += 0.42 * flat + 0.05 * sin(t * 0.13) * flat
        all(flat, 0, -0.16, -0.1)
      }
      beat += load + 0.7 * flat
      plant = 1 - flat
    }

    // Water and light leave by the stone. Draw the arms round it, brace
    // the feet, then snap open and ride the recoil.
    mutating func jet(_ b: BattleBeat, _ live: Float, _ clock: Float) {
      let t = b.age, h = b.impact
      let big = b.move == .hydroPump || b.move == .hydroCannon || b.move == .hyperBeam || b.move == .solarBeam
      let size: Float = big ? 1.35 : 1
      let draw = pulse(t, 3, 38, 44, 58) * live
      let aim = smooth(t, 45, 60) * live
      let jolt = pulse(t, 50, 58, 61, 84) * live
      let kick = pulse(h, 0, 4, 8, 20)
      let settle = pulse(h, 14, 22, 24, 38)
      lean += V2(0, -0.17 * size) * draw + V2(0, 0.13) * aim - V2(0, 0.12 * size) * jolt
      lean += V2(0, -0.2 * size) * kick + V2(0, 0.08) * settle
      shift.z -= 0.05 * size * jolt
      crown.pose(draw, 0, 1.15, 0.6)
      arms(draw, 0.12, 1.1, 0.6)
      legs(draw, 0.34, 0.1, 0.1)
      // Held open, each arm shudders on its own as the pressure runs by.
      let run = aim * (big ? 1 : 0.6)
      crown.pose(aim, 0.05 * sin(clock * 0.83) * run, -0.36 * size, -0.2)
      arm[0].pose(aim, 0.24 + 0.05 * sin(clock * 0.97) * run, -0.34 * size, -0.2)
      arm[1].pose(aim, 0.24 + 0.05 * sin(clock * 0.89 + 2) * run, -0.34 * size, -0.2)
      legs(aim, 0.3 * size, -0.12, 0.1)
      all(0.8 * kick, 0.2, 0.5, 0.35)
      beat += 0.9 * draw + aim * (0.9 + 0.35 * sin(clock * 0.55)) + 0.6 * kick
    }

    // Up off the ground, square to the foe, turning one slow fifth at a
    // time. Each point reaches the top and the stone answers it.
    mutating func hover(_ b: BattleBeat, _ live: Float, _ weight: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 3, 24, 28, 42) * live
      let hold = smooth(t, 30, 66) * live
      let send = pulse(h, 0, 4, 9, 25)
      let drop = pulse(h, 25, 30, 32, 44)
      let fall = 1 - smooth(h, 16, 28)
      let steps = (0..<5).reduce(Float(0)) { $0 + smooth(t, 48 + Float($1) * 33, 66 + Float($1) * 33) }
      wheel -= home(fifth * steps, max(smooth(h, 1, 24), 1 - weight))
      for i in 0..<5 {
        beat += pulse(t, 58 + Float(i) * 33, 65 + Float(i) * 33, 67 + Float(i) * 33, 86 + Float(i) * 33) * live
      }
      crouch(0.9 * load + 0.9 * drop)
      shift.y += 0.3 * max(hold, send * 0.9) * fall + 0.028 * sin(t * 0.061) * hold
      lean.y += -0.08 * hold + 0.25 * send
      let swell = 0.12 * sin(t * 0.061 - 0.9)
      all(hold, 0.06, 0.18 + swell, 0.22)
      all(send, 0, -0.62, -0.3)
      beat += 1.2 * send
      plant = 1 - max(hold, send)
    }

    // Swift and the winds are thrown off the points: gather, one full
    // cartwheel on the spot, arms wide as each star leaves.
    mutating func scatter(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 4, 32, 37, 50) * live
      let roll = pulse(t, 40, 56, 84, 100) * live
      let hold = pulse(t, 86, 104, 250, 264) * live
      let kick = pulse(h, 0, 5, 7, 20)
      wheel += 0.7 * load - full * smooth(t, 38, 92)
      crouch(0.85 * load)
      shift.y += 0.17 * arc(t, 44, 90) * live
      arm[0].pose(load, -0.2, 0.7, 0.5)
      arm[1].pose(load, 0.5, 0.5, 0.4)
      all(roll, 0, -0.3, -0.24)
      lean.x += 0.1 * hold
      arm[0].pose(hold, -0.05, 0.42, 0.1)
      arm[1].pose(hold, 0.55, -0.2, 0)
      crown.pose(hold, 0.4, 0.1, 0.2)
      lean.y -= 0.13 * kick
      arms(0.6 * kick, 0.4, -0.2)
      beat += load + 0.8 * roll + 0.35 * hold + 0.7 * kick
      plant = 1 - roll
    }

    // Call the water up behind it and ride down with the crest.
    mutating func tide(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let bowed = pulse(t, 4, 36, 44, 70) * live
      let raise = smooth(t, 50, 98) * live
      let crash = pulse(h, 0, 6, 10, 26)
      let sway = sin((t - 60) * 0.058)
      lean += V2(0, 0.24) * bowed + V2(0.09 * sway, -0.13) * raise + V2(0, 0.36) * crash
      crouch(0.7 * bowed + 0.6 * crash)
      crown.pose(bowed, 0, 0.8, 0.3)
      arms(bowed, -0.42, 0.55, 0.2)
      crown.pose(raise, 0.24 * sin((t - 60) * 0.058 - 0.7), -0.4, -0.25)
      arm[0].pose(raise, 0.74 + 0.2 * sway, -0.12, 0.1)
      arm[1].pose(raise, 0.74 - 0.2 * sway, -0.12, 0.1)
      legs(raise, 0.12, 0, 0)
      crown.pose(crash, 0, 0.9, 0.5)
      arms(crash, -0.1, 1.05, 0.45)
      beat += 0.4 * bowed + raise * (0.45 + 0.35 * sin(t * 0.12)) + crash
    }

    mutating func ward(_ b: BattleBeat, _ live: Float) {
      let t = b.age * (215 / b.statusDuration)
      let load = pulse(t, 4, 27, 32, 48)
      let set = smooth(t, 42, 62) * (1 - smooth(t, 168, 198)) * live
      let free = pulse(t, 178, 192, 195, 213)
      switch b.move {
      case .recover, .rest:
        if b.move == .rest {
          // Over on its back like something the tide left.
          let lie = smooth(t, 20, 56) * (1 - smooth(t, 166, 200)) * live
          dive -= 1.45 * lie
          shift.y += 0.13 * pulse(t, 166, 180, 184, 200)
          let doze = pulse(t, 66, 96, 104, 146)
          // The back is a low peak. Hang all five tips down onto the turf.
          all(lie, 0, -0.34 + 0.2 * doze, -0.16)
          beat += 0.8 * pulse(t, 72, 94, 100, 132)
          plant = 1 - lie
          return
        }
        // Close up round the stone, then grow back one arm at a time.
        all(load, 0.05, 0.9, 0.7)
        all(set, 0, 1.12, 0.9)
        lean.y += 0.1 * set
        shift.y += 0.03 * set
        func grow(_ i: Float) -> Float { smooth(t, 98 + 15 * i, 112 + 15 * i) * live }
        func over(_ i: Float) -> Float { pulse(t, 100 + 15 * i, 111 + 15 * i, 113 + 15 * i, 134 + 15 * i) * live }
        crown.pose(grow(0), 0, 0.06)
        arm[0].pose(grow(1), 0.05, 0.1)
        leg[0].pose(grow(2), 0, 0)
        leg[1].pose(grow(3), 0, 0)
        arm[1].pose(grow(4), 0.05, 0.1)
        crown.pose(over(0), 0, -0.5, -0.2)
        arm[0].pose(over(1), 0.24, -0.45, -0.2)
        leg[0].pose(over(2), 0.26, -0.1)
        leg[1].pose(over(3), 0.26, -0.1)
        arm[1].pose(over(4), 0.24, -0.45, -0.2)
        for i in 0..<5 { beat += 0.9 * over(Float(i)) }
        beat += 0.6 * load + 0.4 * set
        plant = 1 - 0.4 * set
      case .cosmicPower, .calmMind, .meditate, .amnesia, .focusEnergy:
        // Face the sky it came from and trade signals with it.
        crouch(0.8 * load + 0.8 * free)
        lean.y -= 0.44 * set
        shift.y += 0.24 * set
        wheel -= fifth * 5 * smooth(t, 46, 186)
        all(set, 0.05, -0.3 - 0.1 * sin(t * 0.09), -0.12)
        let code = pulse(t, 66, 71, 74, 84) + pulse(t, 84, 89, 92, 102) + pulse(t, 112, 117, 134, 146)
          + pulse(t, 146, 151, 154, 164)
        beat += 1.2 * code + 0.2 * set
        plant = 1 - set
      case .rainDance, .sunnyDay, .hail, .sandstorm, .dragonDance, .swordsDance:
        // Pirouette with both arms up, dip, and once more the other way.
        let a = smooth(t, 40, 94), c = smooth(t, 112, 166)
        turn += 0.5 * load - full * a + full * c
        crouch(0.8 * load + 0.75 * pulse(t, 91, 101, 104, 117) + 0.8 * free)
        shift.y += 0.16 * arc(t, 46, 90) + 0.2 * arc(t, 116, 162)
        arms(set, 0.72, 0.08, 0.2)
        crown.pose(set, 0.3 * sin(t * 0.1), -0.2, -0.1)
        leg[0].pose(0.8 * pulse(t, 46, 58, 74, 90), 0.3, 0.5, 0.2)
        leg[1].pose(0.8 * pulse(t, 118, 130, 146, 162), 0.3, 0.5, 0.2)
        beat += 0.6 * load + pulse(t, 60, 68, 72, 90) + pulse(t, 134, 142, 146, 164)
        plant = 1 - max(pulse(t, 40, 48, 88, 95), pulse(t, 112, 119, 160, 167))
      case .lightScreen, .reflect, .protect, .substitute:
        // Step into it, both arms out, the stone lit behind the pane.
        crouch(0.7 * load)
        let push = pulse(t, 42, 54, 58, 80) * live
        lean.y += -0.13 * load + 0.16 * push + 0.05 * set
        arms(load, -0.2, -0.4, 0)
        arms(set, 0.2, 0.86, -0.5)
        crown.pose(set, 0, 0.5, -0.2)
        legs(set, 0.32, -0.1, 0)
        beat += 0.4 * load + 0.75 * set + 0.5 * push
      default:
        // Harden. Everything flexible locks at once, with one hard flash.
        crouch(0.7 * load)
        all(load, 0, 0.5, 0.4)
        let snap = pulse(t, 44, 49, 52, 70)
        all(set, 0.02, -0.06, -0.02)
        legs(set, 0.16, 0, 0)
        lean.y += 0.05 * set - 0.08 * snap
        shift.x += 0.011 * snap * sin(t * 2.1)
        beat += 1.3 * snap + 0.4 * set
        all(0.6 * free, 0.1, 0.24, 0.1)
      }
    }

    // Confuse Ray and the rest: it has no face to pull, so it swings the
    // light from side to side and lets the arms follow it like weed.
    mutating func lure(_ b: BattleBeat, _ live: Float) {
      let t = b.age * (215 / b.statusDuration)
      let load = pulse(t, 4, 24, 28, 44) * live
      let w = pulse(t, 30, 58, 160, 196) * live
      let a = (t - 44) * 0.104
      crouch(0.7 * load)
      lean += V2(0.17 * sin(a), 0.08 + 0.05 * cos(2 * a)) * w
      crown.pose(w, -0.42 * sin(a - 0.9), 0.34, 0.4)
      arm[0].pose(w, 0.24 + 0.4 * sin(a - 0.7), 0.42, 0.4)
      arm[1].pose(w, 0.24 - 0.4 * sin(a - 0.7), 0.42, 0.4)
      beat += 0.5 * load + w * pow(abs(sin(a)), 3)
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float, _ clock: Float) {
      guard !b.targetsSelf else { return }
      let h = b.impact
      if b.missed {
        // Go edge-on, on one foot, and let it pass the flat of the star.
        let slip = pulse(b.age, 46, 72, 92, 126)
        turn += 1.36 * slip
        lean.x += 0.1 * slip
        crown.pose(slip, 0.35, -0.2, 0)
        arms(slip, 0.5, 0.15, 0.2)
        crouch(0.7 * pulse(b.age, 30, 42, 46, 60) + 0.7 * pulse(b.age, 118, 128, 130, 143))
        beat += slip
        return
      }
      let delay: Float
      switch b.move {
      case .bite, .thunderShock, .earthquake: delay = 4
      case .rockSlide, .armThrust, .spark, .flameWheel: delay = 6
      case .poisonSting, .rollout, .doubleKick, .focusPunch, .dig: delay = 7
      case .rockSmash, .bide: delay = 8
      case .mudSlap, .leafBlade, .magnitude: delay = 3
      case .fireBlast: delay = 5
      default: delay = 0
      }
      let hit = h - delay
      let wait = weight * (1 - smooth(hit, 0, 5))
      let guardUp = max(min(1, b.pressure), b.status ? 0 : smooth(b.performanceAge, 60, 120)) * wait
      let shock: Bool
      switch b.move {
      case .thunder, .thunderbolt, .thunderShock, .shockWave, .thunderWave, .spark: shock = true
      default: shock = false
      }
      // The arms come round to cover the stone. It is all it minds about.
      lean.y += 0.05 * guardUp
      crown.pose(0.8 * guardUp, 0, 0.62, 0.5)
      arms(0.85 * guardUp, 0.08, 0.86, 0.55)
      legs(guardUp, 0.3, 0.05, 0.1)
      lean.x += 0.009 * sin(clock * 1.2) * guardUp
      beat *= 1 - 0.7 * guardUp
      guard h >= 0 else { return }

      let snap = pulse(hit, 0, 3, 6, 17)
      let above = b.move == .rockSlide || b.move == .rockTomb || b.move == .rockThrow
      if above {
        crouch(1.2 * snap)
        crown.pose(snap, 0.3, 0.95, 0.4)
      } else {
        // The middle goes first and five tips are left behind.
        lean += V2(-0.1, -0.38) * snap
        all(snap, 0, 0.92, 0.55)
      }
      if shock {
        let jolt = pulse(hit, 0, 2, 13, 25)
        all(0.8 * jolt, 0, -0.3, -0.16)
        shift.x += 0.02 * sin(clock * 2.6) * jolt
        crown.out += 0.12 * sin(clock * 2.2) * jolt
        arm[0].out += 0.12 * sin(clock * 2.5 + 1) * jolt
        arm[1].out += 0.12 * sin(clock * 2.3 + 3) * jolt
      }
      beat = beat * (1 - smooth(hit, 0, 3)) + 1.3 * pulse(hit, 0, 2, 5, 15)
      if !b.knockout {
        // Reel back onto the heels, windmill, catch it on the front foot.
        let reel = pulse(hit, 8, 15, 18, 29)
        lean += V2(0.08, -0.1) * reel
        arm[0].pose(reel, 0.62, -0.25, 0)
        arm[1].pose(pulse(hit, 11, 19, 21, 32), 0.62, -0.25, 0)
        crouch(0.85 * pulse(hit, 23, 29, 31, 38))
        beat += 0.7 * pulse(hit, 24, 29, 31, 38)
        return
      }
      // Spun off its points, over backwards, and flat. The stone tries
      // twice to catch, dimmer each time, and goes out.
      let over = smooth(hit, 4, 21)
      let drop = min(1, max(0, (hit - 4) / 17))
      dive -= 1.5 * drop * drop * (3 - 2 * drop)
      wheel += 0.5 * smooth(hit, 2, 24)
      lean *= 1 - over
      let slap = pulse(hit, 19, 22, 23, 33)
      shift.y += 0.22 * arc(hit, 3, 20) + 0.05 * arc(hit, 22, 31)
      let limp = smooth(hit, 12, 27)
      crown.pose(limp, 0.12, -0.3, -0.12)
      arm[0].pose(limp, -0.14, -0.24, -0.16)
      arm[1].pose(limp, 0.1, -0.32, -0.1)
      leg[0].pose(limp, 0.12, -0.28, -0.12)
      leg[1].pose(limp, -0.1, -0.2, -0.2)
      all(0.6 * slap, 0, 0.5, 0.3)
      beat *= 1 - over
      beat += 0.8 * pulse(hit, 28, 32, 34, 42) + 0.42 * pulse(hit, 44, 48, 50, 60) - 0.9 * smooth(hit, 10, 30)
      plant = 1 - smooth(hit, 2, 8)
    }

    // Between opponents: a cartwheel away from the camera and back.
    mutating func salute(_ t: Float) {
      let load = pulse(t, 0, 11, 13, 21)
      let pop = pulse(t, 44, 54, 68, 82)
      crouch(0.8 * load + 0.8 * pulse(t, 40, 46, 47, 57))
      wheel += 0.3 * load - full * smooth(t, 14, 44)
      shift.y += 0.24 * arc(t, 16, 43)
      all(pulse(t, 14, 22, 34, 44), 0, -0.24, -0.1)
      arms(pop, 0.5, 0, 0.2)
      crown.pose(pop, 0, -0.35, -0.1)
      beat += pulse(t, 46, 52, 55, 64) + pulse(t, 60, 66, 69, 82)
      plant = 1 - pulse(t, 14, 19, 38, 44)
    }

    // The fight is over. High spin like a coin, land wide, arms to the sky
    // and the full signal.
    mutating func triumph(_ t: Float) {
      let load = pulse(t, 0, 9, 11, 17)
      let air = arc(t, 13, 42)
      crouch(1.1 * load + 1.1 * pulse(t, 39, 44, 45, 54))
      shift.y += 0.62 * air
      turn += 0.4 * load - 2 * full * smooth(t, 11, 43)
      arms(smooth(air, 0, 0.6), -0.25, 0.4, 0.3)
      legs(smooth(air, 0, 0.6), -0.3, 0.15, 0)
      let pose = pulse(t, 44, 53, 68, 81)
      arms(pose, 0.82, -0.05, 0.14)
      crown.pose(pose, 0, -0.42, -0.14)
      legs(pose, 0.26, 0, 0)
      lean += V2(0.075 * sin((t - 50) * 0.3), -0.07) * pose
      beat += 1.2 * pulse(t, 46, 50, 52, 59) + 1.2 * pulse(t, 57, 61, 63, 72)
      plant = 1 - smooth(air, 0, 0.25)
    }
  }

  // What to keep of the stage's own motion. The turf is solved here.
  private struct Stance {
    var star = Star()
    var stage = Pose(position: .zero, yaw: 0)
    var travel = V.zero
    var trunk = Q(angle: 0, axis: up)
    var tip = V.zero  // where the hub's rest mark goes, before contact
    var flight: Float = 0
  }

  private static func rewind(_ b: BattleBeat, _ n: Float) -> BattleBeat {
    var past = b
    if let c = b.contact, c >= n {
      past.contact = c - n
    } else {
      past.age = max(0, b.age - (n - (b.contact ?? 0)))
      past.contact = nil
    }
    return past
  }

  private static func local(_ p: V2, _ side: Float) -> V {
    let axis = V2(0.8, -0.6) * side
    return V(dot(p, V2(axis.y, -axis.x)), 0, dot(p, axis))
  }

  private static func sample(_ event: Encounter, _ hero: Bool, _ ago: Float) -> Stance {
    let side: Float = hero ? 1 : -1
    let near = -side
    var s = Stance()
    let beat = event.inBattle ? event.shot.map { ago > 0 ? rewind($0, ago) : $0 } : nil
    let cheer = hero ? event.finish.map { $0.cheer > 0 ? max(0.01, $0.cheer - ago) : 0 } ?? 0 : 0
    var quiet: Float = 1 - pulse(cheer, 0, 6, 72, 81)
    var weight: Float = 0
    var win: Float = -1
    var gap: Float = cheer < 40 ? -cheer : 81 - cheer
    if let b = beat {
      b.apply(&s.stage, actor: side)
      let rock = b.move == .rockThrow || b.move == .rockTomb
      let end: Float = b.status ? b.statusDuration : b.move == .absorb ? 426 : rock ? 382 : 264
      weight = b.missed ? 1 - b.resolve : 1 - smooth(b.age, end - 46, end - 1)
      if b.side == side || !b.targetsSelf {
        quiet = min(quiet, 1 - smooth(b.age, 0, 14) * weight * (1 - smooth(b.impact, 24, 37)))
      }
      // Ticks back to the interruption, or on to the frame it lets go.
      if quiet < 1 {
        let still: Float = b.side == side ? 36 : 0
        gap = b.contact != nil ? (!b.knockout ? 38 : b.impact < 50 ? still : 90) - b.impact
          : b.age < 40 ? -b.age : (b.missed ? 145 : end) - b.age
      }
      if b.knockout {
        if b.side == side {
          win = (b.impact - (b.move == .absorb ? 78 : 38)) * 1.6
          quiet = min(quiet, 1 - pulse(win, 0, 9, 70, 82))
        } else {
          quiet = min(quiet, 1 - smooth(b.impact, 0, 6))
        }
      }
    }
    var entry: Float = -1
    let span: Float = hero ? 34 : 33
    if beat == nil, event.inBattle, cheer == 0 {
      let raw = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if raw < span { entry = max(0, raw - ago) }
      if entry >= 0 { quiet = 0.5 * smooth(entry, span - 8, span) }
    }
    let clock = Float(event.tick) - ago
    let frame = max(0, event.tick - Int(ago) + (hero ? 660 : 990))
    s.star.idle(frame, max(0, quiet), frame + Int(gap.rounded()))
    if entry >= 0 { s.star.emerge(entry, span) }

    var keep = V(1, 1, 1)  // position, flight, stage pitch and bank
    if let b = beat {
      if b.side == side {
        let live = weight * (1 - smooth(b.impact, 0, 12))
        switch b.move {
        case .rapidSpin, .rollout, .flameWheel:
          keep = V(1, 0.35, 0)
          s.star.gyre(b, weight)
        case .psychic, .confusion, .futureSight, .thunder, .thunderbolt, .thunderShock, .shockWave, .absorb,
          .megaDrain, .gigaDrain, .sheerCold:
          keep = .zero
          s.star.hover(b, live, weight)
        case .swift, .twister, .gust, .blizzard, .rockSlide, .rockThrow, .rockTomb:
          keep = .zero
          s.star.scatter(b, live)
        case .surf, .muddyWater, .waterSpout, .earthquake, .magnitude:
          keep = .zero
          s.star.tide(b, live)
        default:
          if b.targetsSelf || b.move == .block || b.move == .sandstorm || b.move == .hail {
            keep = .zero
            s.star.ward(b, live)
          } else if b.status {
            keep = .zero
            s.star.lure(b, live)
          } else if b.ranged {
            keep = .zero
            s.star.jet(b, live, clock)
          } else {
            keep.z = 0
            s.star.fling(b, weight)
          }
        }
        if win > 0 { s.star.salute(win) }
      } else {
        s.star.receive(b, weight, clock)
        keep.z = b.knockout ? 0 : 0.3
      }
    }
    if cheer > 0 {
      // MoveFinish turns the winner to its trainer. Keep only the turn.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      s.stage.yaw += -1.38 * smooth(cheer, 4, 45) - 0.22 * spring
      s.stage.tilt += 0.12 * (crouch - spring)
      s.stage.lift += 0.28 * spring
      keep = .zero
      s.star.triumph(cheer)
    }

    s.travel = local(s.stage.position, side)
    var ground = s.travel * keep.x
    if let b = beat, b.side == side, !b.ranged, !b.missed, b.move != .dig, b.move != .dive {
      // No result came. Drift home instead of vanishing off the mark.
      ground *= weight + (1 - weight) * smooth(b.impact, 0, 4)
    }
    if let b = beat {
      if b.side != side && b.knockout && b.impact > 12 {
        // Hold the mark where it went over until the recall takes it.
        var landing = b
        landing.contact = (b.contact ?? 0) - b.impact + 23
        var last = Pose(position: .zero, yaw: 0)
        landing.apply(&last, actor: side)
        ground += (local(last.position, side) - ground) * smooth(b.impact, 12, 23)
      } else if b.side != side && !b.missed {
        ground *= 1 - (1 - weight) * (1 - smooth(b.impact, 0, 7))
      }
    }
    var flight = s.stage.lift
    let under = beat?.side == side && (beat?.move == .dig || beat?.move == .dive)
    if !under {
      // Drop the few hundredths the stage adds to clear other feet.
      flight *= smooth(flight, 0.015, 0.11) * keep.y
      if entry >= 0 { flight = 0 }
    }
    if beat?.knockout == true && beat?.side != side {
      let h = beat?.impact ?? 0
      flight *= 1 - smooth(h, 10, 22) * (1 - smooth(h, 33, 42))
    }
    s.trunk = bow(V2(s.star.lean.x * near, s.star.lean.y))
      * Q(angle: s.stage.yaw + near * s.star.turn, axis: up)
      * Q(angle: s.stage.tilt * keep.z + s.star.dive, axis: right)
      * Q(angle: s.stage.action.z * keep.z - near * s.star.wheel, axis: front)
    s.flight = flight + s.star.shift.y
    s.tip = ground + s.star.shift * V(near, 0, 1)
    return s
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 120, joints.count == 23, joints[0].name == "Hub", joints[2].name == "Core",
      joints[3].name == "Crown1", joints[22].name == "RArm4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    return solve(joints, hero ? -1 : 1, sample(event, hero, 0), sample(event, hero, 3), sample(event, hero, 6))
  }

  // The part of each arm that can touch the turf, along, across and out.
  private static let points: [V] = [
    V(635, 0, -38), V(626, 28, -36), V(626, -28, -36), V(589, 48, -36), V(589, -48, -36),
    V(622, 0, -16), V(620, 0, -56), V(540, 0, 20), V(530, 0, -85),
  ]
  // Ends of the seal's six straps, the stone and the flat of the back.
  private static let body: [V] = [
    V(330, 0, 75), V(-330, 0, 75), V(180, 262, 75), V(-180, 262, 75), V(180, -262, 75), V(-180, -262, 75),
    V(0, 0, 225), V(80, 0, 200), V(-80, 0, 200), V(0, 0, -225), V(0, 187, -38), V(0, -315, -40),
  ]

  // Rotation from a to b as a vector, a tick rate for the trailing arms.
  private static func swing(_ a: Q, _ b: Q) -> V {
    var q = b * a.inverse
    if q.real < 0 { q = Q(vector: -q.vector) }
    let v = q.imag, n = length(v)
    return n < 1e-6 ? .zero : v / n * 2 * atan2f(n, q.real)
  }

  private static func solve(
    _ j: [RescueJoint], _ near: Float, _ s: Stance, _ a: Stance, _ b: Stance
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func bend(_ i: Int, _ q: Q, _ move: V = .zero, _ size: V = V(1, 1, 1)) {
      let p = j[i].pivot
      var local = M(q) * M(diagonal: SIMD4(size, 1))
      let r = local * SIMD4(p, 0)
      local.columns.3 = SIMD4(p + move - V(r.x, r.y, r.z), 1)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    let d = s.star
    // The stone swells out of its ring on a flash and sinks when it dims.
    let glow = min(1.3, max(-0.9, d.beat))
    bend(2, Q(angle: 0, axis: up), V(0, 0, 0.006 * glow),
      V(1 + 0.026 * max(0, glow), 1 + 0.026 * max(0, glow), 1 + (glow > 0 ? 0.42 : 0.3) * glow))

    // Trail the turn it has just made and the shove it has just had, all
    // in the star's own axes. Tips lag most. A planted foot barely can.
    let undo = s.trunk.inverse
    let rate = undo.act(swing(a.trunk, s.trunk))
    let was = undo.act(swing(b.trunk, a.trunk))
    let lift = up * (s.flight - 2 * a.flight + b.flight)
    let shove = undo.act(s.tip - 2 * a.tip + b.tip + lift)
    let share: [Float] = [0.34, 0.28, 0.22, 0.16]
    let gather: [Float] = [0, 0.14, 0.4, 0.46]
    let loose: [Float] = [0.12, 0.2, 0.3, 0.38]
    for i in 0..<5 {
      // Joint order is fixed. Which one is nearer the camera is not.
      let c = cos(spokes[i]), e = sin(spokes[i])
      let hand: Float = i == 1 || i == 2 ? 1 : -1
      let slot = hand == near ? 0 : 1
      let foot = i == 2 || i == 3
      let pose = i == 0 ? d.crown : foot ? d.leg[slot] : d.arm[slot]
      let turn = i == 0 ? -near * pose.out : hand * pose.out
      let along = V(c, e, 0), across = V(-e, c, 0)
      let drag = cross(0.55 * rate + 0.75 * (rate - was), along) + 2.6 * shove
      let firm: Float = foot ? 1 - 0.85 * d.plant : 1
      let trail = -soft(dot(drag, across), 0.5) * firm
      let flap = -soft(dot(drag, front), 0.62) * firm
      // Forward is about the across axis, turned so a plus curl is +Z.
      let hinge = -across
      for k in 0..<4 {
        let curl = pose.curl * share[k] + pose.hook * gather[k] + flap * loose[k]
        let side = turn * share[k] + trail * loose[k]
        bend(3 + 4 * i + k, Q(angle: side, axis: front) * Q(angle: curl, axis: hinge))
      }
    }

    // Find the turf. Pose first, then drop the star until something
    // stands, and hold that foot where it was put.
    var low = Float.infinity
    var feet = [Float.infinity, Float.infinity]
    var mark = [V.zero, V.zero]
    for i in 0..<5 {
      let c = cos(spokes[i]), e = sin(spokes[i])
      for (n, q) in points.enumerated() {
        let rest = V(q.x * c - q.y * e, 524 + q.x * e + q.y * c, q.z) / 768
        let link = n < 7 ? 6 : 5
        let p = m[link + 4 * i] * SIMD4(rest, 1)
        let w = s.trunk.act(V(p.x, p.y, p.z) - hub)
        low = min(low, w.y)
        if i == 2 || i == 3, w.y < feet[i - 2] {
          feet[i - 2] = w.y
          // Slide between neighbouring points instead of jumping.
          let q4 = m[6 + 4 * i] * SIMD4((V(620 * c, 524 + 620 * e, -38)) / 768, 1)
          mark[i - 2] = s.trunk.act(V(q4.x, q4.y, q4.z) - hub) - (V(620 * c, 524 + 620 * e, -38) / 768 - hub)
        }
      }
    }
    for q in body {
      low = min(low, s.trunk.act(V(q.x, 524 + q.y, q.z) / 768 - hub).y)
    }
    let pick = 1 / (1 + exp((feet[0] - feet[1]) / 0.022))
    let slip = -(mark[0] * pick + mark[1] * (1 - pick))
    let hold = min(1, max(0, d.plant))
    // `spot` is where the middle of the star belongs in the stage frame.
    let scale = max(0.02, s.stage.scale)
    let size = max(0.6, scale)
    let spot = V(0, 0, hub.z) + s.tip + V(slip.x, 0, slip.z) * hold + up * (s.flight - low * size)

    // Undo the renderer's yaw, then pitch, about the actor's own mark.
    let back = Q(angle: -s.stage.tilt, axis: right) * Q(angle: -s.stage.yaw, axis: up)
    let origin = s.travel + up * s.stage.lift
    let q = back * s.trunk
    var root = M(q)
    root.columns.3 = SIMD4(back.act(spot - origin) / size - q.act(hub), 1)
    return m.map { root * $0 }
  }
}
