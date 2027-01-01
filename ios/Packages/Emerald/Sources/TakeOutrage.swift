import Metal
import simd

// Outrage. The user snaps, and its rage breaks out of it as a dragon of fire. It circles
// the hall once, rears up behind its user, holds its breath, and closes its jaws round
// the target. Then it carries it up and goes down through the floor with it.
//
// Four long shots. There is one fast moment in each and nothing else moves in it.
struct OutrageTake: Take {
  init() {}

  // MARK: Clock, in frames from the cartridge's blow

  static let birth: Float = -142     // it breaks out
  static let ride: Float = -98
  private static let turn: Float = -39
  static let crash: Float = 36       // the target goes through the floor

  /// Bodies and dragon stop dead in the bite and in the crash, and make up for it.
  /// Camera and light do not stop.
  static func clock(_ h: Float) -> Float {
    guard h > -1, h < 54 else { return h }
    return Acting.curve(h, [(-2, -2), (-1, -1), (0, 0), (7, 0.8), (15, 12), (18, 18), (35, 35), (36, 36), (39, 36.4), (43, 42), (47, 47), (54, 54)])
  }
  /// The face before anything else.
  static func cutIn(_ c: Cue) -> Bool { c.cutIn && c.t < 44 && c.hit < -110 }
  /// 0 daylight in the hall, 1 a red dusk.
  static func dusk(_ c: Cue) -> Float { smooth(c.hit, -170, -140) * (1 - leave(c)) }
  /// The hall gets its floor and its daylight back when all is said and done.
  static func leave(_ c: Cue) -> Float { c.knockout ? smooth(c.fall, 50, 74) : c.after(2, 26) }
  static func mark(_ k: Court) -> V3 { k.from(.target, V3(0.1, 0, 2.3)) }
  static func contacts(_ k: Court) -> [(at: V3, time: Float)] {
    [(k.from(.target, V3(0, 1.0, 0.35)), 0), (mark(k) + V3(0, 0.3, 0), crash)]
  }

  // MARK: Camera. It is in the fight, and never stands.

  func shots(_ cue: Cue, _ court: Court) -> [Shot] {
    let far = 1 + 0.42 * court.tall
    let own = court.userTop / 2.1, goal = court.targetTop / 1.8
    var list = [Shot]()
    if cue.cutIn {
      // The face. It fills the picture, then the roar throws it at the lens.
      list.append(Shot(.open(0)) { c, k in
        let slide = 1 - smooth(c.t + 3, 0, 9), roar = Acting.thrown(c.t - 21, 12)
        return Lens(eye: k.from(.user, V3(1.75 - 0.40 * roar, 1.42 - 0.40 * roar, 2.75 - 0.45 * roar - 0.004 * c.t) * far * own),
                    look: k.from(.user, V3(0, (1.56 + 0.20 * roar) * own, 0.35 + 1.6 * slide * slide)),
                    fov: 34 + 8 * roar, roll: 0.06 - 0.16 * roar, shake: 0.22 * roar * exp(-max(0, c.t - 21) / 8))
      })
    }
    list += [
      // Rising. Low before the user while it glows, then slowly up with what breaks out
      // of it, until it roars overhead.
      Shot(.open(cue.cutIn ? 44 : 0)) { c, k in
        let u = smooth(c.hit, cue.cutIn ? -190 : -230, Self.birth), up = smooth(c.hit, Self.birth + 2, -108)
        let a = 0.98 - 0.42 * u - 0.10 * up, r = (4.9 - 0.7 * u + 2.0 * up) * far
        return Lens(eye: k.from(.user, V3(r * cos(a), 0.25 + 0.15 * u + 0.35 * up, r * sin(a))), look: k.from(.user, V3(0.1 * up, 0.95 * own + 2.2 * up, 0.25 * up)),
                    fov: 46 + 12 * up, roll: -0.04 + 0.05 * up, shake: 0.30 * Acting.swell(c.hit, Self.birth, Self.birth + 4, Self.birth + 24))
      },
      // Beside its cheek, once round the hall.
      Shot(.blow(-98)) { c, k in
        let u = smooth(c.hit, -104, -34)
        return follow(c, k) { d in
          let heart = k.along(0.5, V3(0, 1.4, 0)), inward = normalize((heart - d.skull) * V3(1, 0, 1))
          return Lens(eye: d.skull + inward * (5.3 - 2.4 * smooth(c.hit, -104, -62) + 0.2 * u) + d.nose * (1.4 - 0.6 * u) + V3(0, -0.35 + 0.55 * u, 0),
                      look: d.skull + d.nose * (0.16 * d.size) + V3(0, 0.12, 0), fov: 56, roll: -0.10 + 0.13 * u, shake: 0.03)
        }
      },
      // The breath and the bite, straight from the side: the one on the left holds still,
      // the one on the right can only watch. Then the jaws are shut.
      Shot(.blow(-39)) { c, k in
        let wait = smooth(c.hit, -44, -4), go = smooth(c.hit, -11, 3), on = smooth(c.hit, 5, 31), high = Acting.swell(c.hit, 5, 21, 38)
        return Lens(eye: k.from(.target, V3((7.6 - 0.5 * wait - 2.0 * go) * far, 2.0 - 0.3 * go - 0.7 * on, -3.5 + 2.9 * go + 1.7 * on)),
                    look: k.from(.target, V3(0, 2.45 - 1.05 * go + 0.75 * high, -3.6 + 3.4 * go + 1.8 * on)), fov: 48, roll: 0.03 - 0.03 * go,
                    shake: c.hit < 0 ? 0 : 0.28 * exp(-c.hit / 5))
      },
      // Thrown back by the blast; then slowly nearer, and on round the one on the ground
      // until the other comes into the picture behind it.
      Shot(.blow(Self.crash)) { c, k in
        let p = c.hit - Self.crash, w = flight(Self.clock(c.hit), k), kick = Acting.thrown(p, 26), close = smooth(p, 16, 190)
        let a = 0.42 + 0.06 * kick + 0.50 * close + 0.0008 * max(0, p - 60), r = (6.2 + 1.2 * kick - 2.9 * close) * far
        return Lens(eye: k.from(.target, V3(r * cos(a), 0.42 + 0.40 * kick - 0.20 * close * goal, 1.7 + r * sin(a))),
                    look: k.from(.target, V3(0, 0.85 + 0.72 * w.y + 0.8 * kick * (1 - close), 0.9 + 0.7 * close)),
                    fov: 54 - 9 * close, roll: 0.05 - 0.05 * close, shake: p < 0 ? 0 : 0.60 * exp(-p / 8))
      },
    ]
    return list
  }

