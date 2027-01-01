import Metal
import simd

// Blast Burn. Fire comes into a cold room: the user lights its wrists, the room's
// own flames turn, it leaps, and one fist opens the floor all the way to the target.
// After one held breath the whole floor goes up.
struct BlastBurnTake: Take {
  init() {}

  // MARK: Clock, in frames from the cartridge's blow

  static let lit: Float = -210    // the wrists have caught, the cut-in begins
  static let solo: Float = -160   // and ends
  static let jump: Float = -98    // feet leave the floor
  static let slam: Float = -34    // the fist meets it
  static let rise: Float = 100    // it stands up and turns its back
  static let crash: Float = 108   // the target comes down
  private static let wide: Float = 39, low: Float = 90, hero: Float = 132, last: Float = 164

  /// Time after the blow. It runs a little faster when the health bar will be quick.
  static func clock(_ c: Cue) -> Float {
    guard c.hit > 0 else { return c.hit }
    return c.hit / min(1, max(0.5, c.drop / 185))
  }
  private static func frame(_ p: Float) -> Mark { .blow(p) }
  private static func after(_ c: Cue, _ p: Float) -> Float { p * min(1, max(0.5, c.drop / 185)) }

  // MARK: Places

  /// The lane is shorter for fighters that stand closer.
  static func scale(_ k: Court) -> Float { min(1.15, k.gap / 4.1) }
  /// Where the fist lands.
  static func fist(_ k: Court) -> V3 { k.target - k.forward * (3 * scale(k)) }
  /// How far the user's feet are from its mark, along the lane.
  static func reach(_ k: Court) -> Float { max(0.2, k.gap - 3 * scale(k) - 0.62) }
  static func height(_ h: Float) -> Float {
    if h < jump || h > slam { return 0 }
    let top: Float = 3.9
    let u = min(1, (h - jump) / 26), hang = 0.22 * smooth(h, jump + 14, slam - 12)
    let d = max(0, (h - (slam - 17)) / 17)
    return (top * (1 - pow(1 - u, 2.8)) + hang) * (1 - pow(d, 1.7))
  }
  /// One turn over its head on the way up.
  static func flip(_ h: Float) -> Float { 2 * .pi * smooth(h, jump + 13, slam - 20) }
  /// Which foot is in the air while it turns round. -1 to 1.
  static func step(_ own: Float) -> Float {
    let u = own > 500 ? (own - 1000) / 22 : (own - rise - 4) / 30
    return u > 0 && u < 1 ? sin(2 * .pi * u) : 0
  }
  /// The target's flight in the column. 0 on the floor.
  static func flight(_ p: Float) -> Float {
    guard p > 0 else { return 0 }
    let up = 2.7 * (1 - exp(-p / 13)) + 0.10 * sin(p * 0.12) * smooth(p, 10, 40)
    if p < crash {
      let d = max(0, (p - (crash - 24)) / 24)
      return up * (1 - d * d)
    }
    let b = (p - crash) / 17
    return b < 1 ? 0.95 * b * (1 - b) : 0
  }
  /// 0 a cold room, 1 every flame has turned.
  static func heat(_ c: Cue) -> Float { smooth(c.hit, solo + 2, jump - 26) * (1 - c.after(2, 26)) }

  private static let drift: Float = 0.55

  // A short bar can finish before the fall. Trim the hang for ordinary rigs
  // so they have their feet under them when the bar stops.
  private static func receiverClock(_ cue: Cue, _ court: Court) -> Float {
    let p = clock(cue)
    guard cue.landed, court.targetSpecies != 343 else { return p }
    let land = min(crash, max(40, 2 * cue.drop))
    return p + (crash - land) * smooth(p, 10, land - 10)
  }

  // MARK: Camera

  /// Used again in the same fight: no cut-in and no lettering. The wait is spent in the view of
  /// the fight, and it goes back there as soon as the target is down.
  static func short(_ all: [Shot], _ home: Float, _ far: Float) -> [Shot] {
    let view = { (_: Cue, k: Court) in Lens(eye: k.along(0.5, V3(7.4 * far, 2.5, -0.6)), look: k.along(0.5, V3(0, 0.75, 0)), fov: 36) }
    let slow = Shot(.open(0)) { c, k in
      let u = smooth(c.t, 0, 120)
      return Lens(eye: k.along(0.5 - 0.12 * u, V3((7.4 - 1.5 * u) * far, 2.5 - 0.7 * u, -0.6)), look: k.along(0.5 - 0.12 * u, V3(0, 0.75 + 0.15 * u, 0)), fov: 36)
    }
    return [slow] + all[2..<(all.count - 3)] + [Shot(.blow(home), ease: 30, view)]
  }

