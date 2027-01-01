import simd

/// Blizzard. Build a crosswind around the caster, turn it down the lane,
/// chase the leading edge, then shatter the frozen wave at the damage tick.
struct BlizzardTake: PaintedMove {
  private let ice = V3(0.16, 0.86, 1)
  private let dusk = V3(0.13, 0.27, 0.96)
  private let white = V3(0.85, 1, 1)

  private func mouth(_ k: Court, _ view: TakeView? = nil) -> V3 {
    if let view, !view.userBones.isEmpty {
      if k.userSpecies == 404, view.userBones.count == 45 {
        let upper = view.userBones[32] * V4(0, 0.439, 1.91, 1)
        let lower = view.userBones[33] * V4(0, 0.36, 1.95, 1)
        let point = (upper + lower) * 0.5
        return view.userWorldPoint(V3(point.x, point.y, point.z))
      }
      if let body = k.userBody {
        return view.userWorldPoint(body.howlOrigin(view.userBones))
      }
    }
    return k.from(.user, V3(0, 0.57 * k.userTop, k.userFront))
  }

  private func heart(_ k: Court) -> V3 {
    k.from(.target, V3(0, 0.51 * k.targetTop, 0))
  }

  func shots(_ cue: Cue, _ k: Court) -> [Shot] {
    [
      Shot(.open(0)) { c, k in
        let q = c.blow(-367, -226)
        return k.portrait(
          .user, size: 2.22 - 0.52 * q, angle: 0.16 + 1.08 * q, height: 0.52,
          tilt: 1.83 - 1.89 * q, bank: 0.12 * q - 0.048)
      },
      Shot(.blow(-225)) { c, k in
        let q = c.blow(-225, -143)
        var l = k.portrait(
          .user, size: 1.77 - 0.17 * q, angle: 0.42 + 0.61 * q, height: 0.69,
          tilt: 0.26 - 0.49 * q, bank: -0.14 + 0.16 * q)
        l.look += k.forward * k.userFront * 0.54 + k.up * (0.30 * sin(q * .pi))
        l.shake = 0.019 * Acting.swell(c.hit, -177, -162, -144)
        return l
      },
      Shot(.blow(-142)) { c, k in
        let p = c.blow(-143, -57)
        let a = 0.38 + 0.43 * p
        var l = k.twoShot(
          a, reach: 0.83 - p * 0.089, rise: 0.027 + 1.16 * p, aim: 0.45,
          slant: 0.12 - 0.91 * sin(.pi * p), bank: 0.154 - 0.239 * p)
        l.shake = sin(p * .pi) * 0.012
        return l
      },
      Shot(.blow(-48)) { c, k in
        let back = c.blow(-48, 0)
        let splinter = 1 - pow(1 - c.blow(-3, 38), 3)
        var l = k.portrait(
          .target, size: 2.04 - back * 0.31 + splinter * 1.17,
          angle: 0.49 - 0.57 * back - 0.55 * splinter,
          height: 0.59, tilt: 1.14 - 1.61 * back + 1.52 * splinter, bank: -0.16 + 0.22 * splinter)
        l.shake = 0.06 * Acting.swell(c.hit, -1, 1, 27)
        return l
      },
      Shot(.blow(36), ease: 18) { c, k in
        k.twoShot(
          0.52, reach: 1.13, rise: 1.72 - c.blow(34, 84), aim: 0.56, slant: 0.22, bank: 0.066)
      },
    ]
  }

  func act(_ role: Role, _ c: Cue, _ k: Court) -> Act {
    guard role == .user else { return Acting.hurt(c, k, force: 1.17) }
    let t = c.hit
    var a = Act()
    let lift = Acting.swell(t, -284, -198, -158)
    let roll = Acting.arc(t, -335, -173)
    let push = c.blow(-183, -150) * (1 - c.blow(-90, -18))
    let swing = Acting.swell(t, -165, -139, -47)
    let buoyant: Float = k.userSpecies == 404 ? 1 : 0
    a.offset = V3(0, buoyant * (0.41 * lift + 0.09 * push), 0.31 * swing - 0.22 * lift)
    a.turn = -0.19 * roll + 0.12 * swing
    a.bank = buoyant * (0.34 * roll - 0.23 * push) + 0.054 * lift
    a.pitch = -0.18 * lift + 0.17 * push
    a.squash = 0.063 * swing
    a.stretch = 0.055 * lift
    a.body = .attack(
      200 * c.blow(-293, -165), impact: c.landed ? min(37, t) : nil,
      own: k.userSpecies == 404 ? t : nil)
    return a
  }