  private func follow(_ c: Cue, _ k: Court, _ lens: (Dragon) -> Lens) -> Lens {
    // Before it exists and after it is gone, the nearest moment that has it.
    let t = min(48, max(Self.birth + 14, Self.clock(c.hit)))
    return Self.dragon(t, k).map(lens) ?? Lens(eye: k.along(0.5, V3(7, 1.6, 0)), look: k.along(0.5, V3(0, 1, 0)), fov: 46)
  }

  // MARK: Bodies

  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act {
    role == .user ? attacker(cue, court) : victim(cue, court)
  }

  private func attacker(_ c: Cue, _ k: Court) -> Act {
    var a = Act()
    let h = Self.clock(c.hit)
    let home = c.landed ? c.after(-14, 16) : 0
    a.offset.y = 0.10 * Acting.arc(c.rest, -14, 16)
    func track(_ keys: [(Float, Float)]) -> Float { Acting.curve(h, keys) }
    // It moves with what it has let loose: sinks back, throws itself forward.
    a.pitch = track([(-142, 0), (-128, -0.16), (-90, -0.04), (-40, 0), (-14, -0.20), (0, 0.24), (16, 0.10), (28, -0.12), (36, 0.20), (58, 0), (400, 0)]) * (1 - home)
    a.squash = track([(-170, 0), (-150, 0.10), (-141, 0.14), (-132, -0.07), (-110, 0), (400, 0)])
    if k.userSpecies == 334 {
      // The cut-in has a clock of its own, so that a quick text only shortens it.
      a.body = .own(Self.cutIn(c) ? c.t - 212 : h)
    } else {
      a.body = .attack(200 * c.progress, impact: c.landed ? 37 * smooth(c.hit, 0, 90) : nil)
    }
    return a
  }

  /// How far the target leans back, over the whole move.
  private static func tilt(_ h: Float) -> Float {
    Acting.curve(h, [(-60, 0), (-34, 0), (-20, -0.12), (-3, -0.16), (0, -0.10), (0.8, -0.34), (12, -0.40), (22, -0.75), (36, -1.50), (45, -1.20), (57, -1.45), (900, -1.42)])
  }

