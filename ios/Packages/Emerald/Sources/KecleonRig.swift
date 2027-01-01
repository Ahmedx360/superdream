import simd

// A chameleon does nothing slowly and then everything at once. The arms are
// straight out and the tongue is fully extended in the bind, so both are
// authored from scratch. Packed units and degrees. Positive X in a
// performance is always the nearer side of the battle camera.
enum KecleonRig {
  private typealias V = SIMD3<Float>
  private typealias W = SIMD2<Float>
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

  // A struck spring: one overshoot, a smaller answer, then still.
  private static func ring(_ t: Float, _ period: Float) -> Float {
    guard t > 0, t < period * 2.5 else { return 0 }
    let fade = 1 - t / (period * 2.5)
    return sin(2 * .pi * t / period) * fade * fade
  }

  private struct Arm {
    // Upper azimuth from lateral and its elevation, then forearm azimuth
    // from forward (positive is outward) and its elevation.
    var aim: SIMD4<Float>
    var roll: Float  // zero faces the palm to the belly, 90 to the ground
    var droop: Float
    var curl: V

    init(_ sweep: Float, _ rise: Float, _ out: Float, _ reach: Float,
         roll: Float = 58, droop: Float = 14, curl: Float = 18) {
      aim = SIMD4(sweep, rise, out, reach)
      self.roll = roll
      self.droop = droop
      self.curl = V(repeating: curl)
    }

    mutating func to(_ other: Arm, _ t: Float) {
      aim += (other.aim - aim) * t
      roll += (other.roll - roll) * t
      droop += (other.droop - droop) * t
      curl += (other.curl - curl) * t
    }
  }

  private struct Foot {
    var step = V.zero
    var point: Float = 0
    var fan: Float = 9
    var toes: Float = 0
  }

  // Reach is a multiple of the modelled length. Under about 0.1 the whole
  // muscle is folded behind the lips.
  private struct Tongue {
    var reach: Float = 0
    var lift: Float = 0
    var curl: Float = 0
    var sway: Float = 0
    var aside: Float = 0
    var hook: Float = 0
  }

  private struct Motion {
    var pelvis = V(0, -13, 0)
    var hips = V.zero
    var chest = V(5, 0, 0)
    var look = V(-1, 0, 0)
    var gape: Float = 0
    var tongue = Tongue()
    // Forward and up on the surface of each turret, near eye first.
    var eyes = [W.zero, W.zero]
    var lids = W(1, 1)
    var crest = W.zero
    var spurs: Float = 0
    var tail = V.zero
    var coil: Float = 0  // positive winds tighter
    var near = Arm(8, -55, -4, 9)
    var far = Arm(2, -60, 4, -7)
    var step = Foot(), back = Foot()
    var path = V.zero
    var spin: Float = 0
    var dive: Float = 0

    mutating func gaze(_ a: W, _ t: Float) {
      for i in 0..<2 { eyes[i] += (a - eyes[i]) * t }
    }

    mutating func shut(_ t: Float) { lids *= 1 - t }

    mutating func arms(_ a: Arm, _ b: Arm, _ t: Float) {
      near.to(a, t)
      far.to(b, t)
    }

    mutating func tuck(_ t: Float) {
      step.step += V(4, 46, 34) * t
      back.step += V(0, 27, -46) * t
      step.point -= 13 * t
      back.point += 31 * t
      step.toes -= 16 * t
      back.toes += 22 * t
    }

    // Move the body along the lane while each sole holds its own mark.
    // Marks are absolute, in field units along the path.
    mutating func walk(_ body: Float, _ a: Float, _ b: Float, liftA: Float, liftB: Float) {
      path.z = body
      step.step.z += (a - body) * 768
      back.step.z += (b - body) * 768
      step.step.y += 35 * liftA
      back.step.y += 35 * liftB
      step.point += 15 * liftA
      back.point += 15 * liftB
    }

    // Stand like a leaf: rock out in halting steps, freeze, and let the two
    // eyes patrol separately. Track a fly, take it, chew, look innocent.
    init(_ frame: Int, _ free: Float) {
      let t = Float(frame % 540)
      let breath = sin(Float(frame) * 0.047)
      func look(_ keys: [(Float, W)]) -> W {
        var g = keys[keys.count - 1].1
        for (start, mark) in keys { g += (mark - g) * smooth(t, start, start + 5) }
        return g
      }
      let hunt = pulse(t, 262, 276, 338, 352) * free
      eyes[0] = look([(26, W(0.8, 0.3)), (81, W(-0.7, -0.4)), (139, W(-0.2, 0.9)),
                      (203, W(1, 0.1)), (386, W(-0.9, 0.3)), (431, W(0.5, -0.7)), (505, W(0.1, 0.1))]) * free
      eyes[1] = look([(49, W(-0.8, 0.5)), (112, W(0.9, 0)), (171, W(0.1, -0.8)),
                      (228, W(0.7, 0.8)), (374, W(0.4, 0.6)), (462, W(-1, 0)), (516, W(0, 0.1))]) * free
      let fly = W(0.95, 0.75 - 0.5 * smooth(t, 276, 299))
      gaze(fly, hunt)
      let wink = pulse(t, 66, 69, 71, 76) + pulse(t, 420, 423, 425, 431)
      let other = pulse(t, 190, 193, 195, 201) + pulse(t, 422, 425, 427, 434)
      let gulp = pulse(t, 318, 324, 327, 338) * free
      lids = W(1 - wink * free, 1 - other * free)
      shut(0.85 * gulp)

      // Three rocks, each checked before it arrives.
      let rock = 0.55 * smooth(t, 30, 44) + 0.45 * smooth(t, 50, 60) - 1.35 * smooth(t, 88, 104)
        - 0.4 * smooth(t, 110, 119) + 1.25 * smooth(t, 149, 166) - 0.5 * smooth(t, 172, 184)
      let sway = rock * free
      pelvis += V(-13 * sway, 2.5 * breath - 9 * hunt, 7 * sway + 10 * hunt)
      hips = V(2 * sway, 5 * sway, 3 * sway)
      chest += V(1.6 * breath + 7 * hunt, -7 * sway, 4 * sway)
      self.look += V(-1.4 * breath, 9 * sway, -5 * sway)
      near.aim += SIMD4(0, 1.5, 0, 3) * breath
      far.aim += SIMD4(0, 1, 0, 3) * sin(Float(frame) * 0.047 - 0.9)
      near.aim.w += 13 * sway
      far.aim.w -= 11 * sway
      near.droop -= 9 * sway

      let snap = pulse(t, 300, 304, 307, 314) * free
      let cock = pulse(t, 276, 294, 299, 302) * free
      self.look += V(-15 * hunt + 9 * snap + 16 * gulp, 13 * hunt, -7 * hunt)
      self.look.x -= 7 * cock
      pelvis.z += 13 * snap - 11 * cock
      gape = 0.24 * cock + 0.92 * snap
      tongue.reach = 1.75 * snap
      tongue.lift = 21
      tongue.curl = 27 * (1 - smooth(t, 303, 307))
      let chew = pulse(t, 326, 329, 330, 334) + pulse(t, 336, 339, 340, 345)
      gape += 0.2 * chew * free
      crest = W(3 * sway, -3 * sway) + W(repeating: -9 * cock + 15 * snap + 9 * gulp)
      spurs = 9 * cock - 5 * snap

      // The scroll relaxes a notch at a time and is wound straight back up.
      let slack = 0.5 * smooth(t, 366, 378) + 0.5 * smooth(t, 392, 403) - smooth(t, 446, 455)
      let flick = ring(t - 452, 21)
      tail = V(3 * breath + 5 * sway - 8 * slack * free, -10 * sway + 13 * slack * free, 0)
      tail.x += 9 * flick * free + 6 * snap
      coil = 0.12 * breath - 0.85 * slack * free + 0.55 * flick * free - 0.3 * hunt

      // Pick at the grass with one foot and wiggle the near claws.
      let lift = pulse(t, 472, 483, 487, 498) * free
      back.step += V(0, 24, 9) * lift
      back.point = 17 * lift
      back.toes = 21 * lift
      pelvis.x += 17 * lift
      hips.z -= 4 * lift
      for i in 0..<3 {
        let u = t - 5 * Float(i)
        near.curl[i] += 40 * (pulse(u, 210, 215, 217, 225) + pulse(u, 398, 403, 405, 413)) * free
      }
    }

