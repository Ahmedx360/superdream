import simd

/// Eruption travels under the floor. The first vent opens beneath the
/// attacker. Each following vent opens further down the same fracture.
struct EruptionTake: PaintedMove {
  private let lava = V3(1, 0.056, 0.006)
  private let hot = V3(1, 0.58, 0.062)
  private let sun = V3(1, 0.91, 0.48)

  private func center(_ k: Court) -> V3 {
    k.from(.target, V3(0, k.targetTop * 0.49, -k.targetFront * 0.21))
  }

  func shots(_ cue: Cue, _ k: Court) -> [Shot] {
    [
      Shot(.open(0)) { c, k in
        let swing = c.blow(-426, -291)
        var l = k.portrait(
          .user, size: 1.91 - 0.61 * swing, angle: -0.76 + swing * 1.44,
          height: 0.31 + 0.18 * swing, tilt: 1.27 - 1.47 * swing, bank: 0.052)
        l.shake = 0.011 * Acting.arc(c.hit, -390, -287)
        return l
      },
      Shot(.blow(-288)) { c, k in
        let snap = c.blow(-288, -233)
        return k.portrait(
          .user, size: 1.48 - 0.27 * snap, angle: 0.86 + 0.31 * snap,
          height: 0.49 + 0.09 * snap, tilt: -0.19, bank: -0.082)
      },
      Shot(.blow(-232)) { c, k in
        let tilt = c.blow(-185, -162)
        let rise = Acting.swell(c.hit, -232, -188, -160)
        var l = k.portrait(
          .user, size: 1.23 + rise * 0.14 + tilt * 0.08, angle: 1.06 - c.blow(-232, -159) * 0.82,
          height: 0.56 + 0.23 * rise - 0.20 * tilt, tilt: -0.34 + tilt * 0.11,
          bank: -0.089 * (1 - tilt))
        l.shake = 0.052 * Acting.swell(c.hit, -165, -159, -130)
        return l
      },
      Shot(.blow(-144)) { c, k in
        let run = c.blow(-144, -45)
        var l = k.twoShot(
          0.27 + run * 0.46, reach: 0.91 - run * 0.25, rise: 0.18 + run * 1.28,
          aim: 0.41, slant: -0.68 + run * 1.17, bank: 0.075 - run * 0.15)
        l.shake = 0.015 * (1 - run)
        return l
      },
      Shot(.blow(-46)) { c, k in
        let pull = c.blow(-45, -9)
        let burst = 1 - pow(1 - c.blow(-4, 35), 3)
        var l = k.portrait(
          .target, size: 1.98 - 0.66 * pull + 2.37 * burst, angle: 0.89 - 1.27 * burst,
          height: 0.44 + burst * 0.79, tilt: 0.74 - 0.79 * pull + burst * 1.51,
          bank: 0.127 - 0.19 * burst)
        l.shake = 0.072 * Acting.swell(c.hit, -3, 0, 28)
        return l
      },
      Shot(.blow(37), ease: 15) { c, k in
        k.twoShot(0.54, reach: 1.17, rise: 0.13 + c.blow(44, 91) * 0.59, aim: 0.62, slant: -0.31)
      },
    ]
  }

  func act(_ role: Role, _ c: Cue, _ k: Court) -> Act {
    guard role == .user else { return Acting.hurt(c, k, force: 1.29) }
    var a = Act()
    let t = c.hit
    let low = Acting.swell(t, -385, -289, -258) + Acting.swell(t, -263, -235, -209)
    let lift = Acting.swell(t, -232, -188, -160)
    let slam = Acting.swell(t, -180, -161, -101)
    let roar = Acting.swell(t, -151, -93, -36)
    a.pitch = 0.17 * low - 0.32 * lift + 0.38 * slam - 0.11 * roar
    a.squash = 0.08 * low + 0.13 * slam
    a.stretch = 0.08 * lift
    a.bank = -0.042 * lift + 0.031 * roar
    a.turn = -0.26 * low + 0.21 * lift + 0.04 * roar
    a.offset = V3(0, 0.13 * lift, 0.22 * slam - 0.13 * lift)
    a.body = .attack(
      200 * c.blow(-233, -158), impact: t >= -158 ? min(37, t + 158) : nil,
      own: k.userSpecies == 405 ? c.hit : nil)
    return a
  }

