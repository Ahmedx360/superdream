import simd

// A wind chime that happens to be alive. It hangs from its own gold crown,
// so the bell swings like a clapper about a point above its head and rings
// when anything touches it. It has no feet: the ribbon does the acting, and
// each link of it replays where the throat was a few ticks ago.
// Author in packed 1/768 units and degrees. Bearings are mirrored with the
// battle side, positive X is the side nearer to the camera.
enum ChimechoRig {
  private typealias V = SIMD3<Float>
  private typealias Q = simd_quatf
  private typealias M = simd_float4x4
  private static let x = V(1, 0, 0), y = V(0, 1, 0), z = V(0, 0, 1)
  private static let rad = Float.pi / 180
  private static let lagTicks = 2, samples = 14
  private static let sash = 16..<27, hems = 27..<29
  // Bow at the top of the crown, and the middle of the bell.
  private static let hook = V(-5, 1010, 3) / 768, heart = V(-5, 782, 11) / 768

  private static func turn(_ a: V) -> Q {
    Q(angle: a.y * rad, axis: y) * Q(angle: a.x * rad, axis: x) * Q(angle: a.z * rad, axis: z)
  }

  private static func pulse(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  private static func bow(_ t: Float) -> Float { 4 * t * (1 - t) }

  // A struck pendulum: one push, then it gives the energy back.
  private static func sway(_ t: Float, _ rate: Float, _ loss: Float) -> Float {
    t <= 0 ? 0 : sin(t * rate) * exp(-t * loss)
  }

  // The ribbon as a drawn curve. Zero hangs straight down, 90 points ahead,
  // 180 straight up. Slant is the same thing toward the near side.
  private struct Curl {
    var hold: Float = 0
    var root: Float = 0, tip: Float = 0, hook: Float = 0
    var slant: Float = 0, sweep: Float = 0, twist: Float = 0

    init(_ root: Float = 0, _ tip: Float = 0, hook: Float = 0, slant: Float = 0, sweep: Float = 0, twist: Float = 0) {
      self.root = root
      self.tip = tip
      self.hook = hook
      self.slant = slant
      self.sweep = sweep
      self.twist = twist
    }

    mutating func to(_ o: Curl, _ t: Float) {
      guard t > 0 else { return }
      let part = hold < 0.001 ? 1 : t
      root += (o.root - root) * part
      tip += (o.tip - tip) * part
      hook += (o.hook - hook) * part
      slant += (o.slant - slant) * part
      sweep += (o.sweep - sweep) * part
      twist += (o.twist - twist) * part
      hold += (1 - hold) * t
    }

    static func mix(_ a: Curl, _ b: Curl, _ t: Float) -> Curl {
      var c = a.hold < 0.001 ? b : a
      if a.hold >= 0.001 && b.hold >= 0.001 {
        c.root += (b.root - a.root) * t
        c.tip += (b.tip - a.tip) * t
        c.hook += (b.hook - a.hook) * t
        c.slant += (b.slant - a.slant) * t
        c.sweep += (b.sweep - a.sweep) * t
        c.twist += (b.twist - a.twist) * t
      }
      c.hold = a.hold + (b.hold - a.hold) * t
      return c
    }
  }

  private struct Arm {
    var lift: Float = 0, reach: Float = 0
  }

  private struct Motion {
    // Tiles along the lane, and the height of the hem over the grass.
    var path = V(0, 0.13, 0)
    var lean = V.zero, spin: Float = 0
    // 1 swings from the crown, 0 turns about the middle of the bell.
    var hang: Float = 1
    var squash: Float = 0
    // The shiver of a struck bell and the crown answering it.
    var ring: Float = 0, crown = SIMD2<Float>.zero
    var jaw: Float = 0.13, smile: Float = 0
    var lid: Float = 0, brow: Float = 0, joy = false, wide: Float = 0
    var near = Arm(), far = Arm(), nub: Float = 0
    var curl = Curl()
    // Air moving past the ribbon, near side positive, and how rough it is.
    var wind = V.zero, ruffle: Float = 0
    var limp: Float = 0

    init(_ frame: Int, _ free: Float) {
      let t = Float(((frame % 640) + 640) % 640)
      let f = Float(frame)
      // It never quite hangs still, but the drift has no steady beat.
      let drift = sin(f * 0.021 + 0.8 * sin(f * 0.0083))
      path.y += 0.017 * drift
      lean.z += 1.6 * sin(f * 0.0173 + 0.6)
      ruffle = 0.2 + 0.1 * drift
      guard free > 0 else { return }
      // A breeze comes through from the far side. The bell gives way, the
      // ribbon streams, and on the way back it chimes with its eyes shut.
      let gust = pulse(t, 38, 84, 118, 164) * free
      wind.x += 0.62 * gust
      wind.z -= 0.16 * gust
      ruffle += 0.95 * gust
      lean.z -= 9 * gust
      path.x += 0.045 * gust
      far.lift += 26 * gust
      near.lift -= 9 * gust
      let first = t - 148
      lean.z += 15 * sway(first, 0.105, 0.021) * free
      strike(first - 6, 1.1 * free)
      strike(first - 38, 0.65 * free)
      let sing = pulse(t, 146, 156, 206, 236) * free
      jaw += 0.62 * pulse(t, 150, 157, 168, 180) * free + 0.44 * pulse(t, 183, 189, 199, 214) * free
      smile += 0.8 * sing
      if sing > 0 { joy = true }
      lid = max(lid, pulse(t, 148, 153, 214, 222) * free)
      nub += 14 * sway(first, 0.21, 0.017) * free
      // Something moved. It turns all the way round to look, ribbon after.
      let look = pulse(t, 262, 278, 318, 337) * free
      let other = pulse(t, 334, 352, 384, 402) * free
      lean += V(5 * look - 3 * other, 31 * look - 25 * other, 7 * look - 8 * other)
      path.y += 0.02 * look
      wide += 0.6 * pulse(t, 264, 270, 292, 310) * free
      near.reach += 15 * look
      far.reach += 17 * other
      // One pirouette, for the pleasure of the ribbon.
      let dip = pulse(t, 424, 436, 438, 449) * free
      let rise = pulse(t, 438, 457, 486, 517) * free
      spin += 360 * smooth(t, 441, 492)
      path.y += -0.055 * dip + 0.105 * rise
      lean.x += 6 * dip - 5 * rise
      near.lift += -17 * dip + 47 * rise
      far.lift += -17 * dip + 47 * rise
      smile += 0.7 * rise
      jaw += 0.3 * rise
      strike(t - 494, 0.55 * free)
      // Nearly asleep. The bell sinks by its own weight, then catches itself.
      let doze = pulse(t, 540, 594, 603, 609) * free
      let start = pulse(t, 603, 609, 614, 634) * free
      path.y -= 0.06 * doze
      lean += V(13 * doze - 8 * start, 0, 5 * doze)
      lid = max(lid, 0.93 * doze)
      jaw += -0.08 * doze + 0.2 * start
      near.lift += -13 * doze + 23 * start
      far.lift += -13 * doze + 23 * start
      wide += start
      path.y += 0.045 * start
      strike(t - 606, 0.5 * free)
      // Blinks, one of them double.
      for a in [Float(12), 104, 251, 329, 408, 417, 524] {
        lid = max(lid, pulse(t, a, a + 3, a + 4, a + 9) * free)
      }
    }

    // Hand over from idling to acting and back. A half finished pirouette is
    // completed or taken back, whichever is shorter.
    static func mix(_ a: Motion, _ b: Motion, _ t: Float) -> Motion {
      var c = b
      func f(_ p: Float, _ q: Float) -> Float { p + (q - p) * t }
      c.path = a.path + (b.path - a.path) * t
      c.lean = a.lean + (b.lean - a.lean) * t
      c.spin = f(a.spin, (a.spin / 360).rounded() * 360) + b.spin
      c.hang = f(a.hang, b.hang)
      c.squash = f(a.squash, b.squash)
      c.ring = f(a.ring, b.ring)
      c.crown = a.crown + (b.crown - a.crown) * t
      c.jaw = f(a.jaw, b.jaw)
      c.smile = f(a.smile, b.smile)
      c.lid = f(a.lid, b.lid)
      c.brow = f(a.brow, b.brow)
      c.wide = f(a.wide, b.wide)
      c.joy = t < 0.5 ? a.joy : b.joy
      c.near = Arm(lift: f(a.near.lift, b.near.lift), reach: f(a.near.reach, b.near.reach))
      c.far = Arm(lift: f(a.far.lift, b.far.lift), reach: f(a.far.reach, b.far.reach))
      c.nub = f(a.nub, b.nub)
      c.curl = Curl.mix(a.curl, b.curl, t)
      c.wind = a.wind + (b.wind - a.wind) * t
      c.ruffle = f(a.ruffle, b.ruffle)
      c.limp = f(a.limp, b.limp)
      return c
    }

    // Metal on metal: too fast to follow, and gone in half a second.
    mutating func strike(_ t: Float, _ force: Float) {
      guard t > 0, t < 70 else { return }
      let fade = exp(-t * 0.072) * force
      ring += fade * sin(t * 1.55)
      crown += SIMD2(9 * sin(t * 0.83), -13 * sin(t * 0.61 + 0.3)) * fade
    }

    // The ball bursts overhead. It drops out spinning with the ribbon wound
    // up, brakes on the air, and the ribbon unrolls past it and snaps tight.
    mutating func enter(_ t: Float) {
      let high = 1 - smooth(t, 8, 31)
      let under = pulse(t, 23, 33, 34, 50)
      let wound = 1 - smooth(t, 24, 42)
      path.y += 0.56 * high - 0.075 * under
      spin -= 540 * (1 - smooth(t, 4, 44))
      squash += -0.09 * pulse(t, 6, 14, 20, 29) + 0.14 * pulse(t, 28, 33, 35, 45)
      lean += V(-9 * high + 12 * under, 0, 9 * sway(t - 42, 0.17, 0.045))
      curl.to(Curl(35, 330, hook: 110, twist: 120), wound)
      lid = max(lid, 1 - smooth(t, 27, 34))
      jaw += 0.85 * pulse(t, 41, 47, 58, 72)
      smile += pulse(t, 41, 50, 64, 82)
      near.lift += 58 * under - 25 * high
      far.lift += 58 * under - 25 * high
      ruffle += 0.8 * high
      strike(t - 41, 1.5)
    }

    // Pull back up the arc like the hammer of a gong, crown to the target.
    mutating func ram(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(5, collision(beat))
      let hard = beat.move == .doubleEdge || beat.move == .strength || beat.move == .facade
      let ends: Float = 33
      let hold = weight * (1 - smooth(tick, 0, 4))
      let nod = pulse(t, 6, 22, 28, 44) * hold
      let back = smooth(t, 34, 92) * hold
      let brink = smooth(t, 92, 142) * hold
      let go = struck ? smooth(tick, 0, hit) : 0
      let ret = struck ? smooth(tick, hit + 2, ends) : 0
      let fly = go * (1 - ret)
      let tremble = sin(t * 0.77) * brink
      path = V(0, 0.13 + 0.10 * nod + 0.29 * back + 0.05 * brink, -0.42 * back - 0.09 * brink)
      path.z += 1.98 * fly
      path.y += -0.27 * fly - 0.16 * bow(go) + 0.41 * bow(ret)
      hang = 1 - max(back, max(fly, bow(ret)))
      lean = V(17 * nod - 37 * back - 9 * brink + 81 * fly - 47 * bow(ret), 0, 2.2 * tremble)
      if hard { spin += 360 * go }
      squash += 0.05 * back - 0.10 * bow(go) + 0.2 * pulse(tick, hit - 1, hit + 1, hit + 2, hit + 8) * go
      curl.to(Curl(-31, 74, hook: 47, sweep: 8 * tremble), back)
      ruffle += 1.1 * fly
      strike(tick - hit, struck ? (hard ? 2.4 : 1.8) : 0)
      lid = max(lid, 0.42 * back, pulse(tick, 0, 3, hit + 5, hit + 13))
      brow += back
      joy = false
      jaw = 0.13 - 0.12 * back + 0.72 * pulse(tick, hit, hit + 3, hit + 9, hit + 19)
      smile -= 0.7 * back
      near.lift += 20 * nod - 41 * back - 25 * fly + 66 * bow(ret)
      far.lift += 20 * nod - 41 * back - 25 * fly + 66 * bow(ret)
      near.reach -= 26 * fly
      far.reach -= 26 * fly
      nub += -21 * back + 37 * bow(ret)
      let level = struck ? tick - ends : 0
      lean.x += 13 * sway(level, 0.19, 0.075)
    }

    // The ribbon is the only limb with any reach. Float in, throw the bell
    // over backward and let the hem crack out from underneath.
    mutating func lash(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hit = max(5, collision(beat))
      let ends: Float = 34
      let hold = weight * (1 - smooth(tick, 0, 4))
      let gather = pulse(t, 4, 24, 32, 54) * hold
      let near1 = smooth(t, 36, 96)
      let wind1 = smooth(t, 58, 118) * hold
      let go = struck ? smooth(tick, 0, hit) : 0
      let ret = struck ? smooth(tick, hit + 5, ends) : 0
      let ease = struck ? 1 - ret : weight
      let snap = go * (1 - smooth(tick, hit + 6, hit + 19))
      path = V(0.03 * wind1, 0.13 + 0.06 * near1 * ease + 0.11 * wind1 + 0.17 * snap + 0.12 * bow(ret),
               0.5 * near1 * ease + 0.77 * go * (1 - ret))
      hang = 1 - 0.7 * max(snap, wind1)
      lean = V(9 * gather + 24 * wind1 - 41 * snap + 8 * bow(ret), -33 * wind1 + 17 * snap, -11 * wind1 + 7 * snap)
      let waver = sin(t * 0.093) * wind1
      curl.to(Curl(22, -35, hook: -22), gather)
      curl.to(Curl(-52, -139, hook: -48 + 13 * waver, slant: 9 * waver, twist: 21 * waver), wind1)
      curl.to(Curl(71, 96, hook: 13, slant: -4, twist: -9), go)
      curl.to(Curl(38, -24, hook: -46), struck ? smooth(tick, hit + 7, hit + 17) : 0)
      curl.hold *= struck ? 1 - smooth(tick, 27, 39) : 1
      strike(tick - hit, struck ? 0.9 : 0)
      lid = max(lid, 0.38 * wind1)
      brow += wind1 + 0.5 * snap
      jaw = 0.13 + 0.7 * snap - 0.08 * wind1
      smile += -0.5 * wind1 + 0.6 * bow(ret)
      near.lift += 21 * gather - 28 * wind1 + 71 * snap
      far.lift += 21 * gather + 33 * wind1 + 58 * snap
      nub -= 24 * snap
      squash += 0.05 * gather - 0.07 * snap
    }

    // Astonish. Hide behind its own ribbon, then be suddenly enormous.
    mutating func startle(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, tick = beat.contact ?? 0
      let struck = beat.contact != nil
      let hold = weight * (1 - smooth(tick, 0, 3))
      let creep = smooth(t, 8, 66) * hold
      let peek = pulse(t, 74, 84, 100, 112) * hold
      let boo = struck ? pulse(tick, 0, 4, 17, 34) : 0
      let ease = struck ? 1 - smooth(tick, 17, 38) : weight
      path = V(0, 0.13 - 0.05 * creep + 0.26 * boo, 1.02 * smooth(t, 26, 96) * ease + 0.42 * boo)
      hang = 1 - boo
      lean = V(17 * creep - 9 * peek - 21 * boo, 13 * peek, 9 * peek)
      squash += 0.13 * creep - 0.15 * boo
      curl.to(Curl(63, 168, hook: 31), creep)
      curl.to(Curl(-13, -58, hook: -75, twist: 32), boo)
      curl.hold *= struck ? 1 - smooth(tick, 24, 38) : 1
      lid = max(lid, 0.9 * creep * (1 - peek) * (1 - boo))
      wide += 1.3 * boo + 0.4 * peek
      jaw = 0.13 - 0.12 * creep + 1.05 * boo
      near.lift += -33 * creep + 96 * boo
      far.lift += -33 * creep + 96 * boo
      ring += 0.9 * boo * sin(tick * 1.4)
      crown += SIMD2(9 * sin(tick * 1.1), 11 * sin(tick * 0.9)) * boo
      ruffle += 1.3 * boo
    }

    // Its real voice. A breath, then the whole bell is swung three times by
    // the ribbon and each swing is a note.
    mutating func chime(_ beat: BattleBeat, _ weight: Float) {
      let whole = beat.status
      let t = whole ? beat.age * (215 / beat.statusDuration) : beat.performanceAge
      let hold = weight * (whole ? 1 : 1 - smooth(beat.impact, 6, 26))
      let breath = pulse(t, 5, 40, 52, 65) * hold
      path = V(0, 0.13 + 0.075 * breath, -0.09 * breath)
      lean = V(-15 * breath, 0, 0)
      squash = -0.075 * breath
      near.lift += 27 * breath
      far.lift += 27 * breath
      lid = max(lid, 0.8 * breath)
      jaw = 0.13 + 0.16 * breath
      for (i, a) in [Float(56), 91, 126].enumerated() {
        let s: Float = i & 1 == 0 ? 1 : -1
        let big = 0.8 + 0.13 * Float(i)
        let toll = pulse(t, a, a + 11, a + 17, a + 37) * hold
        lean.z += 23 * s * big * toll
        lean.x += 9 * toll
        path.x += 0.075 * s * big * toll
        path.z += 0.10 * big * toll
        jaw += 0.83 * big * pulse(t, a + 5, a + 11, a + 20, a + 34) * hold
        strike(t - a - 11, 1.45 * big * hold)
        curl.to(Curl(-17, 21, slant: -20 * s, sweep: -38 * s, twist: 41 * s), 0.8 * toll)
        near.lift += (s > 0 ? 49 : -13) * toll
        far.lift += (s > 0 ? -13 : 49) * toll
        nub += 19 * s * toll
      }
      let sing = pulse(t, 60, 68, 158, 178) * hold
      if sing > 0 { joy = beat.move != .screech && beat.move != .roar }
      lid = max(lid, joy ? sing : 0.35 * sing)
      brow += joy ? 0 : sing
      smile += joy ? 0.7 * sing : -0.5 * sing
      ruffle += 0.7 * sing
    }

    // Psychic work is done by winding. The ribbon climbs into a spiral over
    // its back, the bell hardly moves, and letting go of it is the blow.
    mutating func conjure(_ beat: BattleBeat, _ weight: Float) {
      let status = beat.status
      let t = status ? beat.age * (230 / beat.statusDuration) : beat.age
      let h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 6))
      let shut = pulse(t, 6, 22, 34, 48) * hold
      let climb = smooth(t, 24, 84) * hold
      let sink = pulse(t, 2, 17, 24, 44) * hold
      let fire = status ? pulse(t, 118, 130, 146, 174) * weight : pulse(h, 0, 5, 14, 31)
      let slow = sin(t * 0.058), late = sin(t * 0.058 - 1.1)
      path = V(0.03 * late * climb, 0.13 - 0.045 * sink + 0.21 * climb + 0.018 * slow * climb,
               -0.14 * climb + 0.33 * fire)
      lean = V(11 * sink - 8 * climb + 27 * fire, 7 * slow * climb, 5 * late * climb)
      curl.to(Curl(14, 48), sink)
      curl.to(Curl(-42, -248, hook: -64 + 19 * slow, slant: 7 * late, sweep: 15 * slow, twist: 34 * late), climb)
      curl.to(Curl(63, 83, hook: 28, twist: 33), fire)
      curl.hold *= status ? 1 - smooth(t, 172, 204) * (1 - weight) : 1 - smooth(h, 21, 37)
      lid = max(lid, shut, 0.44 * climb)
      brow += climb
      wide += 1.1 * fire
      jaw = 0.13 - 0.1 * climb + 0.62 * fire
      smile -= 0.35 * climb
      near.lift += 39 * climb + 6 * slow * climb + 34 * fire
      far.lift += 39 * climb - 6 * slow * climb + 34 * fire
      near.reach += 31 * fire
      far.reach += 31 * fire
      crown += SIMD2(3.5 * slow, 5 * late) * climb
      strike(status ? t - 124 : h - 1, 1.2)
      // Hold the shiver just under a note the whole time.
      ring += 0.16 * sin(t * 1.3) * climb
      ruffle += 0.4 * climb
    }