    // Spill out as a ball, land wide, throw the arms and tail open.
    mutating func enter(_ t: Float) {
      let ball = 1 - smooth(t, 6, 23)
      let land = pulse(t, 19, 26, 28, 41)
      let bloom = pulse(t, 27, 37, 41, 58)
      tuck(0.7 * ball)
      pelvis.y -= 26 * ball + 49 * land
      chest.x += 23 * ball + 15 * land - 13 * bloom
      look += V(24 * ball + 9 * land - 12 * bloom, 0, -11 * bloom)
      arms(Arm(48, -45, -34, 34, curl: 52), Arm(44, -49, -31, 27, curl: 52), ball)
      arms(Arm(-14, 13, 38, 42, roll: 10, droop: -14, curl: -12),
           Arm(-20, 4, 47, 35, roll: 6, droop: -10, curl: -12), bloom)
      shut(ball)
      gaze(W(0.8, 0.2), land)
      tail += V(24 * ball + 21 * bloom, 0, 0)
      coil += 0.9 * ball - 0.7 * bloom + 0.6 * ring(t - 38, 13)
      crest += W(repeating: 27 * ball - 16 * bloom)
      let blep = pulse(t, 31, 37, 40, 47)
      gape = max(gape, 0.65 * bloom)
      tongue.reach = max(tongue.reach, 0.85 * blep)
      tongue.curl -= 24 * blep
    }

    // Three short halting steps, near foot, far foot, near foot. The
    // chameleon rocks back before it trusts each one.
    private mutating func stalk(_ k: Float, _ distance: Float, _ w: Float) {
      let one = smooth(k, 5, 19), b = smooth(k, 25, 42), three = smooth(k, 48, 62)
      let a = 0.5 * (one + three)
      let go = 0.25 * smooth(k, 9, 22) + 0.5 * smooth(k, 28, 45) + 0.25 * smooth(k, 51, 65)
      let near = bow(one) + bow(three)
      let sink = smooth(k, 2, 20) * w
      let check = (pulse(k, 17, 22, 23, 28) + pulse(k, 41, 46, 47, 52) + pulse(k, 61, 67, 68, 75)) * w
      walk(distance * go * w - 0.03 * check, distance * a * w, distance * b * w,
           liftA: near * w, liftB: bow(b) * w)
      pelvis += V(18 * (bow(b) - near) * w, -24 * sink, 0)
      hips += V(0, 9 * 2 * (a - b) * w, 0)
      chest += V(12 * sink, -11 * 2 * (a - b) * w, 0)
      look += V(-10 * sink + 5 * check, 0, 6 * 2 * (a - b) * w)
      self.near.aim.w += 26 * check
      far.aim.w += 19 * 2 * (a - b) * w
      tail += V(8 * sink, 12 * 2 * (b - a) * w, 0)
      coil += 0.35 * sink
      crest += W(repeating: 11 * sink)
      // Until the leap, one eye still watches the audience.
      gaze(W(0.95, 0.1), smooth(k, 60, 70) * w)
    }

    // Leave from both feet, hang in front of the target with the claws
    // cocked, and rake on the HP edge.
    mutating func claw(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let chop = beat.move == .cut
      let both = beat.move == .rockSmash || beat.move.rawValue == "fury swipes"
      let quick = beat.move == .furyCutter || both
      let takeoff: Float = quick ? 24 : chop ? 78 : 101
      let arrival: Float = quick ? 63 : chop ? 146 : 171
      let hit = max(2, collision(beat))
      let time = h - hit
      let drive = smooth(h, 0, hit)
      let w = weight * (1 - drive)
      let first: Float = quick ? 0 : 0.34
      if !quick { stalk(t * 101 / takeoff, first, w) }
      let u = min(1, max(0, (t - takeoff) / (arrival - takeoff)))
      let load = pulse(t, takeoff - (quick ? 20 : 25), takeoff - 6, takeoff - 1, takeoff + 7) * w
      let fly = bow(u) * w
      let set = pulse(t, arrival - 5, arrival + 3, arrival + 5, arrival + 21) * w
      let ready = smooth(u, 0.05, 0.75) * w
      let ends: Float = 30
      let back = smooth(h, hit + 6, ends)
      let stroke = drive * (1 - back)
      let sweep = smooth(time, -1, 4) * stroke
      let home = bow(back) + bow(weight) * (1 - drive)
      let land = pulse(h, ends - 3, ends + 1, ends + 2, 38)
      let dip = bow(drive)
      // walk() has already set the lane for the stalk.
      let mark = path.z
      path = V(-0.1 * ready * (1 - drive) + 0.06 * stroke, 0.46 * fly + 0.17 * dip + 0.31 * home,
               mark + (1.13 - first) * u * w + 1.57 * stroke)
      step.step.z *= 1 - u
      self.back.step.z *= 1 - u
      tuck(min(1, fly + 0.55 * dip))
      self.back.step.y += 12 * home
      step.step += V(0, 38, -30) * home
      self.back.step += V(0, 30, 28) * home
      // Lunge onto the near sole. The far heel peels off behind it.
      step.step.z += 53 * stroke * (1 - dip)
      self.back.step.z -= 63 * stroke * (1 - dip)
      self.back.point += 26 * stroke * (1 - dip)
      self.back.toes -= 24 * stroke * (1 - dip)

      pelvis += V(0, -53 * load - 38 * set - 25 * stroke - 14 * ready - 45 * land, -13 * load + 15 * stroke)
      hips += V(6 * load, -13 * ready + 18 * sweep, 0)
      chest += V(17 * load - 9 * fly + 13 * stroke + 10 * sweep, 25 * ready - 33 * sweep, -8 * ready + 11 * sweep)
      look += V(-9 * load - 6 * ready - 8 * stroke, -14 * ready + 15 * sweep, 9 * ready - 12 * sweep)
      gaze(W(1, -0.1), min(1, ready + stroke))
      let cocked = Arm(-34, chop ? 41 : 22, 46, chop ? 88 : 66, roll: 62, droop: -30, curl: -10)
      near.to(Arm(-42, -48, 25, -20, curl: 35), load)
      far.to(Arm(-38, -50, 20, -12, curl: 35), load)
      near.to(cocked, ready)
      far.to(both ? cocked : Arm(31, -26, 16, 21, roll: 40, droop: -8, curl: 8), ready)
      let rake = Arm(chop ? 72 : 61, chop ? 11 : 4, 12, 11, roll: 82, droop: -14, curl: 4)
      let after = Arm(chop ? 76 : 71, -32, -52, -37, roll: 96, droop: 26, curl: 45)
      near.to(rake, stroke)
      near.to(after, sweep)
      if both {
        let late = smooth(time, 2, 7) * stroke
        far.to(rake, stroke)
        far.to(after, late)
      } else {
        far.to(Arm(-44, -20, 39, 12, roll: 20, droop: -8, curl: 6), stroke)
      }
      gape = 0.32 * ready + 0.8 * pulse(h, 0, hit, hit + 4, hit + 11)
      crest += W(repeating: 16 * load - 8 * fly - 19 * dip + 12 * sweep)
      spurs += 13 * ready - 9 * sweep
      tail += V(-6 * load + 19 * fly + 26 * dip - 5 * sweep, -14 * ready + 27 * sweep, 0)
      coil += 0.6 * load - 0.7 * fly - 0.5 * dip + 0.8 * ring(time - 1, 13) * (1 - back)
      arms(Arm(12, -28, 34, 26, curl: 6), Arm(7, -33, 38, 18, curl: 6), home * 0.8)
      chest.x -= 8 * home
    }