  func shots(_ cue: Cue, _ court: Court) -> [Shot] {
    let far = 1 + 0.45 * court.tall, tall = court.tall
    let top = court.userTop, goal = court.targetTop
    let s = Self.fist(court), t = court.target
    func at(_ o: V3, _ n: Float, _ u: Float, _ f: Float) -> V3 { o + court.near * n + court.up * u + court.forward * f }
    let all = [
      // A wrist catches fire, close.
      Shot(.open(0)) { c, k in
        let u = c.t / (c.cutIn ? 24 : 64)
        return Lens(eye: k.from(.user, V3((1.90 - 0.25 * u) * far, top * (0.64 + 0.08 * u), (1.45 + 0.15 * u) * far)), look: k.from(.user, V3(0.18, top * (0.66 + 0.03 * u), 0.42)),
                    fov: 36 - 3 * u, roll: -0.08)
      },
      // The cut-in: the face, and a hard push on the roar.
      Shot(.blow(Self.lit)) { c, k in
        let u = c.hit - Self.lit, slide = 1 - smooth(u, 0, 9), push = Acting.thrown(u - 13, 12)
        return Lens(eye: k.from(.user, V3((2.2 - 0.40 * push) * far, top * (0.84 - 0.10 * push), 2.05 - 0.35 * push - 0.004 * u)),
                    look: k.from(.user, V3(0, top * (0.79 - 0.03 * push), 0.10 + 2.6 * slide * slide)),
                    fov: 36, roll: 0.08 - 0.16 * push, shake: 0.14 * push * exp(-max(0, u - 13) / 7))
      },
      // Behind its shoulder: the room catches, one flame after the other.
      Shot(.blow(Self.solo)) { c, k in
        let u = (c.hit - Self.solo) / 34
        return Lens(eye: k.from(.user, V3(3.5 - 1.7 * u * (2 - u) * 0.8, 0.40 + 0.55 * u, -2.7 - 1.3 * u) * far),
                    look: k.along(0.60, V3(-0.4, 1.35 + 0.5 * tall, 0)), fov: 52, roll: -0.03)
      },
      // It coils, the ice draws back from it.
      Shot(.blow(Self.jump - 28)) { c, k in
        let u = (c.hit - Self.jump + 28) / 28
        return Lens(eye: k.from(.user, V3((3.2 - 1.5 * u) * far, 0.22, (1.9 + 0.7 * u) * far)), look: k.from(.user, V3(0, 1.02 - 0.32 * u, 0.1)),
                    fov: 46, roll: 0.05, shake: 0.06 * u)
      },
      // From the floor behind the target: up and over, with the hall round it.
      Shot(.blow(Self.jump - 2)) { c, k in
        let h = c.hit - 2, y = Self.height(h), away = Self.reach(k) * smooth(h, Self.jump, Self.slam)
        // It closes in while the body slows down at the top.
        let near = smooth(h, Self.jump + 2, Self.jump + 34)
        return Lens(eye: at(t, (1.5 + 0.3 * near) * far, 0.22, 1.9 * far), look: k.from(.user, V3(-0.25 * (1 - near), 1.05 + 0.90 * y, away)),
                    fov: 50 - 19 * near, roll: -0.08 + 0.05 * y / 4)
      },
      // Straight down at the lens.
      Shot(.blow(Self.slam - 23)) { c, k in
        let h = c.hit - 1, y = Self.height(h), away = Self.reach(k) * smooth(h, Self.jump, Self.slam)
        let fall = smooth(h, Self.slam - 17, Self.slam)
        // Right under it, and it does not get out of the way.
        return Lens(eye: at(s, 0.40 * far, 0.14 + 0.42 * fall, (0.90 - 0.25 * fall) * far), look: k.from(.user, V3(0.62 * fall * fall, 1.0 + y + 0.34 * fall * fall, away + 0.35 * fall)),
                    fov: 38 + 8 * fall, roll: 0.14 + 0.12 * fall, shake: 0.10 * fall)
      },
      // At floor level in front of the fist. The cracks run at the lens.
      Shot(.blow(Self.slam)) { c, k in
        let u = max(0, c.hit - Self.slam)
        return Lens(eye: at(s, 3.1 * far, 0.26, (1.15 + 0.004 * u) * far), look: at(s, 0, 0.74, -0.30),
                    fov: 50 + 6 * exp(-u / 4), roll: -0.10, shake: 0.55 * exp(-u / 5) * (u > 0 ? 1 : 0))
      },
      // They reach the target. The floor lifts under it.
      Shot(.blow(-20)) { c, k in
        let u = (c.hit + 20) / 13
        return Lens(eye: at(t, (4.4 - 0.5 * u) * far, 0.46, -1.4 * far), look: at(t, 0, goal * 0.46, -0.25), fov: 46 - 3 * u, roll: 0.06, shake: 0.04 + 0.10 * u * u)
      },
      // Past the kneeling user. Nothing moves. Then the picture fills.
      Shot(.blow(-9)) { c, k in
        let h = Self.clock(c), kick = Acting.thrown(h, 26), slow = max(0, c.hit + 9)
        return Lens(eye: at(s, (3.3 + 0.6 * kick) * far, 0.50 + 0.12 * kick, (-3.0 - 1.1 * kick + 0.012 * slow) * far),
                    look: at(t, 0, 1.15 + 1.45 * kick + 0.030 * max(0, h), -1.15), fov: 48 + 8 * kick - 0.5 * slow * (h > 0 ? 0 : 1), roll: -0.05 + 0.05 * kick,
                    shake: h > 0 ? 0.50 * exp(-h / 9) + 0.07 * (1 - smooth(h, 30, 46)) : 0)
      },
      // How big it is.
      Shot(.blow(Self.after(cue, Self.wide))) { c, k in
        let u = (Self.clock(c) - Self.wide) / 44
        // Round the column and down again, the way the plates fall.
        let turn = -0.72 + 0.92 * u * (2 - u) * 0.9, r: Float = 9.0 - 0.8 * u
        return Lens(eye: at(t, r * cos(turn) * far, 8.6 - 2.9 * u * u, r * sin(turn)), look: at(t, 0, 1.70 + 0.35 * u, -0.6), fov: 51, roll: 0.09 - 0.12 * u,
                    shake: 0.05)
      },
      // A ton and a half comes down.
      Shot(.blow(Self.after(cue, Self.low))) { c, k in
        let p = Self.clock(c), fall = Self.receiverClock(c, k)
        let u = fall - Self.crash
        let y = Self.flight(k.targetSpecies == 343 ? fall - 2 : min(fall - 2, Self.crash))
        return Lens(eye: at(t, (5.9 - 0.012 * (p - Self.low)) * far, 0.42, (-2.6 + 0.022 * (p - Self.low)) * far), look: at(t, 0, 0.95 + 0.80 * y, 0.2), fov: 48 + 5 * min(1, y), roll: 0.05,
                    shake: u > 0 ? 0.62 * exp(-u / 5) : 0)
      },
      // It has already turned its back.
      Shot(.blow(Self.after(cue, Self.hero))) { c, k in
        let u = (Self.clock(c) - Self.hero) / 32
        return Lens(eye: at(s, (3.1 - 1.0 * u) * far, 0.42 + 0.18 * u, (-4.6 + 0.6 * u) * far), look: at(s, 0.15, 1.05, 0.6), fov: 44, roll: -0.03)
      },
      // The one on the ground tries once more.
      Shot(.blow(Self.after(cue, Self.last))) { c, k in
        let u = (Self.clock(c) - Self.last) / 36
        return Lens(eye: at(t, (3.6 - 0.8 * u) * far, 0.46 + 0.24 * u, (-3.3 + 1.1 * u) * far), look: at(t, 0, 0.66, 0.1), fov: 44, roll: 0.04 - 0.03 * u)
      },
      Shot(.rest(0), ease: 24) { c, k in
        Lens(eye: k.along(0.5, V3(7.4 * far, 2.5, -0.6)), look: k.along(0.5, V3(0, 0.75, 0)), fov: 36)
      },
    ]
    return cue.again ? Self.short(all, Self.after(cue, Self.hero), far) : cue.cutIn ? all : [all[0]] + all[2...]
  }

