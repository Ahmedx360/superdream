import simd

/// Volt Tackle. Trace a charge in the air, catch the attacker from below
/// as it jumps, then follow the last dash to the opponent's leading edge.
struct VoltTackleTake: PaintedMove {
  private let gold = V3(1, 0.54, 0.025)
  private let sky = V3(0.10, 0.66, 1)
  private let white = V3(1, 0.97, 0.57)

  private func reach(_ k: Court) -> Float {
    max(0.54, k.gap - k.targetFront * 0.78 - k.userFront * 1.07)
  }

  private func path(_ t: Float, _ k: Court) -> V3 {
    let jump = Acting.arc(t, -101, -49)
    let lunge = smooth(t, -34, 1)
    let fall = 1 - smooth(t, 1, 43)
    let charged = smooth(t, -131, -107) * (1 - smooth(t, -37, -8))
    let height = min(1.42, max(0.12, k.targetTop * 0.58 - k.userTop * 0.42))
    let leap = 0.46 * jump + 0.51 * Acting.arc(t, -37, 3)
    let up = leap + height * lunge * (1 - smooth(t, 3, 25)) + 0.47 * Acting.arc(t, 2, 30)
    let across = reach(k) * lunge * fall
    let feint = 0.31 * sin(6.28 * jump * 0.38) - 0.17 * Acting.arc(t, -49, -6)
    return V3(feint, up, across - 0.35 * charged - 0.13 * Acting.arc(t, 25, 64))
  }

  private func center(_ t: Float, _ k: Court) -> V3 {
    k.from(.user, path(t, k) + V3(0, 0.49 * k.userTop, k.userFront * 0.24))
  }

  func shots(_ cue: Cue, _ k: Court) -> [Shot] {
    [
      Shot(.open(0)) { c, k in
        let pull = c.blow(-341, -201)
        return k.portrait(
          .user, size: 1.61 - 0.53 * pull, angle: -0.17 + 0.84 * pull, height: 0.55,
          tilt: 0.39 - 0.53 * pull, bank: -0.047)
      },
      Shot(.blow(-198)) { c, k in
        let shift = c.blow(-198, -147)
        var l = k.portrait(
          .user, size: 1.46 - 0.28 * shift, angle: 0.87 - 0.49 * shift, height: 0.495, tilt: -0.065,
          bank: 0.07)
        l.look.y -= 0.021 * k.userTop
        return l
      },
      Shot(.blow(-147)) { c, k in
        let dolly = c.blow(-147, -54)
        let lift = path(c.hit, k)
        let step = k.near * lift.x + k.forward * (lift.z + 0.12 * dolly) + k.up * (0.69 * lift.y)
        return k.portrait(
          .user, size: 1.18 + 0.27 * dolly, angle: 0.85 - 0.87 * dolly, height: 0.57,
          tilt: -0.36 + 0.42 * dolly, bank: -0.042, eyeOffset: step * 0.41, lookOffset: step)
      },
      Shot(.blow(-53)) { c, k in
        let rush = c.blow(-43, -7)
        var l = k.twoShot(
          0.28 + rush * 0.25, reach: 0.91 + rush * 0.01, rise: 0.38 - 0.61 * rush,
          aim: 0.5, slant: -0.44 + 0.64 * rush, bank: 0.12 - 0.21 * rush)
        l.shake = 0.024 * Acting.arc(c.hit, -37, -23)
        return l
      },
      Shot(.blow(-8)) { c, k in
        let recoil = c.blow(-1, 26)
        var l = k.twoShot(
          0.73 - 0.19 * recoil, reach: 0.77 + 0.44 * recoil,
          rise: -0.19 + 0.67 * recoil, aim: 0.54, slant: 0.04 - 0.39 * recoil,
          bank: 0.11 * (1 - recoil))
        if c.landed { l.shake = 0.073 * (1 - c.blow(1, 22)) }
        return l
      },
    ]
  }

  func act(_ role: Role, _ c: Cue, _ k: Court) -> Act {
    guard role == .user else { return Acting.hurt(c, k, force: 1.07) }
    var a = Act()
    let h = c.hit
    let ready = c.blow(-210, -164) * (1 - c.blow(-132, -100))
    let compress = Acting.swell(h, -145, -106, -91) + Acting.swell(h, -63, -46, -32)
    let shoot = c.blow(-45, -22) * (1 - c.blow(0, 6))
    a.offset = path(h, k)
    a.turn = 0.55 * ready - 0.22 * compress + 0.18 * Acting.ring(h, 28, 24)
    a.pitch = 0.18 * compress - 0.24 * Acting.arc(h, -107, -74) + 0.66 * shoot
    a.pitch -= 0.39 * Acting.swell(h, 1, 10, 34)
    a.bank = 0.15 * c.blow(-52, -22) * (1 - c.blow(3, 22))
    a.squash = 0.19 * compress + 0.16 * Acting.swell(h, 22, 31, 45)
    a.stretch = 0.09 * Acting.arc(h, -40, -8)
    a.flash = 0.067 * shoot
    a.body = .attack(
      200 * c.blow(-146, -8), impact: c.landed ? min(37, h) : nil,
      own: k.userSpecies == 25 ? c.hit : nil)
    return a
  }