  func screen(_ c: Cue, _ k: Court) -> Screen {
    var s = Screen()
    let launch = c.open(3, 30) * c.blow(-447, -390)
    let late = c.blow(43, 85)
    let heat = c.blow(-376, -194) * (1 - late)
    s.home = 1 - launch * (1 - late)
    s.labels = 1 - launch * (1 - c.blow(36, 65))
    s.vignette = 0.43 * heat
    s.tint = V4(1, 0.56, 0.61, 0.59 * heat)
    s.headline(
      c, start: -288, stop: -232, paper: V3(0.81, 0.064, 0.013), ink: V3(0.11, 0.004, 0.042),
      light: V3(1, 0.83, 0.24), slant: 0.26)
    s.lines = 0.021 * Acting.swell(c.hit, -19, 1, 16)
    s.linesFrom = center(k)
    s.linesTint = hot
    s.ring(k.user, age: c.hit + 160, radius: 3.8, life: 31, strength: 1.11, color: hot)
    s.ring(k.along(0.64), age: c.hit + 68, radius: 2.7, life: 26, strength: 0.69, color: lava)
    if c.landed {
      s.ring(center(k), age: c.hit, radius: 4.3, life: 23, strength: 1.31, color: sun)
      s.ring(k.target, age: c.hit - 8, radius: 5, life: 39, strength: 1.16, color: lava)
      s.flash = V4(1, 0.82, 0.41, 0.29 * (1 - c.blow(0, 6)))
    }
    return s
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let ramp = c.blow(-417, -305) * (1 - c.blow(45, 84))
    let launch = c.blow(-159, -23)
    let tremor = Acting.swell(c.hit, -183, -160, -127)
    let burst = c.blow(-31, 0) * (1 - c.blow(16, 49))
    let flicker = 0.69 + 0.09 * sin(c.t * 0.33) + 0.052 * cos(c.t * 0.77)
    let p = k.along(launch, V3(0.46, 0.19 + 0.82 * burst * c.blow(0, 14), 0.36 * (1 - launch)))
    let brightness = ramp * flicker + 1.6 * tremor + burst * (1.04 + 1.27 * c.blow(-3, 6))
    return Lamp(
      at: p, color: V3(1, 0.24 + 0.33 * burst, 0.037), radius: 2.64 + burst * 2.4,
      strength: brightness, ambient: 1 - 0.72 * ramp + 0.19 * burst)
  }

  func volume(_ c: Cue, _ k: Court, _ view: TakeView) -> MoveVolume? {
    guard c.hit > -248, c.hit < 78 else { return nil }
    let front = c.blow(-159, -23)
    let core = k.along(front)
    let gain = c.blow(-247, -165) * (1 - c.blow(29, 78))
    return MoveVolume(
      medium: .ash, origin: k.user, destination: k.target, center: core,
      radius: max(0.89, 0.75 * k.userFront), gain: gain)
  }