  /// How the target flies: near, up, forward. In the jaws it goes where they go.
  private func flight(_ h: Float, _ k: Court) -> V3 {
    func track(_ keys: [(Float, Float)]) -> Float { Acting.curve(h, keys) }
    var free = V3(track([(0, 0), (36, 0.1), (400, 0.2)]),
                  track([(0, 0), (6, 0.2), (21, 2.3), (36, 0), (46, 0.80), (57, 0.10), (63, 0.22), (70, 0.12), (150, 0.12), (172, 0), (900, 0)]),
                  track([(-60, 0), (-10, 0.10), (0, 0.10), (36, 2.1), (48, 2.25), (60, 2.3), (400, 2.3)]))
    let hold = smooth(h, -0.8, 0.4) * (1 - smooth(h, Self.crash - 1.5, Self.crash))
    if hold > 0, let d = Self.dragon(h, k) {
      let p = d.skull + d.nose * (0.40 * d.size) - k.target
      // It is held by the middle, and tilts round its feet.
      let lean = Self.tilt(h), half = 0.5 * k.targetTop
      let held = V3(dot(p, k.near) + 0.28, p.y - half * cos(lean), dot(p, k.forward) + half * sin(lean))
      free += (held - free) * hold
    }
    free.y = max(0, free.y)
    return free
  }

  private func victim(_ c: Cue, _ k: Court) -> Act {
    var a = Acting.reel(c, from: 150)
    let h = Self.clock(c.hit)
    let home = c.knockout ? 0 : c.after(-4, 22)
    func track(_ keys: [(Float, Float)]) -> Float { Acting.curve(h, keys) }
    var free = flight(h, k)
    free.z *= 1 - home
    a.offset += free
    // The first frames of that pose are pale. In the jaws it has to stay dark.
    if c.landed, c.hit < 40 { a.body = .hurt(12) }
    // It shrinks from what rears up before it.
    a.turn += track([(0, 0), (400, 0)])
    a.pitch += Self.tilt(h)
      // Tries to get up. Only one that still has health manages.
      + (c.knockout ? 0.34 * Acting.swell(c.hit, 98, 120, 142) + 0.03 * sin(c.t * 0.16) * c.blow(76, 96)
         : 0.34 * Acting.swell(c.hit, 94, 112, 128) + 1.42 * max(c.blow(130, 158), c.after(-26, 4)))
    a.squash += track([(-60, 0), (-20, 0.05), (0, 0.02), (0.8, 0.15), (12, 0), (36, 0.26), (42, -0.04), (54, 0.10), (62, 0), (400, 0)])
    return a
  }

  // MARK: Screen and light