  // MARK: Bodies

  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act {
    var a = Act()
    let h = cue.hit
    if role == .user {
      let p = Self.clock(cue)
      let home = 1 - cue.after(0, 22)
      a.offset.z = Self.reach(court) * smooth(h, Self.jump, Self.slam) * home
      a.offset.y = Self.height(h)
      // Round over the near shoulder, and round again to face its opponent.
      a.turn = 2.75 * smooth(p, Self.rise + 4, Self.rise + 34) * home
      a.stretch = 0.10 * Acting.arc(h, Self.jump - 1, Self.jump + 12) + 0.12 * Acting.arc(h, Self.slam - 10, Self.slam + 2)
      // On the clock of the move, and from 1000 on the way back into its guard.
      a.body = .own(cue.landed && cue.rest >= 0 ? 1000 + cue.rest : min(400, p))
      // Anybody but Blaziken winds up and strikes as it always does.
      if court.userSpecies != 282 { a.body = .attack(200 * smooth(h, Self.solo, Self.slam), impact: cue.landed ? min(37, p * 0.3) : nil) }
      return a
    }
    let p = Self.receiverClock(cue, court)
    // The floor bulges under it first.
    a.offset.y = cue.landed ? Self.flight(p) + 0.26 * exp(-p / 4) : 0.26 * pow(smooth(h, -20, 0), 2)
    a.offset.z = Self.drift * smooth(p, 0, Self.crash) * (cue.knockout ? 1 : 1 - cue.after(0, 24))
    // Turned slowly by the blast, on its side for a moment, down on its belly.
    let air = smooth(p, 0, 18) * (1 - smooth(p, Self.crash - 26, Self.crash - 2))
    a.bank = 0.42 * air * sin(0.6 + p * 0.045)
    a.pitch = -0.46 * air + 0.16 * smooth(p, 60, 96) * (1 - smooth(p, Self.crash - 8, Self.crash))
    a.turn = 0.55 * smooth(p, 0, 80) * (1 - smooth(p, 80, Self.crash + 6))
    // -7 to 190 on the clock of the move. 1000 on: it gathers itself. 2000 on: it does not.
    a.body = .own(!cue.landed || cue.rest < -4 ? min(400, p) : (cue.knockout ? 2000 : 1000) + cue.rest + 4)
    if court.targetSpecies != 343 {
      // Catch the weight in the rig's hurt pose instead of bouncing the whole model.
      if p >= Self.crash { a.offset.y = 0 }
      let catchWeight: Float = cue.knockout ? 0 : 8 * smooth(p, Self.crash, Self.crash + 14)
      let hurt = 12 * smooth(p, 0, 10) + catchWeight
      a.body = !cue.landed ? .idle : cue.knockout && cue.fall > 0
        ? .faint(12 + 78 * smooth(cue.fall, 0, 60)) : .hurt(hurt + (25 - catchWeight) * cue.after(-2, 22))
    }
    if cue.knockout {
      a.flash = smooth(cue.rest, 40, 62)
      a.scale = 1 - smooth(cue.rest, 50, 70)
    }
    return a
  }

