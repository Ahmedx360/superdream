import Metal
import simd

// Frenzy Plant. Two fists go into the ground here, roots as thick as columns race
// through the floor, and over there a whole tree goes up with the target in its crown.
struct FrenzyPlantTake: Take {
  init() {}

  // MARK: Clock, in frames from the cartridge's blow

  static let call: Float = -276   // the cut-in begins
  static let draw: Float = -226   // it is over, the leaves gather
  static let slam: Float = -158   // both hands meet the floor
  static let race: Float = -138   // the roots run
  static let ring: Float = -84    // they come up round the target
  static let hush: Float = -36    // nothing moves
  static let wide: Float = 40, under: Float = 80, wither: Float = 118, crash: Float = 144, turn: Float = 160, last: Float = 197

  static func clock(_ c: Cue) -> Float { BlastBurnTake.clock(c) }
  private static func after(_ c: Cue, _ p: Float) -> Float { p * min(1, max(0.5, c.drop / 185)) }

  /// The user springs before it strikes the floor.
  static func height(_ h: Float) -> Float {
    let u = (h - (slam - 34)) / 34
    guard u > 0, u < 1 else { return 0 }
    return 1.15 * 4 * u * (1 - u) * (0.75 + 0.5 * u)
  }
  static let tower: Float = 6.7
  /// Daylight goes as the roots come, and comes back when they let go. 0 to 1.
  static func storm(_ c: Cue) -> Float {
    smooth(c.hit, slam - 6, ring - 10) * (c.landed ? 1 - smooth(clock(c), wither + 4, turn + 6) : 1)
  }
  /// The last pull of the user's arms: the tree takes one more leap. 0 to 1.
  static func surge(_ p: Float) -> Float { let u = max(0, p - under - 10); return 1 - exp(-u / 6) * cos(u * 0.22) }
  /// The target in the crown of the tree. 0 on the floor.
  static func flight(_ p: Float) -> Float {
    guard p > 0 else { return 0 }
    if p < crash {
      let d = max(0, (p - (crash - 21)) / 21)
      return (tower * (1 - exp(-p / 11)) + 1.1 * surge(p) + 0.16 * sin(p * 0.11) * smooth(p, 12, 40)) * (1 - d * d)
    }
    let b = (p - crash) / 15
    return b < 1 ? 0.8 * b * (1 - b) : 0
  }
  /// How far the roots have come, 0 at the fists, 1 at the target.
  static func front(_ h: Float) -> Float {
    let u = min(1, max(0, (h - slam) / (ring - slam + 6)))
    return 0.10 * smooth(h, slam, slam + 8) + 0.90 * u * u * (2.1 - 1.1 * u)
  }

  // MARK: Camera