  func screen(_ c: Cue, _ k: Court) -> Screen {
    var s = Screen()
    let h = c.hit
    s.ground = (V3(0.78, 0.09, 0.02), V3(0.07, 0.008, 0.03))
    s.streak = V3(1, 0.45, 0.07)
    s.rush = 1.5
    s.slant = 0.2
    s.titleTint = V3(1, 0.80, 0.20)
    s.title = !c.cutIn ? 0 : c.open(4, 12) + c.open(36, 44)
    let warm = V3(1, 0.66, 0.32)
    func wave(_ at: V3, _ time: Float, _ reach: Float, _ life: Float, _ facing: V3, _ power: Float, rings: Int = 1) {
      if let p = Pulse.burst(at, age: h - time, reach: reach, life: life, facing: facing, rings: rings, power: power, tint: warm) { s.pulses.append(p) }
    }
    if Self.cutIn(c) {
      s.backdrop = 1
      s.flash = V4(1, 0.93, 0.8, 1 - c.open(0, 3))
      s.lines = 0.7 * c.open(20, 24) * (1 - c.open(38, 44))
      let mouth = k.from(.user, V3(0, 1.38, 1.0))
      s.linesFrom = mouth
      s.linesTint = V3(1, 0.93, 0.78)
      for i in 0..<3 {
        if let p = Pulse.burst(mouth, age: c.t - 21 - 6 * Float(i), reach: 3.4, life: 22, rings: 1, power: 1, tint: warm) { s.pulses.append(p) }
      }
      return s
    }
    s.scene = V2(0, Self.dusk(c) * (h > Self.crash ? 1 + 0.8 * (1 - smooth(h, Self.crash + 40, 160)) : 1))
    s.vignette = 0.30 * (1 - c.blow(90, 130))
    s.cast = h < -45 || h > 60
    // It breaks out, roars twice, and the floor gives way.
    wave(k.from(.user, V3(0, 1.0, 0)), Self.birth + 2, 9, 44, .zero, 1.2)
    let hits = Self.contacts(k), mouth = k.from(.user, V3(0.7, 4.3, 0.9))
    for i in 0..<2 { wave(mouth, -119 + 11 * Float(i), 7, 34, .zero, 1.5) }
    wave(k.from(.target, V3(0.1, 0.12, 2.3)), Self.crash + 3, 13, 50, k.up, 1.8)

    s.lines = 0.55 * c.blow(-9, -4) * (1 - c.blow(-1, 0))
    s.linesFrom = k.from(.target, V3(0, 1.1, 0.2))
    s.linesTint = V3(1, 0.74, 0.40)
    // The held breath: the colour drains, everything is still.
    let breath = c.blow(-34, -24) * (1 - c.blow(-11, -7))
    s.tint = V4(0.46, 0.46, 0.80, 0.42 * breath)
    s.vignette += 0.25 * breath
    s.bars = 0.055 * c.blow(-150, -146) * (1 - Self.leave(c)) * (1 - c.after(0, 18))
    (s.dark, s.light) = (V3(0.035, 0.004, 0.020), V3(1, 0.90, 0.66))
    for (i, hit) in hits.enumerated() where h >= hit.time {
      let u = h - hit.time
      if u < 3 {
        s.two = 1
        s.linesFrom = hit.at
      }
      if i == 1, u >= 3 { s.flash.w = 0.10 * exp(-(u - 3) / 1.3) }
    }
    s.flash = V4(1, 0.62, 0.20, s.flash.w < 0.02 ? 0 : s.flash.w)
    s.labels = c.blow(104, 116) * (1 - (c.fall > 0 ? smooth(c.fall, 20, 40) : 0))
    return s
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let t = Self.clock(c.hit)
    let blaze = [0, Self.crash].map { c.hit < $0 ? 0 : 1 - smooth(c.hit - $0, 0, 10) }.max()!
    // What hangs in the jaws keeps its own colour: hardly any lamp, and its own light.
    let prey = smooth(c.hit, -10, -2)
    let gust = 0.92 + 0.08 * sin(c.t * 0.9) * sin(c.t * 0.37)
    let rest = 1 - Self.leave(c)
    if c.hit < Self.crash - 2, let d = Self.dragon(t, k) {
      let on = smooth(c.hit, Self.birth, Self.birth + 14)
      return Lamp(at: d.skull + d.nose * (0.45 * d.size) - V3(0, 0.35, 0), color: V3(1, 0.36, 0.10), radius: 8, strength: on * (0.85 + 0.4 * blaze) * gust * (1 - 0.85 * prey),
                  ambient: 1 - (0.58 - 0.50 * prey) * on)
    }
    if c.hit < 0 {
      let on = Self.cutIn(c) ? 0 : smooth(c.hit, -170, Self.birth)
      return Lamp(at: k.from(.user, V3(0.8, 0.4, 0.8)), color: V3(1, 0.38, 0.10), radius: 5, strength: 1.5 * on * gust, ambient: 1 - 0.55 * on)
    }
    let p = c.hit - Self.crash, fire = 1 - smooth(p, 46, 110)
    return Lamp(at: Self.mark(k) + k.near * (1.6 * smooth(p, 40, 90) - 0.6) + V3(0, 0.3 + 1.7 * fire, 0), color: V3(1, 0.38, 0.14 + 0.08 * fire), radius: 4.5 + 6 * fire,
                strength: (0.55 + 1.9 * fire) * gust * rest, ambient: 1 - (0.36 + 0.22 * fire) * rest)
  }

  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? {
    try? OutrageSurface(device, library, samples: samples)
  }

  // MARK: The dragon

