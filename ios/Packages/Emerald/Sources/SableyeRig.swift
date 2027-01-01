import simd

// The spines on the elbows point back, the knees out and the hands nearly
// touch the ground in the bind. Author in packed units and degrees. Positive
// X in a performance is always the nearer side of the battle camera.
enum SableyeRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func bow(_ t: Float) -> Float { 4 * t * (1 - t) }

  private struct Hand {
    // Upper azimuth from lateral, forearm azimuth from forward, both
    // elevations from horizontal. The wrist can lead or trail either link.
    var aim: SIMD4<Float>
    var bend: V
    var curl: V

    init(_ sweep: Float, _ rise: Float, _ out: Float, _ reach: Float,
         _ lift: Float, _ roll: Float, _ grip: Float) {
      aim = SIMD4(sweep, rise, out, reach)
      bend = V(lift, roll, 0)
      curl = V(repeating: grip)
    }

    mutating func to(_ other: Hand, _ t: Float) {
      aim += (other.aim - aim) * t
      bend += (other.bend - bend) * t
      curl += (other.curl - curl) * t
    }
  }

  private struct Foot {
    var step = V.zero
    var point: Float = 0
    var fan: Float = 0
  }

  private struct Motion {
    var pelvis = V.zero
    var belt = V.zero
    var plate = V.zero
    var look = V.zero
    var gaze = V.zero
    var ears = SIMD2<Float>.zero
    var tips = SIMD2<Float>.zero
    var lead = Hand(-13, -34, 8, 16, -7, 12, 0.20)
    var far = Hand(-19, -47, 18, -3, -3, -6, 0.38)
    var step = Foot(), back = Foot()
    var path = V.zero
    var divePitch: Float = 0

    init(_ frame: Int, _ free: Float) {
      // A little thief surveying the floor. Freeze mid-reach, ratchet the
      // head around in two fast looks, count the loot on three fingers.
      let t = Float(frame % 421)
      let breath = sin(Float(frame) * 0.066)
      let drift = sin(Float(frame) * 0.043)
      let listen = pulse(t, 34, 48, 67, 95) - 0.63 * pulse(t, 74, 84, 98, 127)
      let sneak = pulse(t, 137, 180, 204, 248)
      let snatch = pulse(t, 198, 214, 242, 277)
      let glance = pulse(t, 277, 284, 321, 355) - 0.7 * pulse(t, 309, 319, 337, 370)
      let shuffle = pulse(t, 340, 362, 369, 409)
      let weight = (0.72 * listen - sneak + 0.65 * snatch + shuffle) * free
      let dip = (sneak + 0.53 * shuffle) * free
      pelvis = V(33 * weight + 6 * drift, -11 + 6 * breath - 25 * dip, 11 * dip)
      belt = V(0, -5 * weight, 4 * weight)
      plate = V(-7 + 2 * breath + 11 * dip, -9 + 12 * weight, -3 * drift - 6 * weight)
      look = V(-10 - 3 * breath, 5 * drift, 4 + 2 * breath)
      look += V(14 * sneak - 7 * snatch, 22 * listen - 26 * glance, -23 * listen + 17 * glance) * free
      gaze = V(2 * sneak, 4 * (listen - glance), 3 * snatch) * free
      let prickle = pulse(t, 22, 27, 29, 38) - 0.46 * pulse(t, 32, 39, 40, 49)
      let answer = pulse(t, 54, 60, 63, 78) + pulse(t, 289, 295, 296, 311)
      ears = SIMD2(-6 + 3 * drift, -2 - 2 * drift)
      ears += SIMD2(16 * prickle - 11 * sneak, -17 * answer + 8 * glance) * free
      tips = SIMD2(6 * breath, -4 * breath) + SIMD2(-17 * prickle, 14 * answer) * free
      lead.aim.w += 5 * drift
      far.aim.w += 4 * sin(Float(frame) * 0.066 - 1)
      lead.bend.x += 7 * breath
      far.bend.y += 5 * drift
      lead.to(Hand(20, -27, -12, 0, -8, -13, -0.22), sneak * free)
      lead.to(Hand(2, -38, -29, 39, 14, 23, 0.80), snatch * free)
      far.to(Hand(-36, -18, 39, -16, 2, -14, 0.1), sneak * free)
      far.to(Hand(-12, -23, 11, 29, 15, 9, 0.45), shuffle * free)
      for i in 0..<3 {
        let u = t - 5 * Float(i)
        lead.curl[i] += 0.65 * pulse(u, 107, 114, 117, 128) * free
        far.curl[2 - i] -= 0.77 * pulse(u, 353, 359, 361, 375) * free
      }
      back.step += V(8, 32, 40) * pulse(t, 338, 355, 358, 376) * free
      back.point = -15 * pulse(t, 338, 350, 357, 372) * free
    }

    mutating func fold(_ base: Float, _ tip: Float) {
      ears += SIMD2(base, base * 0.87)
      tips += SIMD2(tip, tip * 1.12)
    }

    mutating func bound(_ t: Float, reverse: Bool = false) {
      let stride: Float = reverse ? -1 : 1
      step.step += V(14, 49, 62 * stride) * t
      back.step += V(-2, 26, -65 * stride) * t
      step.point += (reverse ? 22 : -16) * t
      back.point += (reverse ? -12 : 26) * t
      step.fan += 17 * t
      back.fan += 9 * t
    }

    mutating func enter(_ t: Float) {
      let tucked = 1 - smooth(t, 5, 22)
      let land = pulse(t, 19, 27, 28, 40)
      let reveal = pulse(t, 23, 35, 37, 57)
      bound(tucked)
      pelvis.y -= 48 * land
      plate.x += 18 * land - 9 * reveal
      look += V(19 * tucked + 14 * land - 10 * reveal, -20 * tucked, 13 * reveal)
      lead.to(Hand(22, -40, -29, 24, 15, 22, 0.72), tucked)
      far.to(Hand(20, -44, -33, 14, 24, 19, 0.91), tucked)
      lead.to(Hand(-15, 14, 36, 29, 22, -21, -0.3), reveal)
      far.to(Hand(-12, 2, 31, 21, 5, -28, -0.32), reveal)
      fold(-20 * tucked - 17 * land + 9 * reveal, -21 * pulse(t, 24, 31, 31, 43))
    }

    // Crouch, hop to a mark and wait there with the claw drawn until the
    // HP edge. Scratch rakes across, Cut chops from high outside, and
    // Rock Smash brings both fists down together. The bind's three long
    // points trail one another through the wrist break.
    mutating func rake(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let chop = beat.move == .cut
      let hammer = beat.move == .rockSmash
      let quick = beat.move == .furyCutter || hammer
      let takeoff: Float = quick ? 24 : chop ? 78 : 101
      let arrival: Float = quick ? 63 : chop ? 146 : 171
      let spring = smooth(t, takeoff, arrival)
      let travel = min(1, max(0, (t - takeoff) / (arrival - takeoff)))
      let wind = pulse(t, 3, takeoff * 0.8, takeoff, takeoff + 23)
      let hit = max(2, collision(beat))
      let time = h - hit
      let drive = smooth(h, 0, hit)
      let arc = bow(drive)
      let prep = weight * (1 - drive)
      let load = wind * prep
      let high = spring * prep
      let fly = bow(travel) * prep
      let sweep = smooth(time, 0, hammer ? 3 : 5)
      let retreat = smooth(h, hit + 5, 29)
      let stroke = drive * (1 - retreat)
      let follow = sweep * stroke
      let returnArc = bow(retreat) + bow(weight) * (1 - drive)
      let land = pulse(h, 25, 30, 31, 37)
      let ready = smooth(t, 2, takeoff + 9) * prep
      let set = pulse(t, arrival - 10, arrival, arrival + 1, arrival + 15) * prep
      // The stage path for Scratch is a kicking bird. Place the toes on
      // the ground at both holds, then launch the leading hand at eye level.
      path = V(0.12 * fly - 0.12 * high + 0.08 * stroke, 0, 1.04 * travel * prep)
      path.z += (hammer ? 1.65 : 1.72) * stroke + (hammer ? 0 : 0.06) * follow
      path.y = (quick ? 0.20 : 0.38) * fly + 0.29 * returnArc
      let drop = smooth(time, 0, 5)
      path.y += (hammer ? 0.35 : 0.14) * arc + (hammer ? 0 : 0.48) * drive * (1 - drop)
      bound(min(1, fly + 0.84 * arc + (hammer ? 0 : 0.83) * drive * (1 - drop)))
      bound(returnArc, reverse: true)
      let crush = pulse(time, 2, 5, 6, 11)
      pelvis += V(-29 * ready + 26 * stroke, -46 * load - 22 * set - 33 * crush - 37 * land, -24 * load + (hammer ? 25 : 0) * follow)
      belt += V(5 * load, 10 * ready - 14 * stroke, 5 * fly - 6 * crush)
      plate += V(15 * load - 8 * high + 13 * stroke + 17 * follow, 34 * ready - 21 * stroke - 14 * follow, 8 * ready - 11 * stroke)
      look += V(11 * load - 9 * fly + 14 * follow, 5 * ready - 9 * stroke, -14 * ready + 18 * follow)
      fold(-14 * load - 12 * fly + 9 * high - 15 * stroke + 12 * crush,
           -17 * high + 23 * stroke - 26 * crush + 12 * returnArc - 14 * land)
      gaze.z += 5 * ready + 6 * stroke
      lead.to(Hand(-13, -31, 51, 11, -6, 11, 0.72), ready)
      lead.to(Hand(10, chop ? -4 : -17, 69, 39, 17, -12, hammer ? 1 : -0.36), min(1, high + fly * 0.5))
      far.to(Hand(38, -23, -9, 14, -8, 18, 0.52), ready)
      if hammer {
        far.to(Hand(7, 1, 56, 43, 10, 13, 1), min(1, high + 0.5 * fly))
        lead.to(Hand(62, 14, -9, -18, 13, -18, 1), stroke)
        far.to(Hand(51, 11, -14, -19, 11, -14, 1), stroke)
        far.aim.w -= 20 * follow
      } else {
        lead.to(Hand(51, 12, 5, 21, 31, -11, -0.38), stroke)
        far.to(Hand(-12, -12, 68, -29, -4, -17, 0.32), stroke)
        lead.aim.x += (chop ? 5 : 11) * follow
        lead.aim.z -= (chop ? 19 : 47) * follow
        for i in 0..<3 {
          let snag = pulse(time - 0.69 * Float(i), 0, 4.7, 6, 12)
          lead.curl[i] += 0.95 * snag
        }
      }
      lead.aim.w -= (hammer ? 20 : chop ? 56 : 42) * follow
      lead.bend.x -= 32 * follow
      lead.bend.y -= 34 * follow
      lead.bend.z -= (chop ? 4 : 12) * follow
      lead.to(Hand(-10, -29, 31, 17, -10, 21, 0.61), returnArc)
      far.to(Hand(7, -27, 36, 22, 4, 8, 0.57), returnArc)
      plate.x += 8 * land - 8 * returnArc
      look.x += 10 * pulse(h, 29, 32, 32, 37)
    }

    // Ambush from the blind side. Pursuit cuts behind the target's
    // sidestep. The close-up startle unfurls both hands at once. On the
    // retreat one hand stays clenched as if it stole something.
    mutating func ambush(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let steal = beat.move == .pursuit || beat.move.rawValue == "knock off"
      let scare = beat.move.rawValue == "astonish" || beat.move == .bite
      let clap = beat.move.rawValue == "fake out"
      let tick = beat.contact ?? 0
      let contact = collision(beat) + (beat.move == .pound ? 4 : beat.move == .tackle && beat.side < 0 ? 5 : 0)
      let unlock = smooth(tick, 0, max(3, contact))
      let delay = max(0, contact - 5)
      let close = smooth(tick, delay, max(3, contact))
      let ends: Float = steal ? 28 : 30
      let ret = smooth(tick, contact + 5, ends)
      let drive = close * (1 - ret)
      let spring = smooth(t, 31, 81)
      let sneak = pulse(t, 4, 29, 31, 57)
      let hold = weight * (1 - unlock)
      let coil = sneak * hold
      let skulk = spring * hold
      let boundOut = bow(spring) * hold
      let jump = bow(unlock)
      let skid = pulse(tick, contact, contact + 4, contact + 5, contact + 12)
      let rebound = bow(ret) + bow(weight) * (1 - unlock)
      let land = pulse(h, ends - 7, ends - 1, ends, 37)
      path = V((steal ? -0.43 : -0.22) * skulk, 0.19 * boundOut, 0.73 * skulk)
      path += V(0.13 * drive, 0.15 * jump + 0.26 * rebound, 1.72 * unlock * (1 - ret))
      bound(min(1, boundOut + jump))
      bound(rebound, reverse: true)
      pelvis += V(-35 * skulk + 24 * skid, -45 * coil - 34 * skulk - 25 * skid - 30 * land, -20 * coil + 22 * skid)
      plate += V(11 * coil + 17 * skulk + 20 * drive - 13 * skid, 25 * skulk - 26 * drive, 15 * skulk - 18 * skid)
      look += V(13 * coil - 6 * jump + 6 * drive, -16 * skulk - 8 * skid, -21 * skulk + 18 * skid)
      fold(-9 * coil - 21 * skulk - 15 * jump + 18 * skid, 18 * jump - 19 * drive + 14 * rebound)
      lead.to(Hand(-12, -32, -8, 26, -8, 21, 0.96), coil)
      lead.to(Hand(-40, -15, 42, -22, -5, -21, 0.41), skulk)
      far.to(Hand(16, -32, -32, 11, 14, 9, 0.8), min(1, coil + skulk))
      if scare || clap {
        lead.to(Hand(26, -10, 49, 19, 23, -19, -0.35), jump)
        far.to(Hand(18, -12, 43, 9, 17, -26, -0.3), jump)
        plate.y += 28 * drive
        plate.z += 17 * skid
        let side: Float = clap ? -39 : 21
        lead.to(Hand(61, 9, side, 17, 21, 18, -0.32), drive)
        far.to(Hand(55, -16, side, 12, 27, 13, -0.32), drive)
        look.x -= 17 * drive - 25 * skid
      } else {
        lead.to(Hand(53, 9, -4, 6, 27, 8, -0.16), drive)
        far.to(Hand(-39, -9, 48, -37, -2, -26, 0.44), drive)
        lead.aim.z -= 38 * skid
        lead.curl += V(1.12, 1, 0.88) * skid
      }
      lead.to(Hand(7, -28, -36, 27, -6, 16, 0.93), rebound)
      far.to(Hand(-23, 8, 39, 7, 12, -12, -0.36), rebound)
      look += V(12 * land, 24 * rebound, -9 * rebound)
    }

    // Hold a gem between the hands, sight along a facet and send it out
    // with a staggered finger release. A stare goes still at the lock,
    // while a self-directed move closes the claws around the chest ruby.
    mutating func cast(_ beat: BattleBeat, _ weight: Float, _ frame: Float) {
      let t = beat.age, h = beat.impact
      let stare = ["leer", "mean look", "night shade", "confuse ray"].contains(beat.move.rawValue)
      let inward = beat.targetsSelf || beat.move.rawValue == "detect"
      let prep = weight * (1 - smooth(h, 0, 9))
      let gather = pulse(t, 5, 41, 44, 67) * prep
      let emit = smooth(t, 44, 68) * prep
      let press = pulse(t, 54, 73, 84, 118) * prep
      let snap = pulse(h, 0, 5, 6, 17)
      let catchBack = pulse(h, 10, 18, 19, 33)
      let twine = sin(frame * 0.12) * emit
      let focus = min(1, emit + snap)
      path = .zero
      pelvis += V(22 * gather - 19 * emit, -30 * gather + 16 * press - 23 * catchBack, 25 * focus)
      plate += V(-9 * gather + 13 * focus - 12 * snap, 16 * gather - 12 * focus, 6 * twine)
      look += V(12 * gather - 7 * press + 4 * focus - 10 * snap, 13 * gather, 19 * gather - 9 * focus)
      fold(-12 * gather + 9 * focus - 15 * snap, -17 * press + 15 * catchBack)
      lead.to(Hand(17, -45, -28, 17, 19, 33, 0.7), gather)
      far.to(Hand(13, -51, -31, 7, 24, 34, 0.6), gather)
      if inward {
        plate.x += 8 * emit
        look += V(12, -16, 18) * emit
        lead.to(Hand(6, -42, -32, 17, 4, 9, 0.89), emit)
        far.to(Hand(27, -47, -21, 8, 7, 26, 0.81), emit)
      } else if stare {
        let lock = pulse(t, 81, 96, 145, 168) * prep
        let twitch = pulse(t, 113, 117, 117, 124) * prep
        look += V(8 * lock, 4 * twitch, -16 * lock + 9 * twitch)
        gaze += V(focus, 2 * twitch, 6 * lock)
        lead.to(Hand(18, -25, 5, 29, 22, 17, -0.36), focus)
        far.to(Hand(3, -33, 4, 29, 16, 5, -0.33), focus)
        lead.aim += SIMD4(-26, 8, 38, -44) * lock
        lead.bend.x -= 14 * lock
        lead.curl += V(0.03, 0.55, 0.84) * lock
        far.aim += SIMD4(-16, 15, 28, -9) * lock
        far.bend.y += 31 * lock
        ears.y -= 16 * twitch
      } else {
        lead.to(Hand(54, 8, -12, 16, 24, -22, -0.36), focus)
        far.to(Hand(26, -26, 14, 27, 12, 28, -0.22), focus)
        lead.bend.y += 16 * twine - 23 * snap
        far.aim.w -= 12 * twine + 24 * snap
        for i in 0..<3 {
          let pull = (1 + sin(frame * 0.23 - Float(i))) * 0.31
          lead.curl[i] += pull * emit
          far.curl[2 - i] += (0.68 - pull) * emit
        }
        if beat.move == .confusion {
          let glide = smooth(t, 42, 91) * weight * (1 - smooth(h, 12, 32))
          path.z = 0.41 * glide
          path.y = 0.17 * bow(glide)
          bound(bow(glide))
        }
      }
    }

    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      let duck = pulse(t, 20, 44, 49, 75)
      let jump = smooth(t, 46, 85)
      let set = pulse(t, 78, 87, 89, 103)
      let reset = smooth(t, 97, 136)
      let leap = bow(jump), recoil = bow(reset), wide = jump - reset
      let land = pulse(t, 130, 136, 137, 144)
      path = V(attacking ? -0.17 : 0.48, 0, attacking ? 0.96 : -0.22) * wide
      path.y += (attacking ? 0.27 : 0.19) * leap + 0.18 * recoil
      bound(leap)
      bound(recoil, reverse: true)
      pelvis.y -= 28 * duck + 39 * set + 23 * land
      plate += V(9 * duck + 15 * set, 26 * duck - 35 * wide, 23 * wide)
      look += V(12 * set, -27 * wide, 21 * wide - 14 * recoil)
      fold(-14 * leap + 15 * set - 9 * recoil, 21 * set - 18 * land)
      lead.to(Hand(-35, -8, 29, 15, 22, 7, 0.9), duck)
      lead.to(attacking ? Hand(63, -12, -29, 5, 12, -9, 0.15) : Hand(-16, -15, 28, 45, 12, -18, -0.22), wide)
      far.to(Hand(-4, 3, 49, -19, 1, -18, -0.26), wide)
      lead.curl += V(repeating: 0.74 * set)
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float, _ frame: Float) {
      let h = beat.impact
      let delay = collision(beat)
      var t = h - delay
      if beat.move == .scratch || beat.move == .cut {
        // MoveSlash pads its ground contacts for RescueRig's squash. The
        // independent soles need neither pad. Match the retimed recoil.
        let cut = beat.move == .cut
        let extra = delay - (cut ? 3 : 2)
        t += extra * smooth(h, 5 + extra, 33)
        let stop = pulse(t, 9, 15, 16, 24)
        path.y = max(0, path.y - 0.034 * stop - 0.049 * beat.landing)
      } else if beat.move == .pursuit || beat.move == .furyCutter {
        // The generic flurry pads the lift for the bank of a much wider
        // foot. Keep the sidestep and both ballistic arcs, landing flat.
        let cutter = beat.move == .furyCutter
        let toss = bow(smooth(t, 0, 12))
        let hop = bow(smooth(t, 14, 25))
        let slip = smooth(beat.age, 18, 65) * (1 - smooth(beat.age, 211, 262))
        let dodge = slip + (1 - slip) * smooth(t, -delay, 0)
        let stepOut: Float = cutter ? 0 : bow(dodge) * (1 - smooth(t, 0, 1))
        let rise = (cutter ? 0.18 : 0.28) * toss + (cutter ? 0.11 : 0.13) * hop
        path.y = 0.12 * stepOut + rise + (beat.knockout ? 0.57 * smooth(h, 33, 78) : 0)
        bound(stepOut)
      } else if beat.move == .facade || beat.move == .headbutt {
        let drop: Float = beat.move == .facade ? 11 : 14
        path.y = (beat.move == .facade ? 0.215 : 0.36) * bow(smooth(t, 0, drop))
        path.y += 0.116 * bow(smooth(t, drop + 3, 27))
        if beat.knockout { path.y += 0.57 * smooth(h, 33, 78) }
      }
      let ready = smooth(beat.performanceAge, 18, beat.ranged ? 76 : 100)
      let brace = ready * weight * (1 - smooth(t, 0, 4))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let shudder = fear * sin(frame * 0.58)
      let shock = pulse(t, 0, 3, 4, 11)
      let fling = pulse(t, 1, 6, 7, 16)
      let catchFoot = pulse(t, 7, 13, 14, 21)
      let stagger = pulse(t, 13, 19, 19, 27) * (1 - smooth(h, 27, 36))
      let settle = pulse(h, 25, 31, 31, 37)
      let foldBack = beat.knockout ? smooth(t, 9, 24) : 0
      if beat.status { path = .zero }
      pelvis += V(-17 * brace + 27 * shock, -24 * brace - 40 * catchFoot - 20 * settle, -24 * shock - 16 * fear)
      plate += V(12 * brace - 26 * shock + 19 * catchFoot - 13 * fear, 15 * brace - 24 * fling, -14 * shock)
      look += V(6 * brace - 22 * fling + 14 * catchFoot, -8 * brace + 27 * shock, 14 * brace - 23 * fling + 6 * shudder)
      gaze += V(-3 * fear, 2 * shudder, 5 * brace - 7 * shock)
      fold(-9 * brace - 13 * fear + 16 * shock - 25 * fling + 11 * catchFoot, -27 * shock + 24 * fling - 14 * settle)
      lead.to(Hand(18, -39, -22, 22, 6, 13, 0.76), brace)
      far.to(Hand(-17, -34, -3, 7, 14, -6, 0.52), brace)
      lead.to(Hand(5, -11, 3, 45, 18, 14, 0.51), fear)
      far.to(Hand(-34, 2, 28, 10, 7, -21, -0.13), fear)
      lead.aim.z += 9 * shudder
      lead.to(Hand(-27, 22, 43, 36, 27, -32, -0.38), fling)
      far.to(Hand(-44, 9, 56, -21, -4, -12, -0.29), fling)
      bound(0.92 * fling * smooth(path.y, 0, 0.06), reverse: true)
      lead.to(Hand(13, -40, 19, -6, -8, 14, 0.04), catchFoot)
      far.to(Hand(-9, -39, 16, 6, 17, 2, 0.21), catchFoot)
      step.step += V(6, 43, -42) * stagger
      look += V(7 * settle, 0, 17 * stagger)
      if beat.knockout {
        // The knees buckle before the heavy head. The near hand goes
        // slack first. Let the ear tips fall a few ticks after the chin.
        let fall = smooth(t, 14, 31)
        let droop = smooth(t, 20, 36)
        pelvis += (V(10, -74, -16) - pelvis) * foldBack
        plate += (V(24, -13, -12) - plate) * foldBack
        look += (V(41, -16, -27) - look) * fall
        step.step *= 1 - foldBack
        back.step *= 1 - foldBack
        // At this elbow angle the outer point (230,5,-67) is the third
        // support, within a quarter of a packed unit on either side.
        lead.to(Hand(-5, -11, 51, -26.04, 2, -19, 0.06), foldBack)
        far.to(Hand(-2, -26, 25, -14, 8, 4, 0.24), fall)
        fold(-21 * fall, -20 * droop)
      }
    }

    mutating func win(_ t: Float, held: Bool) {
      let gather = pulse(t, 0, 10, 11, 21)
      let spring = sin(Float.pi * smooth(t, 13, 39))
      let land = pulse(t, 35, 42, 43, 53)
      let admire = smooth(t, 39, 54) * (held ? 1 : 1 - smooth(t, 62, 80))
      let flash = pulse(t, 50, 55, 56, 62) + 0.65 * pulse(t, 60, 64, 64, 70)
      path.y = 0.28 * spring
      bound(spring)
      step.fan += 22 * spring
      back.fan += 19 * spring
      pelvis += V(-21 * gather + 23 * admire, -37 * gather - 38 * land, 0)
      belt.y += 17 * spring
      plate += V(12 * gather - 9 * spring + 15 * land, -19 * spring + 24 * admire, 9 * spring)
      look += V(11 * gather - 12 * spring + 9 * land + 8 * admire, 26 * admire, 23 * spring - 17 * admire)
      fold(-16 * gather + 13 * spring - 21 * land + 15 * flash, -20 * spring + 13 * land - 15 * flash)
      lead.to(Hand(19, -40, -34, 2, 27, 11, 0.78), gather)
      lead.to(Hand(1, 16, 68, 43, 25, -34, -0.42), spring)
      far.to(Hand(9, -5, 65, 23, 11, -21, -0.38), spring)
      lead.to(Hand(10, -25, 11, 34, 12, 31, 0.45), admire)
      far.to(Hand(-23, -37, -24, 9, 9, 8, 0.87), admire)
      for k in 0..<3 {
        lead.curl[k] -= 0.82 * pulse(t - 2 * Float(k), 52, 55, 58, 63)
      }
      lead.bend.y -= 31 * flash
    }

    // Keep the cartridge's tunnel, disappearance and breach intact. Scoop
    // twice with opposite hands, pitch the ears through the opening and
    // emerge with the talons flung up on either side of the head.
    mutating func burrow(_ b: BattleBeat) {
      let t = b.performanceAge, h = b.impact
      let ready = 1 - smooth(h, 0, 4)
      let first = pulse(t, 2, 13, 15, 22) * ready
      let second = pulse(t, 16, 24, 25, 32) * ready
      let dig = first + second
      let dive = pulse(t, 25, 41, 46, 56) * ready
      let reach = pulse(h, 4, 8, 10, 19)
      let leap = pulse(h, 6, 10, 12, 29)
      let land = pulse(h, 28, 31, 32, 37)
      let bounce = bow(smooth(h, 12, 31))
      let giveUp = pulse(t, 237, 244, 245, 252) * ready
      let launch = smooth(t, 25, 32)
      path *= 1 - ready * (1 - launch)
      path.y -= 0.046 * land + 0.04 * pulse(t, 247, 253, 254, 262) * ready
      divePitch = 97 * dive - 14 * leap - 12 * giveUp
      pelvis.y -= 41 * dig + 36 * land
      plate += V(19 * dig + 11 * dive, 21 * (second - first), 13 * leap)
      look += V(24 * dig + 16 * dive - 9 * reach + 18 * land, 8 * bounce, -14 * reach)
      fold(-16 * dig - 21 * dive + 9 * reach, -16 * leap + 18 * bounce)
      let scoop = Hand(26, -39, 8, -19, -3, -6, 0.27)
      far.to(Hand(-6, -26, 41, -13, -7, -22, 0.31), first)
      lead.to(Hand(-8, -23, 40, 5, -12, -15, 0.43), second)
      lead.to(scoop, first)
      far.to(scoop, second)
      lead.to(Hand(31, -18, -12, 8, 21, -19, -0.21), dive)
      far.to(Hand(36, -23, 2, 4, 13, -7, -0.3), dive)
      lead.to(Hand(15, -2, 45, 44, 13, 7, -0.3), reach)
      far.to(Hand(-9, -17, 37, 29, 28, -16, -0.42), reach)
      bound(dive + 0.73 * leap)
      bound(0.78 * bounce + giveUp, reverse: true)
    }
  }

  // All orientations are absolute in the battle bind. Attach each link to
  // the already posed socket, then make a rest-to-posed skinning matrix.
  private static func place(_ joint: RescueJoint, _ q: Q, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(joint.pivot), 1)
    return m
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  private static func leg(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ foot: Foot,
                          _ mirror: V, _ palette: inout [M]) {
    let hip = joints[i], knee = joints[i + 2], pad = joints[i + 4]
    let root = point(palette[0], hip.pivot)
    // Pitch against the lower hull of the actual sole, from heel to middle
    // claw. All the toes stay together when the heels leave the ground.
    let pitch = foot.point * rad
    let a = sin(pitch), b = cos(pitch)
    var support = -Float.infinity
    for p in [SIMD2<Float>(-168, 25), SIMD2(-151, 19), SIMD2(-135, 9), SIMD2(-118, 7),
              SIMD2(-102, 2), SIMD2(-84, 1), SIMD2(-59, 0), SIMD2(-18, 0), SIMD2(-13, 2),
              SIMD2(-7, 8)] {
      support = max(support, (p.x + 121) * a + (38 - p.y) * b)
    }
    var target = pad.pivot + foot.step * mirror / 768
    target.y = (support + foot.step.y) / 768
    let sole = turn(V(foot.point, s * foot.fan, 0))
    let upper = knee.pivot - hip.pivot, lower = pad.pivot - knee.pivot
    let line = target - root
    let axis = normalize(line)
    let pole = V(0.47 * s, 0, 1)
    let toward = normalize(pole - dot(axis, pole) * axis)
    let reach = min(length(line), length(upper) + length(lower) - 0.0001)
    let u = (length_squared(upper) - length_squared(lower) + reach * reach) / (2 * reach)
    let rise = sqrt(max(0, length_squared(upper) - u * u))
    let hinge = root + axis * u + toward * rise
    let thigh = Q(from: normalize(upper), to: normalize(hinge - root))
    let shin = Q(from: normalize(lower), to: normalize(target - hinge))
    palette[i] = place(hip, thigh, at: root)
    palette[i + 1] = place(knee, simd_slerp(thigh, shin, 0.5), at: hinge)
    palette[i + 2] = place(knee, shin, at: hinge)
    palette[i + 3] = place(pad, simd_slerp(shin, sole, 0.5), at: target)
    palette[i + 4] = place(pad, sole, at: target)
  }

  private static func arm(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ h: Hand,
                          _ plate: Q, _ palette: inout [M]) {
    let shoulder = joints[i + 1], elbow = joints[i + 3], wrist = joints[i + 5]
    // Let the shoulder blade glide outward and forward. This opens
    // the inside of the arm on the otherwise very tight cross-body cut.
    let glide = plate.act(V(17 * s, -5, 15)) * (smooth(h.aim.x, 7, 59) / 768)
    let socket = point(palette[2], shoulder.pivot) + glide
    let a = h.aim * rad
    let lateral = V(s * cos(a.x) * cos(a.y), sin(a.y), sin(a.x) * cos(a.y))
    let upper = plate * Q(from: normalize(elbow.pivot - shoulder.pivot), to: lateral)
    let hinge = socket + upper.act(elbow.pivot - shoulder.pivot)
    // Measure the diagonal of the forearm. Preserve this plane when
    // raising the hand, then pronate around the new direction of reach.
    let lower = normalize(wrist.pivot - elbow.pivot)
    let bind = Q(angle: atan2(lower.x, lower.z), axis: y) * Q(angle: -asin(lower.y), axis: x)
    let aim = Q(angle: s * a.z, axis: y) * Q(angle: -a.w, axis: x)
    let roll = h.bend.y * s * rad
    let fore = aim * Q(angle: 0.35 * roll, axis: z) * bind.inverse
    let palm = aim * Q(angle: roll, axis: z) * turn(V(-h.bend.x, s * h.bend.z, 0)) * bind.inverse
    let end = hinge + fore.act(wrist.pivot - elbow.pivot)
    palette[i] = place(shoulder, simd_slerp(plate, upper, 0.5), at: socket - 0.55 * glide)
    palette[i + 1] = place(shoulder, upper, at: socket)
    palette[i + 2] = place(elbow, simd_slerp(upper, fore, 0.5), at: hinge)
    palette[i + 3] = place(elbow, fore, at: hinge)
    palette[i + 4] = place(wrist, simd_slerp(fore, palm, 0.5), at: end)
    palette[i + 5] = place(wrist, palm, at: end)
    let across = normalize(V(0.61, 0, -s * 0.79))
    for k in 0..<3 {
      let index = i + 6 + k * 2
      let base = joints[index], tip = joints[index + 1]
      let curl = min(1, max(-0.44, h.curl[k]))
      let fan = (Float(k) - 1) * (0.08 - 0.17 * curl)
      let digit = palm * Q(angle: fan, axis: normalize(V(-0.79, 0, -s * 0.61)))
      let hook = digit * Q(angle: 0.76 * curl, axis: across)
      let claw = hook * Q(angle: 0.88 * curl, axis: across)
      let knuckle = end + palm.act(base.pivot - wrist.pivot)
      palette[index] = place(base, hook, at: knuckle)
      palette[index + 1] = place(tip, claw, at: knuckle + hook.act(tip.pivot - base.pivot))
    }
  }

  private static func pose(_ joints: [RescueJoint], _ m: Motion, _ near: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let mirror = V(near, 1, 1), angles = V(1, near, near)
    let hips = turn(m.belt * angles), chest = turn(m.plate * angles), head = turn(m.look * angles)
    palette[0] = place(joints[0], hips, at: joints[0].pivot + m.pelvis * mirror / 768)
    func attach(_ i: Int, _ q: Q, lift: Float = 0) {
      let j = joints[i]
      let socket = point(palette[j.parent], j.pivot) + y * (lift / 768)
      palette[i] = place(j, q, at: socket)
    }
    attach(1, simd_slerp(hips, chest, 0.5))
    attach(2, chest)
    // The chin sits below the top of the shoulder at bind. Extend the
    // short neck as it cocks so the low cheek slides past the collar.
    let clearance = 6 + 0.67 * abs(m.look.z - m.plate.z) + 0.54 * abs(m.look.x - m.plate.x)
    attach(3, simd_slerp(chest, head, 0.5), lift: clearance * 0.55)
    attach(4, head, lift: clearance * 0.45)
    for i in [5, 26] {
      let s: Float = i == 5 ? 1 : -1
      let front = s == near
      let k = front ? 0 : 1
      // The diamonds stay rigid, including their bevels. Cant the sockets
      // inward to concentrate. The two ear forks flick at different rates.
      attach(i, head * turn(V(m.gaze.x, near * m.gaze.y, s * m.gaze.z)))
      let bend = m.ears[k], lag = m.tips[k]
      let ear = head * turn(V(0.84 * bend, -s * bend * 0.32, s * bend))
      attach(i + 1, ear)
      attach(i + 2, ear * turn(V(lag, 0, 0.6 * s * lag)))
      attach(i + 3, ear * turn(V(-0.42 * lag, s * 0.37 * lag, -s * 0.26 * bend)))
      arm(joints, i + 4, s, front ? m.lead : m.far, chest, &palette)
      leg(joints, i + 16, s, front ? m.step : m.back, mirror, &palette)
    }
    // Z was centered on the face and ear tips. Put the center of the
    // support polygon under the battle mark instead.
    let pitch = Q(angle: m.divePitch * rad, axis: x)
    let pivot = V(0, 0.28, 0)
    var stage = M(undo * pitch)
    let shift = pitch.act(V(0, 0, 93.0 / 768) - pivot) + pivot
    stage.columns.3 = SIMD4(undo.act(offset + shift), 1)
    return palette.map { stage * $0 }
  }

  // Align the claw, flash and receiving flinch with MoveSlash / MoveFlurry.
  // An early HP write can leave up to ten frames of approach to finish.
  private static func collision(_ beat: BattleBeat) -> Float {
    switch beat.move {
    case .scratch, .cut:
      let cut = beat.move == .cut
      let loaded = smooth(beat.performanceAge, cut ? 70 : 94, cut ? 146 : 171)
      let ready = loaded * (1 - smooth(beat.age, 217, 262))
      return (cut ? 3 : 2) + (cut ? 6 : 10) * (1 - ready)
    case .pursuit, .furyCutter:
      let cut = beat.move == .furyCutter
      let ready = smooth(beat.performanceAge, 32, cut ? 69 : 81) * (1 - smooth(beat.age, 211, 262))
      return (cut ? 6 : 7) + 3 * (1 - ready)
    case .rockSmash: return 8
    case .headbutt, .spark, .armThrust, .rockSlide: return 6
    case .facade, .poisonSting, .rollout, .lowKick, .dig: return 7
    case .bite, .thunderShock: return 4
    default: return 0
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 47, joints[2].name == "GemPlate", joints[14].name == "LPalm",
      joints[26].name == "RDiamond", joints[46].name == "RSole"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    let frame = event.tick + (hero ? 0 : 143)
    let entry = hero ? event.throwTime - 52 : Float(event.foeThrow ?? 100) - 32
    let held = event.inBattle && !hero && event.finish?.won == false
    let cheer = event.inBattle && hero ? event.finish?.cheer ?? 0 : 0
    var busy: Float = held ? 1 : pulse(cheer, 0, 10, 59, 80)
    var beat = event.inBattle ? event.shot : nil
    if let b = beat, b.side == near && b.targetsSelf && !b.missed { beat = nil }
    var weight: Float = 0
    if let b = beat {
      let duration: Float = b.status ? b.statusDuration : b.move == .absorb ? 426
        : b.move == .rockThrow || b.move == .rockTomb ? 382 : 264
      weight = 1 - smooth(b.age, duration - 48, duration - 1)
      let active = max(smooth(b.age, 0, 23) * weight, smooth(b.impact, 0, 5))
      let end: Float = b.knockout ? (b.move == .absorb ? 134 : 89) : 37
      let rest = b.missed ? b.resolve : smooth(b.impact, end - 14, end)
      busy = max(busy, active * (1 - rest))
    } else if event.inBattle && entry >= 0 {
      busy = max(busy, 1 - smooth(entry, 31, 56))
    }
    var m = Motion(frame, 1 - busy)
    var stage = Pose(position: .zero, yaw: 0)
    if let b = beat {
      let attacking = b.side == -near
      b.apply(&stage, actor: -near)
      // Recover the stock path in local battle axes. Keep real knockback
      // and scale/fade. Cancel generic banks about the floor under the feet.
      m.path = V(dot(stage.position, SIMD2(0.6, 0.8)), stage.lift,
                 dot(stage.position, SIMD2(0.8, -0.6)) * -near)
      if b.missed {
        m.miss(b, attacking)
      } else if !attacking {
        m.react(b, weight, Float(frame))
      } else {
        switch b.move.rawValue {
        case "dig", "faint attack":
          m.burrow(b)
        case "scratch", "cut", "fury cutter", "rock smash", "fury swipes":
          m.rake(b, weight)
        case "mean look", "confuse ray", "night shade", "shadow ball", "detect":
          m.cast(b, weight, Float(frame))
        case "pursuit", "astonish", "fake out", "knock off", "shadow punch":
          m.ambush(b, weight)
        default:
          if b.ranged { m.cast(b, weight, Float(frame)) }
          else { m.ambush(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 34 {
          m.win((b.impact - 34) * 1.48, held: held)
        }
      }
    } else if event.inBattle {
      if entry >= 0 { m.enter(entry) }
      if held { m.win(81, held: true) }
    }
    if cheer > 0 {
      let jump = sin(Float.pi * smooth(cheer, 13, 39))
      let dip = sin(Float.pi * smooth(cheer, 0, 15)) + 0.7 * sin(Float.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
      m.win(cheer, held: false)
    }
    let undo = Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let actual = V(dot(stage.position, SIMD2(0.6, 0.8)) * near, stage.lift,
                   dot(stage.position, SIMD2(0.8, -0.6)) * -near)
    // Field scales the local matrices before adding the lane and lift.
    // Dig can reach zero scale while its root travels underground.
    let delta = (m.path * V(near, 1, 1) - actual) / max(0.001, stage.scale)
    return pose(joints, m, near, undo, delta)
  }
}