  func screen(_ c: Cue, _ k: Court) -> Screen {
    var s = Screen()
    let live = c.open(3, 35) * c.blow(-363, -274)
    let full = live * (1 - c.blow(35, 70))
    let charged = c.blow(-276, -101) * (1 - c.blow(3, 26))
    s.home = 1 - full
    s.labels = 1 - live * (1 - c.blow(13, 36))
    s.vignette = charged * 0.47
    s.tint = V4(0.51, 0.71, 1, 0.51 * charged)
    s.lines = 0.07 * c.blow(-48, -34) * (1 - c.blow(-27, -11))
    s.linesTint = white
    s.linesFrom = center(c.hit, k)
    if c.cutIn {
      s.headline(
        c, start: -198, stop: -147, paper: V3(0.08, 0.29, 0.52),
        ink: V3(0.01, 0.013, 0.075), light: V3(1, 0.79, 0.11), slant: -0.18)
    }
    s.ring(k.user, age: c.hit + 39, radius: 2.1, life: 19, strength: 0.92, color: sky)
    if c.landed {
      s.ring(center(0, k), age: c.hit, radius: 3.57, life: 24, strength: 1.11, color: sky)
      s.ring(k.target, age: c.hit - 6, radius: 2.93, life: 27, strength: 0.88, color: gold)
    }
    return s
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let pulse = c.blow(-319, -108) * (1 - c.blow(9, 51))
    let flash = c.blow(-7, 0) * (1 - c.blow(5, 25))
    let point = center(min(0, c.hit), k)
    let light = 0.79 + 0.13 * sin(c.t * 0.54)
    return Lamp(
      at: point + k.near * 0.24 - k.forward * 0.32, color: V3(1, 0.52, 0.025),
      radius: 2.2 + 2.6 * flash, strength: pulse * light + flash * 0.49,
      ambient: 1 - pulse * 0.82 + flash * 0.04)
  }

  /// The same leaders persist for several frames. Side forks leave the
  /// actual joints of the leader rather than buzzing over the whole screen.
  private func arc(
    _ ink: inout MoveCanvas, _ p: V3, _ q: V3, _ w: Float, _ seed: Int, _ rgb: V3, _ glow: Float
  ) {
    guard w > 0.001, glow > 0.005 else { return }
    let d = q - p
    let jitter = min(0.49, length(d) * 0.26)
    guard length_squared(d) > 0.00001 else { return }
    let axis = normalize(d)
    let normal = abs(axis.y) < 0.87 ? V3(0, 1, 0) : V3(1, 0, 0)
    let x = normalize(cross(axis, normal)) * jitter
    let y = cross(axis, x)
    let n = MoveCanvas.noise
    var path = [p]
    for i in 1..<15 {
      let f = Float(i) / 15
      let a = n(seed + 3 * i) - 0.5
      let b = n(seed + 3 * i + 1) - 0.5
      let sweep = sin(f * .pi)
      let skew = sin(f * 7.6 + Float(seed % 71))
      let pos = p + d * f + (x * (a + skew * 0.7) + y * (b - 0.39)) * sweep
      path.append(pos)
      if i == 4 || i == 11 {
        let side: Float = i == 4 ? -1 : 1
        let end = pos + d * 0.21 + (x + y * b) * side * 0.93
        let elbow = (pos + end) * 0.5 + y * (a * 0.75)
        let heel = elbow + 0.24 * (end - elbow) + (y * 0.17 + x * 0.16) * side
        let fork = [pos, (pos + elbow) * 0.5 - 0.12 * x, elbow, heel, end]
        ink.line(fork, w * 0.35, rgb, glow * 0.73, taper: 1)
      }
    }
    path.append(q)
    ink.line(path, w * 1.92, rgb, glow * 0.16, taper: 0.72)
    ink.line(path, w * 0.68, rgb, glow * 1.13, taper: 0.72)
    ink.line(path, w * 0.21, V3(1, 1, 0.95), glow, taper: 0.62)
  }