    // Kecleon's own weapon. Creep close, lock both turrets on one spot and
    // fire the tongue. It sticks for a beat, then drags the head after it.
    mutating func lash(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let rushed = beat.move == .pursuit || beat.move.rawValue == "fake out"
      let k = t * (rushed ? 1.7 : 1)
      let hit = max(3, collision(beat))
      let fire = smooth(h, 0, hit)
      let w = weight * (1 - fire)
      stalk(k, 0.3, w)
      let u = min(1, max(0, (k - 79) / 26))
      let load = pulse(k, 66, 77, 79, 84) * w
      let land = pulse(k, 101, 108, 110, 124) * w
      let ready = smooth(k, 100, 126) * w
      let ends: Float = 33
      let back = smooth(h, hit + 13, ends)
      let out = fire * (1 - back)
      let stick = fire * (1 - smooth(h, hit + 4, hit + 10))
      let yank = pulse(h, hit + 3, hit + 6, hit + 7, hit + 13)
      let gulp = pulse(h, hit + 9, hit + 13, hit + 14, hit + 20)
      let home = bow(back) + bow(weight) * (1 - fire)
      let touch = pulse(h, ends - 3, ends, ends + 1, 38)
      let mark = path.z
      path = V(0, 0.29 * bow(u) * w + 0.26 * home, mark + 0.5 * u * w + 0.8 * out)
      step.step.z *= 1 - u
      self.back.step.z *= 1 - u
      tuck(bow(u) * w)
      step.step += V(0, 33, -28) * home
      self.back.step += V(0, 26, 26) * home
      // Brace a long, low base before the shot.
      let base = min(1, ready + out)
      step.step.z += 43 * base
      self.back.step.z -= 47 * base
      self.back.point += 15 * base
      self.back.toes -= 14 * base
      pelvis += V(0, -47 * load - 41 * land - 27 * base - 40 * touch - 8 * gulp,
                  -25 * ready + 36 * stick - 20 * yank)
      hips.x += 5 * base
      chest += V(12 * load - 7 * ready + 23 * stick - 11 * yank + 9 * gulp, 9 * ready - 8 * stick, 0)
      look += V(3 * ready - 9 * stick + 10 * yank + 19 * gulp, 0, -8 * ready + 5 * stick - 11 * yank)
      gaze(W(1, -0.35), min(1, ready + fire * (1 - gulp)))
      shut(gulp)
      gape = 0.2 * ready + stick + 0.72 * yank + 0.22 * gulp
      gape = min(1.05, max(gape, 0.95 * pulse(h, 0, hit * 0.5, hit + 7, hit + 11)))
      let reel = smooth(h, hit + 4, hit + 10)
      tongue.reach = 3.05 * smooth(h, 0.3, hit) * (1 - reel)
      tongue.lift = -7 + 11 * yank
      tongue.curl = 14 * bow(fire) - 36 * yank
      tongue.sway = 10 * yank
      tongue.hook = 22 * stick * smooth(h, hit - 1, hit + 1)
      arms(Arm(-31, -43, 24, 12, roll: 74, droop: -9, curl: 0),
           Arm(-36, -39, 31, 3, roll: 74, droop: -9, curl: 0), base)
      arms(Arm(-52, -18, 43, 24, roll: 60, droop: -24, curl: -10),
           Arm(-55, -13, 47, 15, roll: 60, droop: -24, curl: -10), stick)
      arms(Arm(28, -39, -19, 38, curl: 40), Arm(24, -44, -14, 31, curl: 40), gulp)
      crest += W(repeating: 13 * load + 17 * ready - 27 * stick + 21 * yank)
      spurs += 12 * ready - 14 * stick
      tail += V(-5 * ready + 20 * stick - 9 * yank + 13 * home, 9 * ready - 14 * yank, 0)
      coil += 0.75 * ready - 1.15 * stick + 0.7 * ring(h - hit - 6, 12)
    }

    // Hide in plain sight, then be far too close, all at once.
    mutating func startle(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age, h = beat.impact
      let hit = max(2, collision(beat))
      let boo = smooth(h, 0, hit)
      let w = weight * (1 - boo)
      stalk(t * 0.9, 0.36, w)
      let hide = smooth(t, 74, 104) * w
      let back = smooth(h, hit + 13, 34)
      let show = boo * (1 - back)
      let peak = pulse(h, 0, hit, hit + 9, hit + 16)
      let jump = bow(min(1, max(0, h / (hit + 6))))
      let home = bow(back) + bow(weight) * (1 - boo)
      let land = pulse(h, 30, 34, 34, 38)
      path = V(0, 0.27 * jump + 0.24 * home, path.z + 1.18 * show)
      tuck(0.65 * jump)
      step.step += V(0, 33, -28) * home
      self.back.step += V(0, 26, 26) * home
      // Pressed flat and motionless, arms folded over the zigzag.
      pelvis += V(0, -62 * hide - 34 * land - 19 * show * (1 - jump), -9 * hide)
      chest += V(22 * hide - 15 * peak, 0, 0)
      look += V(-6 * hide - 7 * peak, -9 * hide, 13 * peak)
      arms(Arm(53, -53, -44, 14, curl: 50), Arm(49, -57, -40, 7, curl: 50), hide)
      arms(Arm(24, 21, 20, 58, roll: 88, droop: -38, curl: -16),
           Arm(17, 14, 27, 51, roll: 88, droop: -38, curl: -16), show)
      lids *= 1 - 0.62 * hide
      gaze(W(0.9, 0.1), min(1, hide + show))
      let blab = ring(h - hit, 7.5) * peak
      gape = 1.1 * peak + 0.2 * show
      tongue.reach = 1.35 * peak
      tongue.curl = -33 * peak + 26 * blab
      tongue.sway = 38 * blab
      crest += W(repeating: 24 * hide - 31 * peak) + W(9, -9) * blab
      spurs += 18 * hide - 24 * peak
      tail += V(-7 * hide + 31 * show, 0, 0)
      coil += hide - 1.2 * peak + 0.5 * blab
    }