  func screen(_ c: Cue, _ k: Court) -> Screen {
    var s = Screen()
    let live = c.open(3, 29) * c.blow(-394, -334)
    let strength = c.blow(-314, -153) * (1 - c.blow(15, 72))
    s.home = 1 - live * (1 - c.blow(42, 72))
    s.labels = 1 - live * (1 - c.blow(23, 51))
    s.tint = V4(0.31, 0.63, 1, 0.63 * strength)
    s.vignette = 0.42 * strength
    s.lines = 0.021 * Acting.swell(c.hit, -143, -64, 0)
    s.linesFrom = heart(k)
    s.linesTint = ice
    if let suction = Pulse.gather(
      mouth(k), left: -165 - c.hit, reach: 2.86, life: 63, power: 0.83, tint: ice)
    {
      s.pulses.append(suction)
    }
    s.ring(mouth(k), age: c.hit + 161, radius: 3.18, life: 21, strength: 1.12, color: ice)
    if c.landed {
      s.flash = V4(0.69, 0.97, 1, 0.094 * (1 - c.blow(0, 4)))
      s.ring(heart(k), age: c.hit, radius: 4.71, life: 28, strength: 1.08, color: white)
      s.ring(k.target, age: c.hit - 4, radius: 3.39, life: 19, strength: 0.8, color: dusk)
    }
    return s
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let s = c.blow(-338, -239) * (1 - c.blow(22, 69))
    let cast = Acting.swell(c.hit, -249, -162, -114)
    let punch = Acting.swell(c.hit, -46, 0, 40)
    let p = mouth(k)
    let q = p + (heart(k) - p) * c.blow(-148, -37)
    return Lamp(
      at: q + k.near * 0.66, color: V3(0.26, 0.81, 1), radius: 3.2 + 1.17 * punch,
      strength: 0.36 * s + 0.77 * cast + 0.81 * punch, ambient: 1 - 0.66 * s + 0.26 * punch)
  }

  func volume(_ c: Cue, _ k: Court, _ view: TakeView) -> MoveVolume? {
    guard c.hit > -307, c.hit < 82 else { return nil }
    let launch = c.blow(-169, -65)
    let start = mouth(k, view)
    let focus = start + (heart(k) - start) * launch
    let gain = c.blow(-307, -186) * (1 - c.blow(27, 82))
    return MoveVolume(
      medium: .frost, origin: start, destination: heart(k), center: focus,
      radius: 0.46 + 0.51 * launch, gain: gain)
  }

