import simd

/// Shadow Ball. Matter falls into a small suspended well before it
/// accelerates across the stage, collapses and leaves a ring of light.
struct ShadowBallTake: PaintedMove {
  private let dusk = V3(0.084, 0.017, 0.31)
  private let violet = V3(0.56, 0.081, 1)
  private let lilac = V3(0.83, 0.53, 1)
  private let magenta = V3(1, 0.051, 0.52)

  private func well(_ t: Float, _ k: Court) -> V3 {
    let hover = smooth(t, -184, -124)
    let pull = Acting.swell(t, -91, -69, -44)
    let height = k.userTop * (0.35 + 0.18 * hover + 0.058 * pull)
    let source = k.from(
      .user, V3(0.12 * hover, height, k.userFront + 0.55 - 0.16 * pull + 0.24 * smooth(t, -67, -47))
    )
    let impact = k.from(.target, V3(0, 0.59 * k.targetTop, -k.targetFront * 0.66 - 0.085))
    let flight = smooth(t, -50, -1)
    let q = source + (impact - source) * flight
    return q + (k.near * 0.29 + k.up * 0.34) * sin(.pi * flight)
  }

  func shots(_ cue: Cue, _ k: Court) -> [Shot] {
    [
      Shot(.open(0)) { c, k in
        let q = c.blow(-219, -147)
        var l = k.portrait(
          .user, size: 1.54 - 0.58 * q, angle: 0.43 + 0.81 * q,
          height: 0.61, tilt: 0.31 - 0.59 * q, bank: 0.061 - 0.11 * q)
        l.look += k.forward * (0.16 * k.userFront) + k.up * 0.09
        return l
      },
      Shot(.blow(-135)) { c, k in
        let q = c.blow(-134, -50)
        var l = k.portrait(
          .user, size: 1.42 + q * 0.29, angle: 0.57 - 0.41 * q,
          height: 0.49, tilt: 0.24 + 0.21 * q, bank: 0.12 - 0.23 * q)
        l.look += (well(c.hit, k) - l.look) * 0.39
        l.shake = 0.015 * Acting.swell(c.hit, -78, -53, -42)
        return l
      },
      Shot(.blow(-47)) { c, k in
        let q = c.blow(-46, -3)
        var l = k.twoShot(
          0.45 + q * 0.32, reach: 0.85 - 0.16 * q, rise: 0.45 - 0.57 * q,
          aim: 0.61, slant: 0.53 - 1.13 * q, bank: -0.11 + q * 0.26)
        l.look += (well(c.hit, k) - l.look) * 0.52
        return l
      },
      Shot(.blow(-5)) { c, k in
        let snap = 1 - pow(1 - c.blow(-5, 25), 3)
        var l = k.portrait(
          .target, size: 1.36 + 1.09 * snap, angle: 0.71 - 1.31 * snap,
          height: 0.52, tilt: -0.03 + 0.22 * snap, bank: -0.13 + 0.18 * snap)
        l.shake = 0.042 * Acting.swell(c.hit, -4, 0, 19)
        return l
      },
      Shot(.blow(29), ease: 12) { c, k in
        k.twoShot(0.61, reach: 1.13, rise: 1.6 - c.blow(36, 72) * 0.87, aim: 0.68, slant: -0.29)
      },
    ]
  }

  func act(_ role: Role, _ c: Cue, _ k: Court) -> Act {
    guard role == .user else { return Acting.hurt(c, k, force: 1.17) }
    var a = Act()
    let t = c.hit
    let reach = Acting.swell(t, -140, -104, -75)
    let pull = Acting.swell(t, -104, -69, -49)
    let shoot = c.blow(-60, -43) * (1 - c.blow(-28, 19))
    let float = Acting.arc(t, -190, -51)
    let buoyant: Float = k.userSpecies == 94 ? 1 : 0
    a.offset = V3(0.083 * pull, 0.23 * float * buoyant, 0.19 * reach - 0.23 * pull + 0.28 * shoot)
    a.turn = 0.28 * reach - 0.43 * pull + 0.24 * shoot
    a.pitch = -0.09 * float - 0.24 * pull + 0.33 * shoot
    a.bank = -0.09 * reach + 0.12 * pull - 0.16 * shoot
    a.squash = 0.12 * pull + 0.086 * shoot
    a.stretch = 0.092 * reach
    a.body = .attack(
      200 * c.blow(-111, -48), impact: t > -48 ? min(t + 48, 37) : nil,
      own: k.userSpecies == 94 ? c.hit : nil)
    return a
  }