    // Turn the back mid-leap and bring the whole scroll round as a club.
    // The far side of the same turn carries it home again.
    mutating func swipe(_ beat: BattleBeat, _ weight: Float) {
      // Pound spends its first four confirmed ticks travelling. Spin on
      // the raw contact so the scroll arrives with the shared flash.
      let t = beat.performanceAge, h = beat.contact ?? -1
      let hit = max(4, collision(beat))
      let whirl = smooth(h, 0, hit)
      let w = weight * (1 - whirl)
      stalk(t, 0.32, w)
      let u = min(1, max(0, (t - 101) / 61))
      let load = pulse(t, 76, 95, 101, 109) * w
      let set = pulse(t, 157, 166, 168, 186) * w
      let ready = smooth(t, 120, 165) * w
      let ends: Float = 32
      let back = smooth(h, hit + 5, ends)
      let out = whirl * (1 - back)
      let hop = bow(whirl), home = bow(back)
      let quit = bow(weight) * (1 - whirl)
      let jar = pulse(h, hit - 1, hit + 1, hit + 2, hit + 8)
      let land = pulse(h, ends - 3, ends, ends + 1, 38)
      path = V(0, 0.38 * bow(u) * w + 0.2 * hop + 0.33 * home + 0.24 * quit,
               path.z + 0.8 * u * w + 1.74 * out)
      step.step.z *= 1 - u
      self.back.step.z *= 1 - u
      tuck(min(1, bow(u) * w + hop + home + quit))
      spin = -38 * ready + 180 * whirl + 180 * back
      pelvis += V(0, -52 * load - 36 * set - 18 * ready - 22 * jar - 46 * land, 20 * jar)
      hips += V(4 * load, -7 * ready - 14 * hop, 0)
      chest += V(15 * load + 7 * ready + 21 * out, -21 * ready + 17 * hop, 0)
      // Lead with the eyes. The head comes round before the hips do.
      hips.x += 13 * out
      look += V(-8 * load + 6 * ready + 9 * out, 26 * ready + 34 * hop + 27 * out * (1 - home) + 25 * home, 6 * hop)
      gaze(W(0.9, 0), ready)
      gaze(W(-1, 0), out)
      arms(Arm(-26, -36, 39, 13, curl: 14), Arm(41, -31, -24, 25, curl: 14), ready)
      arms(Arm(14, -9, 34, 9, roll: 76, droop: -7, curl: -4),
           Arm(9, -5, 39, 14, roll: 76, droop: -7, curl: -4), min(1, hop + home))
      arms(Arm(44, -28, 5, 14, curl: 5), Arm(35, -31, 11, 9, curl: 5), jar)
      tail += V(-4 * ready + 25 * hop + 27 * out - 21 * jar, 25 * ready - 32 * hop - 21 * home, 0)
      coil += 0.6 * ready + 0.9 * whirl * (1 - back) - 0.5 * home + 0.7 * ring(h - hit, 11)
      crest += W(repeating: 12 * load + 17 * hop - 12 * jar + 10 * home)
      gape = 0.45 * pulse(h, 0, hit, hit + 3, hit + 12)
    }

    // A thin body has to become a horn. Fill it, plant the tail, and let
    // two blasts travel from the scroll out through the frill.
    mutating func cry(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      // Screech pushes its second ring out thirteen ticks behind the first.
      let shrill = beat.move == .screech
      let first = shrill ? 76 * beat.statusDuration / 215 : 69
      let gap: Float = shrill ? 13 : 37
      let fill = pulse(t, 24, 54, first - 11, first - 1) * weight
      let one = pulse(t, first - 7, first, first + gap * 0.5, first + gap * 0.85) * weight
      let two = pulse(t, first + gap * 0.8, first + gap + 1, first + 43, first + 80) * weight
      let sip = pulse(t, first + gap * 0.5, first + gap * 0.8, first + gap * 0.84, first + gap) * weight
      let voice = one + two
      let rasp = sin(t * 1.27) * voice
      path = .zero
      step.step.z += 29 * smooth(t, 14, 30) * weight
      step.step.y += 19 * bow(smooth(t, 14, 30)) * weight + 19 * bow(weight)
      pelvis += V(0, -10 * fill - 26 * voice - 6 * sip, -20 * fill + 24 * voice - 9 * sip)
      chest += V(-15 * fill + 15 * voice - 8 * sip, 0, 0)
      look += V(-11 * fill - 11 * voice - 7 * sip, 0, 5 * one - 7 * two + 1.3 * rasp)
      gape = 0.25 * fill + 1.1 * voice + 0.4 * sip + 0.06 * rasp
      tongue.reach = 0.62 * voice
      tongue.curl = 21 * voice + 7 * rasp
      arms(Arm(-24, -39, 30, 47, curl: 45), Arm(-28, -42, 33, 40, curl: 45), fill)
      arms(Arm(-39, -24, 47, -17, roll: 70, droop: -15, curl: -12),
           Arm(-44, -21, 51, -24, roll: 70, droop: -15, curl: -12), min(1, voice))
      crest += W(repeating: 21 * fill - 25 * voice) + W(4, -4) * rasp
      spurs += 11 * fill - 19 * voice + 3 * rasp
      tail += V(-6 * fill + 17 * voice, 0, 0)
      coil += 0.9 * fill - 0.8 * one - 1 * two + 0.07 * rasp
      gaze(W(0.7, 0.3), fill)
      lids *= 1 - 0.55 * min(1, voice)
    }

    // The eyes do the aiming. They wander off in opposite directions, then
    // snap together on the target and the shot follows that line.
    mutating func cast(_ beat: BattleBeat, _ weight: Float, _ frame: Float) {
      let t = beat.age, h = beat.impact
      let name = beat.move.rawValue
      let mesmer = ["leer", "confuse ray", "hypnosis", "psychic", "confusion", "future sight",
                    "night shade", "swagger", "flash", "attract", "tail whip"].contains(name)
      let hands = ["shadow ball", "weather ball", "water pulse", "thunderbolt", "shock wave",
                   "thunder wave", "thunder", "rock tomb", "rock throw", "rock slide", "swift",
                   "ancient power", "sand-attack", "mud-slap", "earthquake", "magnitude"].contains(name)
      let hold = weight * (1 - smooth(h, 5, 17))
      let gather = pulse(t, 6, 38, 45, 64) * hold
      let emit = smooth(t, 47, 63) * hold
      let kick = pulse(h, 0, 3, 5, 15) + (h < 0 ? pulse(t, 58, 63, 65, 80) * hold : 0)
      let calm = pulse(h, 13, 20, 21, 34)
      path = .zero
      // One deliberate step into the lane, taken back at the end.
      let stride = smooth(t, 14, 31) * weight
      step.step += V(3, 0, 47) * stride
      step.step.y += 27 * bow(smooth(t, 14, 31)) + 27 * bow(weight)
      step.point += 13 * bow(smooth(t, 14, 31))
      pelvis += V(0, -13 * stride - 12 * gather - 9 * kick, 19 * stride - 18 * gather + 13 * emit - 17 * kick)
      let stroll = t * 0.13
      gaze(W(cos(stroll), sin(stroll)), gather)
      eyes[1] += (W(-cos(stroll * 0.83), sin(stroll * 0.83 + 1)) - eyes[1]) * gather
      gaze(W(1, 0), min(1, emit + kick))
      crest += W(repeating: 13 * gather - 15 * emit + 13 * kick)
      if mesmer {
        // Counter-rotating stare. The scroll behind keeps the same time.
        let turn = t * 0.115
        eyes[0] += (0.95 * W(cos(turn), sin(turn)) - eyes[0]) * emit
        eyes[1] += (0.95 * W(-cos(turn), sin(turn)) - eyes[1]) * emit
        look += V(5 * emit - 6 * gather, 0, 11 * sin(turn * 0.5) * emit)
        chest += V(9 * emit, 0, -6 * sin(turn * 0.5) * emit)
        arms(Arm(28, -31, 14, 31, roll: 88, droop: -29, curl: -9),
             Arm(23, -36, 19, 24, roll: 88, droop: -29, curl: -9), emit)
        near.aim.z += 13 * cos(turn) * emit
        near.aim.w += 13 * sin(turn) * emit
        far.aim.z += 13 * cos(turn) * emit
        far.aim.w -= 13 * sin(turn) * emit
        tail += V(13 * emit, 15 * sin(turn * 0.5) * emit, 0)
        coil += 0.75 * sin(turn * 0.5) * emit
      } else if hands {
        chest += V(-9 * gather + 13 * emit - 9 * kick, 16 * gather - 8 * emit, 0)
        look += V(7 * gather - 8 * emit - 4 * kick, -8 * gather, 7 * gather)
        arms(Arm(21, -52, -33, 19, roll: 9, curl: 26), Arm(17, -49, -29, 33, roll: 9, curl: 26), gather)
        arms(Arm(63, -7, 3, 13, roll: 88, droop: -44, curl: -13),
             Arm(56, -15, 7, 7, roll: 88, droop: -44, curl: -13), emit)
        near.aim.w += 24 * kick
        far.aim.w += 19 * kick
        gape = 0.4 * kick
        tail += V(9 * emit - 11 * kick, -9 * gather, 0)
        coil += 0.8 * gather - 0.4 * emit + 0.4 * ring(h - 2, 14)
      } else {
        // Breath, beam and spray all leave between the jaws.
        chest += V(-13 * gather + 17 * emit - 12 * kick, 0, 0)
        look += V(-9 * gather - 9 * emit - 5 * kick, 0, 0)
        gape = 0.16 * gather + 0.86 * emit
        tongue.reach = 0.2 * emit
        arms(Arm(-22, -44, 21, 41, curl: 43), Arm(-27, -47, 25, 33, curl: 43), gather)
        arms(Arm(-34, -41, 37, -13, roll: 73, droop: -12, curl: 2),
             Arm(-39, -37, 41, -20, roll: 73, droop: -12, curl: 2), emit)
        tail += V(-5 * gather + 6 * emit - 8 * kick, 0, 0)
        coil += 0.9 * gather - 0.5 * emit + 0.5 * kick
        spurs += 9 * gather - 11 * emit
      }
      look.x += 13 * calm
      shut(0.9 * calm)
      pelvis.y -= 11 * calm
    }

