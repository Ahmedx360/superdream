import simd

// An abandoned doll that something else is wearing. It hangs from its crest
// as if from a string: the stuffing goes slack, then one yank stands it up.
// Author in packed units and degrees. Positive X is the nearer side of the
// battle camera. The cowl, tail and zip pull replay where the head and hips
// were a few ticks ago, so every start and stop travels down to the tip.
enum BanetteRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180
  private static let still = Q(angle: 0, axis: V(0, 1, 0))
  private static let lagTicks = 3, samples = 9

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func bow(_ t: Float) -> Float { 4 * t * (1 - t) }

  private struct Arm {
    // Upper azimuth from lateral, forearm azimuth from forward, elevations
    // from horizontal. Gravity ignores the pitch of the chest they hang on.
    var aim: SIMD4<Float>
    var lift: Float, roll: Float, grip: Float

    init(_ sweep: Float, _ rise: Float, _ out: Float, _ reach: Float,
         _ lift: Float, _ roll: Float, _ grip: Float) {
      aim = SIMD4(sweep, rise, out, reach)
      self.lift = lift
      self.roll = roll
      self.grip = grip
    }

    mutating func to(_ other: Arm, _ t: Float) {
      aim += (other.aim - aim) * t
      lift += (other.lift - lift) * t
      roll += (other.roll - roll) * t
      grip += (other.grip - grip) * t
    }

    static let slack = Arm(2, -47, 34, -66, -16, 0, 0.42)
    static let dangle = Arm(16, -38, 18, -72, -13, 6, 0.5)
    static let flare = Arm(4, 15, 81, 41, 21, -14, -0.34)
    static let push = Arm(79, 3, 4, 1, 37, 0, -0.34)
    static let clutch = Arm(33, -37, -71, 7, 2, 10, 0.3)
  }

  private struct Foot {
    var step = V.zero
    var point: Float = 0
    var fan: Float = 0
  }

  private struct Motion {
    var pelvis = V.zero
    var hips = V.zero, belly = V.zero, chest = V.zero, look = V.zero
    var lead = Arm(5, -41, 33, -42, -12, 0, 0.32)
    var far = Arm(-7, -37, 52, -37, -18, 8, 0.24)
    var step = Foot(), back = Foot()
    var ears = SIMD2<Float>.zero
    var crest = V.zero
    var cowl: Float = 0, coil: Float = 0, sway: Float = 0
    var tail = V.zero
    var zip: Float = 0
    var path = V.zero
    var spin: Float = 0
    // How far the string has gone slack, and the far hand on the zip pull.
    var pinch: Float = 0

    init(_ frame: Int, _ free: Float, _ near: Float) {
      let t = Float(((frame % 467) + 467) % 467)
      let f = Float(frame)
      let breath = sin(f * 0.052)
      // Slowly nod off to one side. Something remembers to look alive.
      let loll = pulse(t, 16, 84, 119, 126)
      let snap = pulse(t, 119, 125, 126, 141)
      let stare = pulse(t, 121, 128, 191, 222)
      let fidget = pulse(t, 226, 258, 316, 346)
      let tugs = pulse(t, 268, 274, 275, 283) + 0.8 * pulse(t, 288, 294, 295, 304)
      let drag = pulse(t, 362, 380, 384, 400)
      let crawl = pulse(t, 336, 382, 400, 452)
      pelvis = V(15 * loll - 11 * stare - 16 * drag, -7 + 3 * breath - 9 * loll + 6 * snap, 0) * free
      hips.z = (5 * loll - 5 * drag) * free
      belly = V(3 + 1.6 * breath, 0, (-3 * loll + 3 * stare) * free)
      chest = V(4 + 2.1 * breath + (9 * loll - 7 * snap) * free, (9 * fidget - 7 * stare) * free,
                (4 * loll - 3 * drag) * free)
      look = V(3 - 2 * breath, 0, 0)
      look += V(17 * loll - 9 * snap + 5 * fidget, 11 * loll + 13 * stare - 8 * fidget,
                -21 * loll + 9 * stare + 6 * drag) * free
      look += V(2, -4 * near, -5 * near) * (tugs * free)
      crest.x = (6 * loll - 14 * snap) * free
      lead.to(.slack, 0.6 * loll * free)
      far.to(.slack, 0.8 * loll * free)
      let prickle = pulse(t, 138, 142, 143, 151) + 0.7 * pulse(t, 154, 157, 158, 166)
      ears = SIMD2(-7 * loll + 13 * prickle, -4 * loll + 6 * pulse(t, 171, 175, 176, 187)) * free
      coil = 0.3 * breath + (1.05 * crawl + 0.4 * pulse(t, 128, 150, 176, 205)) * free
      sway = (8 * crawl * sin((t - 336) * 0.081) - 5 * loll) * free
      tail.x = (4 * breath + 15 * snap - 6 * loll) * free
      tail.y = (17 * pulse(t, 176, 184, 186, 196) - 21 * pulse(t, 188, 197, 199, 214)) * free
      pinch = fidget * free
      zip = 13 * tugs * free
      // One stub drags across the grass and pats itself down again.
      back.step = V(0, 17, 22) * (drag * free)
      back.point = 19 * pulse(t, 360, 372, 380, 394) * free
    }

    // Both stub legs swing from the bag of the body.
    mutating func dangle(_ t: Float, split: Float = 24) {
      step.step += V(-5, 0, split) * t
      back.step += V(-2, 0, -split) * t
      step.point += 27 * t
      back.point += 41 * t
    }

    mutating func sit(_ t: Float) {
      pelvis += (V(0, -84, -14) - pelvis) * t
      step.step += (V(12, 41, 88) - step.step) * t
      back.step += (V(7, 39, 75) - back.step) * t
      step.point += (-66 - step.point) * t
      back.point += (-51 - back.point) * t
      step.fan += 20 * t
      back.fan += 27 * t
    }

    // Fall out of the ball as a heap. The crest goes taut first, then the
    // shoulders, and the arms arrive last.
    mutating func enter(_ t: Float) {
      let heap = 1 - smooth(t, 25, 35)
      let slump = 1 - smooth(t, 27, 39)
      let limp = 1 - smooth(t, 31, 46)
      let thud = pulse(t, 17, 22, 23, 31)
      let hang = pulse(t, 28, 36, 38, 51)
      let settle = pulse(t, 42, 48, 49, 57)
      sit(heap)
      belly.x += 13 * heap + 9 * thud
      chest += V(22 * slump + 13 * thud - 8 * hang, 9 * slump, -7 * slump)
      look += V(35 * slump + 9 * thud - 15 * hang + 8 * settle, -8 * slump + 10 * hang, 21 * slump - 13 * hang)
      crest.x += 17 * heap - 27 * hang
      path.y += 0.085 * hang
      dangle(hang, split: 9)
      pelvis.y -= 13 * settle
      lead.to(.slack, limp)
      far.to(.slack, limp)
      lead.to(Arm(9, -9, 41, -37, -30, 0, 0.1), hang * (1 - 0.5 * limp))
      far.to(Arm(-4, 3, 58, -29, -37, 0, 0), hang * (1 - 0.5 * limp))
      ears += SIMD2(-15, -21) * heap + SIMD2(13, 9) * hang
      coil += 0.8 * hang
    }

    // The string is cut, then it is jerked up by the crest and carried in.
    // It hovers there with its arms hanging until the cartridge writes HP.
    // Astonish hides the grin until that tick. Everything else swings the
    // long lead arm over the top like a wet towel.
    mutating func lunge(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge
      let scare = beat.move == .astonish
      let butt = beat.move == .headbutt || beat.move == .tackle || beat.move == .facade
      let tick = beat.contact ?? 0
      // Pound and a foe's Tackle strike a few ticks into the contact clock.
      let late: Float = beat.move == .pound ? 4 : beat.move == .tackle && beat.side < 0 ? 5 : 0
      let hit = max(4, collision(beat) + late)
      let ends: Float = 30
      let open = smooth(tick, 0, hit)
      let close = smooth(tick, max(0, hit - 5), hit)
      let ret = smooth(tick, hit + 6, ends)
      let hold = weight * (1 - open)
      let drive = close * (1 - ret)
      let cut = pulse(t, 3, 21, 29, 41) * hold
      let yank = pulse(t, 31, 41, 43, 61) * hold
      let stalk = smooth(t, 36, 84)
      let hover = stalk * hold
      let carry = bow(stalk) * hold
      let leap = bow(open)
      let away = bow(ret) + bow(weight) * (1 - open)
      let after = pulse(tick, hit, hit + 4, hit + 6, hit + 15)
      let land = pulse(tick, ends - 5, ends, ends + 1, ends + 9)
      let sink = sin(t * 0.071) * hover
      path = V(-0.19 * hover + 0.09 * drive, 0, 0.71 * hover)
      path.z += (butt ? 1.62 : 1.56) * open * (1 - ret)
      path.y = 0.13 * yank + 0.16 * carry + (0.105 + 0.022 * sink) * hover
      path.y += 0.19 * leap + 0.10 * drive + 0.27 * away
      sit(0.62 * cut)
      dangle(min(1, yank + hover + leap + drive))
      dangle(-0.7 * away)
      pelvis.y -= 27 * land
      belly += V(17 * cut - 8 * yank + 6 * hover + 8 * drive, 0, 0)
      chest += V(27 * cut - 15 * yank + 11 * hover - 7 * leap, 24 * hover - 9 * leap, 8 * hover)
      look += V(31 * cut - 21 * yank, -12 * cut, -17 * cut + 9 * yank)
      crest.x += 13 * cut - 31 * yank - 9 * hover
      ears += SIMD2(-15 * cut + 12 * yank, -19 * cut + 9 * yank)
      lead.to(.slack, min(1, cut + 0.8 * yank))
      far.to(.slack, min(1, cut + 0.8 * yank))
      coil += 0.7 * hover - 0.5 * drive
      tail.x += 23 * yank + 11 * hover - 18 * drive
      if scare {
        // Head on its chest, swinging a little. The face comes up last.
        look += V(37 * hover, -9 * hover, 13 * hover + 4 * sink)
        lead.to(.dangle, hover)
        far.to(.dangle, hover)
        let boo = max(drive, 0.75 * after)
        chest += V(-13 * boo, -6 * boo, 0)
        look += V(-23 * leap - 11 * drive + 6 * after, 0, -15 * after)
        lead.to(.flare, boo)
        far.to(Arm(7, 9, 74, 53, 19, 14, -0.34), boo)
        ears += SIMD2(23, 21) * boo
        crest.x -= 19 * boo
        cowl += 38 * boo
        coil += 0.9 * after
      } else if butt {
        look += V(-15 * hover - 24 * leap + 41 * drive - 15 * after, 0, 9 * hover)
        chest += V(-9 * leap + 25 * drive - 21 * after, -18 * hover, 0)
        lead.to(Arm(-34, -14, 122, -31, -21, 0, 0.3), min(1, 0.7 * hover + leap + drive))
        far.to(Arm(-42, -9, 115, -19, -21, 0, 0.3), min(1, 0.7 * hover + leap + drive))
        lead.to(.flare, 0.6 * after)
        far.to(.flare, 0.5 * after)
      } else {
        let across = smooth(tick, hit - 1, hit + 6) * (1 - ret)
        look += V(9 * hover - 8 * drive, -17 * hover + 13 * drive, 19 * hover - 24 * across)
        lead.to(Arm(-31, 29, 98, 59, -39, 0, 0.1), hover)
        far.to(.dangle, 0.8 * hover)
        lead.to(Arm(-12, 48, 34, 71, -34, 0, -0.1), leap)
        chest += V(8 * drive + 13 * across, -23 * drive - 17 * across, -9 * across)
        lead.to(Arm(61, 11, -8, 12, 19, -11, -0.36), drive)
        lead.aim += SIMD4(9, -29, -31, -39) * across
        lead.lift -= 41 * across
        lead.grip += 0.9 * across
        far.to(Arm(-36, -11, 103, -23, -16, 0, 0.2), drive)
      }
      // Blown home by its own swing, then dropped on both feet.
      lead.to(Arm(31, -5, 21, 21, -31, 0, 0.1), away)
      far.to(Arm(24, 4, 31, 29, -33, 0, 0.1), away)
      chest.x += 9 * away + 12 * land
      look += V(9 * away + 15 * land, 13 * away, -11 * away)
      ears -= SIMD2(9, 13) * land
    }

    // Cup the seed low against the belly, raise it at arm's length, sight
    // over the claws and shove. These cues are the ones MovePhantom draws.
    mutating func hurl(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let prep = weight * (1 - smooth(h, 0, 9))
      let cup = pulse(t, 5, 41, 44, 67) * prep
      let sight = smooth(t, 44, 68) * prep
      let press = pulse(t, 54, 73, 84, 118) * prep
      let snap = pulse(h, 0, 4, 6, 17)
      let recoil = pulse(h, 9, 17, 19, 34)
      let knead = sin(t * 0.13)
      let shake = sin(t * 0.47) * press
      let out = min(1, sight + snap)
      path = .zero
      path.z = 0.12 * snap - 0.05 * recoil
      pelvis += V(0, -31 * cup + 9 * sight - 19 * snap - 17 * recoil, -13 * cup + 14 * sight + 23 * snap - 18 * recoil)
      belly.x += 13 * cup - 7 * sight + 8 * snap
      chest += V(21 * cup - 9 * sight + 11 * snap - 15 * recoil, 0, 0)
      look += V(19 * cup - 5 * sight + 3 * snap - 19 * recoil, 0, 13 * cup - 9 * sight + 2 * shake)
      lead.to(Arm(44, -37, -31, -5, 9, 41, 0.18), cup)
      far.to(Arm(44, -41, -34, -14, 13, 41, 0.18), cup)
      lead.to(Arm(52, -9, -13, 14, 26, 21, -0.2), out)
      far.to(Arm(49, -15, -17, 9, 24, 25, -0.2), out)
      lead.aim += SIMD4(0, 3, 0, 5) * (knead * sight)
      far.aim += SIMD4(0, -3, 0, -5) * (knead * sight)
      lead.to(.push, snap)
      far.to(.push, snap)
      lead.to(Arm(27, 17, 27, 54, 9, 0, 0), recoil)
      far.to(Arm(22, 11, 34, 43, 6, 0, 0), recoil)
      step.step += V(4, 0, 27) * max(sight, snap)
      back.step += V(0, 0, -21) * max(sight, snap)
      ears += SIMD2(-11, -14) * cup + SIMD2(9, 7) * sight - SIMD2(23, 21) * snap
      coil += 0.6 * sight + 0.7 * press
      cowl += 9 * sight + 21 * snap
      tail.x += 14 * press - 19 * snap
      crest.x += 9 * cup - 13 * snap + 9 * recoil
    }

    // Take hold of the pull and let the curse out through the zip. The
    // two loud beats match the rings that MoveShriek sends.
    mutating func scream(_ beat: BattleBeat, _ near: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      let grab = pulse(t, 5, 30, 57, 64)
      let cock = pulse(t, 35, 60, 63, 75)
      let voice = pulse(t, 63, 76, 119, 161)
      let high = pulse(t, 67, 76, 77, 88)
      let low = pulse(t, 80, 89, 92, 111)
      let reach = pulse(t, 55, 72, 121, 161)
      let done = pulse(t, 133, 155, 157, 184)
      let rattle = sin(t * 1.26) * voice * (1 - smooth(t, 104, 146))
      path = .zero
      path.z = 0.07 * voice
      path.y = 0.075 * bow(smooth(t, 66, 78))
      pinch = max(pinch, grab)
      zip += 21 * cock + 34 * high - 21 * low + 11 * rattle
      pelvis += V(0, -25 * grab - 22 * low - 21 * done, 0)
      belly.x += 9 * grab - 11 * voice
      chest += V(15 * grab - 22 * cock - 13 * voice + 13 * low + 9 * done, 0, 2 * rattle)
      look += V(13 * grab - 21 * cock - 9 * high + 15 * low + 21 * done, 2.4 * rattle, -7 * near * grab - 4 * rattle)
      lead.to(.flare, reach)
      far.to(Arm(3, 7, 84, 32, 24, 12, -0.34), reach)
      lead.aim += SIMD4(0, 7, 0, 14) * high - SIMD4(0, 19, 0, 27) * low
      far.aim += SIMD4(0, 9, 0, 17) * high - SIMD4(0, 15, 0, 21) * low
      lead.to(.slack, done)
      far.to(.slack, done)
      ears += SIMD2(17, 19) * voice + SIMD2(4, -4) * rattle - SIMD2(16, 13) * done
      crest.x -= 14 * voice - 11 * done
      cowl += 24 * voice + 5 * rattle
      coil += 0.8 * voice
      tail.x += 18 * high - 9 * low
      step.fan += 13 * voice
      back.fan += 13 * voice
    }

    // It works the target like a marionette: one hand pays out string
    // while the other draws it in. On release both wrists drop.
    mutating func conduct(_ beat: BattleBeat, _ weight: Float, _ near: Float) {
      let t = beat.age, h = beat.impact
      let prep = weight * (1 - smooth(h, 1, 11))
      let slack = pulse(t, 3, 22, 28, 43) * prep
      let rise = smooth(t, 27, 58) * prep
      let work = smooth(t, 49, 78) * prep
      let pull = sin((t - 49) * 0.104)
      let next = sin((t - 49) * 0.104 - 0.7)
      let fire = pulse(h, 0, 4, 6, 19)
      let relax = pulse(h, 14, 23, 25, 37)
      let lock = pulse(t, 79, 93, 131, 158) * prep
      path = .zero
      path.y = (0.075 + 0.02 * pull) * rise
      path.z = 0.10 * lock + 0.13 * fire
      dangle(rise * (1 - fire), split: 11)
      pelvis.y -= 24 * slack + 21 * fire + 17 * relax
      belly.x += 11 * slack - 4 * rise + 9 * fire
      chest += V(17 * slack - 9 * rise + 20 * fire, 9 * pull * work, 4 * next * work)
      look += V(24 * slack - 5 * rise + 11 * lock + 9 * fire + 11 * relax, 6 * next * work,
                -14 * slack + 21 * lock - 8 * fire)
      lead.to(.slack, slack)
      far.to(.slack, slack)
      lead.to(Arm(43, 4, 9, 31, -34, 0, 0.1), rise)
      far.to(Arm(37, -6, 14, 17, -34, 0, 0.1), rise)
      lead.aim += SIMD4(0, 15, 4, 21) * (pull * work)
      far.aim -= SIMD4(0, 15, 4, 21) * (pull * work)
      lead.lift -= 17 * next * work
      far.lift += 17 * next * work
      lead.grip += (0.35 + 0.35 * next) * work
      far.grip += (0.35 - 0.35 * next) * work
      lead.to(.push, fire)
      far.to(Arm(61, -7, -4, 1, 31, 0, -0.3), fire)
      ears += SIMD2(-11, -13) * slack + SIMD2(8 + 5 * next, 8 - 5 * next) * rise - SIMD2(17, 19) * fire
      crest.x += 11 * slack - 17 * rise
      coil += 0.95 * rise
      sway += 9 * next * work
      cowl += 10 * rise + 15 * fire
      tail += V(12 * rise - 14 * fire, 13 * next * work, 0)
    }

    // Wrap the long arms around the stitches and rock, chin tucked, while
    // the cowl keeps watch over the shoulders.
    mutating func hug(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      let bend = pulse(t, 4, 34, 46, 68) * weight
      let close = smooth(t, 20, 57) * weight
      let bloom = pulse(t, 88, 103, 121, 159) * weight
      let hold = close * (1 - bloom)
      let rock = sin((t - 57) * 0.083) * hold
      path = .zero
      path.y = 0.12 * bloom
      dangle(bloom, split: 6)
      pelvis += V(11 * rock, -31 * bend - 9 * hold + 5 * bloom, 0)
      hips.z += 5 * rock
      belly.x += 9 * bend + 5 * hold - 9 * bloom
      chest += V(15 * bend + 9 * hold - 17 * bloom, 0, 5 * rock)
      look += V(13 * bend + 15 * hold - 27 * bloom, 0, 9 * rock)
      lead.to(.clutch, hold)
      far.to(Arm(28, -48, -74, -3, 2, 10, 0.3), hold)
      lead.to(.flare, bloom)
      far.to(Arm(2, 11, 79, 37, 23, 10, -0.3), bloom)
      ears += SIMD2(-13, -13) * hold + SIMD2(15, 15) * bloom
      crest.x -= 15 * bloom
      cowl += 14 * hold + 23 * bloom
      coil += 0.5 * hold + 0.8 * bloom
      tail.x += 15 * bloom
    }

    // A rag doll is easy to miss. It folds at the waist and swings
    // under the blow. Its own missed swing winds the arms around it.
    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      let load = pulse(t, 14, 41, 47, 66)
      let go = smooth(t, 46, 82), home = smooth(t, 98, 137)
      let out = go * (1 - home)
      let flop = pulse(t, 70, 86, 91, 113)
      let land = pulse(t, 129, 136, 137, 144)
      path = attacking ? V(-0.13, 0, 0.94) * out : V(0.47, 0, -0.17) * out
      path.y = (attacking ? 0.27 : 0.17) * bow(go) + 0.17 * bow(home)
      dangle(bow(go) + 0.8 * bow(home))
      pelvis.y -= 21 * load + 34 * flop + 19 * land
      chest += V(14 * load + 21 * flop, attacking ? -37 * out : 21 * out, attacking ? -9 * out : -19 * out)
      belly += V(9 * flop, 0, attacking ? 0 : -13 * out)
      look += V(16 * flop + 11 * land, -15 * out, 24 * out)
      if attacking {
        lead.to(Arm(-29, 33, 101, 57, -37, 0, 0.1), load)
        lead.to(Arm(73, -21, -73, -21, -19, 0, 0.6), out)
        far.to(Arm(-39, -13, 116, -21, -14, 0, 0.2), out)
      } else {
        lead.to(.slack, max(load, 0.7 * out))
        far.to(Arm(-5, 9, 77, -13, -39, 0, 0.1), out)
      }
      ears += SIMD2(-13, -17) * flop
      coil += 0.6 * out
      zip += 12 * out
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float, _ near: Float) {
      let h = beat.impact
      let t = h - collision(beat)
      // Moves pad a banked bind to keep it above the grass. These soles
      // find the ground themselves, so drop the pad but keep real hops.
      path.y *= smooth(path.y, 0.022, 0.095)
      if beat.status { path = .zero }
      let ready = smooth(beat.performanceAge, 21, beat.ranged ? 76 : 98)
      let brace = ready * weight * (1 - smooth(t, -1, 3))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let quake = fear * sin(beat.age * 0.79)
      let dent = pulse(t, 0, 2, 3, 8)
      let whip = pulse(t, 2, 7, 9, 19)
      let flop = pulse(t, 9, 16, 18, 29)
      let up = pulse(h, 25, 32, 33, 45)
      let alive: Float = beat.knockout ? 0 : 1
      let air = smooth(path.y, 0.02, 0.12)
      dangle(air * (1 - brace), split: 17)
      pelvis += V(-6 * brace, -19 * brace - 25 * fear - 29 * flop * alive, -21 * dent)
      // The blow sinks into the stuffing before the head hears about it.
      belly.x += 5 * brace - 27 * dent + 11 * whip + 14 * fear
      chest += V(11 * brace + 22 * dent - 25 * whip + 16 * flop * alive + 13 * fear, 11 * brace - 17 * whip, -9 * whip)
      look += V(-6 * brace + 29 * dent - 33 * whip + 23 * flop * alive + 14 * fear,
                -9 * brace + 19 * whip + 5 * quake, 11 * brace - 23 * whip + 15 * flop * alive + 4 * quake)
      lead.to(Arm(42, -21, -19, 27, 9, 0, 0.2), brace)
      far.to(Arm(33, -27, -9, 19, 5, 0, 0.25), brace)
      // Hide behind both mitts.
      lead.to(Arm(53, -5, -39, 49, 4, 0, 0.35), fear)
      far.to(Arm(49, -9, -43, 41, 4, 0, 0.35), fear)
      lead.aim.w += 5 * quake
      far.aim.w -= 5 * quake
      lead.to(Arm(47, -3, 21, 9, -27, 0, 0), max(dent, 0.86 * whip))
      far.to(Arm(39, 11, 38, 21, -31, 0, 0), max(dent, 0.86 * whip))
      lead.to(.slack, flop * alive)
      far.to(.slack, flop * alive)
      ears += SIMD2(-9, -7) * brace - SIMD2(21, 24) * fear + SIMD2(19, -23) * whip - SIMD2(17, 9) * (flop * alive)
      crest.x += 21 * dent - 31 * whip + 15 * flop * alive - 14 * up * alive
      look.x -= 9 * up * alive
      tail += V(-19 * dent + 23 * whip, 19 * whip, 0)
      zip += 29 * whip - 17 * flop
      coil += 0.3 * brace - 0.5 * fear
      if beat.knockout {
        // Nobody is holding the string. Knees, waist, chin and hands reach
        // the ground in that order. Then the grudge lifts out by the crest
        // and the empty doll swings below it.
        let knees = smooth(t, 7, 17), waist = smooth(t, 11, 22), chin = smooth(t, 14, 25)
        let bounce = pulse(t, 23, 26, 26, 31)
        let taken = smooth(h, 37, 55)
        path.y *= 1 - 0.6 * knees * (1 - taken)
        sit(knees * (1 - taken))
        belly += (V(23, 0, 5) - belly) * (waist * (1 - 0.7 * taken))
        chest += (V(37, 8, 9) - chest) * (waist * (1 - 0.6 * taken))
        look += (V(31 - 8 * bounce, 15, 36) - look) * chin
        lead.to(.slack, waist)
        far.to(.slack, waist)
        lead.to(Arm(9, -58, 22, -76, -9, 0, 0.45), taken)
        far.to(Arm(4, -55, 31, -79, -9, 0, 0.45), taken)
        dangle(taken, split: 8)
        ears += (SIMD2(-24, -29) - ears) * chin
        crest.x += (19 - 41 * taken - crest.x) * chin
        coil *= 1 - chin
        cowl += (-9 - cowl) * chin
      }
    }

    // Bounce, hang in the air for a beat, then the shoulders start to
    // shake with laughter behind the zipped grin. Hold on a crooked bow.
    mutating func win(_ t: Float, held: Bool) {
      let load = pulse(t, 0, 10, 12, 20)
      let jump = sin(.pi * smooth(t, 13, 39))
      let land = pulse(t, 36, 42, 43, 52)
      let gloat = smooth(t, 41, 54) * (held ? 1 : 1 - smooth(t, 63, 80))
      let giggle = abs(sin((t - 44) * 0.34)) * pulse(t, 44, 50, 63, 76)
      path.y = 0.28 * jump
      dangle(jump, split: 19)
      spin += 17 * sin(.pi * 2 * smooth(t, 13, 39))
      pelvis += V(9 * gloat, -31 * load - 35 * land - 9 * gloat + 9 * giggle, 0)
      belly.x += 9 * load - 11 * jump + 8 * land
      chest += V(15 * load - 13 * jump + 13 * land + 11 * gloat + 7 * giggle, 15 * gloat, 6 * gloat)
      look += V(17 * load - 19 * jump + 17 * land + 5 * gloat - 9 * giggle, 17 * gloat, -23 * gloat)
      lead.to(.slack, load)
      far.to(.slack, load)
      lead.to(Arm(9, 33, 49, 61, -29, 0, -0.1), jump)
      far.to(Arm(4, 26, 56, 52, -34, 0, -0.1), jump)
      // One mitt covers the grin, the other sweeps out for the bow.
      lead.to(Arm(-9, -13, 76, -17, 24, -21, -0.2), gloat)
      far.to(Arm(56, -19, -33, 47, 11, 0, 0.3), gloat)
      ears += SIMD2(-11, -11) * load + SIMD2(17, 14) * jump - SIMD2(18, 21) * land + SIMD2(9, -7) * gloat
      crest.x += 9 * load - 19 * jump + 13 * land
      coil += 0.9 * jump + 0.8 * gloat
      tail += V(17 * jump - 11 * land, 15 * gloat * sin(t * 0.21), 0)
      zip += 17 * giggle
    }
  }

  private static func place(_ joint: RescueJoint, _ q: Q, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(joint.pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Swing a link up about its root only as far as needed to rest on the turf.
  private static func rest(_ q: Q, _ dir: V, _ length: Float, from base: V, above floor: Float) -> Q {
    let d = q.act(dir)
    let need = min(0.92, (floor - base.y) / length)
    guard d.y < need else { return q }
    var flat = V(d.x, 0, d.z)
    flat = length_squared(flat) > 0.0001 ? normalize(flat) : V(0, 0, d.y < 0 ? 1 : -1)
    return Q(from: d, to: normalize(flat * sqrt(1 - need * need) + y * need)) * q
  }

  private struct Torso {
    var q = [Q](repeating: BanetteRig.still, count: 5)
    var at = [V](repeating: .zero, count: 5)
  }

  private static func torso(_ joints: [RescueJoint], _ m: Motion, _ near: Float) -> Torso {
    let a = V(1, near, near)
    var body = Torso()
    let hips = turn(m.hips * a)
    let belly = hips * turn(m.belly * a)
    let chest = belly * turn(m.chest * a)
    // The heavy head is authored against the world, not the slumping spine.
    let head = turn(m.look * a) * simd_slerp(still, chest, 0.42)
    body.q = [hips, simd_slerp(hips, belly, 0.8), chest, simd_slerp(chest, head, 0.5), head]
    body.at[0] = joints[0].pivot + m.pelvis * V(near, 1, 1) / 768
    for i in 1..<5 {
      body.at[i] = body.at[i - 1] + body.q[i - 1].act(joints[i].pivot - joints[i - 1].pivot)
    }
    return body
  }

  private static func leg(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ foot: Foot,
                          _ mirror: V, _ palette: inout [M]) {
    let hip = joints[i], pad = joints[i + 1]
    let root = point(palette[0], hip.pivot)
    // Heel, ball and toe of the actual stub keep the lowest edge at zero.
    let a = sin(foot.point * rad), b = cos(foot.point * rad)
    var support = -Float.infinity
    for p in [SIMD2<Float>(-54, 10), SIMD2(-42, -27), SIMD2(0, -30), SIMD2(44, -29), SIMD2(51, -14)] {
      support = max(support, p.x * a - p.y * b)
    }
    var target = pad.pivot + foot.step * mirror / 768
    target.y = (support + foot.step.y) / 768
    // Stuffing squashes and stretches along the leg. Hold its volume.
    let bone = pad.pivot - hip.pivot, line = target - root
    let axis = normalize(bone)
    let k = min(1.55, max(0.5, length(line) / length(bone)))
    let l = min(1.22, max(0.86, 1 / sqrt(k)))
    let q = Q(from: axis, to: normalize(line))
    var squash = matrix_identity_float3x3 * l
    for c in 0..<3 { squash[c] += axis * (axis[c] * (k - l)) }
    let r = simd_float3x3(q) * squash
    var m = matrix_identity_float4x4
    for c in 0..<3 { m[c] = SIMD4(r[c], 0) }
    m.columns.3 = SIMD4(root - r * hip.pivot, 1)
    palette[i] = m
    palette[i + 1] = place(pad, turn(V(foot.point, s * foot.fan, 0)), at: target)
  }

  private static func arm(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ h: Arm, _ pinch: Float,
                          _ chest: Q, _ floor: Float, _ palette: inout [M]) {
    let shoulder = joints[i], elbow = joints[i + 2], wrist = joints[i + 4]
    let ahead = chest.act(z)
    let facing = Q(angle: atan2(ahead.x, ahead.z), axis: y)
    // Slide the seam forward and down with the arm, as cloth would.
    let glide = chest.act(V(9 * s * smooth(h.aim.x, 25, 70), 0, 17 * smooth(h.aim.x, 5, 60))) / 768
    let socket = point(palette[2], shoulder.pivot) + glide
    let a = h.aim * rad
    let bone = elbow.pivot - shoulder.pivot
    let lateral = facing.act(V(s * cos(a.x) * cos(a.y), sin(a.y), sin(a.x) * cos(a.y)))
    let thick: Float = 0.045
    var upper = Q(from: normalize(facing.act(V(s, 0, 0))), to: normalize(lateral)) * facing
    upper = rest(upper, normalize(bone), length(bone), from: socket, above: floor + thick)
    var hinge = socket + upper.act(bone)
    let link = wrist.pivot - elbow.pivot
    let lower = normalize(link)
    let bind = Q(angle: atan2(lower.x, lower.z), axis: y)
    let aim = facing * Q(angle: s * a.z, axis: y) * Q(angle: -a.w, axis: x)
    let roll = h.roll * s * rad
    var fore = aim * Q(angle: 0.35 * roll, axis: z) * bind.inverse
    fore = rest(fore, lower, length(link), from: hinge, above: floor + thick)
    var palm = aim * Q(angle: roll, axis: z) * Q(angle: -h.lift * rad, axis: x) * bind.inverse
    let mitt = normalize(V(0.97 * s, 0, 0.24)), span: Float = 262.0 / 768
    if pinch > 0 {
      // Two-link reach from the shoulder to the hanging end of the zip.
      // The mitt arrives level, and its claws close over the metal.
      let end = point(palette[7], V(-292, 672, 636) / 768)
      let grab = normalize(facing.act(V(-0.30 * s, 0.62, 0.72)))
      let goal = end - grab * (span * 0.86) + facing.act(V(s * 0.03, 0, 0.055))
      let line = goal - socket
      let u = length(bone), v = length(link)
      let d = min(length(line), u + v - 0.001)
      let axis = normalize(line)
      let pole = facing.act(V(s, -0.55, -0.2))
      let side = normalize(pole - dot(pole, axis) * axis)
      let along = (u * u - v * v + d * d) / (2 * d)
      let bow = axis * along + side * sqrt(max(0, u * u - along * along))
      let up = Q(from: normalize(bone), to: normalize(bow))
      upper = simd_slerp(upper, up, pinch)
      hinge = socket + upper.act(bone)
      let down = Q(from: lower, to: normalize(goal - socket - bow))
      fore = simd_slerp(fore, down, pinch)
      palm = simd_slerp(palm, Q(from: down.act(mitt), to: grab) * down, pinch)
    }
    let end = hinge + fore.act(link)
    palm = rest(palm, mitt, span, from: end, above: floor + 0.03)
    palette[i] = place(shoulder, simd_slerp(chest, upper, 0.5), at: socket - 0.5 * glide)
    palette[i + 1] = place(shoulder, upper, at: socket)
    palette[i + 2] = place(elbow, simd_slerp(upper, fore, 0.5), at: hinge)
    palette[i + 3] = place(elbow, fore, at: hinge)
    palette[i + 4] = place(wrist, simd_slerp(fore, palm, 0.5), at: end)
    palette[i + 5] = place(wrist, palm, at: end)
    let across = normalize(V(0.24, 0, -0.97 * s))
    var grip = h.grip + (0.46 - h.grip) * pinch
    // Claws that touch the grass spread flat, whichever of them lands first.
    for pass in 0..<4 {
      var low = Float.infinity
      for k in 0..<3 {
        let index = i + 6 + 2 * k
        let base = joints[index], tip = joints[index + 1]
        // Fan the claws when they open. Close from the outside in.
        let curl = min(1, max(-0.4, grip * (1 + 0.16 * Float(k - 1))))
        let fan = s * Float(k - 1) * (0.07 - 0.16 * curl)
        let digit = palm * Q(angle: fan, axis: y) * Q(angle: 0.74 * curl, axis: across)
        let claw = digit * Q(angle: 0.81 * curl, axis: across)
        let knuckle = end + palm.act(base.pivot - wrist.pivot)
        let joint = knuckle + digit.act(tip.pivot - base.pivot)
        palette[index] = place(base, digit, at: knuckle)
        palette[index + 1] = place(tip, claw, at: joint)
        low = min(low, joint.y, joint.y + claw.act(mitt).y * (72.0 / 768))
      }
      let sunk = floor + 0.026 - low
      guard sunk > 0.001, pass < 3 else { break }
      grip *= max(0, 1 - 9 * sunk)
      let d = palm.act(mitt)
      let flat = V(d.x, 0, d.z)
      guard length_squared(flat) > 0.0001 else { break }
      let hinge = normalize(cross(normalize(flat), y))
      palm = Q(angle: min(0.5, 1.05 * sunk / span), axis: hinge) * palm
    }
    palette[i + 4] = place(wrist, simd_slerp(fore, palm, 0.5), at: end)
    palette[i + 5] = place(wrist, palm, at: end)
  }

  private static func pose(_ joints: [RescueJoint], _ past: [Motion], _ near: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    let m = past[0]
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let mirror = V(near, 1, 1)
    let floor = -m.path.y
    let trail = past.map { torso(joints, $0, near) }
    let body = trail[0]
    for i in 0..<5 { palette[i] = place(joints[i], body.q[i], at: body.at[i]) }
    let head = body.q[4]

    // Where the crown and hips have been in the lane, in tiles per tick.
    let crown = zip(past, trail).map { $0.path * mirror + $1.at[4] + $1.q[4].act(V(0, 0.4, -0.2)) }
    let seat = zip(past, trail).map { $0.path * mirror + $1.at[0] }
    func speed(_ p: [V], _ k: Int) -> V {
      let j = min(k, p.count - 2)
      return (p[j] - p[j + 1]) / Float(lagTicks)
    }
    func soft(_ v: Float, _ limit: Float) -> Float { limit * tanh(v / limit) }
    func heading(_ q: Q) -> Q {
      let f = q.act(z)
      return Q(angle: atan2(f.x, f.z), axis: y)
    }

    let sweep = min(14, max(-11, m.crest.x))
    let crest = head * turn(V(0.6 * sweep, 0, 0))
    let v0 = speed(crown, 1)
    palette[5] = place(joints[5], crest, at: point(palette[4], joints[5].pivot))
    let flick = turn(V(sweep + soft(-v0.z * 200, 10), 0, soft(v0.x * 200, 10)))
    palette[6] = place(joints[6], crest * flick, at: point(palette[5], joints[6].pivot))

    // The pull hangs from the corner of the grin. It leaves the cheek on a
    // nod but can never swing through it.
    let nod = head.act(z).y, lean = head.act(x).y
    let kick = speed(crown, 1) - speed(crown, 3)
    let hang = V(min(3, 46 * nod - abs(soft(kick.z * 300, 22))), 0,
                 min(4, soft(-38 * lean + kick.x * 420, 30) - 0.25 * abs(m.zip)))
    palette[7] = place(joints[7], head * turn(hang + V(-0.5 * abs(m.zip), 0, 0)),
                       at: point(palette[4], joints[7].pivot))

    // Seven bends, each following the skull from three ticks further back.
    var base = point(palette[4], joints[8].pivot)
    let tip = V(0, 348, -755) / 768
    for k in 0..<7 {
      let old = trail[k + 1].q[4]
      let depth = Float(k) / 6
      let limp = simd_slerp(old, heading(old), 0.45 + 0.4 * depth)
      let v = speed(crown, k + 1), was = past[k + 1]
      let gain = 0.55 + 0.45 * depth
      let stream = soft(v.z * 470, 42) - soft(v.y * 640, 38)
      let wring: [Float] = [2, -6, 14, -13, 19, 15, 26]
      let pitch = -9 - 11 * depth + was.cowl * (1 - 0.45 * depth) + gain * stream + was.coil * wring[k]
      let yaw = soft(v.x * 520, 40) * gain + near * was.sway * (0.3 + depth)
      var q = limp * turn(V(pitch, yaw, 0))
      let next = k < 6 ? joints[9 + k].pivot : tip
      let bone = next - joints[8 + k].pivot
      q = rest(q, normalize(bone), length(bone), from: base, above: floor + 0.075 - 0.05 * depth)
      palette[8 + k] = place(joints[8 + k], q, at: base)
      base += q.act(bone)
    }

    // The brass tail is stiff but its cloth socket is not.
    for k in 0..<3 {
      let old = trail[k + 1].q[0], v = speed(seat, k + 1), was = past[k]
      let drop = soft(v.z * 230, 21) - soft(v.y * 420, 27)
      let bend = V((k == 0 ? 0.6 : 0.3) * (drop + was.tail.x), 0.42 * (soft(v.x * 380, 30) + near * was.tail.y), 0)
      let q = (k == 0 ? old : Q(palette[14 + k])) * turn(bend)
      let root = point(palette[k == 0 ? 0 : 14 + k], joints[15 + k].pivot)
      let length: Float = k == 2 ? 0.17 : 0.27
      palette[15 + k] = place(joints[15 + k], rest(q, V(0, 0, -1), length, from: root, above: floor + 0.13), at: root)
    }

    for i in [18, 33] {
      let s: Float = i == 18 ? 1 : -1
      let front = s == near
      let bend = front ? m.ears.x : m.ears.y
      let ear = head * turn(V(-0.35 * bend + soft(-v0.z * 170, 15), 0, s * bend))
      palette[i] = place(joints[i], ear, at: point(palette[4], joints[i].pivot))
      arm(joints, i + 1, s, front ? m.lead : m.far, s < 0 ? m.pinch : 0, body.q[2], floor, &palette)
      leg(joints, i + 13, s, front ? m.step : m.back, mirror, &palette)
    }
    // The bind is centered between the grin and the end of the cowl.
    // Stand the feet on the battle mark instead.
    var stage = M(undo * Q(angle: near * m.spin * rad, axis: y))
    let shift = Q(angle: near * m.spin * rad, axis: y).act(V(0, 0, -426.0 / 768))
    stage.columns.3 = SIMD4(undo.act(offset + shift), 1)
    return palette.map { stage * $0 }
  }

  // Ticks between the HP write and the visible contact of each effect.
  private static func collision(_ beat: BattleBeat) -> Float {
    let t = beat.performanceAge
    switch beat.move {
    case .scratch, .cut:
      let cut = beat.move == .cut
      let ready = smooth(t, cut ? 70 : 94, cut ? 146 : 171) * (1 - smooth(beat.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready)
    case .pursuit, .furyCutter:
      let cut = beat.move == .furyCutter
      let ready = smooth(t, 32, cut ? 69 : 81) * (1 - smooth(beat.age, 211, 262))
      return (cut ? 6 : 7) + 3 * (1 - ready)
    case .shadowBall:
      return 4 + (4 * (1 - smooth(t, 68, 138) * (1 - smooth(beat.age, 216, 263)))).rounded()
    case .astonish: return 3
    case .rockSmash: return 8
    case .headbutt, .spark, .armThrust, .rockSlide: return 6
    case .facade, .poisonSting, .rollout, .lowKick, .dig: return 7
    case .bite, .thunderShock: return 4
    default: return 0
    }
  }

  // Everything below is a pure function of the clocks. Evaluate it again
  // with each of them wound back to find where the cloth is coming from.
  private static func motion(_ event: Encounter, hero: Bool, near: Float, beat current: BattleBeat?,
                             back lag: Int) -> (Motion, Pose) {
    let d = Float(lag)
    let frame = event.tick + (hero ? 0 : 211) - lag
    let entry = (hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32) - d
    let held = event.inBattle && !hero && event.finish?.won == false
    let shown = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    let cheer = max(0, shown - d)
    var beat = current
    beat?.age = max(0, (current?.age ?? 0) - d)
    if let contact = current?.contact { beat?.contact = contact > d ? contact - d : nil }
    var busy: Float = held ? 1 : pulse(cheer, 0, 10, 59, 80)
    var weight: Float = 0
    if let b = beat {
      let duration: Float = b.status ? b.statusDuration : b.move == .absorb ? 426
        : b.move == .rockThrow || b.move == .rockTomb ? 382 : 264
      weight = 1 - smooth(b.age, duration - 48, duration - 1)
      let active = max(smooth(b.age, 0, 23) * weight, smooth(b.impact, 0, 5))
      let end: Float = b.knockout ? (b.move == .absorb ? 134 : 89) : 40
      let rest = b.missed ? b.resolve : smooth(b.impact, end - 14, end)
      busy = max(busy, active * (1 - rest))
    } else if event.inBattle && current == nil && entry >= -30 {
      busy = max(busy, 1 - smooth(entry, 38, 62))
    }
    var m = Motion(frame, 1 - busy, near)
    var stage = Pose(position: .zero, yaw: 0)
    if let b = beat {
      let attacking = b.side == -near
      b.apply(&stage, actor: -near)
      m.path = V(dot(stage.position, SIMD2(0.6, 0.8)), stage.lift,
                 dot(stage.position, SIMD2(0.8, -0.6)) * -near)
      if b.missed {
        m.miss(b, attacking)
      } else if !attacking {
        m.react(b, weight, near)
      } else {
        switch b.move {
        case .faintAttack: break  // Its shadow carries the body: keep the stock path.
        case .shadowBall: m.hurl(b, weight)
        case .screech, .roar, .growl, .supersonic: m.scream(b, near)
        default:
          if b.targetsSelf { m.hug(b, weight) }
          else if b.ranged { m.conduct(b, weight, near) }
          else { m.lunge(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 34 {
          m.win((b.impact - 34) * 1.48, held: held)
        }
      }
    } else if event.inBattle {
      if entry >= -30 { m.enter(max(0, entry)) }
      if held { m.win(81, held: true) }
    }
    if cheer > 0 { m.win(cheer, held: false) }
    if shown > 0 && lag == 0 {
      let jump = sin(Float.pi * smooth(shown, 13, 39))
      let dip = sin(Float.pi * smooth(shown, 0, 15)) + 0.7 * sin(Float.pi * smooth(shown, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
    }
    return (m, stage)
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 48, joints[7].name == "ZipPull", joints[14].name == "Cowl6",
      joints[18].name == "LEar", joints[33].name == "REar", joints[47].name == "RSole"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    var beat = event.inBattle ? event.shot : nil
    if let b = beat, b.side == near && b.targetsSelf && !b.missed { beat = nil }
    let (now, stage) = motion(event, hero: hero, near: near, beat: beat, back: 0)
    var past = [now]
    for i in 1..<samples {
      past.append(motion(event, hero: hero, near: near, beat: beat, back: i * lagTicks).0)
    }
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let actual = V(dot(stage.position, SIMD2(0.6, 0.8)) * near, stage.lift,
                   dot(stage.position, SIMD2(0.8, -0.6)) * -near)
    let delta = (now.path * V(near, 1, 1) - actual) / max(0.001, stage.scale)
    return pose(joints, past, near, undo, delta)
  }
}