  func paint(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let t = c.hit
    guard t > -356, t < 98 else { return }
    let n = MoveCanvas.noise
    let wind = c.blow(-356, -257) * (1 - c.blow(-71, 18))
    let gust = c.blow(-231, -142) * (1 - c.blow(12, 62))
    let u = k.up
    let x = k.near
    let z = k.forward
    let source = mouth(k, ink.view)
    let floor = k.user + u * 0.027
    let swirl = c.blow(-303, -181) * (1 - c.blow(-147, -89))
    let extend = c.blow(-169, -65)
    if t < -61 {
      let diameter = max(1.84, k.userFront * 1.94)
      ink.plane(
        .frost, floor, x * diameter, z * diameter, dusk, wind * 0.88, V3(c.blow(-352, -206), 4, 0))
      let focus = source + u * (0.052 * swirl) + z * (0.19 * swirl)
      let fire = Acting.swell(t, -228, -161, -124)
      ink.sprite(.light, focus, 0.92, ice, 0.27 * swirl, V3(14, 0, 0))
      ink.sprite(.flare, focus, 1.14, white, fire * 0.65, tilt: 0.22, height: 0.61)
      let ring = c.blow(-178, -152)
      // Loose ice draws towards the mouth in inclined orbits. It
      // accelerates as the radius collapses and then enters the jet.
      for i in 0..<85 {
        let seed = n(i + 331)
        let phase = seed + c.t * (0.009 + 0.012 * n(i + 471))
        let q = phase - floorf(phase)
        let angle = Float(i) * 2.4 + 3.0 * q + q * q * 4.11
        let radial = x * cos(angle) + u * sin(angle)
        let tangent = u * cos(angle) - x * sin(angle)
        let scale = (0.87 + seed * 1.31) * (1 - 0.37 * fire)
        let r = (1 - q * q) * scale
        let depth = r * (n(i + 732) - 0.67)
        let p = focus + radial * r + z * depth
        let fade = sin(.pi * q) * swirl * (1 - ring * 0.66)
        let size = fade * (0.013 + n(i + 12) * 0.058)
        let dir = normalize(tangent - radial * q + z * (n(i + 731) - 0.28))
        if i.isMultiple(of: 3) {
          let wobble = sin(11 * q + seed)
          let axis = (dir + radial * wobble) * size
          ink.shard(p - axis, axis * 2.85, size, angle, ice: true, heat: 0.48, seed: seed)
          ink.sprite(.flare, p, size * 3.4, white, fade * pow(abs(wobble), 8), tilt: angle)
        } else {
          ink.streak(p - dir * (0.09 + 0.16 * q), p, size * 0.46, white, fade)
        }
      }
    }
    if t >= -168 && t < 13 {
      sweep(&ink, c, k, progress: extend)
    }
    if t > -148 { crystals(&ink, c, k) }

    // Snow crossing the camera, sparser toward the back of the court.
    for i in 0..<145 {
      let f = n(i + 30) + c.t * (0.006 + n(i + 410) * 0.019)
      let q = f - floorf(f)
      let v = 0.75 * n(i + 874) + 0.53 * gust
      let dir = z * gust + x * (0.6 - 0.8 * gust)
      let p = k.along(q * 1.53 - 0.23, V3(5 * n(i + 515) - 2.1, 0.08 + 2.83 * n(i + 108), 0))
      let pt = p + u * (0.15 * cos(6.28 * q + Float(i)) + (0.5 - q) * v)
      let width = 0.008 + 0.016 * n(i + 31)
      let brightness = (0.64 * wind + 0.36 * gust) * sin(q * .pi)
      if i % 9 == 1 {
        ink.sprite(.flare, pt, width * 6.84, white, brightness, tilt: q * 1.42)
      } else {
        ink.streak(pt, pt + dir * (v * gust * 0.32 + width) - u * width, width, white, brightness)
      }
    }
  }