    // Fold up behind the scroll with only a slit of each eye showing.
    mutating func conceal(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      let fold = pulse(t, 22, 58, 126, 158) * weight
      let deep = pulse(t, 60, 88, 101, 122) * weight
      let open = pulse(t, 134, 152, 163, 190) * weight
      path = .zero
      pelvis += V(0, -43 * fold - 13 * deep + 6 * open, 0)
      chest += V(17 * fold - 12 * open, 0, 0)
      look += V(13 * fold + 7 * deep - 15 * open, 0, -7 * open)
      arms(Arm(47, -56, -42, 21, roll: 22, curl: 45), Arm(43, -60, -38, 12, roll: 22, curl: 45), fold)
      arms(Arm(4, -17, 29, 33, roll: 34, droop: -12, curl: -8),
           Arm(0, -22, 33, 26, roll: 34, droop: -12, curl: -8), open)
      lids *= 1 - 0.8 * fold - 0.2 * deep
      crest += W(repeating: 25 * fold - 22 * open)
      tail += V(16 * fold + 9 * open, 27 * fold, 0)
      coil += 1.1 * fold + 0.3 * deep - 0.8 * open + 0.5 * ring(t - 152, 15) * weight
    }

    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      let load = pulse(t, 22, 43, 47, 54)
      let leap = min(1, max(0, (t - 48) / 35))
      let plant = pulse(t, 81, 88, 91, 105)
      let reset = smooth(t, 101, 139)
      let land = pulse(t, 136, 141, 142, 150)
      let out = smooth(t, 48, 83) - reset
      let air = bow(leap), hop = bow(reset)
      path = V(attacking ? -0.17 : 0.5, 0, attacking ? 0.98 : -0.18) * out
      path.y = (attacking ? 0.29 : 0.22) * air + 0.19 * hop
      tuck(air)
      step.step += V(0, 33, -28) * hop
      back.step += V(0, 26, 26) * hop
      pelvis.y -= 39 * load + 43 * plant + 29 * land
      if attacking {
        // The tongue snaps shut on nothing and it has to pretend otherwise.
        let snap = pulse(t, 74, 80, 82, 91)
        gape = 0.95 * snap + 0.25 * pulse(t, 93, 97, 98, 103)
        tongue.reach = 1.9 * snap
        tongue.curl = -30 * smooth(t, 79, 86)
        chest += V(13 * load + 17 * plant, -16 * out, 0)
        look += V(12 * plant, 29 * pulse(t, 98, 109, 120, 138), -8 * out)
        arms(Arm(38, -14, 22, 19, curl: 4), Arm(-28, -11, 41, 14, curl: 4), out)
        gaze(W(1, 0), load + out * (1 - plant))
        gaze(W(-1, 0.7), pulse(t, 94, 100, 121, 135))
      } else {
        // Lean out of the lane and leave only the zigzag where it stood.
        chest += V(9 * load - 7 * out, 14 * out, 21 * out)
        look += V(0, -17 * out, -25 * out)
        arms(Arm(-12, 7, 41, 38, roll: 45, droop: -16, curl: -8),
             Arm(4, -22, 23, 32, roll: 45, droop: -16, curl: -8), out)
        gaze(W(0.9, -0.2), out)
        eyes[0] += (W(-0.8, 0.5) - eyes[0]) * plant
      }
      crest += W(repeating: 10 * load - 14 * air + 13 * plant)
      tail += V(17 * air - 9 * plant, -25 * out, 0)
      coil += 0.6 * load - 0.7 * air + 0.6 * ring(t - 87, 15)
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float, _ frame: Float) {
      let h = beat.impact
      let t = h - collision(beat)
      // The shared recoil raises squashing bodies to protect their feet.
      // These soles are solved, so remove that small pad from contacts.
      path.y *= smooth(path.y, 0.045, 0.14)
      if beat.status { path = .zero }
      let air = smooth(path.y, 0.015, 0.2)
      let ready = smooth(beat.performanceAge, 22, beat.ranged ? 80 : 104)
      let brace = ready * weight * (1 - smooth(t, 0, 3))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let shake = fear * sin(frame * 0.81)
      let shock = pulse(t, 0, 2.5, 4, 11)
      let fling = pulse(t, 1, 6, 8, 17)
      let catchFoot = pulse(t, 9, 14, 15, 24)
      let dizzy = pulse(t, 12, 17, 24, 35) * (beat.knockout ? 0 : 1)
      let fall = beat.knockout ? smooth(t, 11, 24) : 0
      let limp = beat.knockout ? smooth(t, 16, 31) : 0

      pelvis += V(-9 * brace, -23 * brace - 21 * fear - 39 * catchFoot, -15 * brace - 12 * fear - 21 * shock)
      hips += V(-7 * shock, 0, 0)
      chest += V(11 * brace - 25 * shock - 9 * fling + 17 * catchFoot - 8 * fear, 13 * brace - 21 * fling, 7 * fling)
      look += V(-4 * brace + 21 * shock - 27 * fling + 11 * catchFoot, -9 * brace + 12 * fear + 25 * fling, 9 * shake - 17 * fling)
      // The nearest eye watches the danger. The other looks for a way out.
      gaze(W(1, 0), brace + fear)
      eyes[1] += (W(-0.9, 0.5) - eyes[1]) * fear
      lids *= 1 - 0.88 * min(1, shock + 0.7 * fling)
      let reel = frame * 0.42
      eyes[0] += (W(cos(reel), sin(reel)) - eyes[0]) * dizzy
      eyes[1] += (W(-cos(reel), sin(reel)) - eyes[1]) * dizzy
      arms(Arm(41, -36, -18, 34, roll: 20, curl: 30), Arm(33, -43, -22, 24, roll: 20, curl: 30), brace)
      arms(Arm(38, -8, -14, 66, roll: 82, droop: -21, curl: 8),
           Arm(29, -20, 4, 58, roll: 82, droop: -21, curl: 8), fear)
      arms(Arm(46, 6, 28, 19, roll: 58, droop: 22, curl: 0),
           Arm(33, 17, 41, 34, roll: 58, droop: 17, curl: 0), fling)
      arms(Arm(-8, -29, 37, -14, roll: 78, droop: -14, curl: -6),
           Arm(-14, -24, 42, -7, roll: 78, droop: -14, curl: -6), catchFoot)
      step.step += V(7, 21, 57) * air
      back.step += V(-4, 33, 21) * air
      step.point -= 21 * air
      back.point -= 13 * air
      gape = 0.75 * shock + 0.5 * fling + 0.15 * fear
      tongue.reach = 0.75 * fling
      tongue.curl = -20 * fling
      tongue.sway = 31 * fling
      crest += W(repeating: 11 * brace + 23 * fear - 21 * shock + 26 * fling - 9 * catchFoot) + W(4, -4) * shake
      spurs += 13 * fear + 17 * shock
      tail += V(-3 * brace + 24 * shock - 7 * fling + 5 * catchFoot, 17 * fear - 20 * fling, 0)
      coil += 0.5 * brace + 0.95 * fear - 1.1 * shock + 0.75 * ring(t - 6, 14)
      if beat.knockout {
        // Sit down hard against the scroll. The head nods, both eyes
        // shut, and the tongue is the last thing to unroll.
        let bump = pulse(t, 22, 25, 25, 31)
        pelvis += (V(0, -117, -74) - pelvis) * fall
        hips += (V(-19, 0, 0) - hips) * fall
        chest += (V(4 + 7 * bump, -6, 5) - chest) * fall
        look += (V(31 - 9 * bump, 11, -17) - look) * limp
        step = Foot(step: step.step * (1 - fall) + V(9, 13, 74) * fall, point: -34 * fall, fan: 9 + 17 * fall)
        back = Foot(step: back.step * (1 - fall) + V(5, 13, 58) * fall, point: -29 * fall, fan: 9 + 13 * fall)
        arms(Arm(9, -58, 19, -42, roll: 66, droop: 8, curl: 24),
             Arm(-5, -53, 26, -36, roll: 66, droop: 8, curl: 24), fall)
        shut(limp)
        gape += 0.42 * limp
        tongue.reach += (0.85 * smooth(t, 23, 35) - tongue.reach) * fall
        tongue.curl += (-78 - tongue.curl) * limp
        tongue.sway += (24 - tongue.sway) * limp
        crest += W(24, 29) * limp
        tail += (V(46, 0, 0) - tail) * fall
        coil += (-0.7 * limp - coil) * fall
      }
    }