  func shots(_ cue: Cue, _ court: Court) -> [Shot] {
    let far = 1 + 0.45 * court.tall, tall = court.tall
    let top = court.userTop, goal = court.targetTop, g = court.gap
    let t = court.target
    func at(_ o: V3, _ n: Float, _ u: Float, _ f: Float) -> V3 { o + court.near * n + court.up * u + court.forward * f }
    let all = [
      // Low, round the claws. The first leaves lift off.
      Shot(.open(0)) { c, k in
        let u = c.t / (c.cutIn ? 30 : 76)
        return Lens(eye: k.from(.user, V3((2.1 - 0.4 * u) * far, 0.35 + 0.25 * u, (1.5 + 0.5 * u) * far)), look: k.from(.user, V3(0, top * (0.60 + (c.cutIn ? 0 : 0.16 * smooth(u, 0.30, 0.75))), 0.1)),
                    fov: 42, roll: 0.10 - 0.05 * u)
      },
      // The cut-in.
      Shot(.blow(Self.call)) { c, k in
        let u = c.hit - Self.call, slide = 1 - smooth(u, 0, 9), push = Acting.thrown(u - 13, 12)
        return Lens(eye: k.from(.user, V3((2.15 - 0.30 * push) * far, top * (0.72 - 0.10 * push), 2.2 - 0.35 * push - 0.004 * u)),
                    look: k.from(.user, V3(0, top * (0.76 + 0.06 * push), 0.12 + 2.4 * slide * slide)), fov: 42, roll: 0.08 - 0.16 * push,
                    shake: 0.14 * push * exp(-max(0, u - 13) / 7))
      },
      // Over its shoulder at the opponent, the leaves drawn in, then it springs.
      Shot(.blow(Self.draw)) { c, k in
        let u = (c.hit - Self.draw) / 44, y = Self.height(c.hit)
        return Lens(eye: k.from(.user, V3((2.7 - 1.2 * u) * far, 0.45 + 0.35 * u, (-2.6 - 0.5 * u) * far)),
                    look: k.along(0.42, V3(-0.15, 1.05 + 0.5 * tall + 0.4 * y, 0)), fov: 52, roll: -0.05)
      },
      // From the floor: it comes down on both hands.
      Shot(.blow(Self.slam - 24)) { c, k in
        let h = c.hit, y = Self.height(h), u = max(0, h - Self.slam)
        return Lens(eye: k.from(.user, V3(1.45 * far, 0.18, (3.0 + 0.012 * u) * far)), look: k.from(.user, V3(0, 0.80 + 1.02 * y, 0.30)),
                    fov: 50 + 8 * exp(-u / 5) * (u > 0 ? 1 : 0), roll: -0.12, shake: u > 0 ? 0.5 * exp(-u / 5) : 0)
      },
      // Ride behind the leading arch. Keep the opponent beyond it, then
      // descend to the opening angle of the orbit as the last lanes arrive.
      Shot(.blow(Self.race)) { c, k in
        let u = (c.hit - Self.race) / (Self.ring - Self.race)
        let tip = 0.62 + Self.front(c.hit) * (g - 1.07)
        let settle = smooth(u, 0.42, 1), r = 3.6 * far
        let chase = k.from(.user, V3(2.3 * far, 1.55, tip - 1.7 * far))
        let orbit = at(t, r * cos(-0.55), 0.22, r * sin(-0.55))
        let look = at(t, 0, goal * 0.62, (tip - g) * 0.45 * (1 - settle))
        return Lens(eye: chase + (orbit - chase) * settle, look: look, fov: 66 - 12 * settle,
                    roll: 0.10 * settle, shake: 0.14 - 0.07 * settle)
      },
      // Round it, as they come up behind and in front.
      Shot(.blow(Self.ring)) { c, k in
        let u = (c.hit - Self.ring) / (Self.hush - Self.ring), a = -0.55 + 1.0 * u * (1.5 - 0.5 * u), r = (3.6 - 0.45 * u) * far
        return Lens(eye: at(t, r * cos(a), 0.22 + 0.10 * u, r * sin(a)), look: at(t, 0, goal * 0.62 + 0.75 * u, 0), fov: 54 + 4 * u, roll: 0.10 - 0.16 * u, shake: 0.07)
      },
      // One breath, straight down between the claws.
      Shot(.blow(Self.hush)) { c, k in
        let u = (c.hit - Self.hush) / 36
        return Lens(eye: at(t, 1.0 - 0.5 * u, 5.4 - 1.3 * u * u, -1.4 + 0.5 * u), look: at(t, 0, 0.8, 0), fov: 46 - 3 * u, roll: 0.10 + 0.32 * u)
      },
      // From the roots straight up the trunk, level with the one who is carried up.
      Shot(.blow(0)) { c, k in
        let h = Self.clock(c), y = Self.flight(max(0, h - 1.5)), lift = Self.flight(max(0, h - 9)), a = 0.75 - 0.023 * h
        // So near that the trunk fills the picture as it goes by.
        let r = 3.6 - 0.9 * smooth(h, 0, 9) + 0.9 * smooth(h, 14, 32)
        return Lens(eye: at(t, r * far * cos(a), 0.25 + 1.02 * lift + 0.5 * smooth(h, 14, 34), r * far * sin(a)), look: at(t, 0, 0.90 + 0.97 * y, 0),
                    fov: 62, roll: 0.16 - 0.007 * h, shake: 0.5 * exp(-h / 8) + 0.07)
      },
      // The size of it.
      Shot(.blow(Self.after(cue, Self.wide))) { c, k in
        // Over its head: it fights the vines, and the arena is far below.
        let u = (Self.clock(c) - Self.wide) / (Self.under - Self.wide), a = 0.35 + 0.55 * u, top = Self.tower
        return Lens(eye: at(t, (3.5 - 0.3 * u) * far * cos(a), top + 3.5 + 0.3 * u, (3.5 - 0.3 * u) * far * sin(a)), look: at(t, 0, top + 0.25, -0.35), fov: 56, roll: -0.10 + 0.12 * u)
      },
      // From the floor behind the user, and the crown is still over the edge.
      Shot(.blow(Self.after(cue, Self.under))) { c, k in
        let u = (Self.clock(c) - Self.under) / (Self.wither + 2 - Self.under)
        return Lens(eye: k.from(.user, V3((1.75 - 0.35 * u) * far, 0.20 + 0.08 * u, (-2.3 - 0.4 * u) * far)), look: at(t, 0, 3.0 + 1.1 * smooth(u, 0.15, 0.7), -1.0), fov: 67, roll: 0.07 - 0.05 * u,
                    shake: 0.16 * Acting.arc(Self.clock(c), Self.under + 9, Self.under + 26))
      },
      // Down it comes.
      Shot(.blow(Self.after(cue, Self.wither + 2))) { c, k in
        let p = Self.clock(c), y = Self.flight(p - 2), u = p - Self.crash
        return Lens(eye: at(t, (4.3 + 0.5 * smooth(p, Self.crash - 8, Self.crash)) * far, max(0.36, 0.94 * y - 0.55), (-1.3 + 0.014 * (p - Self.wither)) * far), look: at(t, 0, 0.72 + 0.97 * y, 0.05), fov: 46 + 6 * min(1, y), roll: 0.05,
                    shake: u > 0 ? 0.5 * exp(-u / 5) : 0)
      },
      // Leaves fall round the victor.
      Shot(.blow(Self.after(cue, Self.turn))) { c, k in
        let u = (Self.clock(c) - Self.turn) / 32
        return Lens(eye: k.from(.user, V3((2.6 - 0.8 * u) * far, 0.40 + 0.15 * u, (-2.4 + 0.5 * u) * far)), look: k.along(0.22, V3(0, 0.95, 0)), fov: 48, roll: -0.04)
      },
      Shot(.blow(Self.after(cue, Self.last))) { c, k in
        let u = (Self.clock(c) - Self.last) / 36
        return Lens(eye: at(t, (3.1 - 0.7 * u) * far, 0.45 + 0.2 * u, (-2.5 + 0.9 * u) * far), look: at(t, 0, 0.62, 0), fov: 44, roll: 0.04 - 0.03 * u)
      },
      Shot(.rest(0), ease: 24) { c, k in
        Lens(eye: k.along(0.5, V3(6.6 * far, 2.3, -0.6)), look: k.along(0.5, V3(0, 0.7, 0)), fov: 36)
      },
    ]
    return cue.again ? BlastBurnTake.short(all, Self.after(cue, Self.turn), far) : cue.cutIn ? all : [all[0]] + all[2...]
  }