    // Anything that has to be thrown is thrown out of an open bell.
    mutating func cast(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.performanceAge, h = beat.impact
      let hold = weight * (1 - smooth(h, 0, 5))
      let load = pulse(t, 4, 30, 44, 70) * hold
      let brim = smooth(t, 48, 104) * hold
      let fire = pulse(h, 0, 4, 12, 29)
      let hum = sin(t * 0.9) * brim
      path = V(0, 0.13 - 0.05 * load + 0.12 * brim, -0.07 * load - 0.17 * brim + 0.10 * fire - 0.13 * pulse(h, 9, 17, 19, 34))
      hang = 1 - 0.5 * brim
      lean = V(12 * load - 23 * brim + 22 * fire, 0, 1.3 * hum)
      squash += 0.07 * load - 0.05 * brim + 0.11 * fire
      ring += 0.3 * hum
      curl.to(Curl(33, 112, hook: 52), load)
      curl.to(Curl(-31, -66, hook: -57, slant: 5 * sin(t * 0.07), twist: 17 * sin(t * 0.051)), brim)
      curl.to(Curl(-56, -84, hook: 8), fire)
      curl.hold *= 1 - smooth(h, 21, 37)
      lid = max(lid, 0.85 * load, 0.4 * brim)
      brow += brim
      jaw = 0.13 + 0.38 * brim + 0.79 * fire
      near.lift += -22 * load + 43 * brim - 31 * fire
      far.lift += -22 * load + 43 * brim - 31 * fire
      near.reach -= 27 * fire
      far.reach -= 27 * fire
      nub += 21 * brim
      ruffle += 0.4 * brim + 1.2 * fire
      strike(h - 1, 1.1)
    }