  private func sweep(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court, progress: Float) {
    let n = MoveCanvas.noise
    let u = k.up
    let x = k.near
    let a = mouth(k, ink.view)
    let b = heart(k)
    let live = c.blow(-166, -137) * (1 - c.blow(-81, -26))
    for j in 0..<10 {
      let seed = n(j + 14)
      let time = c.t * (0.014 + seed * 0.009) + seed
      let shift = time - floor(time)
      let intensity = live * sin(.pi * shift)
      if intensity <= 0.01 { continue }
      let start = (0.68 * shift - 0.12) * progress
      let stop = min(1.18, progress * (0.49 + 0.63 * shift))
      var path = [V3]()
      for i in 0...22 {
        let f = Float(i) / 22
        let v = start + (stop - start) * f
        let theta = 6.28 * seed + 6.82 * v - c.t * 0.113
        let r = 0.096 + (0.36 + 0.71 * seed) * smooth(v, 0, 0.85)
        let q = a + (b - a) * v + u * (0.39 * sin(4.76 * v))
        path.append(q + (x * cos(theta) + u * sin(theta)) * r)
      }
      ink.line(
        path, 0.017 + 0.062 * seed, j % 2 == 0 ? white : ice, 0.45 * intensity,
        taper: 0.34, brush: .flow, offset: 0.16 * c.t + seed)
      if j % 3 == 0 { ink.line(path, 0.016, white, intensity) }
    }
    let edge = a + (b - a) * progress
    ink.sprite(.light, edge, 1.35, ice, 0.39 * live, V3(5, 0, 0))
    for i in 0..<104 {
      let seed = n(i + 133)
      let time = c.t * 0.039 + seed
      let shift = time - floor(time)
      let p = progress * (0.14 + 0.98 * shift)
      let mid = a + (b - a) * p
      let theta = (Float(i) * 2.4 - 4.31 * shift)
      let r = (0.14 + n(i + 11)) * (0.41 + 0.78 * p)
      let pt = mid + (x * cos(theta) + u * sin(theta)) * r
      let len = sin(shift * .pi) * live
      let d = k.forward * (0.19 + 0.44 * seed) + u * (0.54 * n(i + 231) - 0.23)
      if i % 3 == 1 {
        let wind = normalize(d + u * (0.32 * cos(theta)) - x * (0.31 * sin(theta)))
        let width = len * (0.014 + n(i + 11) * 0.048)
        let needle = wind * (width * (2.37 + seed * 4.38))
        ink.shard(
          pt - needle, needle * 1.6, width, theta, ice: true, heat: 0.81,
          shoulder: 0.36 + seed * 0.43, seed: seed)
      } else {
        ink.streak(
          pt - d * len, pt, 0.009 + 0.019 * n(i + 45), i % 3 == 0 ? ice : white, len * 0.87)
      }
    }
  }