  // MARK: Bodies

  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act {
    var a = Act()
    let h = cue.hit, p = Self.clock(cue)
    if role == .user {
      a.offset.y = Self.height(h)
      a.stretch = 0.10 * Acting.arc(h, Self.slam - 36, Self.slam - 22) + 0.10 * Acting.arc(h, Self.slam - 9, Self.slam + 1)
      a.squash = 0.14 * Acting.swell(h, Self.slam - 1, Self.slam + 3, Self.slam + 16)
      a.body = .own(cue.landed && cue.rest >= 0 ? 1000 + cue.rest : min(400, p))
      if court.userSpecies != 279 { a.body = .attack(200 * smooth(h, Self.draw, Self.slam), impact: cue.landed ? min(37, p * 0.3) : nil) }
      return a
    }
    if !cue.landed {
      // Looks for what is under it, then shrinks from what is over it.
      let feel = smooth(h, Self.ring - 8, Self.ring + 4), fear = smooth(h, Self.ring + 20, Self.hush)
      a.turn = 0.30 * feel * sin(h * 0.11) * (1 - fear)
      a.pitch = -0.20 * fear
      a.squash = 0.05 * feel + 0.13 * fear
      a.offset.y = 0.05 * feel * abs(sin(h * 0.45)) * (1 - fear)
      if court.targetSpecies == 329 { a.body = .own(h) }
      return a
    }
    let air = smooth(p, 0, 8) * (1 - smooth(p, Self.crash - 18, Self.crash - 1)), home = cue.knockout ? 0 : cue.after(-2, 22)
    a.offset.y = Self.flight(p)
    a.offset.z = 0.35 * smooth(p, Self.wither, Self.crash) * (1 - home)
    a.bank = 0.30 * air * sin(0.5 + p * 0.050) + 0.14 * air * sin(p * 0.31) * (1 - smooth(p, 84, 114))
    a.pitch = -0.30 * air + 0.30 * smooth(p, Self.crash - 4, Self.crash + 5) * (1 - home) + 0.03 * sin(p * 0.11) * (1 - air)
    a.turn = 0.75 * smooth(p, 0, 80) * (1 - smooth(p, 110, Self.crash + 4)) + 0.22 * air * sin(p * 0.27) * (1 - smooth(p, 84, 114))
    a.squash = 0.22 * Acting.swell(p, 0, 3, 14) + 0.28 * Acting.swell(p, Self.crash - 1, Self.crash + 3, Self.crash + 18) + 0.07 * (1 - air) * (1 - home) * smooth(p, 20, 30)
    a.body = .hurt(12 * smooth(p, 0, 10) + 25 * home)
    if court.targetSpecies == 329 { a.body = .own(cue.rest >= 0 ? 1000 + cue.rest : min(400, p)) }
    if cue.knockout {
      if cue.fall > 0 { a.body = .faint(12 + 78 * smooth(cue.fall, 0, 60)) }
      if court.targetSpecies == 329 { a.body = .own(2000 + cue.fall) }
      a.flash = smooth(cue.fall, 36, 58)
      a.scale = 1 - smooth(cue.fall, 46, 66)
    }
    return a
  }