  func volume(_ c: Cue, _ k: Court, _ view: TakeView) -> MoveVolume? {
    guard c.hit > -269, c.hit < 50 else { return nil }
    let ball = center(min(0, c.hit), k)
    let gain = c.blow(-269, -149) * (1 - c.blow(16, 50))
    return MoveVolume(
      medium: .plasma, origin: center(-32, k), destination: center(0, k),
      center: ball, radius: max(0.48, k.userTop * 0.58), gain: gain)
  }

  private func sparkOrigin(_ side: Float, _ t: Float, _ k: Court, _ v: TakeView) -> V3 {
    // The red cheek patch is weighted to the head in the original rig.
    // Other bodies use their measured face and its actual posed bones.
    if k.userSpecies == 25, v.userBones.count == 35 {
      let patch = v.userBones[7] * V4(0.207 * side, 0.716, 0.335, 1)
      return v.userWorldPoint(V3(patch.x, patch.y, patch.z))
    }
    if let body = k.userBody, !v.userBones.isEmpty {
      let point = body.howlOrigin(v.userBones)
      return v.userWorldPoint(point + V3(side * body.half * 0.39, 0.04, -0.035))
    }
    return center(t, k) + k.near * (side * 0.17) + k.up * 0.14
  }

  func paint(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let t = c.hit
    guard t > -309 && t < 51 else { return }
    if c.landed {
      discharge(&ink, c, k)
      return
    }
    let n = MoveCanvas.noise
    let size = max(0.53, k.userTop * 0.56, k.userFront * 0.75)
    let p = center(t, k)
    let charge = c.blow(-309, -248)
    let power = charge * (0.34 + 0.66 * c.blow(-232, -58))
    let leap = c.blow(-49, -30)
    let f = k.forward
    let u = k.up
    let a = k.near
    // Streamers form at the two cheeks. Voltage jumps between a cheek
    // and the earth, then pulls round the body when the feet lift off.
    for i in 0..<2 {
      let side: Float = i == 0 ? 1 : -1
      let cheek = sparkOrigin(side, t, k, ink.view)
      let surge = 0.72 + 0.18 * sin(t * 0.69 + side * 2) + 0.1 * cos(t * 0.31)
      let heat = (0.42 + power) * surge * charge
      ink.sprite(.light, cheek, size * (0.44 + power * 0.24), gold, heat, V3(7, 0, 0))
      let burn = cheek + (u * 0.014 + f * 0.017)
      ink.sprite(.flare, burn, size * 0.32, white, heat * 1.19, tilt: side * 0.31, height: 0.67)
      for j in 0..<3 {
        let index = i * 5 + j
        let clock = (t + 360) / (7 + Float(index % 4)) + Float(index) * 0.367
        let phase = clock - floor(clock)
        let seed = 47 + 253 * index + 77 * Int(clock)
        let amplitude = Acting.swell(phase, 0, 0.14, 1) * heat
        let reach = 0.57 + 0.69 * n(seed) + 0.34 * power
        let d = side * a * (0.32 + 0.68 * n(seed + 28))
        let offset = d + u * ((n(seed + 91) - 0.48) * 2.37) - f * (0.46 + leap * 0.68)
        let end = cheek + offset * ((0.51 + 0.61 * phase) * reach * size)
        let color = j == 1 ? sky : gold
        arc(&ink, cheek, end, size * (0.073 + power * 0.033), seed, color, amplitude)
        if j == 1 { ink.sprite(.light, end, 0.14, color, amplitude * 0.66) }
      }
    }
    let grounding = c.blow(-155, -101) * (1 - c.blow(-43, -25))
    if grounding > 0 {
      for i in 0..<5 {
        let cycle = (t + 220) / (9 + Float(i)) + Float(i) * 0.31
        let phase = cycle - floor(cycle)
        let seed = 19 * Int(cycle) + 77 * i
        let angle = Float(i) * 2.4 + 0.15 * t + n(seed)
        let ray = a * cos(angle) + f * sin(angle)
        let extent = 0.83 + n(seed + 72) * 1.09
        let point = k.user + ray * (size * extent) + u * 0.034
        let live = grounding * Acting.swell(phase, 0, 0.24, 1)
        let color = i == 0 ? sky : gold
        arc(&ink, p + ray * (size * 0.41), point, 0.074, seed, color, live)
        ink.plane(.light, point, a * 0.32, f * 0.32, color, 0.57 * live, V3(4, 0, 0))
        ink.streak(point, point + u * 0.16, 0.034, white, live)
      }
    }
    if leap > 0 { slipstream(&ink, c, k, size, leap) }
  }