  // MARK: Screen and light

  func screen(_ cue: Cue, _ court: Court) -> Screen {
    var s = Screen()
    let h = cue.hit, p = Self.clock(cue)
    s.backdrop = cue.cutIn && h >= Self.lit && h < Self.solo ? 1 : 0
    s.ground = (V3(0.62, 0.10, 0.02), V3(0.10, 0.02, 0.06))
    s.streak = V3(1, 0.62, 0.20)
    s.rush = 1.25
    s.title = !cue.cutIn ? 0 : smooth(h, -198, -189) + smooth(h, -169, Self.solo)
    s.titleTint = V3(1, 0.72, 0.18)
    // Above 1 the walls catch the light of the column.
    s.scene = V2(0, Self.heat(cue) + (cue.landed ? smooth(p, 0, 3) * (1 - smooth(p, 66, 130)) : 0))
    s.dark = V3(0.035, 0.004, 0.020)
    s.light = V3(1, 0.90, 0.66)
    let struck = h >= Self.slam && h < Self.slam + 3, burst = cue.landed && h < 3
    s.two = struck || burst ? 1 : 0
    let body = court.from(.user, V3(0, Self.height(h) + 1, Self.reach(court) * smooth(h, Self.jump, Self.slam)))
    s.linesFrom = cue.landed ? court.target + V3(0, 0.6, 0) : h < Self.slam ? body : Self.fist(court)
    let dive = smooth(h, Self.slam - 13, Self.slam - 5) * (1 - smooth(h, Self.slam, Self.slam + 8))
    let blast = cue.landed ? 1 - smooth(p, 4, 26) : 0
    s.lines = 0.75 * dive * (1 - 0.90 * smooth(h, Self.slam - 7, Self.slam - 2) * (h < Self.slam ? 1 : 0)) + 0.55 * blast
    s.linesTint = V3(1, 0.86, 0.55)
    if cue.landed { s.flash = V4(1, 0.80, 0.42, h < 3 ? 0 : 0.85 * exp(-(h - 3) / 3.2)) }
    // Cold before, dim in the held breath, hot after.
    let hush = smooth(h, -20, -5) * (1 - smooth(h, -0.5, 0))
    s.tint = V4(0.52, 0.42, 0.62, 0.40 * hush)
    s.vignette = 0.22 + 0.45 * hush
    s.bars = 0.055 * smooth(h, Self.solo - 1, Self.solo) * (1 - cue.after(0, 18))
    s.labels = cue.landed ? smooth(p, Self.hero + 2, Self.hero + 14) : 0
    // Only the two of them, until it is quiet again.
    s.cast = (cue.landed && cue.rest > 0)
    // The voice, the fist, the floor: rings of air that bend the picture.
    func pulse(_ at: V3, _ since: Float, _ reach: Float, _ life: Float, _ way: V3, _ rings: Int, _ power: Float) {
      if let w = Pulse.burst(at, age: since, reach: reach, life: life, facing: way, rings: rings, power: power, tint: V3(1, 0.62, 0.28)) { s.pulses.append(w) }
    }
    if h < Self.solo {
      if !cue.again { pulse(court.from(.user, V3(0, court.userTop * 0.80, 0.55)), h + 189, 6, 30, court.forward, 3, 1.1) }
    } else if !cue.landed {
      pulse(Self.fist(court) + V3(0, 0.08, 0), h - Self.slam - 3, 7, 26, court.up, 2, 1.2)
    } else {
      pulse(court.target + V3(0, 1.2, 0), h - 3, 9, 34, .zero, 2, 1.3)
      pulse(court.target + V3(0, 0.08, 0), h - 3, 9, 40, court.up, 2, 1.1)
      // Leave the ring on the landing mark as the target steps back.
      let mark = court.from(.target, V3(0, 0.08, Self.drift))
      pulse(mark, Self.receiverClock(cue, court) - Self.crash - 1, 5, 26, court.up, 1, 0.8)
    }
    return s
  }