  // MARK: Screen and light

  func screen(_ cue: Cue, _ court: Court) -> Screen {
    var s = Screen()
    let h = cue.hit, p = Self.clock(cue)
    s.backdrop = cue.cutIn && h >= Self.call && h < Self.draw ? 1 : 0
    s.ground = (V3(0.05, 0.30, 0.06), V3(0.01, 0.07, 0.07))
    s.streak = V3(0.62, 1, 0.30)
    s.rush = 1.25
    s.dark = V3(0.010, 0.035, 0.030)
    s.light = V3(0.93, 1, 0.74)
    let struck = h >= Self.slam && h < Self.slam + 3, burst = cue.landed && h < 3
    s.two = struck || burst ? 1 : 0
    s.linesFrom = cue.landed ? court.target + V3(0, 0.8, 0) : court.from(.user, V3(0, 0.8 + Self.height(h), 0.2))
    let dive = smooth(h, Self.slam - 11, Self.slam - 4) * (1 - smooth(h, Self.slam, Self.slam + 8))
    let run = h < Self.ring && h > Self.race ? 0.30 * smooth(h, Self.race, Self.race + 10) * (1 - smooth(h, Self.ring - 18, Self.ring - 6)) : 0
    s.lines = 0.7 * dive + run + (cue.landed ? 0.16 * (1 - smooth(p, 3, 12)) : 0)
    s.linesTint = V3(0.93, 1, 0.72)
    if cue.landed { s.flash = V4(0.86, 1, 0.55, h < 3 ? 0 : 0.45 * exp(-(h - 3) / 1.1)) }
    let shade = smooth(h, Self.ring, Self.hush) * (1 - smooth(h, -0.5, 0))
    s.tint = V4(0.55, 0.66, 0.74, 0.28 * shade + 0.16 * Self.storm(cue))
    s.vignette = 0.20 + 0.30 * Self.storm(cue) + 0.20 * shade
    s.bars = 0.055 * smooth(h, Self.draw - 1, Self.draw) * (1 - cue.after(0, 18))
    s.labels = cue.landed ? smooth(p, Self.turn + 2, Self.turn + 14) : 0
    s.cast = (cue.landed && cue.rest > 0)
    func pulse(_ at: V3, _ since: Float, _ reach: Float, _ life: Float, _ way: V3, _ rings: Int, _ power: Float) {
      if let w = Pulse.burst(at, age: since, reach: reach, life: life, facing: way, rings: rings, power: power, tint: V3(0.80, 1, 0.45)) { s.pulses.append(w) }
    }
    if h < Self.draw {
      if !cue.again { pulse(court.from(.user, V3(0, court.userTop * 0.86, 0.5)), h - Self.call - 21, 6, 30, court.forward, cue.cutIn ? 3 : 2, cue.cutIn ? 1.1 : 0.45) }
    } else if !cue.landed {
      pulse(court.from(.user, V3(0, 0.08, 0.6)), h - Self.slam - 3, 6, 26, court.up, 2, 1.2)
    } else {
      pulse(court.target + V3(0, 0.08, 0), h - 3, 8, 38, court.up, 2, 1.1)
      pulse(court.target + V3(0, 0.08, 0), p - Self.crash - 1, 4.5, 26, court.up, 1, 0.8)
    }
    return s
  }

