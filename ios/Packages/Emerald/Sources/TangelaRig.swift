import simd

// A knot of vines that happens to have feet. The ball, the boots and two
// long vines act. Everything else is carried: locks of loops and the shorter
// loose vines replay where the ball was a few ticks ago, so each start, stop
// and blow runs outward through the tangle.
// Author in packed 1/768 units and degrees. Positive X is the nearer side of
// the battle camera for body and boots. The two whips are both rooted on the
// animal's left, so their angles are never mirrored.
enum TangelaRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180
  private static let lagTicks = 2, samples = 11
  // First joint and length of each loose vine, root to tip.
  private static let chains = [(5, 10), (15, 10), (25, 4), (29, 3), (32, 3), (35, 3), (38, 2), (40, 2)]
  private static let locks = 42..<60

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func bow(_ t: Float) -> Float { 4 * t * (1 - t) }

  // A whip as a drawn curve. Elevation and azimuth (toward its own side) at
  // the root, how both change by the tip, a late extra curl and its stretch.
  private struct Whip {
    var hold: Float = 0
    var aim = SIMD2<Float>(60, 20), bend = SIMD2<Float>(0, 0)
    var hook: Float = 0, reach: Float = 1

    init(_ up: Float = 60, _ out: Float = 20, bend: Float = 0, sweep: Float = 0,
         hook: Float = 0, reach: Float = 1) {
      aim = SIMD2(up, out)
      self.bend = SIMD2(bend, sweep)
      self.hook = hook
      self.reach = reach
    }

    // Take the whip over from whatever carried it, or move it between poses.
    mutating func to(_ other: Whip, _ t: Float) {
      guard t > 0 else { return }
      let part = hold < 0.001 ? 1 : t
      aim += (other.aim - aim) * part
      bend += (other.bend - bend) * part
      hook += (other.hook - hook) * part
      reach += (other.reach - reach) * part
      hold += (1 - hold) * t
    }

    static func mix(_ a: Whip, _ b: Whip, _ t: Float) -> Whip {
      var c = a
      if a.hold < 0.001 { c = b }
      else if b.hold >= 0.001 {
        c.aim += (b.aim - a.aim) * t
        c.bend += (b.bend - a.bend) * t
        c.hook += (b.hook - a.hook) * t
        c.reach += (b.reach - a.reach) * t
      }
      c.hold = a.hold + (b.hold - a.hold) * t
      return c
    }
  }

  private struct Foot {
    var step = V.zero
    var point: Float = 0, fan: Float = 0
  }

  private struct Motion {
    var path = V.zero
    var spin: Float = 0
    var body = V.zero, lean = V.zero
    var squash: Float = 0
    var step = Foot(), back = Foot()
    // Boots hang from the ball instead of standing on the grass.
    var tuck: Float = 0, kick = SIMD2<Float>.zero
    // whip crosses the crown, lash starts over the brow.
    var whip = Whip(), lash = Whip()
    // Shorter vines lift off the ball, the sprig on top has its own mood.
    var bristle: Float = 0, sprig = V.zero, limp: Float = 0
    var puff: Float = 0, brow: Float = 0, jowl: Float = 0
    // A bulge that travels through the locks along an axis.
    var wave = V.zero, crest: Float = -2, swell: Float = 0

    init(_ frame: Int, _ free: Float, _ near: Float) {
      let t = Float(((frame % 548) + 548) % 548)
      let f = Float(frame)
      let breath = sin(f * 0.047)
      squash = 0.013 * breath
      body.y = -5 + 3 * breath
      guard free > 0 else { return }
      // Something shifts inside, from the far hip up to the near shoulder.
      let stir = pulse(t, 18, 34, 72, 92)
      wave = normalize(V(0.8 * near, 0.6, 0.1))
      crest = -1.3 + 2.6 * smooth(t, 14, 94)
      swell = 0.085 * stir * free
      lean += V(2 * stir, 0, -4 * pulse(t, 22, 38, 44, 62) + 5 * pulse(t, 50, 66, 74, 101)) * free
      body.x += (-9 * pulse(t, 22, 38, 44, 62) + 13 * pulse(t, 50, 66, 74, 101)) * free
      // The sprig pricks up twice and the stare turns to follow it.
      let prick = pulse(t, 108, 113, 117, 128) + 0.8 * pulse(t, 127, 132, 139, 158)
      sprig.x += 27 * prick * free
      let look = pulse(t, 136, 150, 226, 243)
      lean += V(-3 * look, 19 * look, 3 * look) * free
      brow -= 0.5 * look * free
      // Two short steps carry the boots round after the eyes, and back.
      let a = smooth(t, 148, 162), b = smooth(t, 164, 178)
      let c = smooth(t, 236, 250), d = smooth(t, 252, 266)
      step.step += V(-7, 0, -27) * ((a - c) * free)
      step.step.y += 21 * (bow(a) + bow(c)) * free
      back.step += V(5, 0, 25) * ((b - d) * free)
      back.step.y += 21 * (bow(b) + bow(d)) * free
      step.fan += 14 * (a - c) * free
      back.fan -= 12 * (b - d) * free
      lean.z += (5 * bow(a) - 5 * bow(b) + 5 * bow(c) - 5 * bow(d)) * free
      body.x += (-13 * bow(a) + 13 * bow(b) - 13 * bow(c) + 13 * bow(d)) * free
      // The crown vine uncoils, feels the air and lies down again.
      let feel = pulse(t, 186, 222, 286, 324)
      let probe = sin((t - 200) * 0.093)
      whip.to(Whip(97 + 9 * probe, 24, bend: -58 - 26 * probe, sweep: 17 * sin((t - 214) * 0.071),
                   hook: -64, reach: 0.92), 0.86 * feel * free)
      // Shake it all out, fast then slow, and let the loops settle.
      let shake = pulse(t, 347, 356, 371, 398)
      let swing = sin((t - 347) * 0.55)
      lean += V(5 * shake, 13 * swing * shake, 3 * swing * shake) * free
      squash += (0.05 * pulse(t, 337, 346, 348, 355) - 0.02 * shake) * free
      body.y -= 24 * pulse(t, 337, 346, 348, 357) * free
      bristle += 9 * shake * free
      // One loop has slid over its eyes. The brow vine flips it away.
      let droop = pulse(t, 416, 458, 474, 480)
      brow += 1.15 * droop * free
      lean += V(5 * droop, 0, -5 * droop) * free
      let flip = pulse(t, 462, 474, 478, 500)
      lash.to(Whip(71, 79, bend: -74, sweep: 31, hook: -52, reach: 0.92), 0.9 * flip * free)
      brow -= 0.6 * pulse(t, 476, 484, 490, 514) * free
      lean.x -= 7 * pulse(t, 474, 481, 485, 504) * free
    }

    // Swing round one boot at a time. The boot on the grass stays exactly
    // where it landed while the ball rolls over it.
    mutating func waddle(_ t: Float, _ a: Float, _ b: Float, _ reach: Float, steps: Int) {
      let u = min(1, max(0, (t - a) / (b - a)))
      let n = Float(steps)
      let gone = reach * smooth(u, 0.02, 1)
      path.z += gone
      var at = SIMD2<Float>.zero, high = SIMD2<Float>.zero, toe = SIMD2<Float>.zero
      for i in 0..<steps {
        let p = min(1, max(0, u * n - Float(i)))
        guard p > 0 else { break }
        let side = i & 1
        let goal = reach * min(1, Float(i + 2) / n)
        at[side] += (goal - at[side]) * smooth(p, 0.12, 0.9)
        let air = bow(smooth(p, 0.05, 0.95))
        high[side] = air
        toe[side] = 25 * sin(.pi * 2 * p) * (p < 0.5 ? 1 : 0.7)
        let s: Float = side == 0 ? 1 : -1
        lean.z += 8 * s * air
        lean.y -= 7 * s * air
        body.x -= 19 * s * air
        body.y += 9 * air - 12 * (1 - air) * bow(u)
      }
      step.step += V(0, 34 * high.x, (at.x - gone) * 768)
      back.step += V(0, 34 * high.y, (at.y - gone) * 768)
      step.point += toe.x
      back.point += toe.y
    }

    mutating func squat(_ t: Float) {
      body.y -= 92 * t
      squash += 0.17 * t
      step.step.x += 21 * t
      back.step.x -= 21 * t
      step.fan += 11 * t
      back.fan -= 11 * t
    }

    // Arrive as a ball of yarn. It lands on its bottom, the loops splash,
    // and only then the folded boots kick out and push it up off the grass.
    mutating func enter(_ t: Float) {
      let sit = 1 - smooth(t, 37, 48)
      let splat = pulse(t, 17, 22, 24, 33)
      let peek = smooth(t, 27, 35)
      let spring = pulse(t, 41, 49, 51, 61)
      let rattle = pulse(t, 50, 57, 62, 77) * sin((t - 50) * 0.62)
      tuck = max(tuck, sit)
      kick = SIMD2(-74 + 31 * peek, -74 + 26 * peek)
      body.y += -206 * sit + 25 * spring
      squash += 0.23 * splat - 0.09 * pulse(t, 28, 33, 35, 42) + 0.08 * pulse(t, 38, 43, 44, 50) - 0.08 * spring
      puff += -0.055 * (1 - smooth(t, 15, 21)) + 0.075 * splat + 0.045 * spring
      lean += V(-9 * sit + 7 * splat, 11 * rattle, 4 * rattle)
      bristle += 46 * splat + 21 * spring
      brow += 0.9 * splat - 0.7 * spring
      jowl += 0.8 * splat
      whip.to(Whip(24, 38, bend: -58, hook: -30, reach: 0.95), 0.75 * splat)
      lash.to(Whip(16, 74, bend: -50, hook: -30), 0.75 * splat)
      whip.to(Whip(93, 12, bend: 40, hook: 40), 0.65 * spring)
      sprig.x += 24 * spring - 30 * splat
    }

    // Two vines are the whole trick. Waddle in, rear them over the crown and
    // keep them turning there until the cartridge writes the damage. Then
    // the ball drops its weight and the crack runs out to the tips.
    mutating func flog(_ beat: BattleBeat, _ weight: Float) {
      let rest = (whip, lash)
      let t = beat.performanceAge
      let tick = beat.contact ?? 0
      let hit = max(3, collision(beat))
      let hold = weight * (1 - smooth(tick, 0, 3))
      let coil = pulse(t, 2, 20, 26, 42) * hold
      let rear = smooth(t, 24, 66) * hold
      let brink = smooth(t, 88, 112) * hold
      let go = beat.contact == nil ? 0 : smooth(tick, 0, hit)
      let snap = beat.contact == nil ? 0 : smooth(tick, 0, hit) * (1 - smooth(tick, hit + 7, hit + 17))
      let ret = beat.contact == nil ? 0 : smooth(tick, 15, 31)
      let ease = beat.contact == nil ? weight : 1 - ret
      waddle(t, 36, 88, 0.56 * ease, steps: 4)
      path.z += 0.21 * snap
      path.y += 0.22 * bow(ret) + (beat.contact == nil ? 0.2 * bow(weight) * smooth(t, 150, 200) : 0)
      let hop = bow(ret)
      tuck = max(tuck, 0.55 * hop)
      kick -= SIMD2(9, 21) * hop
      squat(0.72 * coil + 0.42 * brink + 0.64 * snap)
      let sway = sin(t * 0.088) * rear * (1 - 0.5 * brink)
      lean += V(11 * coil - 16 * rear - 5 * brink + 19 * snap + 9 * hop, 7 * sway - 9 * snap, 5 * sway)
      step.step.z += 58 * snap
      back.step.z -= 39 * snap
      // Reared like a scorpion's tail. The second one waits out to the side.
      let slow = sin(t * 0.066), late = sin(t * 0.066 - 1.1)
      whip.to(Whip(31, 25, bend: 33, hook: 62, reach: 0.8), coil)
      lash.to(Whip(-8, 71, bend: 49, hook: 66, reach: 0.85), coil)
      whip.to(Whip(119 + 7 * slow + 11 * brink, 14, bend: -104 - 15 * late, sweep: 23 * late, hook: -61 - 21 * brink,
                   reach: 1.02), rear)
      lash.to(Whip(71 - 8 * late + 14 * brink, 78, bend: -34 + 19 * slow, sweep: -31 * slow, hook: -88 - 17 * brink,
                   reach: 1.0), rear)
      whip.to(Whip(-6, 1, bend: -43, sweep: -6, hook: 14, reach: 1.24), go)
      lash.to(Whip(31, 33, bend: -67, sweep: -41, hook: -9, reach: 1.24), smooth(tick, hit - 2, hit + 3) * go)
      // The tips wrap past the mark, then the line goes slack and reels home.
      let wrap = pulse(tick, hit + 2, hit + 6, hit + 8, hit + 17) * go
      whip.aim.y -= 14 * wrap
      whip.bend.y -= 57 * wrap
      lash.bend.y += 33 * wrap
      let slack = smooth(tick, hit + 8, hit + 18) * go
      whip.to(Whip(74, 19, bend: -118, hook: -52, reach: 0.95), slack)
      lash.to(Whip(58, 88, bend: -101, sweep: -22, hook: -46, reach: 0.95), slack)
      let home = smooth(tick, 27, 39) * go
      whip = Whip.mix(whip, rest.0, home)
      lash = Whip.mix(lash, rest.1, home)
      bristle += 15 * rear + 17 * snap
      puff += 0.02 * rear - 0.03 * coil
      brow += 0.35 * rear + 0.5 * snap
      sprig.x += 12 * brink - 38 * snap
      let land = beat.contact == nil ? 0 : pulse(tick, 27, 32, 33, 41)
      squash += 0.07 * land - 0.06 * hop
      body.y -= 27 * land
    }

    // It has no fists, but it is a springy ball. Wind down onto the boots,
    // go in crown first with the vines streaming, and bounce off.
    mutating func bowl(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge
      let tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(6, collision(beat) + (beat.move == .tackle && beat.side < 0 ? 5 : 0))
      let ends: Float = 32
      let hold = weight * (1 - smooth(tick, 0, 3))
      let open = struck ? smooth(tick, 0, hit) : 0
      let ret = struck ? smooth(tick, hit + 2, ends) : 0
      let ease = struck ? 1 - ret : weight
      let coil = smooth(t, 78, 116) * hold
      let paw = pulse(t, 6, 18, 20, 30) + pulse(t, 28, 40, 42, 52)
      let roll = beat.move == .rollout || beat.move == .rapidSpin || beat.move == .flameWheel
      waddle(t, 44, 86, 0.54 * ease, steps: 4)
      let quake = sin(t * 0.61) * coil
      path.z += 1.27 * open * (1 - ret)
      path.y += 0.27 * bow(open) + 0.085 * open * (1 - ret) + 0.44 * bow(ret)
      path.y += struck ? 0 : 0.2 * bow(weight) * smooth(t, 150, 200)
      let air = struck ? max(smooth(tick, 0, 3) * (1 - smooth(tick, ends - 5, ends)), 0) : 0
      tuck = max(tuck, air)
      kick = SIMD2(37 * open * (1 - ret) - 23 * bow(ret), 51 * open * (1 - ret) - 34 * bow(ret))
      // Scrape a boot at the grass before the charge.
      back.step += V(0, 13 * paw, -47 * paw) * hold
      back.point += 23 * paw * hold
      squat(1.05 * coil)
      let thump = pulse(tick, hit - 1, hit + 1, hit + 2, hit + 8) * open
      let land = struck ? pulse(tick, ends - 3, ends + 2, ends + 3, ends + 10) : 0
      lean += V(9 * paw * hold + 15 * coil + 38 * open * (1 - ret) - 27 * bow(ret), 3 * quake, 0)
      // It tumbles home over its own back, once, and finds its feet.
      lean.x -= 360 * (struck ? smooth(tick, hit + 1, ends - 3) : 0)
      if roll { lean.x += 360 * (struck ? smooth(tick, 0, hit + 1) : 0) }
      squash += -0.09 * bow(open) + 0.21 * thump + 0.12 * land - 0.05 * bow(ret)
      body.z += 61 * thump
      body.y -= 37 * land
      puff += -0.04 * coil + 0.065 * thump + 0.03 * land
      bristle += -14 * coil + 38 * thump + 12 * bow(ret)
      brow += 0.65 * coil - 0.4 * bow(ret)
      whip.to(Whip(152, 9, bend: 27, sweep: 5 * quake, hook: 35, reach: 0.9), max(0.8 * coil, 0.9 * open * (1 - ret)))
      lash.to(Whip(140, 52, bend: 31, sweep: 6 * quake, hook: 36, reach: 0.95), max(0.8 * coil, 0.9 * open * (1 - ret)))
      sprig.x -= 24 * coil
    }

    // Arms everywhere. Spin on the spot with both vines out like flails,
    // wade in, and let the last turn land.
    mutating func thrash(_ beat: BattleBeat, _ weight: Float) {
      flog(beat, weight)
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let wild = smooth(t, 60, 92) * weight * (1 - smooth(tick, 0, 4))
      let a = t * 0.24
      whip.to(Whip(39 + 23 * sin(a), 20 + 74 * cos(a), bend: -34 * cos(a), sweep: -51 * cos(a - 0.6), reach: 1.05), wild)
      lash.to(Whip(27 + 25 * sin(a + 2.4), 41 + 71 * cos(a + 2.4), bend: 29 * sin(a), sweep: -47 * cos(a + 1.8), reach: 1.05), wild)
      lean += V(6 * sin(a), 15 * cos(a), 8 * sin(a + 0.8)) * wild
      step.step.y += 26 * max(0, sin(a)) * wild
      back.step.y += 26 * max(0, -sin(a)) * wild
      brow -= 0.8 * wild
    }

    // Root the boots, send both vines creeping over the grass to the target
    // and drink. Each swallow travels up the vines and round the ball.
    mutating func drink(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age, h = beat.impact
      let deep: Float = beat.move == .absorb ? 88 : 13
      let hold = weight * (1 - smooth(h, deep, deep + 17))
      let dig = pulse(t, 2, 18, 24, 40) * weight
      let send = smooth(t, 26, 70) * hold
      let sip = smooth(t, 74, 96) * hold
      let gulp = (t * 0.021).truncatingRemainder(dividingBy: 1)
      let fed = pulse(h, 4, 13, deep, deep + 17)
      let glow = beat.move == .absorb ? pulse(h, deep - 6, deep + 7, deep + 13, deep + 30)
        : pulse(h, 7, 15, 17, 32)
      path = .zero
      squat(0.55 * dig + 0.36 * send)
      step.step.z += 33 * send
      back.step.z -= 27 * send
      lean += V(13 * dig + 8 * send - 11 * fed - 9 * glow, -5 * send, 3 * sin(t * 0.05) * send)
      let creep = sin(t * 0.081), after = sin(t * 0.081 - 1.4)
      whip.to(Whip(63, 9, bend: -51, hook: 20, reach: 0.8), dig)
      lash.to(Whip(39, 57, bend: -37, hook: 20, reach: 0.8), dig)
      whip.to(Whip(14 + 4 * creep, 4, bend: -39 + 9 * after, sweep: 13 * after, hook: 47, reach: 1.22), send)
      lash.to(Whip(-41 + 4 * after, 62, bend: 45 + 8 * creep, sweep: -81 + 13 * creep, hook: 15, reach: 1.24), send)
      wave = V(0, 0, -1)
      crest = -1.35 + 2.7 * gulp
      swell = 0.12 * sip * bow(gulp) + 0.07 * fed * bow(gulp)
      squash -= 0.035 * sip * pulse(gulp, 0.55, 0.75, 0.8, 1) + 0.05 * glow
      puff += 0.035 * fed + 0.05 * glow
      body.y += 21 * glow
      bristle += 7 * send + 25 * glow
      brow -= 0.5 * fed + 0.4 * glow
      sprig.x += 21 * glow
      whip.to(Whip(84, 17, bend: 21, hook: 58, reach: 0.95), glow)
      lash.to(Whip(47, 74, bend: 46, hook: 58, reach: 0.95), glow)
    }

    // MoveRazor grows the pair of vines that strike. Drape its own two over the
    // grass like anchors, so it never shows four, and lean into each lash.
    mutating func root(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = smooth(t, 4, 30) * weight * (1 - smooth(h, 30, 46))
      let one = pulse(h, 1, 4, 7, 13), two = pulse(h, 11, 15, 18, 24), slam = pulse(h, 28, 31, 34, 44)
      path = .zero
      squat(0.35 * hold + 0.4 * slam)
      step.step.z += 21 * hold
      back.step.z -= 21 * hold
      lean += V(-6 * hold + 9 * (one + two) + 15 * slam, 9 * (two - one), 0)
      whip.to(Whip(24, 38, bend: -58, hook: -30, reach: 0.95), hold)
      lash.to(Whip(16, 74, bend: -50, hook: -30, reach: 0.95), hold)
      bristle += 9 * hold + 17 * slam
      brow += 0.35 * hold
    }

    // Gather a mouthful inside the tangle, swell, then throw it out through
    // the front with a shove from both boots.
    mutating func cast(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let volley = beat.move == .bulletSeed || beat.move == .mudSlap || beat.move == .poisonSting
      let hold = weight * (1 - smooth(h, 0, 5))
      let load = pulse(t, 3, 27, 41, 66) * hold
      let brim = smooth(t, 41, 92) * hold
      let fire = pulse(h, 0, 4, 9, 24)
      let settle = pulse(h, 17, 25, 27, 38)
      let spit = volley ? max(0, sin(t * 0.42)) * smooth(t, 96, 120) * hold : 0
      path = .zero
      path.z = 0.08 * fire
      squat(0.65 * load + 0.24 * brim + 0.4 * fire + 0.35 * settle)
      step.step.z += 37 * fire
      back.step.z -= 41 * max(0.7 * brim, fire)
      lean += V(12 * load - 17 * brim + 27 * fire + 15 * spit - 6 * settle, 0, 2 * sin(t * 0.11) * brim)
      body.z += -23 * brim + 45 * fire + 21 * spit
      wave = normalize(V(0, 0.35, 1))
      crest = -1.3 + 2.6 * (t * 0.017).truncatingRemainder(dividingBy: 1)
      swell = 0.075 * brim
      puff += -0.045 * load + 0.05 * brim - 0.035 * spit + 0.045 * fire
      squash += -0.05 * brim + 0.06 * fire
      bristle += 25 * brim + 31 * fire
      jowl += 0.5 * brim + 1.1 * fire + 0.7 * spit
      brow += 0.3 * brim - 0.5 * fire
      let turnover = sin(t * 0.079)
      whip.to(Whip(109, 27, bend: -39 + 14 * turnover, sweep: 21 * turnover, hook: -71, reach: 0.95), brim)
      lash.to(Whip(61, 83, bend: 13 - 14 * turnover, sweep: -25 * turnover, hook: -79, reach: 0.95), brim)
      whip.to(Whip(17, 7, bend: -19, hook: -20, reach: 1.13), fire)
      lash.to(Whip(37, 64, bend: -59, sweep: -37, hook: -14, reach: 1.13), fire)
      sprig.x += 13 * brim - 35 * fire
    }

    // Open the whole tangle to the sky like a flower and hold the light.
    // Then the ball shuts, braces and is pushed back over its heels.
    mutating func bloom(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 6))
      let bud = pulse(t, 2, 25, 33, 55) * hold
      let open = smooth(t, 33, 81) * hold
      let blast = pulse(h, 0, 4, 18, 32)
      let shake = sin(h * 1.7) * blast
      path = .zero
      path.z = -0.09 * blast
      squat(0.8 * bud + 0.6 * blast)
      step.step.z += 69 * blast
      back.step.z -= 9 * blast
      body.y += 17 * open
      lean += V(17 * bud - 23 * open + 17 * blast + 1.6 * shake, 1.2 * shake, 0)
      puff += -0.05 * bud + 0.08 * open + 0.03 * blast
      swell = 0.05 * open
      wave = y
      crest = -1.3 + 2.6 * (t * 0.014).truncatingRemainder(dividingBy: 1)
      bristle += 51 * open - 21 * blast
      brow -= 0.9 * open - 0.6 * blast
      whip.to(Whip(98, 39, bend: 26, hook: 41, reach: 1.02), open)
      lash.to(Whip(54, 86, bend: 21, hook: 49, reach: 1.02), open)
      whip.to(Whip(154, 21, bend: -21, sweep: 5 * shake, hook: -30, reach: 0.95), blast)
      lash.to(Whip(159, 53, bend: -29, sweep: 6 * shake, hook: -30, reach: 0.95), blast)
      sprig.x += 25 * open - 41 * blast
    }

    // Pull every loop in and wrap both vines round the face like a scarf.
    mutating func bundle(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      let draw = smooth(t, 8, 49) * weight
      let peek = pulse(t, 86, 99, 113, 133) * weight
      let done = pulse(t, 141, 157, 163, 189) * weight
      path = .zero
      squat((0.95 * draw - 0.35 * peek) * (1 - 0.8 * done))
      puff += -0.06 * draw + 0.095 * done
      brow += 1.05 * draw - 0.9 * peek - 0.8 * done
      jowl -= 0.9 * draw
      bristle += -19 * draw + 37 * done
      lean += V(9 * draw - 8 * peek - 10 * done, 9 * sin(t * 0.07) * draw * (1 - peek), 0)
      whip.to(Whip(38, 34, bend: -61, sweep: -168, hook: -28, reach: 0.72), draw)
      lash.to(Whip(33, 57, bend: -57, sweep: -196, hook: 12, reach: 0.76), draw)
      whip.to(Whip(94, 23, bend: 27, hook: 35), done)
      lash.to(Whip(52, 81, bend: 31, hook: 45), done)
      sprig.x += -21 * draw + 33 * peek + 11 * done
      swell = 0.03 * draw
      wave = y
      crest = 1.2 - 2.4 * smooth(t, 45, 135)
    }

    // A growing fit. The bulge climbs three times, taller every time, and on
    // the last one it leaves the ground with its vines thrown wide.
    mutating func rouse(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age
      path = .zero
      wave = y
      for (i, a) in [Float(14), 53, 92].enumerated() {
        let big = 0.62 + 0.19 * Float(i)
        let dip = pulse(t, a, a + 9, a + 11, a + 19) * weight
        let up = pulse(t, a + 11, a + 21, a + 27, a + 41) * weight
        squat(0.62 * big * dip)
        body.y += 27 * big * up
        squash -= 0.075 * big * up
        lean.x += 8 * dip - 9 * big * up
        puff += 0.04 * big * up
        bristle += 23 * big * up
        if t >= a { crest = -1.4 + 2.8 * smooth(t, a + 6, a + 33) }
        swell += 0.12 * big * pulse(t, a + 3, a + 13, a + 25, a + 36) * weight
      }
      let jump = smooth(t, 104, 130)
      let air = bow(jump) * weight
      path.y = 0.23 * air
      tuck = max(tuck, 0.6 * smooth(air, 0.05, 0.4))
      kick -= SIMD2(17, 8) * air
      let rise = smooth(t, 17, 118) * (1 - smooth(t, 143, 187)) * weight
      let turnover = sin(t * 0.11)
      whip.to(Whip(66 + 31 * rise, 37, bend: 22 * turnover, sweep: 24 * turnover, hook: -41 + 60 * rise, reach: 0.92 + 0.1 * rise), rise)
      lash.to(Whip(23 + 34 * rise, 84, bend: -21 * turnover, sweep: -19 * turnover, hook: -47 + 71 * rise, reach: 0.92 + 0.1 * rise), rise)
      brow -= 0.7 * rise
      sprig.x += 23 * rise
      let land = pulse(t, 126, 132, 133, 145) * weight
      squash += 0.11 * land
      body.y -= 31 * land
    }

    // Lean over and stare. The loops creep and rustle round two fixed eyes,
    // in time with the rings that leave it.
    mutating func loom(_ beat: BattleBeat, _ near: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      let sink = pulse(t, 4, 27, 38, 58)
      let out = pulse(t, 50, 79, 137, 178)
      let rustle = sin(t * 1.1) * pulse(t, 66, 79, 111, 149)
      path = .zero
      path.z = 0.13 * out
      squat(0.7 * sink + 0.15 * out)
      step.step.z += 48 * out - 0.13 * 768 * out
      back.step.z -= 0.13 * 768 * out
      body.y += 21 * out
      body.z += 27 * out
      lean += V(-7 * sink + 21 * out, 1.7 * rustle, (-5 * sink + 6 * out) + 1.1 * rustle)
      puff += -0.04 * sink + 0.055 * out + 0.012 * rustle
      bristle += 29 * out + 5 * rustle
      brow += 0.75 * sink - 0.7 * out
      jowl += 0.8 * out + 0.25 * rustle
      let weave = sin(t * 0.093), after = sin(t * 0.093 - 1.2)
      whip.to(Whip(86, 33, bend: -43 + 22 * weave, sweep: 31 * after, hook: -66, reach: 0.95), out)
      lash.to(Whip(43, 79, bend: -26 - 22 * weave, sweep: -42 + 27 * after, hook: -57, reach: 0.95), out)
      sprig += V(17 * out, 0, 7 * rustle)
      wave = V(0, 0, 1)
      crest = -1.3 + 2.6 * (t * 0.027).truncatingRemainder(dividingBy: 1)
      swell = 0.065 * out
    }

    // Its own miss: the vines hit nothing, wrap round it and it staggers in
    // a circle. Someone else's: the ball leans one way, the boots skip after.
    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let rest = (whip, lash)
      let t = beat.age
      let load = pulse(t, 12, 38, 45, 62)
      let go = smooth(t, 45, 79), home = smooth(t, 98, 137)
      let out = go * (1 - home)
      let land = pulse(t, 77, 82, 85, 97) + pulse(t, 134, 139, 140, 144)
      path = attacking ? V(-0.1, 0, 0.66) * out : V(0.49, 0, -0.14) * out
      path.y = (attacking ? 0.16 : 0.2) * bow(go) + 0.15 * bow(home)
      let air = max(bow(go), bow(home))
      tuck = max(tuck, 0.6 * smooth(air, 0.05, 0.5))
      kick += attacking ? SIMD2(-17, 15) * air : SIMD2(9, 21) * air
      squat(0.7 * load + 0.35 * land)
      if attacking {
        let swing = smooth(t, 66, 79), wrap = pulse(t, 78, 95, 104, 134)
        lean += V(-13 * load + 25 * pulse(t, 66, 77, 84, 99), -24 * wrap, 13 * wrap)
        spin = 360 * smooth(t, 78, 121)
        whip.to(Whip(121, 14, bend: -110, hook: -61), smooth(t, 14, 42) * (1 - smooth(t, 121, 142)))
        lash.to(Whip(74, 77, bend: -40, hook: -80), smooth(t, 14, 42) * (1 - smooth(t, 121, 142)))
        whip.to(Whip(-4, 3, bend: -34, reach: 1.15), swing * (1 - smooth(t, 121, 142)))
        lash.to(Whip(2, 21, bend: -27, sweep: -30, reach: 1.15), swing * (1 - smooth(t, 121, 142)))
        whip.to(Whip(8, 37, bend: -34, sweep: 158, reach: 0.95), wrap)
        lash.to(Whip(-6, 81, bend: -11, sweep: 151, reach: 0.95), wrap)
        whip = Whip.mix(whip, rest.0, smooth(t, 119, 139))
        lash = Whip.mix(lash, rest.1, smooth(t, 119, 139))
        brow += 0.9 * wrap
      } else {
        lean += V(-5 * out, 13 * out, -23 * go * (1 - smooth(t, 78, 96)) + 14 * bow(home))
        body.x += 31 * bow(go)
        brow -= 0.7 * out
        bristle += 21 * out
      }
    }

    mutating func react(_ beat: BattleBeat, _ weight: Float, _ near: Float) {
      let h = beat.impact
      let t = h - collision(beat)
      path.y *= smooth(path.y, 0.022, 0.095)
      if beat.status { path = .zero }
      let ready = smooth(beat.performanceAge, 21, beat.ranged ? 76 : 98)
      let brace = ready * weight * (1 - smooth(t, -1, 3))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let quake = fear * sin(beat.age * 0.83)
      let dent = pulse(t, 0, 2, 4, 10)
      let burst = pulse(t, 2, 6, 9, 21)
      let ends = max(25, 33 - collision(beat))
      let sag = pulse(t, 13, 19, 20, ends)
      let alive: Float = beat.knockout ? 0 : 1
      let air = smooth(path.y, 0.03, 0.12)
      squat(0.36 * brace + 0.62 * fear + 0.4 * sag * alive)
      back.step.z -= 31 * brace
      tuck = max(tuck, 0.7 * air)
      kick += SIMD2(-31, -47) * (air + 0.4 * burst)
      // The blow pushes a hollow into the front of the ball. It comes back
      // out of the far side as a burst of loops.
      lean += V(6 * brace - 25 * dent - 13 * burst + 10 * sag * alive + 6 * fear, 5 * brace - 11 * burst + 4 * quake,
                -7 * burst + 2 * quake)
      body.z -= 35 * dent
      squash += 0.17 * dent - 0.10 * burst + 0.03 * fear
      puff += -0.035 * brace - 0.05 * fear + 0.085 * burst + 0.008 * quake
      wave = V(0, 0, -1)
      crest = -1.2 + 2.5 * smooth(t, 0, 16)
      swell = 0.15 * pulse(t, 0, 3, 12, 20)
      brow += 0.45 * brace + 0.95 * fear + 0.8 * dent - 0.5 * burst + 0.5 * sag * alive
      jowl += -0.5 * brace - 0.7 * fear + 0.9 * burst
      bristle += -11 * brace - 17 * fear + 57 * burst - 13 * sag * alive
      // Half a guard: one vine across the front, the other ready behind it.
      whip.to(Whip(49, 21, bend: -88, sweep: -47, hook: -19, reach: 0.82), 0.72 * max(brace, fear))
      lash.to(Whip(-52, 74, bend: 41, sweep: -139, hook: 14, reach: 0.78), 0.72 * max(brace, fear))
      whip.to(Whip(43, 17, bend: 27, hook: 31, reach: 1.05), max(dent, burst))
      lash.to(Whip(25, 47, bend: 23, hook: 29, reach: 1.05), max(dent, burst))
      whip.to(Whip(11, 27, bend: -61, hook: 0, reach: 0.95), 0.8 * sag * alive)
      lash.to(Whip(-9, 71, bend: -47, hook: 0, reach: 0.95), 0.8 * sag * alive)
      sprig.x += -27 * dent + 35 * burst - 41 * sag * alive - 15 * fear
      if beat.knockout {
        // Knocked onto its back like a dropped ball of wool. It rocks, the
        // boots point at the sky, and then every vine gives up at once.
        let over = smooth(t, 5, 19)
        let rock = pulse(t, 18, 23, 24, 30) - 0.55 * pulse(t, 27, 32, 33, 40)
        let quit = smooth(t, 23, 38)
        path.y *= 1 - over * (1 - smooth(h, 40, 58))
        path.y += 0.10 * bow(smooth(t, 3, 17))
        lean.x += (-97 + 15 * rock - lean.x) * over
        lean.z += (-13 * over)
        body.y += (-92 - body.y) * over
        squash += (0.05 + 0.09 * pulse(t, 15, 18, 20, 27) + 0.09 * quit - squash) * over
        puff += (0.045 * pulse(t, 15, 19, 21, 30) - 0.012 * quit - puff) * over
        tuck = max(tuck, smooth(t, 3, 10))
        kick += (SIMD2(-19 + 21 * quit - 14 * rock, 13 + 17 * quit + 11 * rock) - kick) * over
        limp = quit
        bristle += (21 * (1 - quit) - bristle) * over
        brow += (0.9 * quit - brow) * over
        whip.to(Whip(54, 160, bend: -20, hook: 22, reach: 1), over)
        lash.to(Whip(41, 112, bend: -25, hook: 20, reach: 1), over)
        whip.to(Whip(-21, 151, bend: 9, sweep: 118, reach: 0.94), quit)
        lash.to(Whip(-29, 98, bend: 21, sweep: -97, reach: 0.96), quit)
      }
    }

    // Skip, skip, and a full turn in the air with the vines flung out by
    // it. They wind round the ball on landing and it holds still, pleased.
    mutating func win(_ t: Float, held: Bool) {
      let load = pulse(t, 0, 10, 12, 18)
      let u = smooth(t, 13, 39)
      let jump = sin(.pi * u)
      let land = pulse(t, 36, 42, 43, 52)
      let proud = smooth(t, 43, 56) * (held ? 1 : 1 - smooth(t, 63, 80))
      let bob = held ? 0 : abs(sin((t - 46) * 0.23)) * pulse(t, 46, 53, 61, 74)
      path.y = 0.28 * jump
      spin += 360 * smooth(t, 14, 41)
      tuck = max(tuck, 0.65 * smooth(jump, 0.05, 0.5))
      kick += SIMD2(-22, 13) * jump
      squat(0.85 * load + 0.6 * land)
      squash += -0.08 * jump - 0.05 * proud
      body.y += 19 * proud + 13 * bob
      lean += V(9 * load - 11 * jump + 6 * land - 9 * proud, 7 * proud, 7 * proud - 5 * bob)
      puff += 0.05 * jump + 0.02 * land + 0.035 * proud
      bristle += 41 * jump + 13 * proud
      brow -= 0.9 * jump + 0.8 * proud
      whip.to(Whip(31, 41, bend: 21, sweep: 67, hook: 25, reach: 1.05), jump)
      lash.to(Whip(7, 85, bend: 15, sweep: 61, hook: 25, reach: 1.05), jump)
      let wag = sin(t * 0.27) * proud * (held ? 0.25 : 1)
      whip.to(Whip(91, 11 + 9 * wag, bend: 19, sweep: 27 * wag, hook: -77, reach: 0.95), proud)
      lash.to(Whip(54, 78, bend: 37, sweep: -21 * wag, hook: -91, reach: 0.95), proud)
      sprig += V(21 * jump + 17 * proud, 0, 13 * wag)
      wave = y
      crest = -1.3 + 2.6 * smooth(t, 46, 70)
      swell = 0.08 * proud
    }
  }

  private struct Ball {
    let heart: V
    var q: Q, at: V, stretch: V
    var path: V

    init(_ m: Motion, _ near: Float, _ heart: V) {
      self.heart = heart
      q = TangelaRig.turn(m.lean * V(1, near, near))
      at = heart + m.body * V(near, 1, 1) / 768
      let s = max(-0.2, min(0.36, m.squash))
      stretch = V(1 + 0.45 * s, 1 - s, 1 + 0.45 * s)
      path = m.path * V(near, 1, 1)
    }

    init(_ a: Ball, _ b: Ball, _ t: Float) {
      heart = a.heart
      q = simd_slerp(a.q, b.q, t)
      at = a.at + (b.at - a.at) * t
      stretch = a.stretch + (b.stretch - a.stretch) * t
      path = a.path + (b.path - a.path) * t
    }

    // Squash works upright in the world, whichever way the ball has rolled.
    func act(_ p: V) -> V { at + q.act(p - heart) * stretch }
    func lane(_ p: V) -> V { path + act(p) }

    func matrix(_ q: Q, _ pivot: V, to target: V) -> M {
      let r = simd_float3x3(q)
      var m = matrix_identity_float4x4
      for c in 0..<3 { m[c] = SIMD4(r[c] * stretch, 0) }
      let p = r * pivot * stretch
      m.columns.3 = SIMD4(target - p, 1)
      return m
    }
  }

  private static func place(_ pivot: V, _ q: Q, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func soft(_ v: V, _ limit: Float) -> V {
    let n = length(v)
    return n < 0.00001 ? .zero : v * (limit * tanh(n / limit) / n)
  }

  private static func boot(_ joints: [RescueJoint], _ i: Int, _ s: Float, _ foot: Foot, _ kick: Float,
                           _ tuck: Float, _ ball: Ball, _ near: Float, _ floor: Float, _ palette: inout [M]) {
    let hip = joints[i].pivot, pad = joints[i + 1].pivot
    let root = ball.act(hip)
    // Project the loaded boot about its ankle, including the reflected one.
    let boot = (i + 1)...(i + 1)
    var q = turn(V(foot.point, near * foot.fan, 0))
    var target = pad + foot.step * V(near, 1, 1) / 768
    target.y =
      foot.step.y / 768
      + joints.surface.reach(boot, from: pad, toward: q.inverse.act(-y), or: pad.y)
    if tuck > 0 {
      // Off the ground the short leg folds up against the ball.
      let swing = ball.q * Q(angle: kick * rad, axis: x)
      let hang = root + swing.act(pad - hip) * 0.93
      target += (hang - target) * tuck
      q = simd_slerp(q, swing, tuck)
      // Halfway down, a tipped sole must not dig into the turf.
      let depth = joints.surface.reach(boot, from: pad, toward: q.inverse.act(-y), or: pad.y)
      target.y = max(target.y, floor + depth)
    }
    palette[i + 1] = place(pad, q, at: target)
    let bone = pad - hip, line = target - root
    let axis = normalize(bone)
    let k = min(1.6, max(0.3, length(line) / length(bone)))
    let wide = min(1.2, max(0.88, 1 / sqrt(k)))
    let r = simd_float3x3(Q(from: axis, to: length(line) > 0.001 ? normalize(line) : axis)
      * Q(angle: 0.5 * near * foot.fan * rad, axis: y))
    var squash = matrix_identity_float3x3 * wide
    for c in 0..<3 { squash[c] += axis * (axis[c] * (k - wide)) }
    let n = r * squash
    var m = matrix_identity_float4x4
    for c in 0..<3 { m[c] = SIMD4(n[c], 0) }
    m.columns.3 = SIMD4(root - n * hip, 1)
    palette[i] = m
  }

  private static func pose(_ joints: [RescueJoint], _ past: [Motion], _ near: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    let m = past[0]
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    let floor = -m.path.y
    let heart = joints[0].pivot
    let trail = past.map { Ball($0, near, heart) }
    let ball = trail[0]
    palette[0] = ball.matrix(ball.q, heart, to: ball.at)

    // Read the recent past at any number of ticks.
    func then(_ ticks: Float) -> (Int, Float) {
      let s = min(Float(samples - 1) - 0.001, max(0, ticks / Float(lagTicks)))
      return (Int(s), s - Float(Int(s)))
    }
    func was(_ ticks: Float) -> Ball {
      let (i, f) = then(ticks)
      return Ball(trail[i], trail[i + 1], f)
    }

    boot(joints, near > 0 ? 1 : 3, near, m.step, m.kick.x, m.tuck, ball, near, floor, &palette)
    boot(joints, near > 0 ? 3 : 1, -near, m.back, m.kick.y, m.tuck, ball, near, floor, &palette)

    // Locks are springs on the ball. They trail its motion through the lane.
    for i in locks {
      let p = joints[i].pivot
      let out = normalize((p - heart) * V(1, 1.18, 1))
      let here = ball.lane(p)
      let slow = was(3), slower = was(8)
      var drag = 0.62 * (slow.lane(p) - here) + 0.17 * (slower.lane(p) - slow.lane(p))
      drag = soft(drag, 0.10)
      // Never push a loop through the ball. Let it slide round instead.
      let normal = ball.q.act(out)
      let into = min(0, dot(drag, normal) + 0.035)
      drag -= normal * into
      let d = dot(out, m.wave) - m.crest
      var push = m.puff + m.swell * exp(-d * d / 0.09)
      var slide = V.zero
      switch i {
      case 42, 43, 44:                             // brow
        slide = V(0, -0.105 * m.brow, 0.012 * abs(m.brow))
        if i == 43 { slide *= 0.6 }
        push += 0.012 * max(0, -m.brow)
      case 45, 46, 47:                             // beard
        slide = V(0, -0.05 * m.jowl, 0.02 * max(0, m.jowl))
      default: break
      }
      // A tangle on the ground spreads. Loops under the ball stop at the turf.
      let sag = m.limp * V(normal.x, -0.7, normal.z) * 0.055
      var target = ball.act(p) + drag + normal * push + ball.q.act(slide) + sag
      target.y = max(target.y, floor + 0.13 + (0.1 + 0.14 * min(1, 2 * m.tuck)) * max(0, -normal.y))
      let q = simd_slerp(ball.q, was(4.5).q, 0.55)
      palette[i] = ball.matrix(q, p, to: target)
    }

    for (c, (first, count)) in chains.enumerated() {
      let pivots = (0..<count).map { joints[first + $0].pivot }
      var at = ball.act(pivots[0])
      var frame = ball.q
      var frames = [ball.q], places = [at]
      let long = c < 2
      for k in 0..<(count - 1) {
        let u = Float(k) / Float(count - 2 > 0 ? count - 2 : 1)
        let bone = pivots[k + 1] - pivots[k]
        let size = length(bone)
        // Follow the ball from further back toward the tip.
        let lag = long ? 1.5 + 1.05 * Float(k) : 2 + 2.4 * Float(k)
        let a = was(lag), b = was(lag + 2)
        let old = a.q
        var way = old.act(bone / size)
        let blow = a.lane(pivots[k]) - b.lane(pivots[k])
        let loose: Float = long ? 0.25 + 0.75 * u : 0.4 + 0.6 * u
        way += soft(blow * -5.5, 0.95) * loose
        let away = old.act(normalize(pivots[k + 1] - heart))
        if !long {
          // Shorter vines hinge away from the ball where they are rooted.
          let lift = (m.bristle + (c == 2 ? m.sprig.x : 0)) * rad
          way += away * (0.95 * sin(min(1.3, max(-0.5, lift))) * (0.55 + 0.45 * u))
          if c == 2 { way += ball.q.act(x) * (sin(m.sprig.z * rad) * near) }
        } else {
          way += away * (0.45 * sin(min(1.2, max(-0.4, m.bristle * rad))) * u)
        }
        way = normalize(way)
        var stretch: Float = 1
        if long {
          let (i, f) = then(0.56 * Float(k))
          let pen = c == 0 ? Whip.mix(past[i].lash, past[i + 1].lash, f)
            : Whip.mix(past[i].whip, past[i + 1].whip, f)
          if pen.hold > 0.001 {
            let up = (pen.aim.x + pen.bend.x * u + pen.hook * u * u * u) * rad
            let side = (pen.aim.y + pen.bend.y * u) * rad
            let drawn = V(sin(side) * cos(up), sin(up), cos(side) * cos(up))
            // The root keeps some of its old direction, like a real shoot.
            let part = pen.hold * (k == 0 ? 0.52 : k == 1 ? 0.84 : 1)
            // Whips are drawn in the lane, but still ride on the ball.
            let drift = simd_slerp(Q(angle: 0, axis: y), a.q, 0.3)
            let want = normalize(drift.act(drawn) + soft(blow * -3, 0.5) * u)
            let turn = Q(from: way, to: want)
            way = simd_slerp(Q(angle: 0, axis: y), turn, part).act(way)
            stretch += (pen.reach - 1) * pen.hold
          }
        }
        if m.limp > 0 {
          way = normalize(way + V(way.x * 0.5, -1.5, way.z * 0.5) * (m.limp * (0.5 + 0.5 * u)))
        }
        // Lie along the grass instead of going through it.
        let reach = size * stretch
        let clear = floor + 0.075 - 0.03 * u * (1 - m.limp) + 0.04 * m.limp
        let need = min(0.97, (clear - at.y) / reach)
        if way.y < need {
          var flat = V(way.x, 0, way.z)
          flat = length_squared(flat) > 0.0004 ? normalize(flat) : normalize(V(away.x, 0, away.z + 0.01))
          way = normalize(flat * sqrt(max(0, 1 - need * need)) + y * need)
        }
        let next = Q(from: normalize(frame.act(bone / size)), to: way) * frame
        frame = next.normalized
        at += way * reach
        frames.append(frame)
        places.append(at)
      }
      for k in 0..<count {
        // A node turns half way between the links on either side of it.
        let q = k == 0 ? simd_slerp(ball.q, frames[1], 0.4)
          : k == count - 1 ? frames[k] : simd_slerp(frames[k], frames[k + 1], 0.5)
        palette[first + k] = place(pivots[k], q, at: places[k])
      }
    }
    var stage = M(undo * Q(angle: near * m.spin * rad, axis: y))
    stage.columns.3 = SIMD4(undo.act(offset), 1)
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

  // Everything is a pure function of the clocks. Wind each of them back to
  // find where the tangle is coming from.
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
      let end: Float = b.knockout ? (b.move == .absorb ? 134 : 89) : b.move == .absorb ? 134 : 40
      // Judged on the live clock, so the idle fades in evenly along a vine.
      let live = current ?? b
      let rest = b.missed ? live.resolve : smooth(live.impact, end - 14, end - 1)
      busy = max(busy, active * (1 - rest))
    } else if event.inBattle && current == nil && entry >= -30 {
      busy = max(busy, 1 - smooth(entry, 38, 62))
    }
    var m = Motion(frame, 1 - busy, near)
    var stage = Pose(position: .zero, yaw: 0)
    if let b = beat {
      let attacking = b.side == -near
      b.apply(&stage, actor: -near)
      if !attacking {
        m.path = V(dot(stage.position, SIMD2(0.6, 0.8)), stage.lift,
                   dot(stage.position, SIMD2(0.8, -0.6)) * -near)
      }
      if b.missed {
        m.miss(b, attacking)
      } else if !attacking {
        m.react(b, weight, near)
      } else {
        switch b.move {
        case .absorb, .megaDrain, .gigaDrain: m.drink(b, weight)
        case .solarBeam, .hyperBeam: m.bloom(b, weight)
        case .flail, .outrage: m.thrash(b, weight)
        case .tackle, .headbutt, .doubleEdge, .quickAttack, .strength, .rollout, .rapidSpin, .dig, .flameWheel:
          m.bowl(b, weight)
        case .vineWhip: m.root(b, weight)
        case .protect, .reflect, .lightScreen, .harden, .defenseCurl, .substitute, .amnesia, .rest, .recover:
          m.bundle(b, weight)
        default:
          if b.targetsSelf { m.rouse(b, weight) }
          else if b.status { m.loom(b, near) }
          else if b.ranged { m.cast(b, weight) }
          else { m.flog(b, weight) }
        }
        if b.knockout && (!hero || event.finish == nil) && b.impact > 42 {
          m.win(min(81, (b.impact - 42) * 1.7), held: held)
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
    guard joints.count == 60, joints[0].name == "Ball", joints[4].name == "RBoot",
      joints[15].name == "Whip0", joints[41].name == "Drip1", joints[59].name == "Rump"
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