  func paint(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let t = c.hit
    guard t > -424, t < 106 else { return }
    let u = k.up
    let x = k.near
    let z = k.forward
    let n = MoveCanvas.noise
    let source = k.user + u * 0.028
    let finish = k.target + u * 0.033
    let grow = c.blow(-414, -236)
    let crush = Acting.swell(t, -182, -159, -129)
    let cool = 1 - c.blow(-122, -27)
    ink.plane(
      .crack, k.along(0.5, V3(0, 0.023, 0)), x * 3.3, z * (0.5 * k.gap + 3.3),
      lava, 1, V3(k.gap, t, k.userFront))
    if cool > 0 {
      let heat = grow * cool * (0.79 + 0.13 * sin(t * 0.24))
      ink.sprite(
        .light, source + z * k.userFront, 1.23, lava, heat * 0.39 + crush * 0.51, V3(6, 0, 0))
      for i in 0..<44 {
        let f = n(i + 41) + c.t * (0.009 + 0.011 * n(i))
        let phase = f - floor(f)
        let a = n(i + 135) * 6.28
        let d = x * cos(a) + z * sin(a)
        let rise = min(1.64, k.userTop) * (0.35 + n(i + 8))
        let p = source + d * (0.63 + n(i + 61) * 0.65 + 0.27 * phase)
        let ember = p + u * (rise * phase * grow * grow)
        let edge = 0.012 + n(i + 18) * 0.016
        ink.streak(ember, ember + u * (0.04 + edge * 3), edge, hot, heat * sin(.pi * phase))
      }
    }

    // Each fault throws up two banks of stones. Melt bursts through the
    // gaps, arches across the fissure and sheds incandescent droplets.
    for i in 0..<26 {
      let sign: Float = i.isMultiple(of: 2) ? 1 : -1
      let row = (Float(i / 2) + 0.81 * n(i + 19)) / 13
      let track = 0.5 - 0.5 * cos(.pi * row)
      let lateral = 0.21 + n(i + 36) * 0.43
      let point = k.along(track, V3(sign * lateral, 0, 0))
      let age = t + 159 - row * 136 + n(i + 198) * 4
      let force = Acting.swell(age, -8, 10 + 6 * n(i), 65 + n(i + 2) * 26)
      if force <= 0.001 { continue }
      let seed = n(i + 142)
      let width = (0.18 + 0.26 * n(i + 124)) * sqrt(force)
      let side = x * sign
      let lean = side * (0.14 + 0.47 * seed) + z * (n(i + 5) - 0.42) * 0.61
      let pointUp = u * (0.16 + seed * 0.31 + 0.16 * n(i + 17))
      ink.shard(
        point - u * 0.19, (lean + pointUp) * force + u * 0.18, width, seed * 6, ice: false,
        heat: 0.13 + 0.68 * force, seed: seed)
      if i % 3 == 1 || age < 0 { continue }
      let vent = k.along(track, V3(0.084 * sign, -0.11, 0))
      let power: Float = 0.65 + 1.52 * n(i + 409)
      let life = 36 + 16 * n(i + 51)
      let drift = side * (0.74 + seed * 0.47) + z * (0.53 + 0.81 * n(i + 136))
      fountain(
        &ink, at: vent, drift: drift, rise: power, size: 0.105 + seed * 0.23,
        age: age, life: life, seed: i)
    }
    let surge = c.blow(-81, -1)
    let glow = surge * (1 - c.blow(39, 88))
    guard glow > 0 else { return }
    ink.sprite(.light, finish, 1.67, lava, 0.51 * glow, V3(5, 0, 0))
    if t < 0 {
      for i in 0..<25 {
        let a = Float(i) * 2.399
        let d = x * cos(a) + z * sin(a)
        let h = 0.81 + n(i + 60) * 0.42
        let lift = glow * glow * (0.19 + n(i + 5) * 0.71)
        let p = finish + d * h + u * lift
        let size = 0.009 + 0.054 * glow * n(i)
        ink.shard(p, u * size * 2, size, a + t * 0.04, ice: false, heat: 0.86, seed: n(i + 15))
      }
      return
    }
    burst(&ink, at: finish, c, k)
  }

  private func fountain(
    _ ink: inout MoveCanvas, at vent: V3, drift: V3, rise: Float, size: Float,
    age: Float, life: Float, seed: Int
  ) {
    let n = MoveCanvas.noise
    let feed = 0.27 + n(1217 + seed) * 0.31
    let phase = age / life
    guard phase < 1 + feed, phase > 0 else { return }
    ink.fountain(
      vent, drift: drift, rise: rise, radius: size, phase: phase,
      feed: feed, seed: n(seed))
    let up = V3(0, 1, 0)
    for j in 0..<16 {
      let key = 173 + seed * 16 + j
      let h = n(key + 894)
      let f = phase + 0.21 * h - n(key + 46) * feed
      guard f > 0, f < 1 else { continue }
      let side = cross(up, drift) * (n(key) - 0.5) * (0.7 + f * 0.64)
      let power = rise * (0.76 + 0.57 * n(key + 147))
      let path = drift * (0.86 + h * 0.54) + side * 0.54
      let point = vent + path * f + up * (power * 4 * f * (1 - f))
      let axis = normalize(path + up * (4 * power * (1 - 2 * f)))
      let bead = n(key + 82)
      let r = size * (0.029 + 0.218 * bead * bead) * sqrt(sin(.pi * f))
      ink.shard(
        point - axis * r, axis * (r * (2.9 + 5.3 * abs(f - 0.5))), r, h * 5, ice: false,
        heat: 1.49 - 0.76 * f, seed: h, molten: true)
      if j.isMultiple(of: 3) {
        ink.sprite(.light, point, 4.5 * r, hot, 0.39, V3(5, 0, 0))
      }
    }
  }