  func lamp(_ cue: Cue, _ court: Court) -> Lamp? {
    let h = cue.hit, p = Self.clock(cue)
    let green = V3(0.45, 1, 0.22)
    if h < Self.slam {
      let on = smooth(h, Self.draw, Self.slam - 20)
      return Lamp(at: court.from(.user, V3(0.5, 1 + Self.height(h), 0.7)), color: green, radius: 3, strength: 0.7 * on, ambient: 1 - 0.18 * on)
    }
    if !cue.landed {
      let x = Self.front(h) * court.gap, shade = smooth(h, Self.ring, Self.hush)
      return Lamp(at: court.from(.user, V3(0.4, 0.45, 0.5 + x * 0.85)), color: green + (V3(1, 0.88, 0.40) - green) * smooth(h, Self.race, Self.ring), radius: 3, strength: 0.9 + 1.4 * exp(-(h - Self.slam) / 9),
                  ambient: 0.90 - 0.44 * Self.storm(cue) - 0.12 * shade)
    }
    let rest = 1 - cue.after(0, 24), sap = 1 - smooth(p, 10, 80)
    // What comes down from the tree catches the edge of the one who raised it.
    if p >= Self.under, p < Self.wither + 2 {
      return Lamp(at: court.from(.user, V3(0.55, 2.0, 1.5)), color: V3(0.80, 1, 0.30), radius: 3.2, strength: 1.5 + 1.6 * Self.surge(p), ambient: 1 - 0.40 * Self.storm(cue))
    }
    return Lamp(at: court.target + court.near * 1.6 + V3(0, 1.2 + Self.flight(p), 0), color: V3(1, 0.86, 0.36), radius: 5,
                strength: (0.15 + 1.5 * sap + 0.9 * Self.storm(cue)) * rest, ambient: 1 - 0.46 * Self.storm(cue))
  }

  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? {
    try? FrenzyPlantSurface(device, library, samples: samples)
  }
}