  func lamp(_ cue: Cue, _ court: Court) -> Lamp? {
    let h = cue.hit, p = Self.clock(cue)
    let flick = 1 + 0.07 * sin(cue.t * 0.83) + 0.05 * sin(cue.t * 1.71 + 1)
    if h < Self.solo {
      let on = smooth(h, -226, -214)
      return Lamp(at: court.from(.user, V3(0.7, court.userTop * 0.62, 0.9)), color: V3(1, 0.46, 0.12), radius: 2.6,
                  strength: 0.8 * on * flick, ambient: 1 - 0.18 * on)
    }
    if h < Self.slam {
      let up = Self.height(h) + 1.3
      return Lamp(at: court.from(.user, V3(0.5, up, 0.4 + Self.reach(court) * smooth(h, Self.jump, Self.slam))), color: V3(1, 0.45, 0.12),
                  radius: 4.2, strength: 0.85 * flick, ambient: 0.92 - 0.22 * Self.heat(cue))
    }
    let s = Self.fist(court)
    if !cue.landed {
      let run = smooth(h, Self.slam, -14), hush = smooth(h, -14, -4)
      return Lamp(at: s + (court.target - s) * run + V3(0, 0.12, 0), color: V3(1, 0.40, 0.08), radius: 4.5,
                  strength: (1.9 * exp(-(h - Self.slam) / 9) + 0.75) * flick * (1 + 0.9 * hush * hush), ambient: 0.66 - 0.22 * hush)
    }
    let fire = 1 - smooth(p, 66, 136), rest = 1 - cue.after(0, 24)
    let glow = max(fire, 0.24 * rest)
    // Behind the target while it hangs in the fire, a dark shape. Then the lava in front.
    let side = 1.9 * smooth(p, Self.crash - 22, Self.crash - 2) - 1
    return Lamp(at: court.target + court.near * side - court.forward * 0.6 + V3(0, 0.25 + 1.9 * fire, 0), color: V3(1, 0.42 - 0.05 * fire, 0.12 + 0.11 * fire),
                radius: 4 + 7 * fire, strength: (0.35 + 1.95 * fire) * flick * glow / max(0.24, glow), ambient: 1 - (0.56 * fire + 0.20 * (1 - smooth(p, Self.crash - 22, Self.crash)) + 0.16) * rest)
  }

  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? {
    try? BlastBurnSurface(device, library, samples: samples)
  }
}