  /// The way of the snout.
  private static func path(_ k: Court, _ t: Float) -> [(Float, V3)] {
    var keys = [(Float, V3)]()
    func add(_ t: Float, _ p: V3) { keys.append((t, p)) }
    func user(_ t: Float, _ x: Float, _ y: Float, _ z: Float) { add(t, k.from(.user, V3(x, y, z))) }
    func goal(_ t: Float, _ x: Float, _ y: Float, _ z: Float) { add(t, k.from(.target, V3(x, y, z))) }
    // The cut before the breath hides that it has flown on and turned: from there on its
    // body lies in one line behind it, and everything points at the target.
    if t >= turn {
      user(turn - 34, -0.6, 1.6, -11)
      user(turn - 16, -0.3, 2.3, -6.5)
      user(turn, 0, 3.3, -1.75)
      user(-30, 0, 3.6, -0.9)
      user(-22, 0.05, 3.75, 0.0)
      user(-12, 0.05, 3.85, -0.15)
      user(-7, 0.05, 3.2, 1.0)
      goal(0, 0, 1.05, 0.80)
      goal(1, 0, 1.06, 0.84)
      // One leap with it, and through the floor.
      goal(9, 0, 1.65, 1.15)
      goal(16, 0, 2.6, 1.65)
      goal(22, 0, 2.95, 2.2)
      goal(28, 0, 2.3, 2.65)
      goal(36, 0.05, 0.1, 2.75)
      goal(41, 0.05, -4.5, 2.75)
      goal(59, 0.05, -22, 2.75)
      return keys
    }
    // The ride: along the far wall, from its user's end to the target's. It flies to the
    // right in the picture, as it does in the next one, so the cut carries it on.
    if t >= ride {
      for i in 0...13 {
        let at = ride - 88 + 12 * Float(i), a = -2.35 - 2.05 * (at - ride) / 59
        add(at, k.along(0.5, V3(4.9 * cos(a), 2.5 + 0.35 * sin(at * 0.055), 4.9 * sin(a))))
      }
      return keys
    }
    // Out of the fire, up, and over.
    user(birth, 0, 0.2, -0.5)
    user(-130, 0.10, 2.0, -0.5)
    user(-118, 0.30, 3.8, -0.2)
    user(-108, 0.80, 4.6, 0.8)
    user(-98, 1.7, 4.5, 2.6)
    add(-88, k.along(0.5, V3(2.85, 3.7, 3.98)))
    return keys
  }
  private static let swell: [(Float, Float)] = [(birth, 0.7), (-128, 1.7), (-112, 2.1), (-60, 2.2), (-34, 2.2), (-10, 2.25), (0, 2.4), (74, 2.6)]
  /// 0 shut, 1 as wide as it was sculpted.
  static func gape(_ t: Float) -> Float {
    Acting.curve(t, [(birth, 0.5), (-126, 0.35), (-117, 1.15), (-102, 1.0), (-90, 0.30), (-60, 0.18), (-34, 0.10), (-13, 0.30), (-5, 1.2), (0, 0.95),
                     (0.5, 0.30), (12, 0.24), (36, 0.20), (80, 0.10)])
  }

  struct Dragon {
    var line: [V3], skull, nose, side, top: V3, size: Float
    /// From the hinge of the jaw to the snout.
    var reach: Float { 0.62 * size }
  }
  /// The body lies on the way that the snout has travelled, newest first.
  static func dragon(_ t: Float, _ k: Court) -> Dragon? {
    let keys = path(k, t), first = t >= turn ? turn - 34 : t >= ride ? ride - 88 : birth
    guard t > birth + 1, t < 58 else { return nil }
    let size = Acting.curve(t, swell)
    // The tail burns away while the prey hangs in the air, so that nothing lies over it.
    var line = [V3](), left = 6.4 * size * Acting.curve(t, [(birth, 1), (0, 1), (74, 1)]), s = t, step: Float = 0.25
    while line.count < 420, s >= first {
      let p = Acting.curve(s, keys)
      if let last = line.last {
        let d = distance(last, p)
        left -= d
        if left < 0 { break }
        if d > 0.05 { line.append(p) }
        step = min(1, max(0.08, step * 0.14 / max(0.01, d)))
      } else { line.append(p) }
      s -= step
    }
    guard line.count > 8 else { return nil }
    // A slow wave runs down the body and keeps it alive when the head waits.
    let count = Float(line.count - 1)
    for i in line.indices {
      let f = Float(i) / count, sway = min(1, 3 * f) * 0.10 * size
      line[i] += V3(0, sway * sin(t * 0.15 - f * 15), 0) + k.near * (sway * cos(t * 0.12 - f * 12))
    }
    // The snout runs ahead of the skull by the length of the jaws.
    let reach = 0.62 * size
    var run: Float = 0, i = 0
    while i < line.count - 6, run < reach {
      run += distance(line[i], line[i + 1])
      i += 1
    }
    // Through the bite, seat the hinge between samples so the prey doesn't
    // jump a whole neck segment while the jaws are closing.
    if t > -5, t < 6, run > reach {
      let back = line[i - 1] - line[i]
      let bite = smooth(t, -5, 0) * (1 - smooth(t, 1, 6))
      line[i] += back * (bite * (run - reach) / max(0.0001, length(back)))
    }
    let nose = normalize(line[0] - line[i] + V3(0, 0.0001, 0))
    // In a dive the brow stays turned to the way it came from.
    let steep = smooth(abs(nose.y), 0.70, 0.98)
    let up = normalize(V3(0, 1, 0) * (1 - steep) - k.forward * (steep * (nose.y < 0 ? -1 : 1)) + V3(0, 0.0001, 0))
    var side = normalize(cross(up, nose)), top = cross(nose, side)
    // Leans into its turns.
    let before = normalize(line[i] - line[min(line.count - 1, i + 8)] + V3(0, 0.0001, 0))
    let lean = min(0.7, max(-0.7, 1.3 * dot(nose - before, side)))
    (side, top) = (side * cos(lean) - top * sin(lean), top * cos(lean) + side * sin(lean))
    return Dragon(line: Array(line[i...]), skull: line[i], nose: nose, side: side, top: top, size: size)
  }