  private func burst(_ ink: inout MoveCanvas, at base: V3, _ c: Cue, _ k: Court) {
    let t = c.hit
    let n = MoveCanvas.noise
    let u = k.up
    let x = k.near
    let z = k.forward
    let blast = smooth(t, 0, 8) * (1 - smooth(t, 20, 47))
    let d = smooth(t, 0, 22)
    let shell = min(1, t / 25)
    if shell < 1 {
      let radius = 3.11 * (1 - (1 - shell) * (1 - shell)) + 0.22
      ink.plane(
        .shock, base + u * 0.036, x * radius, z * radius, hot, 1.3 * (1 - shell),
        V3(0.81, 0.019, t * 0.22))
    }
    // The crust buckles. A broken ring of slabs peels up around the vent.
    for i in 0..<19 {
      let a = (Float(i) + n(i + 123) * 0.61) * 0.331
      let dir = x * cos(a) + z * sin(a)
      let h = n(i + 228)
      let age = t - 6 * h
      let life = Acting.swell(age, -4, 11, 61)
      if life < 0.005 { continue }
      let p = base + dir * (0.71 + 0.59 * h + 0.92 * d)
      let ray = u * (0.44 + h * 1.03) + dir * (0.42 + 0.66 * d)
      let depth = 0.063 + 0.26 * h
      let shape = ray * (life * 0.66)
      ink.shard(
        p - u * 0.35, shape + u * 0.35, depth * life, a, ice: false, heat: 0.99 - d * 0.57,
        shoulder: 0.42 + 0.35 * n(i + 201), seed: h)
    }

    for i in 0..<18 {
      let a = Float(i) * 2.399 + 0.37 * n(i + 503)
      let dir = x * cos(a) + z * sin(a)
      let far = 1 - smooth(dot(dir, x), -0.41, 0.62)
      let h = n(i + 728)
      let point = base + dir * (0.22 + 0.24 * h) - u * 0.16
      let height = 0.78 + (1.34 + 2.26 * far) * n(313 + i)
      fountain(
        &ink, at: point, drift: dir * (1.27 + 2.04 * h), rise: height,
        size: 0.114 + 0.18 * h, age: t - 11.4 * n(i + 543), life: 36 + 21 * h, seed: i + 465)
    }

    ink.sprite(.light, base + u * 0.53, 2.21, lava, blast * 0.32, V3(4, 0, 0))
    ink.sprite(
      .flare, base + u * 0.61, 3.1, sun, 0.89 * (1 - c.blow(1, 9)), tilt: -0.09, height: 0.41)
    for i in 0..<88 {
      let f = (t - 10 * n(i + 321)) / (36 + 51 * n(i + 797))
      if f <= 0 || f >= 1 { continue }
      let a = Float(i) * 2.4
      let dir = x * cos(a) + z * sin(a)
      let length = 1 + 3.1 * n(i + 20)
      let high = 0.83 + 3.71 * n(i + 138)
      let start = base + dir * 0.18
      func arc(_ k: Float) -> V3 {
        start + dir * (length * k) + u * (high * (4 * k * (1 - k)))
      }
      let p = arc(f)
      let scale = 0.19 + 0.81 * (1 - smooth(f, 0.41, 1))
      let size = 0.029 + 0.098 * n(i + 76)
      if i % 3 == 0 {
        let spin = 8 * f + a
        let axis = (dir * sin(spin) + u * cos(spin)) * size * scale
        ink.shard(
          p - axis, axis * 2.23, size * scale, spin, ice: false, heat: 0.86 - f * 0.47,
          shoulder: 0.52,
          seed: n(i))
        ink.streak(arc(max(0, f - 0.14)), p, size * 0.82, lava, scale * 0.83)
      } else {
        ink.streak(arc(max(0, f - 0.063)), p, size * 0.22, hot, scale * 1.3)
        ink.sprite(.light, p, size * 0.56, sun, scale * 0.86)
      }
    }
  }
}