  func screen(_ c: Cue, _ k: Court) -> Screen {
    let open = c.open(1, 25) * (1 - c.blow(26, 59))
    var s = Screen()
    let night = c.blow(-202, -113) * (1 - c.blow(8, 55))
    s.home = 1 - open
    s.labels = 1 - c.open(1, 22) * (1 - c.blow(19, 42))
    s.tint = V4(0.61, 0.28, 0.95, 0.53 * night)
    s.vignette = 0.61 * night
    let orb = well(c.hit, k)
    if let pull = Pulse.gather(
      orb, left: -44 - c.hit, reach: 2.35, life: 78, power: 0.79, tint: violet)
    {
      s.pulses.append(pull)
    }
    s.lines = 0.029 * Acting.swell(c.hit, -49, -30, -8)
    s.linesTint = lilac
    s.linesFrom = orb
    if c.landed {
      s.ring(orb, age: c.hit, radius: 3.34, life: 31, strength: 1.02, color: violet)
      s.ring(orb, age: c.hit - 6, radius: 2.28, life: 20, strength: 0.82, color: lilac)
    }
    return s
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let night = c.blow(-197, -131) * (1 - c.blow(9, 53))
    let swell = Acting.swell(c.hit, -122, -66, -33)
    let flash = Acting.swell(c.hit, -4, 3, 31)
    let orb = well(c.hit, k)
    let color = V3(0.69, 0.11 + 0.28 * flash, 1)
    return Lamp(
      at: orb + k.near * 0.48, color: color, radius: 1.84 + 2.11 * flash,
      strength: night + 1.51 * swell + 0.98 * flash, ambient: 1 - 0.83 * night + 0.29 * flash)
  }

  func volume(_ c: Cue, _ k: Court, _ view: TakeView) -> MoveVolume? {
    guard c.hit > -190, c.hit < 55 else { return nil }
    let a = c.blow(-187, -81)
    let radius = 0.13 + a * 0.49 + 0.07 * Acting.swell(c.hit, -79, -57, -43)
    let gain = c.blow(-190, -156) * (1 - c.blow(20, 55))
    return MoveVolume(
      medium: .gravity, origin: well(-50, k), destination: well(0, k),
      center: well(min(0, c.hit), k), radius: radius, gain: gain)
  }

  func paint(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let t = c.hit
    let strength = c.blow(-187, -128) * (1 - c.blow(24, 62))
    guard strength > 0 else { return }
    let p = well(t, k)
    let n = MoveCanvas.noise
    let active = c.blow(-168, -84)
    let radius = 0.21 + active * 0.58 + 0.073 * Acting.swell(t, -79, -57, -43)
    let burst = c.blow(-3, 14) * (1 - c.blow(16, 36))
    let swell = radius * (1 + 1.58 * burst + 0.13 * c.blow(-50, -22))
    let u = normalize(k.up + 0.42 * k.forward)
    let r = normalize(cross(u, k.near))
    let dir = k.near
    let bright = c.blow(-184, -121) * (1 - c.blow(12, 35))
    let place = V3(p.x, 0.042, p.z)
    ink.plane(.light, place, k.near * 1.74, k.forward * 1.74, dusk, 0.89 * strength, V3(4, 0, 0))
    ink.sprite(.light, p, swell * 1.88, violet, 0.12 * bright, V3(4, 0, 0))
    // Draw behind the ball first. Small particles accelerate as they fall in.
    for i in 0..<71 {
      let seed = n(i + 524)
      let time = seed + c.t * (0.009 + 0.016 * n(i + 73))
      let f = time - floor(time)
      let a = 2.4 * Float(i) - f * f * 4.88
      let drift = r * cos(a) + u * sin(a)
      let radial = 1.92 * (1 - f * f) + 0.054
      let wind = drift + dir * (n(i + 61) - 0.5)
      let q = p + wind * radial * swell
      let tangent = r * (-sin(a)) + u * cos(a)
      let fade = sin(.pi * f) * bright
      let trail = tangent * radial * swell * 0.124 + drift * 0.095
      let size = 0.006 + 0.019 * seed
      ink.streak(q + trail, q, size, i % 5 == 0 ? magenta : lilac, fade)
    }
    // The filaments feed the accretion plane and keep spinning after
    // release. Follow previous points on the curve in three dimensions.
    if t > -60, t < 11 {
      for j in 0..<12 {
        let h = n(j + 417)
        let phase = (t + 62) * 0.058 + h
        let turn = phase - floor(phase)
        let color = j % 3 == 1 ? V3(0.27, 0.19, 1.21) : magenta
        let altitude = h * 0.32 + 0.28
        let start = 0.73 * turn
        var path = [V3]()
        for i in 0...25 {
          let f = start + Float(i) / 25 * 0.48
          let a = 2.4 * Float(j) - 4.12 * f + c.hit * 0.071
          let d = (k.near * cos(a) + k.up * sin(a)) * altitude
          let size = 0.51 + 0.44 * sin(.pi * f)
          path.append(well(t - 24 * f, k) + d * size - k.forward * (0.56 * f))
        }
        let amount = Acting.swell(t, -55, -23, 9) * sin(.pi * turn)
        ink.line(path, 0.012 + h * 0.026, color, amount * 0.91, taper: 0.29, brush: .flow)
      }
    }
    if c.landed { unravel(&ink, c, k) }
  }