  // MARK: Light that is seen directly

  func draw(_ ink: inout BattleInk, _ c: Cue, _ k: Court, _ view: TakeView) {
    let toEye = view.toEye
    if Self.cutIn(c) {
      let on = c.open(9, 14) * (1 + 0.5 * Acting.swell(c.t, 19, 23, 34))
      guard k.userSpecies == 334 else { return }
      for s: Float in [-1, 1] {
        guard let p = view.userPoint(8, V3(0.20 * s, 1.50, 1.62)) else { continue }
        // The eye that is turned away from the lens only shines past the face.
        ink.flare(p + toEye * 0.12, toEye, 0.55 * on, V4(1, 0.22, 0.03, 0.95 * min(1, on) * (s * dot(k.near, toEye) > -0.2 ? 1 : 0.4)))
      }
      return
    }
    if let d = Self.dragon(Self.clock(c.hit), k), c.hit < Self.crash {
      // The eyes, by where they sit in the sculpture.
      let stare = 0.75 + 0.6 * Acting.swell(c.hit, -34, -20, -4)
      for s: Float in [-1, 1] {
        let p = d.skull + (d.side * (0.31 * s) + d.top * 0.18 + d.nose * 0.36) * d.reach, out = normalize(d.side * s + d.nose * 0.6)
        let seen = smooth(dot(out, normalize(view.eye - p)), 0, 0.35)
        ink.flare(p + out * 0.05, normalize(view.eye - p), 0.26 * d.size * stare, V4(1, 0.30, 0.05, 0.75 * seen))
      }
    }
    for (i, hit) in Self.contacts(k).enumerated() {
      let u = c.hit - hit.time - 3
      guard u > 0, u < 9 else { continue }
      ink.flare(hit.at + toEye * 0.4, toEye, (1.4 + 1.6 * Float(i)) * (1 - smooth(u, 1, 8)), V4(1, 0.40, 0.08, 0.7 * (1 - smooth(u, 0, 8))))
    }
  }
}

extension TakeView {
  /// A point given in the creature's bind pose, where its skeleton carries it now.
  func userPoint(_ joint: Int, _ v: V3) -> V3? {
    guard userBones.indices.contains(joint) else { return nil }
    let q = userBones[joint] * V4(v, 1)
    return userWorldPoint(V3(q.x, q.y, q.z))
  }
}

extension BattleInk {
  /// A light seen directly (inkFragment brush 17), with a thin cross unless `cross` is false.
  mutating func flare(_ p: V3, _ view: V3, _ radius: Float, _ color: V4, cross plain: Bool = true) {
    guard color.w > 0.004, radius > 0.002 else { return }
    let right = normalize(cross(V3(0, 1, 0), view)), top = cross(view, right)
    func corner(_ x: Float, _ y: Float) -> Vertex {
      Vertex(position: p + right * (x * radius) + top * (y * radius), color: color, brush: V4(x, y, 17, plain ? 0 : 1))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }
}