  private func crystals(_ ink: inout MoveCanvas, _ c: Cue, _ k: Court) {
    let u = k.up
    let x = k.near
    let z = k.forward
    let n = MoveCanvas.noise
    let t = c.hit
    let open = c.blow(-88, -17)
    let base = k.target + u * 0.026
    let alive = 1 - c.blow(31, 78)
    ink.plane(.frost, base, x * 2.47, z * 2.47, ice, 0.87 * alive * open, V3(open, 0.18, 0))
    // Two uneven banks of leaning, translucent blue ice. Seams and crown
    // grow across space. The leading crystals rise before the older ones settle.
    for i in 0..<32 {
      let track = 0.19 + 0.75 * n(i + 507)
      let age = t + 159 - track * 104 - 12 * n(813 + i)
      let e = smooth(age, 0, 12) * (1 - smooth(age, 25, 72))
      if e <= 0 { continue }
      let side: Float = i.isMultiple(of: 2) ? 1 : -1
      let h = n(i + 88)
      let pos = k.along(track, V3(side * (0.31 + 0.86 * h), 0.02, 0))
      let dir = u * (0.18 + 0.96 * h * h) + z * (0.28 + 0.39 * h) + x * side * n(i + 88) * 0.64
      let size = e * (0.062 + 0.228 * n(i + 213))
      ink.shard(
        pos - u * 0.067, dir * e, size, Float(i) * 1.73, ice: true, heat: 1 - smooth(age, 5, 19),
        shoulder: 0.42 + 0.45 * n(i + 115), seed: h)
      ink.plane(.frost, pos, x * 0.7, z * 0.7, ice, e * 0.74, V3(e, h, 0))
      ink.sprite(.light, pos, 0.66, ice, 0.18 * e, V3(2, 0, 0))
    }
    if t < -67 { return }
    let pulse = c.blow(-42, -13) * (1 - c.blow(3, 26))
    let size = max(1.12, min(2.32, k.targetTop))
    let origin = heart(k)
    let crest = c.blow(-48, -4)
    // The lee bank freezes first. Tall needles at the back frame the
    // opponent. At contact each tip shears off along its own long axis.
    for j in 0..<31 {
      let seed = n(1209 + j)
      let angle = 2.4 * Float(j) + n(793 + j) * 0.81
      let dir = x * cos(angle) + z * sin(angle)
      let width = 0.12 + 0.23 * n(j + 631)
      let radius = 0.46 + 0.61 * n(107 + j)
      let towards = dot(dir, normalize(x * 0.83 - z * 0.55))
      let front = smooth(towards, -0.29, 0.38)
      let start = -67 + seed * 23 + front * 28
      let rise = smooth(t, start, start + 19 + 9 * n(j))
      if rise <= 0.01 { continue }
      let b = base + dir * radius - u * 0.12
      let height = size * (0.68 + 0.97 * n(418 + j))
      let side = cross(u, dir)
      let lean = dir * (0.09 + seed * 0.81) + side * ((n(220 + j) - 0.5) * 0.63)
      let reveal = 1 - front * (0.81 - 0.57 * smooth(t, -15, 3))
      let full = (u * (height * reveal) + lean) * rise
      let age = t - seed * 7
      let tip = 0.38 + 0.49 * n(470 + j)
      let breakOff = smooth(age, -1, 6)
      let fade = 1 - smooth(age, 5, 31)
      if fade > 0 {
        let root = b + lean * smooth(age, 0, 23) * 0.39
        let shaft = full * ((1 - 0.61 * breakOff) * fade)
        let flash = Acting.swell(age, -12, 0, 21)
        ink.shard(
          root, shaft, width * fade * rise, angle, ice: true, heat: 0.27 + 0.68 * flash,
          shoulder: tip, seed: seed)
        let twinkle = Acting.swell(t, start + 11, start + 18, start + 25)
        ink.sprite(.flare, b + shaft, 0.31, white, 1.38 * twinkle, tilt: angle)
      }
      if age > 0 {
        let f = min(1, age / (32 + 31 * n(j + 115)))
        let speed = 1 - pow(1 - f, 2)
        let spin = (1 + 6.27 * n(419 + j)) * speed
        let turn = simd_quatf(angle: spin, axis: side)
        let drift = dir * (speed * (1.16 + 2.18 * seed))
        let kick = 0.36 + n(j + 67) * 1.58
        let bounce = (4 * f * (1 - f)) * kick - height * f * f
        let point = b + full * 0.61 + drift * (1 - 0.42 * front) + u * bounce
        let shrink = (1 - smooth(f, 0.26, 0.85)) * breakOff * (0.92 - 0.17 * front)
        let chip = turn.act(full) * ((0.56 - 0.17 * speed) * shrink)
        ink.shard(
          point - chip * 0.38, chip, width * 0.76 * shrink, angle + f * 6,
          ice: true, heat: 0.83 - f * 0.56, shoulder: 0.7 * tip, seed: seed)
      }
    }
    ink.sprite(.light, origin, size * 1.72, ice, 0.12 * pulse, V3(8, 0, 0))
    ink.sprite(
      .flare, origin, 1.41, white, crest * 0.71 * (1 - c.blow(0, 7)), tilt: -0.18, height: 0.64)
    guard c.landed else { return }
    for i in 0..<114 {
      let seed = n(i + 91)
      let time = max(0, t - 8 * seed) / (33 + 40 * n(i + 211))
      if time <= 0 || time >= 1 { continue }
      let a = Float(i) * 2.4
      let dir = x * cos(a) + z * sin(a)
      let h = 0.61 + seed * 1.31
      let distance = 0.34 + time * (1.2 + 2.25 * n(i + 567))
      let pt =
        origin + dir * distance + u * (h * 4 * time * (1 - time) - 1.01 * time + 0.43 * cos(3 * a))
      let r = (1 - smooth(time, 0.33, 1)) * (0.008 + 0.057 * n(i + 914))
      let twist = 2.16 * a + time * 13
      let rise = (u * sin(twist) + dir * cos(twist)) * r
      if i % 3 != 1 {
        ink.shard(
          pt - rise, rise * 2.82, r, a + 7 * time, ice: true, heat: 0.62 - 0.46 * time,
          shoulder: 0.54, seed: seed)
        ink.sprite(.flare, pt, r * 2.03, white, 0.8 * abs(sin(2 * twist)), tilt: twist)
      } else {
        ink.streak(pt - dir * 0.61, pt, r * 0.25, white, 1 - time)
      }
    }
  }
}