    // Draw the ribbon round itself, hang there and hum. Rest goes all the
    // way down and settles the bell into its own ribbon.
    mutating func compose(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      let sleep = beat.move == .rest
      let guarded = beat.move == .protect || beat.move == .reflect || beat.move == .lightScreen
        || beat.move == .harden || beat.move == .defenseCurl
      let draw = smooth(t, 8, 58) * weight
      let bloom = pulse(t, 118, 134, 152, 184) * weight * (sleep ? 0 : 1)
      let hum = sin(t * 0.073)
      let down: Float = sleep ? 0.61 * smooth(t, 30, 92) * weight : 0
      path = V(0, 0.13 + (sleep ? 0 : 0.09) * draw + 0.012 * hum * draw + 0.05 * bloom - down, 0)
      lean = V(9 * draw - 13 * bloom, 0, (sleep ? 9 : 4) * hum * draw * (1 - bloom))
      if sleep { lean.z += 11 * draw }
      let coil = guarded ? Curl(51, 173, hook: 66, twist: 9 * hum) : Curl(-28, 157, hook: 121, sweep: 7 * hum, twist: 31 * hum)
      curl.to(coil, draw * (sleep ? 1 - smooth(t, 26, 70) : 1))
      curl.to(Curl(-20, -47, hook: -44, twist: 24), bloom)
      curl.hold *= 1 - smooth(t, 172, 204)
      if !guarded { joy = true }
      lid = max(lid, guarded ? 0.6 * draw * (1 - bloom) : draw * (1 - (sleep ? 0 : smooth(t, 178, 196))))
      jaw = 0.13 - 0.05 * draw + 0.66 * bloom + (sleep ? 0.14 * max(0, hum) * draw : 0)
      smile += 0.7 * draw
      near.lift += -21 * draw + 77 * bloom
      far.lift += -21 * draw + 77 * bloom
      near.reach += 25 * draw * (1 - bloom)
      far.reach += 25 * draw * (1 - bloom)
      strike(t - 122, sleep ? 0 : 1.1 * weight)
      squash += (sleep ? 0.06 : 0) * draw
      brow += guarded ? 0.6 * draw : 0
    }