  private func unravel(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let n = MoveCanvas.noise
    let p = well(0, k)
    // The crest flashes out into curved jets. Each jet travels in a
    // different inclined plane, carrying the angular momentum of the disc.
    for j in 0..<29 {
      let key = 943 + j * 3
      let seed = n(key)
      let phase = (c.hit - 8 * n(key + 1)) / (17 + seed * 27)
      guard phase > 0, phase < 1 else { continue }
      let angle = Float(j) * 2.4
      let slope = (n(key + 2) - 0.34) * 1.98
      let reach = 0.96 + seed * 2.12
      var points = [V3]()
      for i in 0...21 {
        let f = max(0, phase - Float(i) / 21 * 0.36)
        let r = reach * (1 - pow(1 - f, 3))
        let a = angle - f * (0.28 + seed)
        let d = k.near * cos(a) + k.forward * sin(a) + k.up * (slope - f * 0.32)
        points.append(p + d * r)
      }
      let life = Acting.swell(phase, 0, 0.22, 0.92)
      let color = j % 3 == 0 ? lilac : j % 3 == 1 ? violet : magenta
      ink.line(points, 0.04 + 0.05 * seed, color, life * 1.05, taper: 0.92, brush: .flow)
    }
    for i in 0..<72 {
      let f = (c.hit - 4 * n(i + 279)) / (28 + 41 * n(i + 712))
      if f <= 0 || f >= 1 { continue }
      let a = Float(i) * 2.4 + f * 1.26
      let dir = k.near * cos(a) + k.forward * sin(a)
      let life = 1 - smooth(f, 0.36, 1)
      let reach = 1.1 + 2.33 * n(i + 352)
      let shot = (1 - (1 - f) * (1 - f)) * reach
      let loc = p + dir * shot + k.up * ((n(i + 113) - 0.29) * 2.61 * sin(f * 2.1))
      let width = life * (0.011 + 0.092 * n(i + 28))
      let axis = k.up * sin(9 * f + a) + dir * cos(9 * f + a)
      let side = cross(axis, ink.view.toEye)
      if i % 4 == 0 {
        ink.sprite(.flare, loc, width * 3.21, lilac, life, tilt: a)
      } else {
        ink.plane(
          .spark, loc, side * width, axis * width * 2.15, i % 2 == 0 ? violet : magenta, life)
        ink.streak(loc - dir * (life * 0.26), loc, width * 0.24, lilac, 0.87 * life)
      }
    }
    let flash = (1 - c.blow(1, 14))
    ink.sprite(
      .flare, p + ink.view.toEye * 0.68, 2.24, lilac, flash * 1.92, tilt: -0.15, height: 0.43)
  }
}