  private func slipstream(
    _ ink: inout MoveCanvas, _ c: Cue, _ k: Court, _ size: Float, _ gain: Float
  ) {
    let t = c.hit
    let n = MoveCanvas.noise
    for i in 0..<17 {
      let seed = 79 + 193 * i
      let clock = (t + 56) / (12 + n(seed) * 9) + n(seed + 66)
      let phase = clock - floor(clock)
      let spin = (i.isMultiple(of: 4) ? -1 : 1) * (1.8 + n(seed + 3) * 2.77)
      let leading = phase * 0.51
      var wake = [V3]()
      for j in 0...21 {
        let h = Float(j) / 21
        let v = leading + h * 0.57
        let angle = 2.4 * Float(i) + 0.053 * t - spin * v
        let radial = k.up * cos(angle) + k.near * sin(angle)
        let arm = size * (0.69 + 0.44 * v + 0.37 * n(seed + 73))
        let sample = center(t - (13 + 7 * n(seed + 2)) * v, k)
        let offset = radial * arm - k.forward * size * (v * 1.77 - 0.47)
        wake.append(sample + offset)
      }
      let width = size * (0.029 + n(seed + 76) * 0.093)
      let tint = i % 4 == 1 ? sky : gold
      let power = gain * sin(.pi * phase)
      ink.line(wake, width, tint, power * 0.92, taper: 0.84, brush: .flow, offset: t * 0.19)
      if i.isMultiple(of: 3) {
        ink.line(wake, width * 0.19, white, power * 0.81, taper: 0.96)
      }
    }
    let push = c.blow(-46, -36) * (1 - c.blow(-31, -12))
    let root = k.user + k.up * 0.03
    ink.plane(.light, root, k.forward * 1.91, k.near * 0.74, gold, 0.86 * push, V3(5, 0, 0))
    for i in 0..<42 {
      let phase = (t + 43 - n(i + 143) * 13) / (14 + 32 * n(i + 205))
      if phase <= 0 || phase >= 1 { continue }
      let bounce = k.up * (0.16 + 0.48 * n(i + 12))
      let side = k.near * ((n(i) - 0.5) * 2) - k.forward * (0.53 + n(i + 84))
      let tip = root + bounce * (4 * phase * (1 - phase)) + side * phase
      let width = 0.012 + 0.016 * n(i + 56)
      ink.streak(tip - side * 0.14, tip, width, i % 5 == 1 ? sky : white, 1 - phase)
    }
  }

  private func discharge(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let n = MoveCanvas.noise
    let t = c.hit
    let mark = center(0, k)
    // The first impulse leaves the point of contact. A return stroke
    // follows a split second later, jumping from the deck to the wing.
    let jump = c.blow(0, 4) * (1 - c.blow(6, 26))
    if jump > 0 {
      let high = mark + k.up * 4.04 - k.near * 0.38 + k.forward * 0.53
      let bolt = high + k.near * (0.4 * sin(t * 0.26))
      arc(&ink, bolt, mark, 0.163, 67 + Int(t / 7), sky, jump * 0.92)
      arc(&ink, high, mark, 0.19, 711 + Int(t / 5), gold, jump)
      for i in 0..<7 {
        let angle = Float(i) * 2.4
        let d = k.forward * cos(angle) + k.near * sin(angle)
        let phase = (t - n(i + 761) * 7) / (14 + 16 * n(i + 121))
        guard phase > 0, phase < 1 else { continue }
        let extent = (1.38 + 1.37 * n(i)) * (1 - pow(1 - phase, 4))
        let point = k.target + d * extent + k.up * 0.03
        arc(&ink, mark, point, 0.078, i * 118 + Int(t / 6), i % 3 == 1 ? sky : gold, jump)
        ink.plane(.light, point, k.forward * 0.37, k.near * 0.34, gold, 0.58 * jump)
      }
    }
    for i in 0..<95 {
      let angle = Float(i) * 2.39996
      let f = (t - 7 * n(i + 514)) / (12 + 25 * n(i + 70))
      guard f > 0, f < 1 else { continue }
      let d = k.near * cos(angle) + k.forward * sin(angle)
      let r = d * (0.49 + 2.83 * n(i + 211)) + k.up * (n(i + 228) * 3.1 - 0.73)
      let fly = 1 - pow(1 - f, 3)
      let p = mark + r * fly - k.up * (1.91 * f * f)
      let speed = r * (1 - f) - k.up * (0.81 * f)
      let width = 0.008 + n(i + 311) * 0.033
      ink.streak(p - speed * 0.19, p, width, i % 3 == 0 ? sky : white, 1.11 * (1 - f * f))
      if i % 5 == 0 { ink.sprite(.light, p, 4.7 * width, gold, 1 - f) }
    }
  }
}