    // A yawn that starts at the hem.
    mutating func yawn(_ beat: BattleBeat, _ weight: Float) {
      let t = beat.age * (215 / beat.statusDuration)
      let sag = pulse(t, 4, 34, 44, 66) * weight
      let gape = pulse(t, 46, 87, 124, 152) * weight
      let after = pulse(t, 146, 166, 180, 206) * weight
      path = V(0, 0.13 - 0.05 * sag + 0.085 * gape - 0.045 * after, 0.13 * gape)
      lean = V(12 * sag - 21 * gape + 11 * after, 0, 6 * sag - 8 * gape + 9 * after)
      squash += 0.04 * sag - 0.10 * gape + 0.04 * after
      curl.to(Curl(19, 57, hook: 45), sag)
      curl.to(Curl(-13, -49, hook: -89), gape)
      curl.to(Curl(5, 12), after)
      curl.hold *= 1 - smooth(t, 178, 206)
      lid = max(lid, 0.6 * sag, gape, 0.55 * after)
      jaw = 0.13 + 0.99 * gape
      smile -= 0.4 * gape
      near.lift += 66 * gape - 13 * sag
      far.lift += 45 * gape - 13 * sag
    }

    mutating func miss(_ beat: BattleBeat, _ attacking: Bool) {
      let t = beat.age
      let load = pulse(t, 12, 38, 45, 62)
      let go = smooth(t, 45, 79), home = smooth(t, 98, 140)
      let out = go * (1 - home)
      hang = 1 - out
      if attacking {
        // Too much swing. The ribbon arrives first and carries it round.
        path = V(-0.12 * out, 0.13 + 0.1 * load + 0.19 * bow(home), -0.2 * load + 0.94 * out)
        lean = V(-23 * load + 47 * pulse(t, 52, 66, 72, 92), 0, 19 * pulse(t, 72, 84, 96, 124))
        spin += 360 * smooth(t, 72, 124)
        lid = max(lid, pulse(t, 84, 92, 112, 128))
        jaw = 0.13 + 0.55 * pulse(t, 78, 86, 116, 134)
        smile -= pulse(t, 78, 86, 120, 140)
        near.lift += 70 * out
        far.lift += 70 * out
        crown.y += 17 * sway(t - 76, 0.31, 0.035)
      } else {
        // Weightless things are hard to hit. The rush of air moves it.
        path = V(0.45 * out, 0.13 + 0.21 * bow(go) + 0.07 * out, -0.18 * out)
        lean = V(-9 * out, 17 * out, -37 * go * (1 - smooth(t, 78, 100)) + 21 * bow(home))
        wind.x -= 0.8 * pulse(t, 48, 60, 72, 96)
        ruffle += 1.2 * out
        wide += out
        jaw = 0.13 + 0.42 * out
        far.lift += 78 * out
        near.lift += 24 * out
        strike(t - 137, 0.6)
      }
    }

