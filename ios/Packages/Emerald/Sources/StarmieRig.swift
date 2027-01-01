import simd

// Regular #121. Two stars on one axle with a stone in front. The front star
// carries the weight on two points and the rear one props it from behind,
// clicks round it, and becomes a flywheel when there is work to do. Whatever
// one star does the other answers the opposite way.
// Contact is solved from the hide. The prop finds the turf for itself.
enum StarmieRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)
  private static let full = 2 * Float.pi
  private static let fifth = 2 * Float.pi / 5
  // Crown, arm, foot, foot, arm. The first arm and foot are on +X.
  private static let spokes: [Float] = [90, 18, -54, -126, 162].map { $0 * .pi / 180 }
  private static let rays: [Float] = [54, -18, -90, -162, 126].map { $0 * .pi / 180 }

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
  // Carry a spin on to the next rest instead of winding it back. The front
  // star has a setting to put straight, the rear one rests every fifth.
  private static func home(_ angle: Float, _ w: Float, _ step: Float = full) -> Float {
    angle + (ceilf(angle / step - 0.05) * step - angle) * w
  }
  // Where a running spin stops adding, so `home` has one rest to aim for.
  private static func last(_ b: BattleBeat, _ t: Float) -> Float { min(t, b.missed ? 96 : 214) }
  // One tooth of the escapement: it goes a little past and is pulled back.
  private static func click(_ t: Float, _ a: Float) -> Float {
    smooth(t, a, a + 15) + 0.09 * pulse(t, a + 9, a + 15, a + 15, a + 25)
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
    // Positive X, turn, wheel and spin are authored for the camera side.
    var shift = V.zero
    var lean = V2.zero
    var turn: Float = 0
    var dive: Float = 0  // Stone down flat is a quarter turn, on its back is minus.
    var wheel: Float = 0
    var crown = Arm()
    var arm = [Arm(), Arm()]  // camera side, far side
    var leg = [Arm(), Arm()]
    var fan = Arm()  // all five behind. Out sweeps them round the axle.
    var spin: Float = 0  // of the rear star against the front one
    var tooth: Float = 0  // the same, for clicks that may wrap
    var slide: Float = 0  // of the rear star along the axle
    var beat: Float = 0
    var plant: Float = 1
    var prop: Float = 1  // whether the rear star may stand as well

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
    // Down on the two points, with the stars pressed together.
    mutating func crouch(_ w: Float) {
      leg[0].out += 0.4 * w
      leg[1].out += 0.4 * w
      leg[0].hook += 0.18 * w
      leg[1].hook += 0.18 * w
      arm[0].out -= 0.22 * w
      arm[1].out -= 0.22 * w
      crown.curl += 0.16 * w
      fan.curl += 0.14 * w
      slide += 0.02 * w
      lean.y += 0.05 * w
    }

    // The stone calls in threes, waits, and is answered by a long one.
    static func lamp(_ frame: Int) -> Float {
      let t = Float(frame % 236)
      return 0.8 * (pulse(t, 6, 11, 13, 22) + pulse(t, 24, 29, 31, 40) + pulse(t, 42, 47, 49, 66))
        + pulse(t, 128, 142, 160, 196)
    }

    // It keeps time behind its own back. Two teeth on, a look round, one
    // tooth back, then it lets go of the ground and settles again.
    // `mark` is the frame where this rest was, or will be, interrupted.
    mutating func idle(_ frame: Int, _ quiet: Float, _ mark: Int) {
      let t = Float(frame % 720)
      let stop = Float(((mark % 720) + 720) % 720)
      let sigh = Float(frame % 148)
      let breath = pulse(sigh, 0, 52, 64, 140)
      // In front the arms open as the ones behind close.
      arm[0].out = -0.02 + 0.08 * breath
      arm[1].out = -0.03 + 0.08 * pulse(sigh, 9, 59, 70, 147)
      arm[0].curl = 0.16 - 0.13 * breath
      arm[1].curl = 0.16 - 0.12 * breath
      crown.curl = 0.12 - 0.15 * breath
      leg[0].out = -0.05 - 0.03 * breath
      leg[1].out = -0.05 - 0.03 * breath
      fan.curl = -0.06 + 0.16 * breath
      slide = 0.008 * breath
      beat = Star.lamp(frame) * quiet

      func step(_ a: Float) -> Float {
        (click(t, a) - (quiet < 1 ? smooth(stop, a, a + 15).rounded() : 0)) * quiet
      }
      tooth = fifth * (step(84) + step(122) - step(338))
      // The front star feels each tooth go by: braced, then a small kick.
      for (a, way) in [(Float(84), Float(1)), (122, 1), (338, -1)] {
        let brace = pulse(t, a - 14, a - 3, a, a + 7) * quiet
        let kick = pulse(t, a + 9, a + 15, a + 17, a + 34) * quiet
        lean.x += way * (0.035 * brace - 0.055 * kick)
        lean.y += 0.05 * brace - 0.02 * kick
        fan.curl += 0.2 * brace - 0.16 * kick
        crown.out += way * (0.1 * brace - 0.2 * kick)
        arm[0].out += -0.1 * brace + 0.12 * kick
        arm[1].out += -0.1 * brace + 0.12 * kick
        beat += 0.5 * kick
      }

      // Turn the stone toward something far off, then half back again.
      let look = pulse(t, 186, 212, 256, 284) * quiet
      let more = pulse(t, 226, 240, 258, 280) * quiet
      turn += 0.24 * look + 0.15 * more
      lean += V2(0.05, -0.05) * look
      crown.out -= 0.16 * look + 0.24 * more
      crown.hook += 0.2 * more
      arm[0].out += 0.2 * look
      arm[1].out -= 0.12 * look
      leg[1].pose(0.8 * pulse(t, 190, 206, 212, 226) * quiet, 0.1, 0.34, 0.2)

      // Weightless. The stars drift apart round the axle, stop, come down.
      let load = pulse(t, 446, 464, 468, 480) * quiet
      let rise = smooth(t, 466, 506) * (1 - smooth(t, 596, 626)) * quiet
      let land = pulse(t, 618, 627, 631, 654) * quiet
      crouch(0.7 * load + 0.75 * land)
      shift.y += (0.24 + 0.022 * sin((t - 500) * 0.07)) * rise
      lean.y -= 0.09 * rise
      lean.x += 0.06 * sin((t - 480) * 0.043) * rise
      let drift = smooth(t, 480, 604)
      let past = quiet < 1 ? smooth(stop, 480, 604).rounded() : 0
      tooth += 2 * fifth * (drift - past) * quiet
      turn -= 0.2 * pulse(t, 490, 540, 552, 606) * quiet
      all(rise, 0.02, -0.16, -0.08)
      fan.pose(rise, 0, 0.3, 0.12)
      slide -= 0.03 * rise
      beat += 0.55 * rise + 0.4 * land
      plant = 1 - smooth(rise, 0, 0.3)
    }

    // Out of the ball flat, one star turning each way, and tips up to land.
    mutating func emerge(_ t: Float, _ end: Float) {
      let fly = 1 - smooth(t, end - 17, end - 7)
      dive = -1.15 * fly
      wheel = -full * (1 - coast(t, end - 6))
      spin = 3 * full * (1 - coast(t, end - 3))
      shift.y = 0.34 * pulse(t, 0, 6, end - 17, end - 7)
      all(fly, 0.03, -0.26, -0.1)
      fan.pose(fly, 0, 0.3, 0.1)
      slide -= 0.05 * fly
      crouch(pulse(t, end - 9, end - 5, end - 4, end))
      beat = pulse(t, end - 14, end - 7, end - 5, end)
      plant = min(plant, 1 - fly)
    }

    // Goes in stone first like a drill, the rear star driving against the
    // front, and shuts all five arms on what it meets.
    mutating func bore(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let live = weight * (1 - smooth(h, 0, 5))
      let heavy: Bool
      switch b.move {
      case .doubleEdge, .headbutt, .facade, .strength, .waterfall, .outrage, .dive: heavy = true
      default: heavy = false
      }
      let wind = pulse(t, 8, 66, 88, 108) * live
      let coil = pulse(t, 62, 88, 96, 110) * live
      let fly = smooth(t, 102, 134) * live
      let missing = b.missed ? smooth(b.age, 84, 130) : 0
      let turns: Float = heavy ? 1 : 2
      let most = smooth(t, 98, 186) * 0.88
      let ease = most + (1 - most) * max(smooth(h, 0, 5), missing)
      wheel += 0.5 * wind - turns * full * ease
      // The flywheel starts first and is the last thing to stop.
      let rev = smooth(t, 30, 96) * 2 + smooth(t, 84, 190) * 5 + smooth(h, 0, 40) * 3
      spin += fifth * (rev + (10 - rev) * missing)
      let hit = pulse(h, 0, 3, 8, 16)
      let away = arc(h, 10, 31)
      let land = pulse(h, 28, 32, 34, 46)
      lean += V2(0.06, -0.16) * wind
      dive += (heavy ? 0.5 : 0.26) * fly + (heavy ? 0.34 : 0.1) * hit - 0.42 * away
      crouch(coil + 0.95 * land)
      shift.y += 0.17 * fly + 0.16 * hit
      shift.z -= 0.07 * wind
      // Cocked open while it waits, folded back in flight.
      all(wind, 0.12, -0.42, -0.2)
      all(fly, 0, -0.5, -0.3)
      fan.pose(fly, 0, -0.55, -0.3)
      fan.pose(wind, 0, 0.42, 0.2)
      all(hit, 0, 1.05, 0.7)
      fan.pose(hit, 0, 0.75, 0.4)
      slide += 0.09 * hit - 0.05 * wind - 0.06 * away
      all(away, 0.12, -0.3, -0.16)
      beat += 0.4 * wind + coil + 0.5 * fly + 1.2 * hit
      plant = min(plant, 1 - max(fly, hit, smooth(h, 4, 9) * (1 - smooth(h, 27, 32))))
    }

    // Rapid Spin is two rotors. The front one bites, the rear one holds it up.
    mutating func gyre(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let load = pulse(t, 2, 21, 25, 38) * weight
      let flat = smooth(t, 26, 48) * weight * (1 - smooth(h, 17, 31))
      let brake = pulse(h, 27, 32, 34, 46)
      let roll = b.move == .rollout
      wheel += 0.7 * load
      let run = max(0, last(b, t) - 28), more = max(0, min(h, 18))
      let settle = max(smooth(h, 12, 32), 1 - weight)
      wheel -= home((roll ? 0.24 : 0.36) * run * min(1, run / 30) + 0.34 * more, settle)
      // The rear angle is on top of the front one, so it turns back twice.
      spin += home((roll ? 0.12 : 0.7) * run * min(1, run / 30) + (roll ? 0.12 : 0.66) * more,
        max(smooth(h, 12, 38), 1 - weight), fifth)
      crouch(0.9 * load + 0.85 * brake)
      if roll {
        // Up on edge along its ten points, stone out to the side.
        turn += 1.25 * flat
        all(flat, 0, 0.08, 0.1)
        fan.pose(flat, 0, 0.05, 0.1)
      } else {
        dive += 1.32 * flat
        shift.y += 0.46 * flat + 0.045 * sin(t * 0.13) * flat
        lean.x += 0.08 * sin(t * 0.09) * flat
        all(flat, 0, 0.24, 0.16)
        fan.pose(flat, 0, -0.3, -0.16)
        slide -= 0.07 * flat
      }
      beat += load + 0.8 * flat
      plant = min(plant, 1 - flat)
    }

    // Everything it fires leaves by the stone. The arms shut over it like a
    // bud, the rear star runs up behind as the pump, and it all lets go.
    mutating func jet(_ b: BattleBeat, _ live: Float, _ weight: Float, _ clock: Float) {
      let t = b.age, h = b.impact
      let big = b.move == .hydroPump || b.move == .hydroCannon || b.move == .hyperBeam || b.move == .solarBeam
      let size: Float = big ? 1.35 : 1
      let draw = pulse(t, 3, 38, 45, 58) * live
      let aim = smooth(t, 46, 60) * live
      let jolt = pulse(t, 51, 58, 61, 84) * live
      let kick = pulse(h, 0, 4, 8, 20)
      let settle = pulse(h, 14, 22, 24, 38)
      lean += V2(0, -0.15 * size) * draw + V2(0, 0.11) * aim - V2(0, 0.1 * size) * jolt
      lean += V2(0, -0.16 * size) * kick + V2(0, 0.07) * settle
      shift.z -= 0.055 * size * jolt
      crown.pose(draw, 0, 1.3, 0.8)
      arms(draw, 0.06, 1.3, 0.8)
      legs(draw, 0.3, 0.14, 0.1)
      let run = aim * (big ? 1 : 0.6)
      crown.pose(aim, 0.04 * sin(clock * 0.83) * run, -0.34 * size, -0.2)
      arm[0].pose(aim, 0.16 + 0.04 * sin(clock * 0.97) * run, -0.32 * size, -0.2)
      arm[1].pose(aim, 0.16 + 0.04 * sin(clock * 0.89 + 2) * run, -0.32 * size, -0.2)
      legs(aim, 0.26 * size, -0.05, 0.1)
      // Tucked up clear of the turf before it runs. The feet have it all.
      let pump = pulse(t, 10, 30, 250, 262) * live
      let stroke = max(0, last(b, t) - 14)
      slide += -0.05 * pump - 0.035 * draw + 0.09 * jolt + 0.012 * sin(clock * 0.9) * run
      spin += home((big ? 0.17 : 0.12) * stroke * min(1, stroke / 60), max(smooth(h, 0, 30), 1 - weight), fifth)
      fan.pose(pump, 0, -0.72, -0.36)
      prop = 1 - pump
      all(0.8 * kick, 0.16, 0.45, 0.3)
      beat += 0.9 * draw + aim * (0.9 + 0.35 * sin(clock * 0.55)) + 0.6 * kick
    }

    // Psychic is stillness. It hangs with its stars turning opposite ways a
    // fifth at a time, all ten points aligned on the beat, and then nods.
    mutating func hover(_ b: BattleBeat, _ live: Float, _ weight: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 3, 24, 28, 42) * live
      let hold = smooth(t, 30, 66) * live
      let send = pulse(h, 0, 4, 9, 25)
      let drop = pulse(h, 25, 30, 32, 44)
      let fall = 1 - smooth(h, 16, 28)
      let steps = (0..<5).reduce(Float(0)) { $0 + click(last(b, t), 50 + Float($1) * 33) }
      wheel -= home(fifth * steps, max(smooth(h, 1, 24), 1 - weight))
      spin += 2 * home(fifth * steps, max(smooth(h, 1, 24), 1 - weight), fifth)
      for i in 0..<5 {
        beat += pulse(t, 60 + Float(i) * 33, 66 + Float(i) * 33, 68 + Float(i) * 33, 86 + Float(i) * 33) * live
      }
      crouch(0.85 * load + 0.85 * drop)
      shift.y += 0.32 * max(hold, send * 0.9) * fall + 0.024 * sin(t * 0.061) * hold
      lean.y += -0.1 * hold + 0.27 * send
      all(hold, 0.02, 0.1 + 0.1 * sin(t * 0.061 - 0.9), 0.16)
      fan.pose(hold, 0, -0.16 - 0.1 * sin(t * 0.061 - 0.9), -0.12)
      slide += -0.07 * hold * (1 - send) + 0.07 * send
      all(send, 0, 0.72, 0.42)
      fan.pose(send, 0, 0.8, 0.4)
      beat += 1.3 * send
      plant = min(plant, 1 - max(hold, send * fall))
    }

    // Swift and the winds are slung off the points in one hard pirouette.
    mutating func scatter(_ b: BattleBeat, _ live: Float, _ weight: Float) {
      let t = b.age, h = b.impact
      let load = pulse(t, 4, 32, 37, 50) * live
      let whirl = pulse(t, 40, 54, 84, 98) * live
      let hold = pulse(t, 86, 104, 250, 264) * live
      let kick = pulse(h, 0, 5, 7, 20)
      turn += 0.6 * load - full * smooth(t, 38, 92)
      spin += home(fifth * 5 * smooth(t, 38, 96), 1 - weight, fifth)
      crouch(0.9 * load)
      shift.y += 0.2 * arc(t, 44, 90) * live
      arm[0].pose(load, -0.2, 0.6, 0.4)
      arm[1].pose(load, 0.36, 0.5, 0.3)
      all(whirl, 0.1, -0.34, -0.2)
      fan.pose(whirl, 0, 0.34, 0.2)
      lean.x += 0.08 * hold
      arm[0].pose(hold, -0.05, 0.4, 0.1)
      arm[1].pose(hold, 0.4, -0.16, 0)
      crown.pose(hold, 0.3, 0.1, 0.16)
      lean.y -= 0.12 * kick
      arms(0.6 * kick, 0.32, -0.2)
      beat += load + 0.8 * whirl + 0.35 * hold + 0.7 * kick
      plant = min(plant, 1 - whirl)
    }

    // Bow to the water, draw it up with the wheel behind, and bring it down.
    mutating func tide(_ b: BattleBeat, _ live: Float, _ weight: Float) {
      let t = b.age, h = b.impact
      let bowed = pulse(t, 4, 36, 44, 70) * live
      let raise = smooth(t, 50, 98) * live
      let crash = pulse(h, 0, 6, 10, 26)
      let sway = sin((t - 60) * 0.058)
      lean += V2(0, 0.2) * bowed + V2(0.07 * sway, -0.12) * raise + V2(0, 0.3) * crash
      crouch(0.7 * bowed + 0.6 * crash)
      crown.pose(bowed, 0, 0.7, 0.3)
      arms(bowed, -0.34, 0.5, 0.2)
      crown.pose(raise, 0.2 * sin((t - 60) * 0.058 - 0.7), -0.36, -0.2)
      arm[0].pose(raise, 0.6 + 0.14 * sway, -0.1, 0.1)
      arm[1].pose(raise, 0.6 - 0.14 * sway, -0.1, 0.1)
      let wave = max(0, last(b, t) - 56)
      spin -= home(0.075 * wave * min(1, wave / 40), max(smooth(h, 0, 26), 1 - weight), fifth)
      fan.pose(raise, 0, -0.72, -0.36)
      prop = 1 - raise
      slide -= 0.04 * raise - 0.08 * crash
      crown.pose(crash, 0, 0.9, 0.5)
      arms(crash, -0.06, 1, 0.45)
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
          // Down on the peak of its back, ten points on the turf.
          let lie = smooth(t, 20, 56) * (1 - smooth(t, 166, 200)) * live
          dive -= 1.5 * lie
          shift.y += 0.13 * pulse(t, 166, 180, 184, 200)
          let doze = pulse(t, 66, 96, 104, 146)
          all(lie, 0, -0.28 + 0.18 * doze, -0.12)
          fan.pose(lie, 0, -0.42 + 0.12 * doze, -0.2)
          tooth += fifth * smooth(t, 74, 140) * live
          beat += 0.8 * pulse(t, 72, 94, 100, 132)
          plant = min(plant, 1 - lie)
          return
        }
        // Shut like a bud, front and back, then open a pair at a time.
        all(load, 0.03, 0.9, 0.6)
        all(set, 0, 1.2, 0.9)
        fan.pose(set, 0, 0.95, 0.6)
        lean.y += 0.04 * set
        shift.y += 0.2 * set
        spin += fifth * (2 * smooth(t, 52, 96) + 3 * smooth(t, 96, 176))
        func grow(_ i: Float) -> Float { smooth(t, 98 + 15 * i, 112 + 15 * i) * live }
        func over(_ i: Float) -> Float { pulse(t, 100 + 15 * i, 111 + 15 * i, 113 + 15 * i, 134 + 15 * i) * live }
        crown.pose(grow(0), 0, 0.06)
        arm[0].pose(grow(1), 0.02, 0.1)
        leg[0].pose(grow(2), 0, 0)
        leg[1].pose(grow(3), 0, 0)
        arm[1].pose(grow(4), 0.02, 0.1)
        fan.pose(grow(2.5), 0, -0.1)
        crown.pose(over(0), 0, -0.45, -0.2)
        arm[0].pose(over(1), 0.18, -0.4, -0.2)
        leg[0].pose(over(2), 0.2, -0.2)
        leg[1].pose(over(3), 0.2, -0.2)
        arm[1].pose(over(4), 0.18, -0.4, -0.2)
        for i in 0..<5 { beat += 0.9 * over(Float(i)) }
        beat += 0.6 * load + 0.4 * set
        crouch(0.7 * free)
        plant = min(plant, 1 - set)
      case .cosmicPower, .calmMind, .meditate, .amnesia, .focusEnergy:
        // Lay the axle back to the sky and call home. It answers.
        crouch(0.8 * load + 0.8 * free)
        lean.y -= 0.5 * set
        shift.y += 0.3 * set
        wheel -= full * smooth(t, 46, 186)
        spin += 2 * full * smooth(t, 46, 186)
        all(set, 0.03, -0.24, -0.1)
        fan.pose(set, 0, 0.26, 0.1)
        slide -= 0.06 * set
        let code = pulse(t, 66, 70, 73, 81) + pulse(t, 80, 84, 87, 95) + pulse(t, 94, 98, 101, 112)
          + pulse(t, 128, 136, 154, 168)
        beat += 1.2 * code + 0.2 * set
        plant = min(plant, 1 - set)
      case .rainDance, .sunnyDay, .hail, .sandstorm, .dragonDance, .swordsDance:
        // The front star dances one way while the rear one keeps time.
        let a = smooth(t, 40, 94), c = smooth(t, 112, 166)
        turn += 0.5 * load - full * a + full * c
        spin += fifth * (4 * a - 4 * c)
        crouch(0.8 * load + 0.75 * pulse(t, 91, 101, 104, 117) + 0.8 * free)
        shift.y += 0.18 * arc(t, 46, 90) + 0.22 * arc(t, 116, 162)
        arms(set, 0.56, 0.06, 0.16)
        crown.pose(set, 0.24 * sin(t * 0.1), -0.2, -0.1)
        fan.pose(set, 0, 0.24, 0.14)
        leg[0].pose(0.8 * pulse(t, 46, 58, 74, 90), 0.24, 0.42, 0.2)
        leg[1].pose(0.8 * pulse(t, 118, 130, 146, 162), 0.24, 0.42, 0.2)
        beat += 0.6 * load + pulse(t, 60, 68, 72, 90) + pulse(t, 134, 142, 146, 164)
        plant = min(plant, 1 - max(pulse(t, 40, 48, 88, 95), pulse(t, 112, 119, 160, 167)))
      case .lightScreen, .reflect, .protect, .substitute:
        // The rear star comes round to fill every gap, and all ten points
        // reach forward to hold the edge of the pane.
        crouch(0.7 * load)
        let push = pulse(t, 42, 54, 58, 80) * live
        lean.y += -0.12 * load + 0.14 * push + 0.04 * set
        shift.y += 0.1 * set
        spin += fifth * smooth(t, 34, 58)
        all(load, 0, -0.36, 0)
        all(set, 0.03, 0.72, -0.4)
        fan.pose(set, 0, 0.85, -0.3)
        slide += 0.07 * set + 0.03 * push
        beat += 0.4 * load + 0.75 * set + 0.5 * push
        plant = min(plant, 1 - set)
      default:
        // Harden. Both stars lock, half a tooth apart, with one hard flash.
        crouch(0.7 * load)
        all(load, 0, 0.45, 0.36)
        fan.pose(load, 0, 0.45, 0.3)
        let snap = pulse(t, 44, 49, 52, 70)
        all(set, 0, -0.05, -0.02)
        legs(set, 0.14, 0, 0)
        fan.pose(set, 0, 0, 0)
        slide += 0.05 * set
        lean.y += 0.04 * set - 0.08 * snap
        shift.x += 0.011 * snap * sin(t * 2.1)
        beat += 1.3 * snap + 0.4 * set
        all(0.6 * free, 0.08, 0.2, 0.1)
      }
    }

    // Confuse Ray: the stone swings like a watch on a chain. The rear star
    // rocks against it, so there is never one thing to look at.
    mutating func lure(_ b: BattleBeat, _ live: Float) {
      let t = b.age * (215 / b.statusDuration)
      let load = pulse(t, 4, 24, 28, 44) * live
      let w = pulse(t, 30, 58, 160, 196) * live
      let a = (t - 44) * 0.104
      crouch(0.7 * load)
      shift.y += 0.13 * w
      lean += V2(0.19 * sin(a), 0.05 + 0.05 * cos(2 * a)) * w
      crown.pose(w, -0.34 * sin(a - 0.9), 0.3, 0.3)
      arm[0].pose(w, 0.16 + 0.3 * sin(a - 0.7), 0.36, 0.3)
      arm[1].pose(w, 0.16 - 0.3 * sin(a - 0.7), 0.36, 0.3)
      spin += 0.75 * sin(a - 0.4) * w
      fan.pose(w, 0, 0.3, 0.2)
      slide -= 0.03 * w
      beat += 0.5 * load + w * pow(abs(sin(a)), 3)
      plant = min(plant, 1 - w)
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float, _ clock: Float) {
      guard !b.targetsSelf else { return }
      let h = b.impact
      if b.missed {
        // Up and edge-on in one move, over the top of it, and down.
        let slip = pulse(b.age, 46, 72, 92, 126)
        turn += 1.3 * slip
        shift.y += 0.2 * slip
        spin += fifth * 2 * smooth(b.age, 50, 120)
        all(slip, 0.06, -0.2, -0.1)
        fan.pose(slip, 0, 0.3, 0.1)
        crouch(0.7 * pulse(b.age, 30, 42, 46, 60) + 0.8 * pulse(b.age, 118, 128, 130, 143))
        beat += slip
        plant = min(plant, 1 - slip)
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
      // Arms round the stone, stars pressed together, light turned down.
      lean.y += 0.04 * guardUp
      crown.pose(0.8 * guardUp, 0, 0.62, 0.5)
      arms(0.85 * guardUp, 0.03, 0.8, 0.5)
      legs(guardUp, 0.24, 0.05, 0.1)
      fan.pose(0.8 * guardUp, 0, 0.45, 0.2)
      slide += 0.05 * guardUp
      lean.x += 0.008 * sin(clock * 1.2) * guardUp
      beat *= 1 - 0.7 * guardUp
      guard h >= 0 else { return }

      let snap = pulse(hit, 0, 3, 6, 17)
      let above = b.move == .rockSlide || b.move == .rockTomb || b.move == .rockThrow
      if above {
        crouch(1.2 * snap)
        crown.pose(snap, 0.2, 0.85, 0.4)
        fan.pose(snap, 0, 0.6, 0.3)
      } else {
        // The blow goes down the axle. The front star is driven back on the
        // rear one, which takes it up and is knocked round.
        lean += V2(-0.08, -0.3) * snap
        all(snap, 0, 0.85, 0.5)
        slide += 0.07 * snap
        fan.pose(snap, 0, 0.6, 0.35)
      }
      if shock {
        let jolt = pulse(hit, 0, 2, 13, 25)
        all(0.8 * jolt, 0, -0.26, -0.14)
        fan.pose(0.8 * jolt, 0, -0.2, -0.14)
        shift.x += 0.02 * sin(clock * 2.6) * jolt
        slide += 0.02 * sin(clock * 2.2) * jolt
        crown.out += 0.1 * sin(clock * 2.2) * jolt
        arm[0].out += 0.1 * sin(clock * 2.5 + 1) * jolt
        arm[1].out += 0.1 * sin(clock * 2.3 + 3) * jolt
      }
      beat = beat * (1 - smooth(hit, 0, 3)) + 1.3 * pulse(hit, 0, 2, 5, 15)
      if !b.knockout {
        // The rear star spins off the shock and is caught on a tooth.
        let reel = pulse(hit, 8, 15, 18, 29)
        spin -= fifth * 2 * coast(max(0, hit), 32)
        slide -= 0.06 * reel
        lean += V2(0.07, -0.08) * reel
        arm[0].pose(reel, 0.46, -0.25, 0)
        arm[1].pose(pulse(hit, 11, 19, 21, 32), 0.46, -0.25, 0)
        crouch(0.85 * pulse(hit, 23, 29, 31, 38))
        beat += 0.7 * pulse(hit, 24, 29, 31, 38)
        return
      }
      // Over on its back. The rear star runs down under it like a dropped
      // wheel, and the stone calls three times, each time weaker.
      let over = smooth(hit, 4, 21)
      let drop = min(1, max(0, (hit - 4) / 17))
      dive -= 1.52 * drop * drop * (3 - 2 * drop)
      wheel += 0.4 * smooth(hit, 2, 24)
      spin -= fifth * 4 * coast(max(0, hit), 74)
      lean *= 1 - over
      let slap = pulse(hit, 19, 22, 23, 33)
      shift.y += 0.22 * arc(hit, 3, 20) + 0.05 * arc(hit, 22, 31)
      let limp = smooth(hit, 12, 27)
      crown.pose(limp, 0.1, -0.3, -0.12)
      arm[0].pose(limp, -0.12, -0.24, -0.16)
      arm[1].pose(limp, 0.08, -0.32, -0.1)
      leg[0].pose(limp, 0.1, -0.28, -0.12)
      leg[1].pose(limp, -0.08, -0.2, -0.2)
      fan.pose(limp, 0, -0.34, -0.16)
      all(0.6 * slap, 0, 0.4, 0.3)
      beat *= 1 - over
      beat += 0.8 * pulse(hit, 26, 30, 32, 40) + 0.5 * pulse(hit, 40, 44, 46, 55)
        + 0.25 * pulse(hit, 56, 60, 62, 72) - 0.9 * smooth(hit, 10, 26)
      plant = min(plant, 1 - smooth(hit, 2, 8))
    }

    // Between opponents: the stars swap places once round and lock again.
    mutating func salute(_ t: Float) {
      let load = pulse(t, 0, 11, 13, 21)
      let pop = pulse(t, 44, 54, 68, 82)
      crouch(0.8 * load + 0.8 * pulse(t, 40, 46, 47, 57))
      wheel += 0.3 * load - full * smooth(t, 14, 44)
      spin += 2 * full * smooth(t, 14, 48)
      shift.y += 0.26 * arc(t, 16, 43)
      let air = pulse(t, 14, 22, 34, 44)
      all(air, 0, -0.2, -0.1)
      fan.pose(air, 0, 0.3, 0.1)
      slide -= 0.06 * air
      arms(pop, 0.42, 0, 0.16)
      crown.pose(pop, 0, -0.3, -0.1)
      beat += pulse(t, 46, 52, 55, 64) + pulse(t, 60, 66, 69, 82)
      plant = min(plant, 1 - pulse(t, 14, 19, 38, 44))
    }

    // The fight is over. Straight up like a top, down hard, and every point
    // open behind the stone while it gives the whole signal.
    mutating func triumph(_ t: Float) {
      let load = pulse(t, 0, 9, 11, 17)
      let air = arc(t, 13, 42)
      crouch(1.1 * load + 1.1 * pulse(t, 39, 44, 45, 54))
      shift.y += 0.62 * air
      turn += 0.4 * load - full * smooth(t, 11, 43)
      spin += fifth * 10 * smooth(t, 10, 56)
      let open = smooth(air, 0, 0.6)
      all(open, -0.04, 0.3, 0.2)
      fan.pose(open, 0, -0.3, -0.1)
      slide -= 0.07 * open
      let pose = pulse(t, 44, 53, 68, 81)
      arms(pose, 0.62, -0.05, 0.1)
      crown.pose(pose, 0, -0.36, -0.14)
      legs(pose, 0.2, 0, 0)
      fan.pose(pose, 0, 0.2, 0.1)
      lean += V2(0.06 * sin((t - 50) * 0.3), -0.07) * pose
      beat += 1.2 * pulse(t, 46, 50, 52, 59) + 1.2 * pulse(t, 57, 61, 63, 72)
      plant = min(plant, 1 - smooth(air, 0, 0.25))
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
    let frame = max(0, event.tick - Int(ago) + (hero ? 720 : 1080))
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
          s.star.scatter(b, live, weight)
        case .surf, .muddyWater, .waterSpout, .earthquake, .magnitude:
          keep = .zero
          s.star.tide(b, live, weight)
        default:
          if b.targetsSelf || b.move == .block || b.move == .sandstorm || b.move == .hail {
            keep = .zero
            s.star.ward(b, live)
          } else if b.status {
            keep = .zero
            s.star.lure(b, live)
          } else if b.ranged {
            keep = .zero
            s.star.jet(b, live, weight, clock)
          } else {
            keep.z = 0
            s.star.bore(b, weight)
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
    guard species == 121, joints.count == 44, joints[0].name == "Hub", joints[3].name == "Rear",
      joints[4].name == "Crown1", joints[43].name == "RearRHorn4"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    return solve(joints, hero ? -1 : 1, sample(event, hero, 0), sample(event, hero, 3), sample(event, hero, 6))
  }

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
    let hub = j[0].pivot
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    func bend(_ i: Int, _ q: Q, _ move: V = .zero, _ size: V = V(1, 1, 1)) {
      let p = j[i].pivot
      var local = M(q) * M(diagonal: SIMD4(size, 1))
      let r = local * SIMD4(p, 0)
      local.columns.3 = SIMD4(p + move - V(r.x, r.y, r.z), 1)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    let d = s.star
    // The stone swells out of its collar on a flash and sinks when it dims.
    let glow = min(1.3, max(-0.9, d.beat))
    bend(2, Q(angle: 0, axis: up), V(0, 0, 0.005 * glow),
      V(1 + 0.02 * max(0, glow), 1 + 0.02 * max(0, glow), 1 + (glow > 0 ? 0.45 : 0.3) * glow))
    let slide = min(0.09, max(-0.11, d.slide))
    bend(3, Q(angle: -near * (d.spin + d.tooth), axis: front), V(0, 0, slide))

    // Trail the turn it has just made and the shove it has just had, all
    // in the star's own axes. Tips lag most. A planted foot barely can.
    let undo = s.trunk.inverse
    let rate = undo.act(swing(a.trunk, s.trunk))
    let was = undo.act(swing(b.trunk, a.trunk))
    let lift = up * (s.flight - 2 * a.flight + b.flight)
    let shove = undo.act(s.tip - 2 * a.tip + b.tip + lift)
    // Teeth start again from nought each time round. Spin does not.
    func tooth(_ x: Star, _ y: Star) -> Float {
      let t = y.tooth - x.tooth
      return -near * (y.spin - x.spin + t - (t / fifth).rounded() * fifth)
    }
    let whirl = front * tooth(a.star, d), whirled = front * tooth(b.star, a.star)
    let share: [Float] = [0.34, 0.28, 0.22, 0.16]
    let gather: [Float] = [0, 0.14, 0.4, 0.46]
    let loose: [Float] = [0.12, 0.2, 0.3, 0.38]
    // One arm: `turn` in the plane of the star, `curl` toward the stone.
    func arm(_ first: Int, _ angle: Float, _ turn: Float, _ curl: Float, _ hook: Float, _ lag: V2) {
      let hinge = V(sin(angle), -cos(angle), 0)
      for k in 0..<4 {
        bend(first + k, Q(angle: turn * share[k] + lag.x * loose[k], axis: front)
          * Q(angle: curl * share[k] + hook * gather[k] + lag.y * loose[k], axis: hinge))
      }
    }
    func trail(_ angle: Float, _ rate: V, _ was: V, _ shove: V, _ firm: Float) -> V2 {
      let along = V(cos(angle), sin(angle), 0), across = V(-along.y, along.x, 0)
      let drag = cross(0.5 * rate + 0.7 * (rate - was), along) + 2.4 * shove
      return V2(-soft(dot(drag, across), 0.42), -soft(dot(drag, front), 0.55)) * firm
    }
    for i in 0..<5 {
      // Joint order is fixed. Which one is nearer the camera is not.
      let hand: Float = i == 1 || i == 2 ? 1 : -1
      let slot = hand == near ? 0 : 1
      let foot = i == 2 || i == 3
      let pose = i == 0 ? d.crown : foot ? d.leg[slot] : d.arm[slot]
      arm(4 + 4 * i, spokes[i], (i == 0 ? -near : hand) * pose.out, pose.curl, pose.hook,
        trail(spokes[i], rate, was, shove, foot ? 1 - 0.85 * d.plant : 1))
    }

    // Lowest part of an arm once the trunk has turned it.
    let vertical = s.trunk.inverse.act(up)
    let center = dot(hub, vertical)
    func reach(_ first: Int) -> Float {
      j.surface.low(m, (first + 2)...(first + 3), up: vertical) - center
    }
    var low = Float.infinity
    var feet = [Float.infinity, Float.infinity]
    var mark = [V.zero, V.zero]
    for i in 0..<5 {
      let y = reach(4 + 4 * i)
      low = min(low, y)
      if i == 2 || i == 3 {
        feet[i - 2] = y
        let end = 7 + 4 * i
        let sole = j.surface.end(end, from: hub)
        let p = m[7 + 4 * i] * SIMD4(sole, 1)
        mark[i - 2] = s.trunk.act(V(p.x, p.y, p.z) - hub) - (sole - hub)
      }
    }
    // Whichever rear arm is underneath bends back until it stands level
    // with the feet. Between teeth nothing is, and the feet have it all.
    let level = min(feet[0], feet[1]), carry = min(1, max(0, d.plant))
    let turned = undo.act(-up), wound = m[3]
    for i in 0..<5 {
      let first = 24 + 4 * i
      let ray = wound * SIMD4(cos(rays[i]), sin(rays[i]), 0, 0)
      let under = ray.x * turned.x + ray.y * turned.y
      let w = smooth(under, 0.84, 0.975) * carry * min(1, max(0, d.prop))
      let lag = trail(rays[i], rate + whirl, was + whirled, shove, 1 - 0.9 * w)
      let sweep = -near * d.fan.out
      func pose(_ c: Float) {
        arm(first, rays[i], sweep, d.fan.curl + (c - d.fan.curl) * w, d.fan.hook * (1 - w), lag)
      }
      pose(0)
      if w > 0 {
        var straight: Float = 0.1, bent: Float = -1.7
        for _ in 0..<9 {
          let c = (straight + bent) / 2
          arm(first, rays[i], sweep * (1 - w), c, 0, lag)
          if reach(first) < level { straight = c } else { bent = c }
        }
        pose((straight + bent) / 2)
      }
      low = min(low, reach(first))
    }
    low = min(low, j.surface.low(m, 0...3, up: vertical) - center)

    let pick = 1 / (1 + exp((feet[0] - feet[1]) / 0.022))
    let slip = -(mark[0] * pick + mark[1] * (1 - pick))
    // A foot only holds its mark while the front star is the right way up.
    let grip = carry * smooth(s.trunk.act(up).y, 0.72, 0.93)
    // `spot` is where the middle of the front star belongs on the stage.
    // Some moves swell it past full size, so the drop has to swell too.
    let scale = max(0.02, s.stage.scale), swell = max(1, scale)
    let spot = s.tip + V(slip.x, 0, slip.z) * grip * swell + up * (s.flight - low * swell)

    // Undo the renderer's yaw, then pitch, about the actor's own mark.
    let back = Q(angle: -s.stage.tilt, axis: right) * Q(angle: -s.stage.yaw, axis: up)
    let origin = s.travel + up * s.stage.lift
    let q = back * s.trunk
    var root = M(q)
    root.columns.3 = SIMD4(back.act(spot - origin) / max(0.6, scale) - q.act(hub), 1)
    return m.map { root * $0 }
  }
}