    // Spring, land, then clean its own eye with that tongue.
    mutating func win(_ t: Float, held: Bool, _ frame: Float = 0) {
      let gather = pulse(t, 0, 10, 12, 20)
      let spring = sin(Float.pi * smooth(t, 13, 39))
      let land = pulse(t, 35, 41, 42, 53)
      let pose = smooth(t, 42, 53) * (held ? 1 : 1 - smooth(t, 69, 80))
      // A winning foe stays put and repeats itself every few seconds.
      let again = held && t > 74 ? frame.truncatingRemainder(dividingBy: 211) : 0
      let lick = pulse(t, 49, 56, 62, 69) + pulse(again, 87, 94, 100, 107)
      let relish = pulse(t, 55, 58, 64, 71) + pulse(again, 93, 96, 102, 109)
      let preen = pulse(again, 139, 151, 176, 192)
      path.y = 0.28 * spring
      tuck(0.6 * spring)
      step.fan += 14 * spring
      back.fan += 14 * spring
      pelvis += V(17 * pose, -45 * gather - 43 * land - 5 * pose, 0)
      hips += V(0, 0, 5 * pose)
      chest += V(14 * gather - 13 * spring + 13 * land - 6 * pose, 0, 6 * pose)
      look += V(9 * gather - 13 * spring + 8 * land - 5 * pose, 9 * pose, -13 * pose + 7 * relish)
      arms(Arm(-37, -49, 24, -17, curl: 38), Arm(-41, -46, 21, -12, curl: 38), gather)
      arms(Arm(-5, 44, 17, 71, roll: 45, droop: -12, curl: -14),
           Arm(-9, 37, 23, 64, roll: 45, droop: -12, curl: -14), spring)
      near.to(Arm(-21, -39, -46, -9, roll: 25, droop: 12, curl: 44), pose)
      far.to(Arm(8, -19, 24, 54, roll: 38, droop: -16, curl: 4), pose)
      gape = 0.8 * spring + 0.72 * lick + 0.14 * pose
      // Out through the corner of the lips and back up over the cheek.
      tongue.reach = max(0.55 * spring, 1.95 * lick)
      tongue.aside = 72 * smooth(lick, 0, 0.5)
      tongue.sway = 82 * lick
      tongue.lift = -4 * lick
      tongue.curl = 74 * lick - 22 * spring
      look.y -= 24 * preen
      look.x -= 5 * preen
      far.aim.w += 21 * preen
      eyes[0] += (W(-0.8, 0.2) - eyes[0]) * preen
      lids.x *= 1 - relish
      gaze(W(0.4, 0.5), pose)
      eyes[1] += (W(0.9, 0.7) - eyes[1]) * lick
      crest += W(repeating: 14 * gather - 19 * spring + 15 * land - 7 * pose) + W(9, -4) * relish
      spurs -= 12 * spring
      tail += V(21 * spring - 6 * land + 14 * pose, 21 * pose, 0)
      coil += 0.8 * gather - 1 * spring + 0.6 * ring(t - 41, 15)
    }