    // Hitting a bell makes it ring. It flies back on its string, the crown
    // keeps going, and it takes three swings to stop.
    mutating func react(_ beat: BattleBeat, _ weight: Float) {
      let h = beat.impact
      let t = h - collision(beat)
      let rise = path.y
      path.y = 0.13 + rise * smooth(rise, 0.022, 0.095)
      if beat.status { path = V(0, 0.13, 0) }
      let ready = smooth(beat.performanceAge, 21, beat.ranged ? 76 : 98)
      let brace = ready * weight * (1 - smooth(t, -1, 3))
      let fear = min(1, beat.pressure) * weight * (1 - smooth(h, 0, 12))
      let shake = fear * sin(beat.age * 0.83)
      let alive: Float = beat.knockout ? 0 : 1
      let dent = pulse(t, 0, 2, 4, 11)
      let toss = pulse(t, 1, 6, 9, 23)
      lean += V(7 * brace + 5 * fear, -9 * brace, 4 * brace + 3 * shake)
      path.y += -0.03 * brace - 0.035 * fear + 0.075 * toss
      curl.to(Curl(23, 95, hook: 40, twist: 7 * shake), 0.75 * max(brace, fear))
      lean.x -= 43 * toss
      lean.z += 16 * toss
      lean += V(19 * sway(t - 15, 0.21, 0.07), 0, -14 * sway(t - 10, 0.17, 0.06)) * alive
      squash += 0.19 * dent - 0.07 * toss + 0.03 * fear
      curl.hold *= 1 - smooth(t, 0, 4)
      ruffle += 1.1 * toss + 0.5 * fear
      strike(t, 2.1)
      near.lift += -23 * brace - 27 * fear + 83 * toss
      far.lift += -23 * brace - 27 * fear + 71 * toss
      near.reach += 21 * max(brace, fear)
      far.reach += 21 * max(brace, fear)
      nub += -29 * toss
      lid = max(lid, 0.35 * brace, 0.62 * fear, pulse(t, 0, 2, 11, 20 + 60 * (1 - alive)))
      brow += 0.7 * brace - 0.8 * fear
      jaw = 0.13 - 0.1 * brace + 0.12 * fear + 0.75 * toss
      smile -= fear + 0.6 * brace + pulse(t, 0, 3, 18, 32)
      guard beat.knockout else { return }
      // The string is cut. The bell comes down on its cheek, bounces with a
      // cracked note, rolls once each way, and the ribbon falls over it.
      let fall = min(1, max(0, (t - 7) / 13))
      let down = smooth(t, 7, 12)
      let bounce = 0.085 * bow(min(1, max(0, (t - 20) / 9))) + 0.022 * bow(min(1, max(0, (t - 29) / 6)))
      let roll = 23 * sway(t - 20, 0.2, 0.055)
      hang *= 1 - smooth(t, 3, 12)
      let bed: Float = -0.832
      path.y += (0.205 * (1 - fall * fall) + bed * fall * fall + bounce - path.y) * down
      lean += (V(-16, 24, 81 + roll) - lean) * smooth(t, 6, 20)
      squash += 0.11 * pulse(t, 18, 20, 21, 26) * down
      strike(t - 20, 1.3)
      strike(t - 29, 0.5)
      limp = smooth(t, 6, 17)
      ruffle *= 1 - limp
      curl.hold *= 1 - limp
      lid = max(lid, smooth(t, 0, 3))
      jaw += (0.32 - jaw) * smooth(t, 14, 26)
      smile += (-0.9 - smile) * down
      let slack = smooth(t, 20, 32)
      near.lift += (38 - 71 * slack - near.lift) * down
      far.lift += (38 - 60 * slack - far.lift) * down
      brow *= 1 - down
    }

