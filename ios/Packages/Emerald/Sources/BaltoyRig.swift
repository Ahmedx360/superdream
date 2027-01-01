import simd

// Regular #343 (BPEE 318). A clay top. It has one point to stand on, so
// every weight shift is a lean about that point and every step is a spin.
// The sleeves are never keyed for follow-through: the same performance is
// sampled a few ticks earlier and they trail where the trunk used to be.
enum BaltoyRig {
  private typealias V = SIMD3<Float>
  private typealias M = simd_float4x4
  private typealias Q = simd_quatf
  private static let up = V(0, 1, 0)
  private static let right = V(1, 0, 0)
  private static let front = V(0, 0, 1)
  private static let turnaround = 2 * Float.pi

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }

  // Fast away from the blow, then friction.
  private static func coast(_ t: Float, _ span: Float) -> Float {
    let u = 1 - min(1, max(0, t / span))
    return 1 - u * u * u
  }

  private static func wrap(_ a: Float) -> Float { atan2f(sin(a), cos(a)) }

  // A result can land in mid revolution. Carry on round to the next front.
  private static func home(_ angle: Float, _ w: Float) -> Float {
    angle + (ceilf(angle / turnaround - 0.02) * turnaround - angle) * w
  }

  // Lean from upright towards (toward the camera side, forward).
  private static func bow(_ v: V2) -> Q {
    let r = length(v)
    return r < 1e-5 ? Q(angle: 0, axis: up) : Q(angle: r, axis: V(v.y, 0, -v.x) / r)
  }

  private struct Sleeve {
    // Whole-arm lift and forward reach in radians, and extra curl that
    // gathers towards the cut end. Zero is the drooping bind.
    var lift: Float = 0
    var reach: Float = 0
    var curl: Float = 0

    mutating func pose(_ w: Float, _ l: Float, _ r: Float, _ c: Float = 0) {
      lift += (l - lift) * w
      reach += (r - reach) * w
      curl += (c - curl) * w
    }
  }

  private struct Top {
    // Positive X, turn and roll are authored for the camera side.
    var shift = V.zero
    var lean = V2.zero
    var turn: Float = 0
    var waist = V2.zero
    var nod = V.zero
    var sink: Float = 0
    var pin = V2.zero
    var lead = Sleeve(lift: 0.02, reach: 0.05, curl: 0)
    var far = Sleeve(lift: 0.02, reach: 0.05, curl: 0)
    var brow: Float = 0
    var glare: Float = 0
    var smile: Float = 0
    var squeeze: Float = 0
    var flip: Float = 0
    var down: Float = 0

    mutating func both(_ w: Float, _ l: Float, _ r: Float, _ c: Float = 0) {
      lead.pose(w, l, r, c)
      far.pose(w, l, r, c)
    }

    // A slowing top: the axis walks round the point while it comes upright.
    mutating func wobble(_ size: Float, _ phase: Float) {
      lean += V2(cos(phase), sin(phase)) * size
      nod.x -= 0.5 * size * sin(phase - 0.7)
      nod.z += 0.5 * size * cos(phase - 0.7)
    }

    // Asleep on its feet. It nods off to one side, saves itself with one
    // arm, whirls to get its balance back, then checks who was watching.
    // `mark` is the frame where this sleep was, or will be, interrupted.
    mutating func idle(_ frame: Int, _ quiet: Float, _ mark: Int) {
      let t = Float(frame % 620)
      let sigh = Float(frame % 124)
      let breath = pulse(sigh, 0, 38, 47, 116)
      sink = 0.011 - 0.024 * breath
      nod.x = 0.035 - 0.05 * breath
      lead.lift += 0.075 * breath
      far.lift += 0.058 * pulse(sigh, 7, 45, 53, 121)
      squeeze = -0.32
      brow = 0.2 * breath

      let doze = pulse(t, 14, 124, 131, 139) * quiet
      let nudge = pulse(t, 74, 81, 83, 97) * quiet
      lean += V2(0.205, 0.07) * (doze * doze) - V2(0.032, 0.01) * nudge
      nod += V(0.13, 0.06, 0.2) * doze
      both(0.75 * doze, -0.27, 0.12, -0.16)
      squeeze -= 0.6 * doze
      let save = pulse(t, 131, 139, 142, 164) * quiet
      lean += V2(-0.155, -0.045) * save
      nod += V(-0.17, -0.1, -0.16) * save
      sink -= 0.03 * save
      far.pose(save, 1.02, -0.1, 0.34)
      lead.pose(save, 0.34, -0.34, 0.3)
      brow += save
      squeeze += 0.9 * save
      let teeter = pulse(t, 141, 152, 158, 208) * quiet
      wobble(0.085 * teeter, 2.6 + (t - 141) * 0.185)
      far.lift += 0.34 * teeter * sin((t - 141) * 0.185)
      lead.lift -= 0.34 * teeter * sin((t - 141) * 0.185)

      let coil = pulse(t, 193, 211, 213, 227) * quiet
      turn += 0.52 * coil
      sink += 0.022 * coil
      both(0.8 * coil, -0.2, 0.34, -0.1)
      // Spot like a dancer. The face leaves last and arrives first. Cut
      // off part way, both go home by whichever way round is shorter.
      func whirl(_ t: Float) -> Float { 2 * smooth(t, 212, 296) }
      func face(_ t: Float) -> Float { smooth(t, 225, 247) + smooth(t, 258, 281) }
      let cut = Float(((mark % 620) + 620) % 620)
      let body = whirl(t) - (quiet < 1 ? whirl(cut).rounded() : 0)
      let gaze = face(t) - (quiet < 1 ? face(cut).rounded() : 0)
      turn -= Top.full * body * quiet
      nod.y -= Top.full * (gaze - body) * quiet
      let speed = pulse(t, 216, 244, 262, 294) * quiet
      sink -= 0.02 * speed
      shift += V(0.07 * sin(Top.full * body), 0, 0.05 * (cos(Top.full * body) - 1)) * quiet
      let fade = pulse(t, 268, 292, 296, 384) * quiet
      wobble(0.082 * fade, (t - 268) * 0.137)

      let look = pulse(t, 388, 400, 431, 443) * quiet
      let again = pulse(t, 437, 450, 480, 497) * quiet
      nod += V(-0.05, 0.6, 0.1) * look + V(0.06, -0.52, -0.12) * again
      turn += 0.17 * pulse(t, 398, 416, 440, 458) * quiet - 0.15 * pulse(t, 449, 466, 487, 505) * quiet
      lean += V2(0.035, 0.03) * look - V2(0.04, -0.02) * again
      lead.lift += 0.22 * look - 0.17 * again
      far.lift += 0.24 * again - 0.17 * look
      brow += 0.55 * look + 0.4 * again

      // Two hops on the spot, like the cries it trades with its own kind.
      let first = arc(t, 520, 537), second = arc(t, 547, 569)
      let press = pulse(t, 509, 518, 519, 525) + pulse(t, 535, 542, 545, 552) + pulse(t, 566, 572, 574, 587)
      shift.y += (0.1 * first + 0.165 * second) * quiet
      sink += (0.03 * press - 0.022 * (first + second)) * quiet
      turn += (0.3 * pulse(t, 520, 535, 547, 566) - 0.24 * second) * quiet
      nod.z += (0.12 * first - 0.15 * second) * quiet
      both(0.7 * press * quiet, -0.24, 0.1, -0.1)
      let joy = pulse(t, 516, 527, 570, 594) * quiet
      smile = joy
      squeeze += 0.5 * joy
      brow += 0.45 * joy
    }
    private static let full = 2 * Float.pi

    // Out of the ball already spinning. It touches down on the point and
    // the last of the turn runs out through the arms.
    mutating func emerge(_ t: Float, _ end: Float) {
      let fold = 1 - smooth(t, 9, end - 9)
      turn += 2.5 * Top.full * (1 - coast(t, end))
      both(fold, 0.5, 1.15, 0.5)
      let land = pulse(t, end - 10, end - 6, end - 5, end)
      sink += 0.045 * land
      both(0.6 * land, 0.36, -0.12, 0.22)
      wobble(0.13 * pulse(t, 8, end - 10, end - 9, end), t * 0.3)
      brow = 0.8 * pulse(t, 14, end - 9, end - 8, end)
    }

    // Lift clear of the turf. The trunk revolves with its arms out like
    // a halo and the sleeping face never leaves the opponent.
    mutating func psychic(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let gather = pulse(t, 3, 33, 40, 58) * live
      let hold = smooth(t, 40, 82) * live
      let grip = pulse(h, 0, 4, 6, 13)
      let fling = pulse(h, 5, 11, 14, 29)
      let drop = pulse(h, 13, 20, 21, 32)
      let orbit = home(Top.full * 2 * smooth(t, 44, 224), smooth(h, 0, 15))
      turn -= orbit
      nod.y += orbit
      shift.y += 0.25 * hold + 0.13 * fling * (1 - smooth(h, 11, 19))
      shift.z -= 0.06 * gather
      lean += V2(0, 0.13) * gather + V2(0.045 * sin(t * 0.061), -0.075) * hold
      lean += V2(0, 0.2) * grip + V2(0, -0.19) * fling + V2(0, 0.07) * drop
      nod.x += 0.24 * gather - 0.07 * hold + 0.2 * grip - 0.24 * fling
      waist.y -= 0.1 * hold - 0.16 * fling
      sink += 0.03 * gather - 0.045 * hold + 0.05 * grip + 0.035 * drop
      both(gather, 0.23, 1.32, 0.42)
      both(hold, 0.46, 0.3, 0.32)
      both(grip, 0.52, 1.36, 0.56)
      both(fling, 0.82, -0.3, 0.38)
      brow += 0.5 * hold + 0.7 * fling
      glare += max(gather, hold, grip)
      squeeze += 0.7 * gather + 0.95 * grip
      pin.y -= 0.12 * hold
    }

    // Pogo on the point. Each landing is a cartridge tremor: 54 for the
    // fault, 28, 55 and 84 for Magnitude. Then bore in and keep it shaking.
    mutating func quake(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let wait = weight * (1 - smooth(h, 0, 4))
      let fault = b.move == .earthquake
      let beats: [(Float, Float, Float)] = fault
        ? [(30, 54, 0.62)] : [(13, 28, 0.2), (37, 55, 0.3), (62, 84, 0.46)]
      var crush: Float = 0
      for (i, hop) in beats.enumerated() {
        let (rise, land, tall) = hop
        let air = arc(t, rise, land) * wait
        let load = pulse(t, rise - (fault ? 25 : 10), rise - 5, rise - 3, rise + 3) * wait
        let hit = pulse(t, land - 1.5, land + 1.5, land + 4, land + 15) * wait
        let size = 0.55 + tall
        shift.y += tall * air
        lean += V2(i == 1 ? -0.09 : 0.09, 0.09) * (load * size) + V2(0, -0.1) * (air * size)
        turn -= home(Top.full * smooth(t, rise, land - 2), smooth(h, 1, 22)) * (i == 1 ? -1 : 1)
        both(load, -0.3, 0.45, -0.2)
        both(0.95 * air, 1.05, 0.12, 0.42)
        both(hit, -0.34, 0.2, -0.24)
        sink += (0.042 * load - 0.03 * air + 0.07 * hit) * size
        nod.x += 0.14 * hit - 0.13 * air
        crush = max(crush, hit)
      }
      let start: Float = fault ? 62 : 92
      let bore = smooth(t, start, start + 26) * wait
      let run = max(0, t - start)
      let spin = home(run * min(1, run / 40) * 0.17 * smooth(weight, 0, 0.5), max(smooth(h, 0, 20), 1 - weight))
      turn -= spin
      nod.y += spin
      wobble(0.045 * bore, t * 0.41)
      both(bore, 0.24, 0.0, 0.2)
      let strike = pulse(h, 0, 4, 6, 14)
      let echo = fault ? 0 : pulse(h, 7, 11, 13, 20)
      let free = arc(h, 13, 29)
      shift.y += 0.13 * free
      sink += 0.075 * max(strike, echo) - 0.03 * free
      nod.x += 0.17 * max(strike, echo) - 0.1 * free
      both(max(strike, echo), -0.36, 0.24, -0.24)
      both(0.8 * free, 0.66, -0.1, 0.3)
      glare += max(crush, bore, strike)
      squeeze += max(crush, strike, echo)
    }

    // The haymaker of a top. Wind away, close in on two turns with one
    // sleeve held back, and only let it round when the blow is confirmed.
    mutating func swing(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let live = weight * (1 - smooth(h, 0, 5))
      let wind = pulse(t, 6, 58, 80, 104) * live
      let travel = max(smooth(t, 88, 178), b.missed ? smooth(b.age, 88, 138) : 0)
      let press = smooth(t, 100, 150) * live
      let cock = smooth(t, 150, 184) * live
      let hit = smooth(h, 0, 4)
      let follow = smooth(h, 3, 31)
      let slam = pulse(h, 0, 4, 6, 16)
      let back = pulse(h, 9, 18, 20, 32)
      turn += 0.95 * wind + 0.72 * cock
      turn -= home(2 * Top.full * travel, smooth(h, 1, 24)) + 1.6 * hit * (1 - follow) + Top.full * follow
      let head = b.move == .headbutt || b.move == .facade || b.move == .strength
      lean += V2(0.05, -0.19) * wind + V2(0, 0.17) * press + V2(0.02, head ? 0.42 : 0.27) * slam
      lean += V2(-0.05, -0.13) * back
      wobble(0.04 * cock, b.age * 1.1 + t * 0.2)
      nod += V(0.08, -0.4, 0.07) * wind + V(-0.13, -0.42, 0) * cock
      nod += V(head ? 0.32 : -0.11, head ? 0 : 0.9 * (1 - follow), 0) * slam - V(0.11, 0, 0.1) * back
      sink += 0.03 * wind - 0.03 * press + 0.03 * slam
      lead.pose(wind, 0.1, -0.52, 0.12)
      far.pose(wind, 0.3, 0.92, 0.3)
      lead.pose(cock, 0.46, -0.62, 0.28)
      far.pose(cock, 0.05, 0.4, 0.12)
      lead.pose(slam, 0.36, 0.42, 0.34)
      far.pose(slam, 0.2, -0.5, 0.14)
      both(0.7 * back, 0.6, 0.05, 0.3)
      glare += max(wind, press, slam)
      squeeze += slam + 0.4 * wind
      brow += 0.5 * back
    }

    // Rapid Spin and Rollout: arms straight out and nothing else to say.
    mutating func whirl(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let load = pulse(t, 2, 21, 25, 40) * weight
      let fly = smooth(t, 26, 52) * weight * (1 - smooth(h, 15, 27))
      let hit = pulse(h, 3, 7, 9, 16)
      let dizzy = pulse(h, 21, 26, 27, 37)
      both(load, -0.12, 0.55, -0.06)
      both(fly, 0.32, 0, 0.36)
      sink += 0.035 * load - 0.026 * fly + 0.04 * hit
      nod.x += 0.1 * load + 0.07 * fly
      wobble(0.09 * dizzy, h * 0.34)
      glare += fly
      squeeze += 0.5 * fly + 0.5 * hit
      brow += 0.7 * dizzy
      if b.move == .rollout {
        turn -= home(0.3 * max(0, t - 30) * min(1, max(0, t - 30) / 40) + 0.25 * max(0, min(h, 20)),
          max(smooth(h, 14, 34), 1 - weight))
      }
    }

    // Straight down point first, arms folded up out of the way.
    mutating func drill(_ b: BattleBeat, _ weight: Float) {
      let t = b.performanceAge, h = b.impact
      let load = pulse(t, 1, 15, 18, 27) * weight
      let bore = smooth(t, 21, 36) * weight * (1 - smooth(h, 10, 27))
      let burst = pulse(h, 4, 9, 12, 25)
      turn += 0.8 * load
      turn -= home(6 * Top.full * smooth(t, 20, 74), smooth(h, 0, 16)) + 3 * Top.full * coast(h, 32)
      sink += 0.04 * load
      lean += V2(0, 0.1) * load
      both(load, -0.26, 0.4, -0.15)
      both(bore, 1.12, 0.1, 0.3)
      both(burst, 0.5, 0, 0.34)
      glare += max(bore, burst)
      squeeze += 0.8 * bore
    }

    // Whip a full turn low to the ground so the point throws up the dirt.
    mutating func spray(_ b: BattleBeat, _ live: Float) {
      let t = b.age + max(0, b.impact), h = b.impact
      let load = pulse(t, 4, 34, 39, 50)
      let kick = pulse(t, 40, 51, 57, 78)
      let settle = pulse(t, 64, 78, 80, 108)
      turn += 0.85 * load - Top.full * smooth(t, 38, 66)
      lean += V2(0.13, 0.19) * load + V2(-0.07, -0.39) * kick + V2(0.03, 0.08) * settle
      nod += V(0.06, -0.3, 0.1) * load + V(0.3, 0, 0) * kick
      sink += 0.035 * load + 0.025 * settle
      lead.pose(load, 0.1, -0.5, 0.05)
      far.pose(load, -0.1, 0.7, 0)
      both(kick, 0.58, 0.12, 0.34)
      let wait = smooth(t, 84, 118) * live * (1 - smooth(h, 0, 4))
      both(0.6 * wait, 0.15, 0.55, 0.2)
      lean += V2(0, 0.06) * wait
      glare += max(load, kick)
      squeeze += kick
    }

    // Draw stone up with both sleeves, hold it overhead, pull it down.
    mutating func stone(_ b: BattleBeat, _ live: Float) {
      let slide = b.move == .rockSlide, tomb = b.move == .rockTomb
      let t = b.performanceAge, h = b.impact
      let draw = pulse(t, 5, 33, 41, 64) * live
      let raise = pulse(t, 38, 80, tomb ? 119 : 94, tomb ? 152 : 132) * live
      let cast = pulse(t, tomb ? 116 : 87, tomb ? 149 : 109, 179, 222) * live
      let chop = pulse(h, 0, slide ? 6 : 4, 8, 19)
      let rest = pulse(h, 11, 19, 20, 34)
      let pull = max(cast, chop)
      turn -= home(Top.full * smooth(t, 40, tomb ? 116 : 90), smooth(h, 1, 24))
      shift.y += 0.1 * arc(t, tomb ? 112 : 83, tomb ? 141 : 106) * live
      lean += V2(0, 0.19) * draw + V2(0, -0.13) * raise + V2(0, 0.15) * cast + V2(0, 0.12) * chop
      nod.x += 0.23 * draw - 0.27 * raise + 0.13 * pull - 0.06 * rest
      sink += 0.045 * draw - 0.04 * raise + 0.05 * chop
      both(draw, -0.32, 0.75, -0.2)
      both(raise, 1.18, 0.2, 0.46)
      both(cast, 0.2, 1.12, 0.12)
      both(chop, -0.26, 1.02, -0.12)
      both(0.5 * rest, 0.3, 0, 0.2)
      glare += max(draw, pull)
      brow += 0.8 * raise
      squeeze += 0.7 * draw + 0.8 * chop
    }

    // Beams and shots gather between the two cut ends, then shove back.
    mutating func volley(_ b: BattleBeat, _ live: Float) {
      let t = b.age, h = b.impact
      let draw = pulse(t, 3, 37, 43, 57) * live
      let aim = smooth(t, 43, 60) * live
      let jolt = pulse(t, 52, 60, 62, 84) * live
      let kick = pulse(h, 0, 5, 7, 17)
      let ease = pulse(h, 12, 20, 21, 33)
      turn += 0.42 * draw
      lean += V2(0.03, -0.2) * draw + V2(0, 0.12) * aim - V2(0, 0.1) * jolt - V2(0, 0.29) * kick
      lean += V2(0, 0.08) * ease
      lean += V2(0.012 * sin(t * 1.9), 0.01 * sin(t * 2.7)) * aim
      nod += V(-0.12, -0.2, 0) * draw + V(0.09, 0, 0) * aim - V(0.2, 0, 0) * kick
      sink += 0.026 * draw + 0.032 * kick
      both(draw, 0.24, -0.62, 0.3)
      both(aim, 0.36, 1.22, 0.3)
      both(kick, 0.72, 0.62, 0.48)
      both(0.5 * ease, 0.0, 0.2, 0)
      glare += max(draw, aim)
      squeeze += 0.45 * draw + 0.8 * kick
      brow += 0.4 * kick
    }

    // Harden seizes up with a click. The screens push both ends out in
    // front. Cosmic Power opens to the sky and leaves the ground.
    mutating func ward(_ b: BattleBeat, _ live: Float) {
      let t = b.age * (215 / b.statusDuration)
      let end = 1 - smooth(t, 176, 211)
      let load = pulse(t, 5, 27, 31, 50)
      let set = smooth(t, 42, 63) * (1 - smooth(t, 166, 197)) * live
      let release = pulse(t, 178, 191, 193, 212)
      sink += 0.032 * load + 0.02 * release
      switch b.move {
      case .cosmicPower, .calmMind, .meditate, .recover, .psychic, .focusEnergy:
        let high: Float = b.move == .cosmicPower ? 0.32 : 0.14
        let star = pulse(t, 106, 111, 113, 126) - pulse(t, 115, 119, 121, 137)
        shift.y += high * set
        let orbit = Top.full * smooth(t, 44, 188)
        turn -= orbit
        nod.y += orbit
        lean += V2(0.055 * star, -0.05 * set)
        nod.x -= 0.17 * set
        both(load, 0.0, 1.05, 0.2)
        both(set, 0.86, 0.14, 0.42)
        lead.lift += 0.2 * star
        far.lift -= 0.2 * star
        brow += 0.8 * set
        smile += 0.55 * set
      case .lightScreen, .reflect, .protect, .block:
        turn -= Top.full * smooth(t, 32, 62)
        both(load, 0.1, -0.5, 0.1)
        both(set, 0.42, 1.24, 0.2)
        let push = pulse(t, 55, 62, 65, 84)
        lean += V2(0, -0.1) * load + V2(0, 0.17) * push + V2(0, 0.05) * set
        glare += set
        squeeze += push
      case .sandstorm, .rainDance, .sunnyDay, .hail:
        let whip = smooth(t, 34, 192)
        turn += 0.6 * load - 7 * Top.full * whip
        wobble(0.13 * set, t * 0.12)
        both(load, -0.2, 0.5, -0.1)
        both(set, b.move == .sandstorm ? 0.3 : 0.62, 0, 0.36)
        nod.x -= 0.1 * set
        glare += 0.6 * set
        brow += 0.5 * set
      case .rest, .yawn:
        lean += V2(0.17, 0.07) * set
        nod += V(0.2, 0.05, 0.24) * set
        sink -= 0.025 * pulse(t, 72, 96, 101, 134) - 0.03 * set
        both(set, -0.28, 0.14, -0.18)
        squeeze -= 0.6 * set
      default:
        // Pull in, knock together twice, and stand like a fired pot.
        let clack = pulse(t, 55, 60, 61, 68) + pulse(t, 72, 77, 78, 86)
        both(load, 0.25, -0.35, 0.2)
        both(set, -0.05, 1.3, 0.16)
        sink += 0.05 * set + 0.014 * clack
        turn += 0.09 * pulse(t, 55, 60, 61, 68) - 0.09 * pulse(t, 72, 77, 78, 86)
        lean += V2(0, 0.06) * set
        nod.x += 0.13 * set
        glare += set
        squeeze += set
      }
      brow += 0.4 * release
      glare *= end
    }

    // Swing the crown in a slow figure and let the arms seesaw against it.
    mutating func lure(_ b: BattleBeat, _ live: Float) {
      let t = b.age * (215 / b.statusDuration)
      let w = pulse(t, 18, 58, 152, 200) * live
      let a = (t - 38) * 0.108
      let draw = pulse(t, 4, 22, 26, 44) * live
      lean += V2(0.17 * sin(a), 0.07 + 0.075 * sin(2 * a)) * w - V2(0, 0.12) * draw
      nod += V(0.05, 0.2 * sin(a - 0.5), 0.2 * sin(a - 0.8)) * w
      let sway = sin(a - 0.6)
      lead.pose(w, 0.42 + 0.48 * sway, 0.5, 0.3)
      far.pose(w, 0.42 - 0.48 * sway, 0.5, 0.3)
      both(draw, -0.1, -0.35, 0)
      glare += 0.6 * w
      brow += 0.4 * w
    }

    mutating func receive(_ b: BattleBeat, _ weight: Float, _ clock: Float) {
      guard !b.targetsSelf else { return }
      let h = b.impact
      if b.missed {
        // Let it go by on a full pirouette, chest tucked behind the turn.
        let slip = pulse(b.age, 45, 74, 88, 133)
        turn -= Top.full * smooth(b.age, 46, 104)
        lean += V2(-0.11, -0.1) * slip
        both(slip, 0.5, 0.45, 0.3)
        wobble(0.07 * pulse(b.age, 92, 104, 106, 142), b.age * 0.24)
        smile = pulse(b.age, 98, 110, 120, 142)
        brow += 0.8 * slip
        return
      }
      // The HP edge starts several incoming projectiles' final flight.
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
      let brace = max(min(1, b.pressure), b.status ? 0 : smooth(b.performanceAge, 60, 120)) * wait
      let above = b.move == .rockSlide || b.move == .rockTomb || b.move == .rockThrow
      lean += V2(0.03, above ? -0.05 : 0.1) * brace
      lean += V2(0.011 * sin(clock * 1.3), 0) * brace
      nod.x += (above ? -0.13 : 0.12) * brace
      both(0.85 * brace, above ? 0.95 : 0.32, above ? 0.35 : 0.9, 0.34)
      sink += 0.02 * brace
      squeeze += 0.7 * brace
      glare += 0.5 * brace
      guard h >= 0 else { return }

      let snap = pulse(hit, 0, 3, 5, 14)
      let sting = pulse(hit, 0, 2, 16, 30)
      let push: Float = above ? 0.02 : -0.37
      lean += V2(-0.11, push) * snap
      nod += V(above ? 0.24 : -0.27, 0.3, -0.18) * snap
      sink += (above ? 0.09 : -0.02) * snap
      pin += V2(0.2, above ? 0.1 : 0.42) * snap
      squeeze += 1.1 * sting
      if !b.knockout {
        let u = 1 - min(1, max(0, hit / 34))
        turn += Top.full * (above ? 1 : 2) * (1 - u * u)
        wobble(0.125 * pulse(hit, 7, 14, 15, 35), 2.4 + hit * 0.27)
        brow += 0.9 * pulse(hit, 14, 19, 24, 35)
        return
      }
      // A top that has lost its spin. The axis falls out in one widening
      // turn, the skull knocks on the ground, rocks once and stays there.
      let fall = min(1, max(0, (hit - 5) / 20))
      let angle = 1.17 * fall * fall * fall + 0.22 * smooth(hit, 4, 13) * (1 - fall * fall)
      let rock = 0.11 * arc(hit, 25, 33)
      let way = -0.5 * Float.pi + 0.32 + Top.full * (1 - smooth(hit, 2, 23))
      let out = smooth(hit, 3, 11)
      lean += (V2(cos(way), sin(way)) * (angle - rock) - lean) * out
      turn += Top.full * coast(hit, 25)
      nod += (V(-0.12, 0.28, 0.1) - nod) * smooth(hit, 15, 27)
      both(smooth(hit, 12, 26), 0.12, -0.8, -0.1)
      down = smooth(hit, 10, 22)
      squeeze *= 1 - smooth(hit, 20, 31)
      squeeze -= smooth(hit, 20, 31)
      sink += 0.02 * pulse(hit, 23, 26, 27, 34)
    }

    // One neat pirouette with both arms up, between opponents.
    mutating func salute(_ t: Float) {
      let dip = pulse(t, 0, 10, 12, 20)
      let hop = arc(t, 14, 42)
      let land = pulse(t, 39, 45, 47, 59)
      shift.y += 0.26 * hop
      turn += 0.5 * dip - 2 * Top.full * smooth(t, 12, 48)
      sink += 0.04 * dip + 0.045 * land - 0.03 * hop
      both(dip, -0.26, 0.4, -0.15)
      let cheer = pulse(t, 13, 25, 52, 74)
      both(cheer, 0.98, 0.1, 0.42)
      nod.x -= 0.1 * cheer
      wobble(0.075 * pulse(t, 44, 50, 51, 76), t * 0.22)
      smile = pulse(t, 10, 22, 62, 79)
      brow += 0.7 * cheer
    }

    // Now and then one is seen spinning on its head. Winning will do it.
    mutating func headspin(_ t: Float) {
      let dip = pulse(t, 0, 8, 9, 16)
      let over = smooth(t, 11, 27)
      let back = smooth(t, 60, 73)
      flip = .pi * (over + back)
      shift.y += 0.5 * arc(t, 10, 28) + 0.4 * arc(t, 59, 74)
      let bump = pulse(t, 26, 29, 30, 37) + pulse(t, 53, 58, 58, 62) + pulse(t, 72, 74.5, 75, 80)
      sink += 0.045 * dip + 0.035 * bump
      turn += 0.4 * dip - 3 * Top.full * smooth(t, 23, 66)
      both(dip, -0.28, 0.4, -0.2)
      let open = pulse(t, 10, 22, 60, 74)
      both(open, 0.34, 0, 0.34)
      let hold = pulse(t, 28, 34, 48, 58)
      wobble(0.06 * hold, t * 0.28)
      both(0.8 * pulse(t, 64, 72, 73, 81), 0.85, 0.05, 0.4)
      smile = pulse(t, 8, 20, 72, 81)
      brow += 0.7 * smile
    }
  }

  // What to keep of the stage's own motion. The turf contact is always
  // solved from the clay, so only ever borrow a real flight from it.
  private struct Stance {
    var top = Top()
    var stage = Pose(position: .zero, yaw: 0)
    var travel = V.zero
    var spin: Float = 0
    var axis = Q(angle: 0, axis: up)
    var trunk = Q(angle: 0, axis: up)
    var tip = V.zero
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
          win = (b.impact - (b.move == .absorb ? 78 : 34)) * 1.47
          quiet = min(quiet, 1 - pulse(win, 0, 9, 66, 79))
        } else {
          quiet = min(quiet, 1 - smooth(b.impact, 0, 6))
        }
      }
    }
    // Enter before the idle so a send-out always resolves into rest.
    var entry: Float = -1
    let span: Float = hero ? 34 : 33
    if beat == nil, event.inBattle, cheer == 0 {
      let raw = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 200) - 32
      if raw < span { entry = max(0, raw - ago) }
      if entry >= 0 { quiet = 0.5 * smooth(entry, span - 8, span) }
    }
    let frame = event.tick - Int(ago) + (hero ? 620 : 930)
    s.top.idle(frame, max(0, quiet), frame + Int(gap.rounded()))
    if entry >= 0 { s.top.emerge(entry, span) }

    var keep = V(1, 1, 1)  // position, flight, stage pitch and bank
    var bank = s.stage.action.z
    var pitch = s.stage.tilt
    var tilt = V2.zero
    if let b = beat {
      if b.side == side {
        let live = weight * (1 - smooth(b.impact, 0, 12))
        switch b.move {
        case .rapidSpin:
          // The shader leaves a skinned fighter's bank alone, so recover
          // the axle's own lean from the turning pitch and roll.
          let y = s.stage.yaw
          tilt = V2(bank * -cos(y) + pitch * sin(y), pitch * cos(y) + bank * sin(y))
          tilt.x *= near
          pitch = 0
          bank = 0
          keep.y = smooth(b.impact, 4, 10)
          s.top.whirl(b, weight)
        case .rollout:
          pitch = 0
          bank = 0
          s.top.whirl(b, weight)
        case .dig:
          pitch = 0
          bank = 0
          s.top.drill(b, weight)
        case .confusion, .psychic, .futureSight:
          keep = .zero
          s.top.psychic(b, live)
        case .earthquake, .magnitude:
          keep = .zero
          s.top.quake(b, weight)
        case .mudSlap, .sandAttack, .mudSport:
          keep = .zero
          s.top.spray(b, live)
        case .rockThrow, .rockTomb, .rockSlide:
          keep = .zero
          s.top.stone(b, live)
        default:
          if b.targetsSelf || b.move == .block || b.move == .sandstorm || b.move == .hail || b.move == .yawn {
            keep = .zero
            s.top.ward(b, live)
          } else if b.status {
            keep = .zero
            s.top.lure(b, live)
          } else if b.ranged {
            keep = .zero
            s.top.volley(b, live)
          } else {
            keep.z = 0.35
            s.top.swing(b, weight)
          }
        }
        if win > 0 { s.top.salute(win) }
      } else {
        s.top.receive(b, weight, Float(event.tick) - ago)
        keep.z = b.knockout ? 0.4 * (1 - s.top.down) : 0.4
      }
    }
    if cheer > 0 {
      // MoveFinish turns the winner to its trainer and adds a small hop.
      // Answer with the whole trick and keep only the turn.
      let spring = sin(.pi * smooth(cheer, 13, 39))
      let crouch = sin(.pi * smooth(cheer, 0, 15)) + 0.7 * sin(.pi * smooth(cheer, 37, 52))
      s.stage.yaw += -1.38 * smooth(cheer, 4, 45) - 0.22 * spring
      s.stage.tilt += 0.12 * (crouch - spring)
      s.stage.lift += 0.28 * spring
      keep = .zero
      s.top.headspin(cheer)
    }

    s.travel = local(s.stage.position, side)
    var ground = s.travel * keep.x
    if let b = beat, b.side == side, !b.ranged, b.move != .rapidSpin, b.move != .dig, !b.missed {
      // No result came. Drift home instead of vanishing off the mark.
      ground *= weight + (1 - weight) * smooth(b.impact, 0, 4)
    }
    if let b = beat {
      if b.side != side && b.knockout && b.impact > 12 {
        // Some strikes run a return step after a faint. Hold the mark
        // where it went over until the recall takes it.
        var landing = b
        landing.contact = (b.contact ?? 0) - b.impact + 23
        var last = Pose(position: .zero, yaw: 0)
        landing.apply(&last, actor: side)
        ground += (local(last.position, side) - ground) * smooth(b.impact, 12, 23)
      } else if b.side != side && !b.missed {
        ground *= 1 - (1 - weight) * (1 - smooth(b.impact, 0, 7))
      }
    }
    // Discount the few hundredths the stage adds to clear other feet.
    var flight = s.stage.lift
    if beat?.move != .dig || beat?.side != side {
      flight *= smooth(flight, 0.015, 0.11) * keep.y
      if entry >= 0 { flight = 0 }
    }
    if beat?.knockout == true && beat?.side != side {
      let h = beat?.impact ?? 0
      flight *= 1 - s.top.down * (1 - smooth(h, 33, 42))
    }
    let lean = s.top.lean + tilt
    s.spin = s.stage.yaw + near * s.top.turn
    s.axis = bow(V2(lean.x * near, lean.y))
    if s.top.flip != 0 { s.axis = Q(angle: s.top.flip, axis: right) * s.axis }
    s.trunk = s.axis * Q(angle: s.stage.yaw, axis: up)
      * Q(angle: pitch * keep.z, axis: right) * Q(angle: bank * keep.z, axis: front)
      * Q(angle: near * s.top.turn, axis: up)

    // Whatever part of the clay is lowest is standing on the turf.
    let low = s.trunk.inverse.act(up)
    var support: Float = 0
    support = min(support, low.y * 947 / 768)
    let skull = V(low.x * 252, low.y * 203, low.z * 252)
    support = min(support, (low.y * 600 - length(skull)) / 768)
    support = min(support, (low.y * 300 - 157 * length(low)) / 768)
    s.tip = ground + s.top.shift * V(near, 1, 1) + up * (flight - support)
    if s.top.flip != 0 {
      // Land the crown on the same mark the point left.
      let over = 0.5 - 0.5 * cos(s.top.flip)
      let crown = s.trunk.act(up * (947 / Float(768)))
      s.tip -= V(crown.x, 0, crown.z) * over
    }
    return s
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard species == 318, joints.count == 21, joints[0].name == "Point",
      joints[2].name == "Head", joints[11].name == "LShoulder", joints[20].name == "RHand"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    return solve(joints, hero ? -1 : 1, sample(event, hero, 0), sample(event, hero, 3), sample(event, hero, 6))
  }

  private static func soft(_ x: Float, _ limit: Float) -> Float { limit * tanh(x / limit) }

  private static func solve(
    _ j: [RescueJoint], _ near: Float, _ s: Stance, _ a: Stance, _ b: Stance
  ) -> [M] {
    var m = Array(repeating: matrix_identity_float4x4, count: j.count)
    let d = s.top
    func bend(_ i: Int, _ q: Q, _ move: V = .zero) {
      let p = j[i].pivot
      var local = M(q)
      local.columns.3 = SIMD4(p + move - q.act(p), 1)
      m[i] = j[i].parent < 0 ? local : m[j[i].parent] * local
    }
    // Undo the renderer's yaw, then pitch, about the actor's own mark.
    let undo = Q(angle: -s.stage.tilt, axis: right) * Q(angle: -s.stage.yaw, axis: up)
    let origin = s.travel + up * s.stage.lift
    let scale = max(0.02, s.stage.scale)
    // A shrinking dive keeps the stage's own depth.
    let offset = undo.act(s.tip - origin) / max(0.6, scale)
    var root = M(undo * s.trunk)
    root.columns.3 = SIMD4(offset, 1)
    m[0] = root

    // Everything loose lags the trunk. `whip` is the turn it has made in
    // three ticks, `sway` the tilt, `heave` how hard it is being thrown up.
    let whip = wrap(s.spin - a.spin)
    let jerk = wrap(whip - wrap(a.spin - b.spin))
    let tilt = s.trunk.inverse.act(a.axis.act(up) - s.axis.act(up))
    let heave = s.tip.y - 2 * a.tip.y + b.tip.y
    let slide = s.trunk.inverse.act(s.tip - a.tip)
    let rate = min(1, abs(whip) / 1.1)

    bend(1, Q(angle: d.waist.y - 0.35 * soft(tilt.z, 0.3), axis: right)
      * Q(angle: -d.waist.x * near + 0.35 * soft(tilt.x, 0.3), axis: front))
    let nod = d.nod
    let settle = min(0.06, max(-0.05, d.sink + soft(0.16 * heave, 0.025)))
    bend(2, Q(angle: nod.y * near - 0.22 * soft(jerk, 0.8), axis: up)
      * Q(angle: nod.x - 0.45 * soft(tilt.z, 0.35), axis: right)
      * Q(angle: -nod.z * near + 0.45 * soft(tilt.x, 0.35), axis: front), up * -settle)
    if d.down > 0 {
      // Lying down, the brim of the skull takes the weight.
      let normal = undo.act(up)
      let low = SIMD4(normal, 0) * m[2]
      let hub = m[2] * SIMD4(0, 602 / 768, 0, 1)
      let rim = length(V(low.x * 258, low.y * 205, low.z * 258)) / 768
      let gap = -s.stage.lift / scale - dot(V(hub.x, hub.y, hub.z), normal) + rim
      let rise = SIMD4(normal * (max(0, gap) * smooth(d.down, 0, 0.5)), 0)
      for i in 0..<3 { m[i].columns.3 += rise }
    }
    let brim = s.trunk.inverse.act(up * soft(heave, 0.2))
    bend(3, Q(angle: d.pin.y + soft(0.9 * tilt.z + 0.3 * brim.z, 0.3), axis: right)
      * Q(angle: -d.pin.x * near - soft(0.9 * tilt.x, 0.3), axis: front), up * (soft(-0.1 * heave, 0.012)))
    face(j, d, bend)

    let share: [Float] = [0.4, 0.21, 0.16, 0.13, 0.1]
    let gather: [Float] = [0, 0.14, 0.24, 0.3, 0.32]
    let loose: [Float] = [0.1, 0.19, 0.23, 0.25, 0.23]
    for (first, hand) in [(11, Float(1)), (16, Float(-1))] {
      let pose = hand == near ? d.lead : d.far
      // Spinning throws the sleeves level. A drop leaves them behind.
      let lift = pose.lift + 0.2 * rate * max(0, 1 - pose.lift) + soft(-1.5 * heave, 0.5)
        + hand * soft(1.6 * tilt.x, 0.45)
      let trail = soft(0.62 * whip, 0.95) + hand * soft(0.9 * slide.z, 0.4)
      let hang = soft(1.1 * tilt.z, 0.35)
      for k in 0..<5 {
        let reach = -hand * pose.reach * share[k] - trail * loose[k]
        let raise = hand * (lift * share[k] + (pose.curl + 0.2 * rate) * gather[k])
        bend(first + k, Q(angle: reach - hand * hang * loose[k], axis: up) * Q(angle: raise, axis: front))
      }
      clear(j, first, hand, s, &m)
    }
    return m
  }

  // Rest a hand on the turf instead of pushing it through. Turn the whole
  // sleeve about the shoulder, in whatever attitude the trunk happens to be.
  private static func clear(
    _ j: [RescueJoint], _ first: Int, _ hand: Float, _ s: Stance, _ m: inout [M]
  ) {
    guard s.stage.scale > 0.6, s.tip.y > -0.05 else { return }
    let world = Q(angle: s.stage.yaw, axis: up) * Q(angle: s.stage.tilt, axis: right)
    let normal = world.inverse.act(up)
    let floor = -s.stage.lift / s.stage.scale
    let cap: [V] = [V(500, 117, 6), V(534, 140, 50), V(520, 134, -52), V(548, 244, 12), V(440, 178, -30)]
    for _ in 0..<2 {
      var least = Float.infinity
      var grip = V.zero
      for q in cap {
        let p = m[first + 4] * SIMD4(V(q.x * hand, q.y, q.z) / 768, 1)
        let v = V(p.x, p.y, p.z)
        let y = dot(v, normal)
        if y < least { least = y; grip = v }
      }
      let gap = floor + 0.012 - least
      if gap <= 0 { return }
      let anchor = m[first] * SIMD4(j[first].pivot, 1)
      let root = V(anchor.x, anchor.y, anchor.z)
      let arm = grip - root
      let axis = cross(arm, normal)
      let level = length(axis)
      if level < 0.02 { return }
      let q = Q(angle: min(1.2, gap / level), axis: axis / level)
      var fix = M(q)
      fix.columns.3 = SIMD4(root - q.act(root), 1)
      for k in 0..<5 { m[first + k] = fix * m[first + k] }
    }
  }

  // The eyes are always shut. Smile and sleep are the same crease bowed
  // up or down. The red brow may only rise: its shadow is painted below.
  private static func face(_ j: [RescueJoint], _ d: Top, _ bend: (Int, Q, V) -> Void) {
    let px: Float = 1 / 768
    let brow = min(1, max(0, d.brow))
    let glare = min(1, max(0, d.glare)) * (1 - 0.8 * min(1, max(0, d.smile)))
    let smile = min(1, max(0, d.smile))
    let pinch = min(1, max(-1, d.squeeze))
    let tight = max(0, pinch), slack = max(0, -pinch) * (1 - smile)
    let still = Q(angle: 0, axis: up)
    bend(4, still, V(0, 9 * brow + 2 * glare, 7 * glare + 3 * tight) * px)
    for (i, s) in [(5, Float(1)), (8, Float(-1))] {
      bend(i, Q(angle: s * 0.15 * glare, axis: front),
        V(0, 19 * brow + 13 * glare + 4 * smile, 4 * glare) * px)
      bend(i + 1, still, V(0, 25 * smile + 5 * tight - 17 * slack, 3 * tight) * px)
      bend(i + 2, still, V(0, 15 * smile + 17 * tight - 3 * slack, 5 * max(smile, tight)) * px)
    }
  }
}