    // Leave the cartridge's tunnel and breach alone. Paddle both hands,
    // go in nose first with the scroll disappearing last, burst out.
    mutating func burrow(_ b: BattleBeat) {
      let t = b.performanceAge, h = b.impact
      let ready = 1 - smooth(h, 0, 4)
      let one = pulse(t, 2, 12, 14, 21) * ready
      let two = pulse(t, 14, 22, 24, 31) * ready
      let down = pulse(t, 25, 41, 46, 56) * ready
      let burst = pulse(h, 4, 8, 10, 21)
      let leap = pulse(h, 6, 10, 12, 29)
      let land = pulse(h, 28, 31, 32, 37)
      let quit = pulse(t, 237, 244, 245, 252) * ready
      path *= 1 - ready * (1 - smooth(t, 25, 32))
      path.y *= smooth(path.y, 0.045, 0.14)
      dive = 97 * down - 14 * leap - 12 * quit
      pelvis.y -= 43 * (one + two) + 39 * land
      chest += V(23 * (one + two) + 10 * down, 17 * (two - one), 0)
      look += V(15 * (one + two) + 12 * down - 14 * burst, 0, 0)
      let scoop = Arm(47, -53, -9, -41, roll: 82, droop: 17, curl: 30)
      let throwBack = Arm(-29, -41, 34, -23, roll: 82, droop: -17, curl: 16)
      arms(scoop, throwBack, one)
      arms(throwBack, scoop, two)
      arms(Arm(64, 19, -14, 14, curl: 20), Arm(61, 16, -11, 10, curl: 20), down)
      arms(Arm(28, 34, 11, 71, roll: 82, droop: -21, curl: -9),
           Arm(20, 29, 17, 63, roll: 82, droop: -21, curl: -9), burst)
      tuck(min(1, down + 0.8 * leap + quit))
      shut(down)
      gape = 0.8 * burst
      crest += W(repeating: 24 * (down + one + two) - 23 * burst)
      tail += V(-14 * down + 26 * leap, 0, 0)
      coil += 0.8 * down - 0.7 * burst + 0.6 * ring(h - 30, 13)
    }
  }

  // Absolute orientations in the battle bind, attached to the socket that
  // the parent has already carried away.
  private static func place(_ joint: RescueJoint, _ q: Q, at target: V, _ size: V = V(1, 1, 1)) -> M {
    let m = M(q) * M(diagonal: SIMD4(size, 1))
    var r = m
    let p = m * SIMD4(joint.pivot, 0)
    r.columns.3 = SIMD4(target - V(p.x, p.y, p.z), 1)
    return r
  }

  private static func point(_ m: M, _ p: V) -> V {
    let v = m * SIMD4(p, 1)
    return V(v.x, v.y, v.z)
  }

  // Heel to claw tips, as (z, y). Toes past the hinge fold separately.
  private static let sole: [W] = [W(-37, 57), W(-36, 31), W(-33, 4), W(-20, 2), W(24, 2), W(73, 2)]
  private static let nails: [W] = [W(96, 2), W(119, 0), W(141, 1)]

  private static func ankle(_ foot: Foot) -> W {
    let a = sin(foot.point * rad), b = cos(foot.point * rad)
    let c = sin((foot.point + foot.toes) * rad), d = cos((foot.point + foot.toes) * rad)
    var height = -Float.infinity
    for p in sole { height = max(height, (p.x - 24) * a + (38 - p.y) * b) }
    for p in nails { height = max(height, 53 * a + 17 * b + (p.x - 77) * c + (21 - p.y) * d) }
    // Peel from the ball of the foot, not around the ankle.
    let slip = foot.point > 0 ? 53 - (53 * b - 36 * a) : 0
    return W(slip, height)
  }

  private static func leg(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ foot: Foot,
                          _ hips: Q, _ mirror: V, _ palette: inout [M]) {
    let hip = joints[i], knee = joints[i + 1], pad = joints[i + 3], toe = joints[i + 4]
    let root = point(palette[0], hip.pivot)
    let hold = ankle(foot)
    var target = pad.pivot + foot.step * mirror / 768
    target.y = (hold.y + foot.step.y) / 768
    target.z += hold.x / 768
    let bottom = turn(V(foot.point, s * foot.fan, 0))
    let upper = knee.pivot - hip.pivot, lower = pad.pivot - knee.pivot
    var line = target - root
    let most = length(upper) + length(lower) - 0.0002
    if length(line) > most {
      line = normalize(line) * most
      target = root + line
    }
    let axis = normalize(line)
    let pole = V(0.42 * s, 0, 1)
    let toward = normalize(pole - dot(axis, pole) * axis)
    let reach = length(line)
    let u = (length_squared(upper) - length_squared(lower) + reach * reach) / (2 * reach)
    let hinge = root + axis * u + toward * sqrt(max(0, length_squared(upper) - u * u))
    let thigh = Q(from: normalize(upper), to: normalize(hinge - root))
    let shin = Q(from: normalize(lower), to: normalize(target - hinge))
    palette[i] = place(hip, simd_slerp(thigh, hips * thigh, 0.35), at: root)
    palette[i + 1] = place(knee, simd_slerp(thigh, shin, 0.5), at: hinge)
    palette[i + 2] = place(knee, shin, at: hinge)
    palette[i + 3] = place(pad, bottom, at: target)
    palette[i + 4] = place(toe, bottom * Q(angle: foot.toes * rad, axis: x),
                           at: target + bottom.act(toe.pivot - pad.pivot))
  }

  private static func frame(_ along: V, _ up: V) -> Q {
    let b = normalize(up - dot(up, along) * along)
    return Q(simd_float3x3(along, b, cross(along, b)))
  }

  private static func arm(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ h: Arm,
                          _ chest: Q, _ palette: inout [M]) {
    let shoulder = joints[i + 1], elbow = joints[i + 3], wrist = joints[i + 4]
    let a = h.aim * rad
    let u = chest.act(V(s * cos(a.x) * cos(a.y), sin(a.y), sin(a.x) * cos(a.y)))
    let f = simd_slerp(Q(angle: 0, axis: y), chest, 0.6)
      .act(V(s * sin(a.z) * cos(a.w), sin(a.w), cos(a.z) * cos(a.w)))
    // Keep the elbow a pure hinge. All the twist is spent across the deep
    // shoulder and the wrist, where there is enough skin to hide it.
    let plane = -s * cross(u, f) + 0.12 * chest.act(y)
    let rest = Q(simd_float3x3(V(s, 0, 0), y, V(0, 0, s)))
    let upper = frame(u, plane) * rest.inverse
    let fore = frame(f, plane) * rest.inverse
    // Reach protracts the shoulder instead of tearing the armpit.
    let glide = chest.act(V(-9 * s, 4, 21)) * (smooth(h.aim.x, 25, 75) / 768)
    let socket = point(palette[2], shoulder.pivot) + glide
    let hinge = socket + upper.act(elbow.pivot - shoulder.pivot)
    let end = hinge + fore.act(wrist.pivot - elbow.pivot)
    // Turning about the length of the limb takes the palm down.
    let half = fore * Q(angle: h.roll * 0.45 * rad, axis: x)
    let palm = fore * Q(angle: h.roll * rad, axis: x) * Q(angle: -s * h.droop * rad, axis: z)
    palette[i] = place(shoulder, simd_slerp(chest, upper, 0.5), at: socket - 0.4 * glide)
    palette[i + 1] = place(shoulder, upper, at: socket)
    palette[i + 2] = place(elbow, simd_slerp(upper, half, 0.5), at: hinge)
    palette[i + 3] = place(elbow, half, at: hinge)
    palette[i + 4] = place(wrist, palm, at: end)
    for k in 0..<3 {
      let claw = joints[i + 5 + k]
      let fan = (Float(k) - 1) * -s * (7 - 0.2 * h.curl[k]) * rad
      palette[i + 5 + k] = place(
        claw, palm * Q(angle: fan, axis: y) * Q(angle: -s * h.curl[k] * rad, axis: z),
        at: end + palm.act(claw.pivot - wrist.pivot))
    }
  }

  // The five modelled rings ride one muscle, extruded from the root. Its
  // width gives way as it stretches and it folds up small behind the lips.
  private static func tongue(_ joints: [RescueJoint], _ t: Tongue, _ near: Float,
                             _ head: Q, _ jaw: Q, _ palette: inout [M]) {
    let shown = smooth(t.reach, 0.05, 0.6)
    // It leaves straight along the palate and may only bend past the lips.
    let free = smooth(t.reach, 0.45, 1.05)
    let root = point(palette[4], V(joints[6].pivot.x, 0.957, 0.3 + 0.035 * shown))
    let mouth = simd_slerp(head, jaw, 0.35 + 0.1 * shown)
    let girth = (0.42 + 0.58 * shown) * (1 - 0.22 * smooth(t.reach, 1, 3))
    var at = root
    for i in 0..<5 {
      let u = Float(i) / 4
      let bend = V(-(t.lift + t.curl * u * sqrt(u)) - t.hook * smooth(u, 0.7, 1),
                   near * (t.aside + t.sway * u), 0) * free
      let q = mouth * turn(bend)
      if i > 0 {
        let length = joints[6 + i].pivot.z - joints[5 + i].pivot.z
        at += q.act(z) * (length * max(0.1, t.reach))
      }
      let width = girth * (i == 4 ? 1 + 0.22 * smooth(t.reach, 0.8, 2.4) : 1)
      palette[6 + i] = place(joints[6 + i], q, at: at, V(width, width, i == 4 ? 0.35 + 0.65 * shown : 0.3 + 0.7 * shown))
    }
  }

  // The underside of the tail, where it leaves the hips and rolls up.
  private static let keel = [V(0, 111, -202), V(0, 110, -365), V(0, 183, -495), V(0, 295, -576)]
    .map { $0 / 768 }

  private static func pose(_ joints: [RescueJoint], _ original: Motion, _ near: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    var m = original
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let mirror = V(near, 1, 1), angles = V(1, near, near)
    let hips = turn(m.hips * angles), chest = turn(m.chest * angles), head = turn(m.look * angles)
    // Sink the hips until both ankles are inside the reach of the bones.
    for _ in 0..<3 {
      for (s, foot) in [(near, m.step), (-near, m.back)] {
        let socket = joints[0].pivot + hips.act(V(s * 131, 0, 0) / 768) + m.pelvis * mirror / 768
        let hold = ankle(foot)
        let mark = V(s * 133 + foot.step.x * near, hold.y + foot.step.y, 24 + hold.x + foot.step.z) / 768
        let flat = simd_length(W(mark.x - socket.x, mark.z - socket.z))
        let most: Float = 197.5 / 768
        let height = sqrt(max(0.004, most * most - flat * flat))
        m.pelvis.y -= max(0, socket.y - mark.y - height) * 768
      }
    }
    palette[0] = place(joints[0], hips, at: joints[0].pivot + m.pelvis * mirror / 768)
    func attach(_ i: Int, _ q: Q, lift: Float = 0) {
      palette[i] = place(joints[i], q, at: point(palette[joints[i].parent], joints[i].pivot) + y * (lift / 768))
    }
    attach(1, simd_slerp(hips, chest, 0.5))
    attach(2, chest)
    // The chin hangs lower than the shoulders. Stretch the short neck as
    // the head turns off the chest or the mouth opens over it.
    let clear = 0.45 * abs(m.look.x - m.chest.x) + 0.34 * abs(m.look.z - m.chest.z)
      + 0.2 * abs(m.look.y - m.chest.y) + 13 * min(1, m.gape)
    attach(3, simd_slerp(chest, head, 0.5), lift: 0.5 * min(30, clear))
    attach(4, head, lift: 0.5 * min(30, clear))
    let jaw = head * Q(angle: -37 * (1 - m.gape) * rad, axis: x)
    attach(5, jaw)
    m.tongue.reach = max(m.tongue.reach, 0.42 * smooth(m.gape, 0.35, 0.9))
    tongue(joints, m.tongue, near, head, jaw, &palette)
    let coil = m.coil
    // Rest the scroll on the grass whenever the hips carry it that low.
    var scroll = head
    for _ in 0..<9 {
      let tail = hips * turn(V(m.tail.x * 0.6, -m.tail.y * near * 0.6, m.tail.z * near))
      attach(11, tail)
      let bend = tail * turn(V(m.tail.x * 0.4 + 7 * coil, -m.tail.y * near * 0.4, 0))
      attach(12, bend)
      scroll = bend * Q(angle: 11 * coil * rad, axis: x)
      attach(13, scroll)
      let low = keel.map { min(point(palette[12], $0).y, point(palette[13], $0).y) }.min() ?? 0
      let sunk = 0.004 - low - max(0, m.path.y)
      if sunk <= 0 || m.dive != 0 { break }
      m.tail.x += min(24, sunk * 125)
    }
    attach(14, scroll * Q(angle: 13 * coil * rad, axis: x))
    for i in [15, 31] {
      let s: Float = i == 15 ? 1 : -1
      let front = s == near
      leg(joints, i, s, front ? m.step : m.back, hips, mirror, &palette)
      arm(joints, i + 5, s, front ? m.near : m.far, chest, &palette)
      attach(i + 13, chest * turn(V(0, -s * m.spurs, s * m.spurs)))
      let fold = front ? m.crest.x : m.crest.y
      attach(i + 14, head * turn(V(-0.75 * fold, s * 0.2 * fold, -s * 0.55 * fold)))
      // Slide each pupil across its turret, inside the gold ring. A lid is
      // the same green skin drawn together above and below it.
      let k = front ? 0 : 1
      var g = m.eyes[k]
      g /= max(1, simd_length(g))
      let out = normalize(V(s * 0.93, 0.234, 0.283))
      let ahead = normalize(z - dot(z, out) * out)
      let above = normalize(y - dot(y, out) * out)
      let slide = (g.x * 27 * ahead + g.y * 23 * above) / 768
      let basis = Q(from: y, to: above)
      let lid = max(0.1, min(1, m.lids[k]))
      let squeeze = M(basis) * M(diagonal: SIMD4(1, lid, 1, 1)) * M(basis.inverse)
      var eye = M(head) * squeeze
      let c = joints[i + 15].pivot
      let r = eye * SIMD4(c, 0)
      eye.columns.3 = SIMD4(point(palette[4], c + slide * smooth(lid, 0.05, 0.5)) - V(r.x, r.y, r.z), 1)
      palette[i + 15] = eye
    }
    let lean = Q(angle: m.dive * rad, axis: x)
    let about = V(0, 0.4, 0)
    var stage = M(undo * Q(angle: near * m.spin * rad, axis: y) * lean)
    stage.columns.3 = SIMD4(undo.act(offset + about) - undo.act(lean.act(about)), 1)
    if m.spin != 0 {
      let turned = Q(angle: near * m.spin * rad, axis: y)
      stage.columns.3 = SIMD4(undo.act(offset + turned.act(about - lean.act(about))), 1)
    }
    return palette.map { stage * $0 }
  }

  // Match the claw and impact clocks of the move effects. An early HP write
  // can leave as much as ten frames of approach to close.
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
    case .pound, .tackle: return 4
    default: return 0
    }
  }

  static func palette(_ joints: [RescueJoint], _ species: Int32, _ event: Encounter)
    -> [simd_float4x4]
  {
    guard joints.count == 47, joints[5].name == "Mandible", joints[13].name == "Scroll",
      joints[30].name == "LIris", joints[46].name == "RIris"
    else { return Array(repeating: matrix_identity_float4x4, count: joints.count) }
    let hero = event.ally.species == species
    let near: Float = hero ? -1 : 1
    let frame = event.tick + (hero ? 0 : 217)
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
    // MoveSerpent turns the whole body. Leave its pitch and yaw in.
    var carried = false
    if let b = beat {
      let attacking = b.side == -near
      b.apply(&stage, actor: -near)
      m.path = V(dot(stage.position, W(0.6, 0.8)), stage.lift,
                 dot(stage.position, W(0.8, -0.6)) * -near)
      if b.missed {
        m.miss(b, attacking)
      } else if !attacking {
        m.react(b, weight, Float(frame))
      } else {
        switch b.move.rawValue {
        case "poison tail":
          carried = !b.missed
        case "dig", "dive", "faint attack":
          m.burrow(b)
        case "scratch", "cut", "fury cutter", "rock smash", "fury swipes", "slash", "karate chop",
          "brick break", "shadow claw", "metal claw", "false swipe", "aerial ace", "mega punch",
          "focus punch", "arm thrust", "thunder punch", "ice punch", "fire punch", "dynamic punch":
          m.claw(b, weight)
        case "pound", "tackle", "strength", "body slam", "double-edge", "return", "frustration",
          "secret power", "iron tail", "low kick", "double kick", "mega kick", "rapid spin", "rollout",
          "headbutt", "seismic toss", "facade", "counter", "vital throw":
          m.swipe(b, weight)
        case "astonish":
          m.startle(b, weight)
        case "screech", "growl", "roar", "howl", "supersonic", "snore", "uproar":
          m.cry(b, weight)
        case "absorb", "mega drain", "giga drain":
          m.cast(b, weight, Float(frame))
        default:
          if b.targetsSelf { m.conceal(b, weight) }
          else if b.ranged { m.cast(b, weight, Float(frame)) }
          else { m.lash(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 38 {
          m.win((b.impact - 38) * 1.55, held: held, Float(frame))
        }
      }
    } else if event.inBattle {
      if entry >= 0 { m.enter(entry) }
      if held { m.win(81, held: true, Float(frame)) }
    }
    if cheer > 0 {
      let jump = sin(Float.pi * smooth(cheer, 13, 39))
      let dip = sin(Float.pi * smooth(cheer, 0, 15)) + 0.7 * sin(Float.pi * smooth(cheer, 37, 52))
      stage.tilt += 0.12 * (dip - jump)
      stage.lift += 0.28 * jump
      m.win(cheer, held: false)
    }
    let undo = carried ? Q(angle: 0, axis: y) : Q(angle: -stage.tilt, axis: x) * Q(angle: -stage.yaw, axis: y)
    let actual = V(dot(stage.position, W(0.6, 0.8)) * near, stage.lift,
                   dot(stage.position, W(0.8, -0.6)) * -near)
    // The field scales these matrices before it adds the lane and lift.
    let delta = (m.path * V(near, 1, 1) - actual) / max(0.001, stage.scale)
    return pose(joints, m, near, undo, delta)
  }
}