    // Up on one breath with the ribbon drawing a circle, then a full chord.
    mutating func win(_ t: Float, held: Bool) {
      let load = pulse(t, 0, 10, 12, 19)
      let u = smooth(t, 13, 40)
      let jump = sin(.pi * u)
      let proud = smooth(t, 40, 54) * (held ? 1 : 1 - smooth(t, 64, 80))
      path = V(0, 0.13 - 0.07 * load + 0.36 * jump + 0.05 * proud, 0)
      spin += 720 * smooth(t, 12, 46)
      lean = V(11 * load - 12 * jump - 7 * proud, 0, 0)
      let toll = held ? 0 : sway(t - 42, 0.27, 0.02)
      lean.z += 21 * toll
      strike(t - 45, held ? 0 : 1.5)
      strike(t - 57, held ? 0 : 1.2)
      squash += 0.10 * load - 0.09 * jump
      curl.to(Curl(26, 71, hook: 40), load)
      curl.to(Curl(-47, -88, hook: -28, sweep: 47, twist: 40), jump)
      curl.to(Curl(-23, -96, hook: -61, twist: 29 * toll), proud * 0.85)
      joy = true
      lid = max(lid, smooth(t, 10, 16) * (held ? 0.0 : 1 - smooth(t, 66, 78)))
      jaw = 0.13 + 0.6 * jump + 0.85 * proud * (held ? 0.5 : 1)
      smile += jump + proud
      near.lift += -21 * load + 94 * jump + (61 + 17 * toll) * proud
      far.lift += -21 * load + 94 * jump + (61 - 17 * toll) * proud
      nub += 24 * toll
      ruffle += 0.6 * jump
    }
  }

  // Where the bell was at one moment.
  private struct Bell {
    var q: Q, at: V, yaw: Float

    init(_ m: Motion, _ near: Float) {
      let bearing = (m.lean.y + m.spin) * near
      yaw = bearing * rad
      q = ChimechoRig.turn(V(m.lean.x, bearing, m.lean.z * near))
      let pivot = heart + (hook - heart) * m.hang
      at = pivot + q.act(heart - pivot) + m.path * V(near, 1, 1)
    }

    init(_ a: Bell, _ b: Bell, _ t: Float) {
      q = simd_slerp(a.q, b.q, t)
      at = a.at + (b.at - a.at) * t
      yaw = a.yaw + (b.yaw - a.yaw) * t
    }

    func act(_ p: V) -> V { at + q.act(p - heart) }
  }

  private static func place(_ q: Q, _ pivot: V, at target: V) -> M {
    var m = M(q)
    m.columns.3 = SIMD4(target - q.act(pivot), 1)
    return m
  }

  private static func about(_ p: V, _ q: Q, shift: V = .zero, scale: V = V(1, 1, 1)) -> M {
    var m = M(q)
    for c in 0..<3 { m[c] *= scale[c] }
    let r = m * SIMD4(p, 0)
    m.columns.3 = SIMD4(p + shift - V(r.x, r.y, r.z), 1)
    return m
  }

  private static func soft(_ v: V, _ limit: Float) -> V {
    let n = length(v)
    return n < 0.00001 ? .zero : v * (limit * tanh(n / limit) / n)
  }

  private static func pose(_ joints: [RescueJoint], _ past: [Motion], _ near: Float, _ clock: Float,
                           _ undo: Q, _ offset: V) -> [M] {
    let m = past[0]
    var palette = Array(repeating: matrix_identity_float4x4, count: joints.count)
    var trail = past.map { Bell($0, near) }
    // Whole turns are bookkeeping. Without this the ribbon wrings itself out
    // whenever one is dropped from the count.
    for i in 1..<trail.count {
      let gap = trail[i].yaw - trail[i - 1].yaw
      trail[i].yaw -= (gap / (2 * .pi)).rounded() * 2 * .pi
    }
    let bell = trail[0]
    func then(_ ticks: Float) -> (Int, Float) {
      let s = min(Float(samples - 1) - 0.001, max(0, ticks / Float(lagTicks)))
      return (Int(s), s - Float(Int(s)))
    }
    func was(_ ticks: Float) -> Bell {
      let (i, f) = then(ticks)
      return Bell(trail[i], trail[i + 1], f)
    }

    // A struck shell swings between two ovals. Squash keeps the volume.
    let s = max(-0.2, min(0.25, m.squash)), o = 0.022 * m.ring
    var skull = M(bell.q)
    let size = V(1 + 0.5 * s + o, 1 - s, 1 + 0.5 * s - o)
    for c in 0..<3 { skull[c] *= size[c] }
    let shiver = M(Q(angle: near * 1.5 * m.ring * rad, axis: z))
    skull = skull * shiver
    let seat = skull * SIMD4(heart, 0)
    skull.columns.3 = SIMD4(bell.at - V(seat.x, seat.y, seat.z), 1)
    palette[0] = skull

    let shut = 1 - m.jaw
    palette[1] = skull * about(joints[1].pivot, Q(angle: 0, axis: x), shift: V(0, 50.5 * shut, 7 * max(0, shut)) / 768)
    let blink = min(1, max(0, m.lid))
    for (k, side) in [Float(1), -1].enumerated() {
      let sad = min(0, m.smile), glad = max(0, m.smile)
      palette[2 + k] = skull * about(joints[2 + k].pivot, Q(angle: 0, axis: x),
        shift: V(side * (5 * glad + 2 * sad), 6 * glad + 15 * sad, -2 * glad) / 768)
      let eye = joints[4 + k].pivot
      let out = normalize(V(side * 0.455, 0.25, 0.856))
      let grow = 1 + 0.13 * max(0, m.wide)
      palette[4 + k] = skull * about(eye, Q(angle: 0, axis: x), scale: V(grow, grow, 1 + 0.3 * max(0, m.wide)))
      // A lid tips out from the top first, then lies down over the eye.
      // Turned over, the same lash line smiles.
      let across = normalize(cross(y, out))
      let tip = Q(angle: 25 * bow(blink) * rad, axis: across)
      let slant = Q(angle: -side * 21 * m.brow * bow(blink) * rad, axis: out)
      let flip = Q(angle: m.joy ? .pi : 0, axis: out)
      let peel = m.joy ? Q(angle: 0, axis: x) : tip
      palette[6 + k] = skull * about(joints[6 + k].pivot, slant * peel * flip, shift: out * (10.6 * blink / 768),
        scale: V(1, 1, 1) * (0.86 + 0.14 * smooth(blink, 0, 0.2)))
      // Stub arms. The tip arrives a little after the root.
      let mine = side == near
      let arm = 8 + 2 * k
      let now = mine ? m.near : m.far
      let (i, f) = then(4)
      let a = mine ? past[i].near : past[i].far, b = mine ? past[i + 1].near : past[i + 1].far
      let late = a.lift + (b.lift - a.lift) * f
      let raise = min(74, max(-38, now.lift)), follow = min(30, max(-30, late - now.lift))
      let ahead = normalize(V(side * 0.76, 0, 0.65))
      let hinge = normalize(cross(ahead, y))
      let q = Q(angle: raise * rad, axis: hinge) * Q(angle: -side * now.reach * rad, axis: y)
      palette[arm] = skull * about(joints[arm].pivot, q)
      palette[arm + 1] = palette[arm] * about(joints[arm + 1].pivot, Q(angle: 0.6 * follow * rad, axis: hinge))
    }
    palette[12] = skull * about(joints[12].pivot, Q(angle: near * m.nub * rad, axis: y))
    let wag = past[then(5).0].nub - m.nub
    palette[13] = palette[12] * about(joints[13].pivot, Q(angle: near * 0.7 * wag * rad, axis: y))

    // The crown is heavy and its neck is thin. It lags the bell.
    let before = was(5)
    let shove = bell.q.inverse.act(soft((before.act(hook) - bell.act(hook)) * 2.1, 0.24))
    let nod = Q(angle: (m.crown.x * rad + shove.z), axis: x) * Q(angle: (near * m.crown.y * rad - shove.x), axis: z)
    let half = simd_slerp(Q(angle: 0, axis: x), nod, 0.4)
    palette[14] = skull * about(joints[14].pivot, half)
    palette[15] = palette[14] * about(joints[15].pivot, half)

    // The ribbon: gravity, the air it is dragged through, and then intent.
    let links = Array(sash)
    var at = bell.act(joints[links[0]].pivot)
    var frames = [Q]()
    let grass: Float = 0.045
    for (k, joint) in links.enumerated() {
      let u = Float(k) / Float(links.count - 1)
      let lag = 1 + 1.75 * Float(k)
      let a = was(lag), b = was(lag + 2.5)
      let pivot = joints[joint].pivot
      let bone = k + 1 < links.count ? joints[links[k + 1]].pivot - pivot : V(0, -99, 2) / 768
      let reach = length(bone)
      let yaw = a.yaw
      let toward = Q(angle: -yaw, axis: y)
      let throat = joints[links[0]].pivot
      let drag = soft((b.act(throat) - a.act(throat)) * 7.5, 1.45) * (0.35 + 0.65 * u)
      // Close to the bell the ribbon follows the throat, further down only weight.
      let stiff = (1 - u) * (1 - u) * (1 - 0.7 * m.limp)
      let (i, f) = then(1.2 * Float(k))
      let air = past[i].wind + (past[i + 1].wind - past[i].wind) * f
      let rough = past[i].ruffle + (past[i + 1].ruffle - past[i].ruffle) * f
      var hang = -y * (1 - stiff) + a.q.act(-y) * stiff
      hang += drag + V(air.x * near, 0, air.z) * (0.3 + 0.9 * u)
      let way = toward.act(normalize(hang))
      // Ripples run down the cloth and die out with the air that made them.
      let phase = clock * 0.093 - Float(k) * 0.62
      let wave = rough * (0.25 + 0.75 * u)
      var ahead = atan2(way.z, max(0.02, -way.y) + (way.y > 0 ? 0.001 : 0)) + 0.155 * wave * sin(phase)
      if way.y > 0 { ahead = atan2(way.z, -way.y) }
      var across = asin(max(-0.98, min(0.98, way.x))) + 0.052 * wave * sin(phase * 0.61 + 1.3)
      var wring = 0.13 * wave * sin(phase * 0.73 + 0.4)
      let (j, g) = then(0.62 * Float(k))
      let pen = Curl.mix(past[j].curl, past[j + 1].curl, g)
      if pen.hold > 0.001 {
        let part = pen.hold * (k == 0 ? 0.6 : 1)
        let bend = (pen.root + (pen.tip - pen.root) * u + pen.hook * u * u * u) * rad
        ahead += (bend + 0.35 * (ahead - 0) * u - ahead) * part
        across += ((pen.slant + pen.sweep * u) * near * rad + 0.35 * across * u - across) * part
        wring += pen.twist * near * u * rad * part
      }
      // Cloth levels off as it nears the turf, so no edge digs in.
      across *= smooth(at.y - grass, 0, 0.19)
      var clear = grass
      if m.limp > 0 { clear += 0.012 * Float(links.count - k) / Float(links.count) }
      // Pool on the grass, trailing behind, instead of going through it.
      let need = min(0.96, max(-1, (clear - at.y) / reach))
      if cos(across) * cos(ahead) > -need {
        let lean = min(0.9, max(-0.9, across))
        let limit = acos(max(-1, min(1, -need / cos(lean))))
        across = lean
        // Knocked down backward, it falls across its own front.
        ahead = ahead > 0.35 || m.limp > 0.25 ? max(ahead, limit) : min(ahead, -limit)
      }
      let q = Q(angle: yaw + wring, axis: y) * Q(angle: -ahead, axis: x) * Q(angle: across, axis: z)
      frames.append(q)
      palette[joint] = place(q, pivot, at: at)
      at += q.act(bone)
    }
    let free = smooth(at.y - grass, 0.015, 0.13)
    // Loose corners. Each one is late by its own amount.
    for (k, joint) in hems.enumerated() {
      let side: Float = k == 0 ? 1 : -1
      let last = palette[links.last!]
      let p = joints[joint].pivot
      let gust = 0.24 * m.ruffle * sin(clock * 0.093 - 7.4 - side * 0.9)
      let trail = simd_slerp(Q(angle: 0, axis: y), frames[10].inverse * frames[8], 0.5 * free)
      let curl = Q(angle: (1 - m.limp) * gust * free, axis: x) * Q(angle: side * 0.4 * gust * free * (1 - m.limp), axis: y)
      palette[joint] = last * about(p, (curl * trail).normalized)
    }
    var stage = M(undo)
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

  // Everything is a pure function of the clocks. Wind them back to find out
  // where the bell was when the wave now in the ribbon left it.
  private static func motion(_ event: Encounter, hero: Bool, near: Float, beat current: BattleBeat?,
                             back lag: Int) -> (Motion, Pose) {
    let d = Float(lag)
    let frame = event.tick + (hero ? 0 : 277) - lag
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
      let live = current ?? b
      let rest = b.missed ? live.resolve : smooth(live.impact, end - 14, end - 1)
      busy = max(busy, active * (1 - rest))
    } else if event.inBattle && current == nil && entry >= -30 {
      busy = max(busy, 1 - smooth(entry, 44, 74))
    }
    let calm = Motion(frame, 1)
    var m = Motion(frame, 0)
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
        m.react(b, weight)
      } else {
        switch b.move {
        case .astonish: m.startle(b, weight)
        case .yawn: m.yawn(b, weight)
        case .growl, .screech, .supersonic, .roar, .howl, .sonicBoom: m.chime(b, weight)
        case .tackle, .headbutt, .doubleEdge, .quickAttack, .strength, .rollout, .rapidSpin, .facade, .bide, .dig,
             .flameWheel, .spark, .outrage, .flail, .fly, .dive, .waterfall:
          m.ram(b, weight)
        case .confusion, .psychic, .futureSight, .hypnosis, .confuseRay, .leer, .absorb, .megaDrain, .gigaDrain:
          m.conjure(b, weight)
        default:
          if b.targetsSelf { m.compose(b, weight) }
          else if b.status { m.conjure(b, weight) }
          else if b.ranged { m.cast(b, weight) }
          else { m.lash(b, weight) }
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
    m = Motion.mix(calm, m, busy)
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
    guard joints.count == 29, joints[0].name == "Skull", joints[1].name == "Jaw", joints[8].name == "LArm",
      joints[15].name == "Crown", joints[16].name == "Ribbon0", joints[28].name == "RHem"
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
    // The matte sits a finger above the turf. Scale only changes on recall.
    let offset = actual * (-1 / max(0.001, stage.scale))
    return pose(joints, past, near, Float(event.tick), undo, offset)
  }
}
