import simd

/// A gathering vortex compresses into a spark. The discharge follows the
/// cartridge hit, from the first tracer to the last arc of falling debris.
struct HyperBeamTake: Take {
  private struct Load {
    let draw, seal, live, light: Float
    init(_ c: Cue) {
      let span = min(c.lead, c.again ? 80 : 188)
      draw = c.blow(-span, -span * 0.26)
      seal = c.blow(-min(43, span * 0.55), -min(13, span * 0.21))
      live = draw * (1 - c.blow(4, 19))
      light = live * (1 - 0.24 * seal + 0.05 * sin(0.43 * c.t))
    }
  }

  private func closeUp(_ c: Cue) -> Bool { !c.again && c.lead >= 130 }

  func shots(_ cue: Cue, _ court: Court) -> [Shot] {
    let lane = Shot(.blow(-18)) { c, k in
      // Leave room at both ends for the heel slide and the stagger.
      let high = max(1.2, k.userTop, k.targetTop)
      let half = max(0.73 * high + 0.27, (k.gap * 0.5 + 1.32) / max(0.4, k.aspect))
      let kick = c.blow(-2, 7) * (1 - c.blow(14, 38))
      let glide = c.blow(-18, 28)
      let look = k.along(0.46 + 0.08 * glide, V3(0, high * 0.5, 0))
      let fov = 35 + 21 * k.tall + 5 * kick
      let distance = half / tan(fov * .pi / 360) + 0.38 + 0.44 * kick
      let dolly = k.forward * ((0.17 - 0.43 * glide) * distance)
      let eye = look + k.near * distance + k.up * (0.03 + k.tall + 0.59 * glide) + dolly
      let jolt: Float = c.landed && !c.again ? 0.15 * (1 - c.blow(0, 14)) : 0
      return Lens(
        eye: eye, look: look, fov: fov, roll: k.side * (0.066 - 0.135 * glide), shake: jolt)
    }
    guard closeUp(cue) else { return [lane] }
    return [Shot(.open(0)) { c, k in
        let pull = 0.76 * Load(c).draw + 0.24 * c.blow(-74, -18)
      let high = max(1, k.userTop)
        let aim = k.from(
          .user, V3(0, high * (0.57 + 0.045 * pull), k.userFront * (0.46 + 0.34 * pull)))
      let reach = max(high * 1.98, (k.userFront + 1.35) * 1.5 / max(k.aspect, 0.4))
        let eye =
          aim + k.near * (reach * (1.27 - 0.47 * pull)) + k.forward * (reach * (0.29 + 0.42 * pull))
        return Lens(
          eye: eye + k.up * (0.63 - 0.74 * pull), look: aim, roll: k.side * (0.02 - 0.075 * pull))
    }, lane]
  }

  func screen(_ c: Cue, _ k: Court) -> Screen {
    var s = Screen()
    let start: Float = closeUp(c) ? 205 : 78
    let away = c.blow(-start, -start + 40) * c.open(0, min(32, c.lead * 0.45))
    let load = Load(c)
    let fire: Float = c.landed ? 1 - c.blow(15, 31) : 0
    let intensity: Float = c.again ? 0.65 : 1
    s.home = 1 - away * (1 - c.blow(27, 52))
    s.labels = 1 - away * (1 - c.blow(9, 23))
    s.vignette = max(0.46 * load.light, 0.47 * fire) * intensity
    s.tint = V4(0.63, 0.47, 0.64, max(0.64 * load.live, 0.16 * fire) * intensity)
    s.lines = intensity * max(0.24 * load.seal * load.live, 0.40 * fire)
    s.linesFrom = c.landed ? mark(c, k) : source(c, k)
    s.linesTint = V3(1, 0.81, 0.51)
    if let wake = Pulse.gather(source(c, k), left: -c.hit, reach: 2.45, life: 56, power: 0.74) {
      s.pulses.append(wake)
    }
    if c.landed {
      s.flash = V4(1, 0.93, 0.72, 0.16 * intensity * (1 - c.blow(0, 3)))
      if let kick = Pulse.burst(
        source(c, k), age: c.hit, reach: 2.3, life: 17,
        facing: k.forward, rings: 1, power: intensity)
      {
        s.pulses.append(kick)
      }
      if let ring = Pulse.burst(
        mark(c, k), age: c.hit - 2, reach: 2.9, life: 26,
        facing: k.forward, width: 0.32, power: 1.3 * intensity)
      {
        s.pulses.append(ring)
      }
    }
    return s
  }

  func act(_ role: Role, _ c: Cue, _ k: Court) -> Act {
    var a = Act()
    if role == .target {
      guard c.landed else { return a }
      a = Acting.reel(c, from: 30)
      let slide = Acting.thrown(c.hit, 17) * (1 - c.blow(14, 42))
      let fold = Acting.swell(c.hit, 0, 3, 8)
      let heel = Acting.swell(c.hit, 3, 10, 25)
      a.offset.z += (0.34 + 0.23 * c.power) * slide
      a.pitch += 0.14 * fold - 0.27 * heel
      a.squash += 0.16 * fold + 0.09 * Acting.swell(c.hit, 11, 18, 26)
      a.turn += 0.14 * heel
      a.flash = max(a.flash, 0.42 * (1 - c.blow(0, 5)))
      return a
    }

    let load = Load(c)
    let wind = load.draw * (1 - c.blow(0, 4))
    let set = load.seal * (1 - c.blow(0, 3))
    let kick = Acting.swell(c.hit, 0, 5, 16)
    let slip = c.blow(1, 12) * (1 - c.blow(19, 42))
    // A long bar buys a second breath, never a longer discharge.
    let rise = max(c.after(2, 23), c.blow(61, 95))
    let spent = c.blow(11, 23) * (1 - rise)
    a.offset.z = -0.13 * wind + 0.18 * set - 0.26 * slip
    a.pitch = -0.085 * wind + 0.16 * set - 0.17 * kick + 0.15 * spent
    a.turn = 0.12 * wind - 0.12 * set + 0.08 * spent
    a.squash = 0.11 * wind - 0.085 * set + spent * (0.12 + 0.02 * sin(c.hit * 0.16))
    a.bank = -0.054 * spent
    let age = 58 * load.draw + 142 * load.seal
    if age > 0 {
      let h = 13 * c.blow(0, 13) + 24 * c.blow(13, 38)
      a.body = .attack(age, impact: c.landed ? h : nil)
    }
    return a
  }

  private func source(_ c: Cue, _ k: Court) -> V3 {
    let a = act(.user, c, k)
    let y = k.userTop * 0.66 * (1 - a.squash)
    let z = max(0.14, k.userFront) + 0.12
    let front = min(k.gap * 0.68, z + a.pitch * y)
    return k.from(.user, a.offset + V3(a.turn * z, max(0.22, y - a.pitch * z), front))
  }

  private func mark(_ c: Cue, _ k: Court) -> V3 {
    let a = act(.target, c, k)
    let y = max(0.24, k.targetTop * 0.53)
    let inset = min(k.gap * 0.24, max(0.06, k.targetFront * 0.76))
    return k.from(.target, a.offset + V3(0, y * (1 - a.squash), -inset - y * a.pitch))
  }

  func lamp(_ c: Cue, _ k: Court) -> Lamp? {
    let l = Load(c)
    if !c.landed {
      guard l.draw > 0 else { return nil }
      return Lamp(
        at: source(c, k), color: V3(1, 0.31, 0.045), radius: 2.28,
        strength: 1.94 * l.light, ambient: 1 - (c.again ? 0.23 : 0.62) * l.draw)
    }
    guard c.hit < 32 else { return nil }
    let p = mark(c, k), q = source(c, k)
    let fade = 1 - c.blow(11, 32)
    return Lamp(at: p + (q - p) * (0.38 * fade), color: V3(1, 0.52, 0.13),
      radius: 4.25, strength: 2.9 * fade, ambient: 1 - 0.19 * fade)
  }

  func draw(_ ink: inout BattleInk, _ c: Cue, _ k: Court, _ view: TakeView) {
    let l = Load(c)
    guard l.live > 0 || (c.landed && c.hit < 34) else { return }
    let p: V3
    if let body = k.userBody {
      let mouth = view.userWorldPoint(body.howlOrigin(view.userBones))
      let clearance = min(0.32, max(0.10, k.userTop * 0.14))
      p = mouth + k.forward * clearance
    } else {
      p = source(c, k)
    }
    let q = mark(c, k)
    let axis = length(q - p) > 0.01 ? normalize(q - p) : k.forward
    let lateral = cross(axis, k.up)
    let side = length(lateral) > 0.01 ? normalize(lateral) : k.near
    let up = cross(side, axis)
    let gold = V3(1, 0.48, 0.045), plum = V3(0.12, 0.008, 0.071)
    let hot = V3(1, 0.97, 0.72)
    let size = min(1.24, max(0.72, k.userTop * 0.57))

    if l.live > 0 {
      charge(&ink, c, view, l, p, axis, side, up, size)
    }
    guard c.landed else { return }

    if c.hit < 27 {
      // A hairline connects on the blink. Pressure follows it down the
      // bore. Cut the feed at the mouth first, leaving a travelling tail.
      let tail = c.blow(17, 27)
      let normal = cross(axis, view.toEye)
      let edge = length(normal) > 0.01 ? normalize(normal) : up
      func radius(_ u: Float) -> Float {
        let front = smooth(c.hit - 3 * u, -0.4, 2)
        let ridge = Acting.swell(c.hit - 5 * u, 0, 2, 6)
        let ripple = 1 + 0.09 * sin(13 * u - 0.82 * c.hit)
        let width = (0.052 + 0.228 * front + 0.145 * ridge) * ripple
        return size * width * (0.84 + 0.46 * u) * (1 - tail)
      }
      let start = p + (q - p) * tail
      for i in 0..<12 {
        let u = Float(i) / 12, v = Float(i + 1) / 12
        let a = start + (q - start) * u, b = start + (q - start) * v
        let x = edge * radius(u), y = edge * radius(v)
        for sign: Float in [-1, 1] {
          let m = x * sign, n = y * sign
          ink.quad(a, b, b + n * 0.56, a + m * 0.56, V4(hot, 1), V4(hot, 1))
          ink.quad(a + m * 0.56, b + n * 0.56, b + n, a + m, V4(gold, 1), V4(1, 0.055, 0.023, 1))
          ink.quad(a + m, b + n, b + n * 1.34, a + m * 1.34, V4(plum, 0.88), V4(plum, 0.04))
        }
      }
      let arc = 1 - tail
      ink.flare(q, view.toEye, (0.82 + 0.29 * sin(0.47 * c.hit)) * size, V4(hot, arc))
      ink.flare(q, view.toEye, 1.24 * size, V4(gold, arc), cross: false)
      ink.flare(p, view.toEye, 1.12 * size, V4(hot, arc))
    }
    if c.hit > 1, c.hit < 31 {
      spray(&ink, c.hit - 1, q, axis, side, up, view.toEye, size)
    }

    // The tight coils snap forward. Each bows away from the axis,
    // passes front to back and flakes off at the far end.
    for i in 0..<3 {
      let age = c.hit - 1.5 * Float(i)
      guard age > 0, age < 23 else { continue }
      let open = smooth(age, 0, 5)
      let peel = smooth(age, 11, 23)
      let power = open * (1 - peel)
      func seam(_ u: Float) -> (V3, V3) {
        let t = 2.0944 * Float(i) + u * 1.7 + age * 0.11
        let radial = up * cos(t) + side * sin(t)
        let v = (peel + (1 - peel) * open * u) * (0.92 - 0.11 * peel)
        let bow = sin(u * .pi)
        let distance = (0.34 + 0.20 * bow + 0.35 * peel) * size
        let spine = p + (q - p) * v + radial * distance
        return (spine, spine + radial * (0.079 * bow * power))
      }
      var a = seam(0)
      for j in 1...14 {
        let b = seam(Float(j) / 14)
        ink.quad(a.0, b.0, b.1, a.1, V4(hot, power), V4(gold, power))
        a = b
      }
    }

    // Pressure parts the surface in two banks. Tall sod folds over,
    // hard floors throw low, flat chips that catch the light on one edge.
    let floor = k.ground
    for j in 0..<(c.again ? 4 : 8) {
      let u = Float(j) / (c.again ? 4 : 8)
      for sign: Float in [-1, 1] {
        let seed = sin(43 * Float(j) + sign * 7)
        let drift = cos(17 * Float(j) - 4 * sign)
        let age = c.hit - 3 - 7 * u - sign - 1.7 * drift
        let life: Float = 17 + seed * 4
        guard age > 0, age < life else { continue }
        let t = age / life, arc = 4 * t * (1 - t)
        let h: Float = (floor.sod ? 0.19 : 0.095) * (1 + 0.35 * seed)
        let bank = sign * (0.11 + t * (0.62 + 0.29 * drift))
        let base = k.along(0.19 + u * 0.67 + seed * 0.038, V3(bank, 0.025 + arc * h, 0.29 * t))
        let along = k.forward * ((0.047 + 0.024 * drift) * arc)
        let lean = k.near * (sign * 0.046 * t)
        let bent = base + lean + k.forward * (0.095 * arc * seed)
        let tip = bent + k.up * (floor.sod ? 0.12 * arc : 0.038 * arc)
        let glint = floor.rim + gold * (0.74 * (1 - t))
        ink.quad(base - along, base + along, tip + along * 0.5, tip, V4(floor.clay, arc), V4(glint, arc))
      }
    }
  }

  private func charge(
    _ ink: inout BattleInk, _ c: Cue, _ view: TakeView, _ l: Load,
    _ p: V3, _ axis: V3, _ side: V3, _ up: V3, _ size: Float
  ) {
    let face = view.toEye
    let tangent = cross(V3(0, 1, 0), face)
    let right = length(tangent) > 0.01 ? normalize(tangent) : side
    let top = cross(face, right)
    let gold = V3(1, 0.49, 0.035)
    let ember = V3(1, 0.09, 0.028)
    let peak = l.draw * (1 - 0.52 * l.seal)
    let r = size * (0.027 + 0.22 * peak) * (1 + 0.05 * sin(0.46 * c.t))
    let heat = l.light * (1 + 0.4 * l.seal)
    // Each ribbon has a different orbit and rate. Its head winds into
    // the source while the far end stays thin enough to break up.
    for i in 0..<(c.again ? 6 : 10) {
      let f = Float(i)
      let t = c.t * (0.018 + 0.006 * sin(17 * f)) + f * 0.463
      let u = t - floor(t)
      let span = (1 - u) * (1 - u)
      let angle = 2.4 * f + 3.6 * u + 2.1 * l.seal
      let glow = sin(.pi * u) * l.live
      let sweep = size * (0.35 + 0.65 * span) * (1 - 0.38 * l.seal)
      let tilt = 0.68 * cos(f * 3.92)
      func strand(_ v: Float) -> (V3, V3) {
        let a = angle - v * (0.7 + u)
        let axisDepth = tilt * (span + v) * 0.63
        let unit = right * cos(a) + top * (sin(a) * (1 - abs(tilt) * 0.32))
        let center = p + unit * (r + sweep * (span + v)) + axis * (sweep * axisDepth)
        let edge = unit * (0.021 * size * glow * (1 - v) * (1 + u))
        return (center - edge, center + edge)
      }
      var prev = strand(0)
      if i % 2 == 0 {
        ink.flare(prev.0, face, 0.104 * size, V4(1, 0.91, 0.59, glow))
      }
      for j in 1...9 {
        let next = strand(Float(j) / 9)
        let alpha = glow * (1 - Float(j - 1) / 9)
        ink.quad(prev.0, next.0, next.1, prev.1, V4(1, 0.98, 0.78, alpha), V4(gold, alpha))
        prev = next
      }
    }
    // A dense white centre with a narrow, rotating corona. The very
    // last, compressed beat stays hot even when the camera cuts wide.
    for i in 0..<32 {
      let a = Float(i) * (.pi / 16)
      let b = Float(i + 1) * (.pi / 16)
      let x = right * cos(a) + top * sin(a)
      let y = right * cos(b) + top * sin(b)
      func radius(_ t: Float) -> Float {
        r * (1.19 + 0.16 * sin(5 * t - c.t * 0.22) + 0.09 * sin(11 * t + c.t * 0.36))
      }
      ink.quad(
        p + x * (0.72 * r), p + y * (0.72 * r), p + y * radius(b), p + x * radius(a),
        V4(gold, heat), V4(ember, 0.76 * l.live))
      ink.quad(
        p, p, p + y * (0.83 * r), p + x * (0.83 * r),
        V4(1, 1, 1, l.live), V4(1, 0.87, 0.39, l.live))
    }
    ink.flare(p, face, r * 3.3, V4(gold, 0.72 * heat), cross: false)
    ink.flare(p + face * 0.01, face, r * (2 + 2.5 * l.seal), V4(1, 0.99, 0.76, heat))
  }

  private func spray(
    _ ink: inout BattleInk, _ age: Float, _ p: V3, _ axis: V3,
    _ side: V3, _ up: V3, _ eye: V3, _ size: Float
  ) {
    // The first compression ring expands across the receiving body.
    // Its rim breaks apart as the slower embers fly out of the breach.
    let travel = smooth(age, 0, 17)
    let fire = smooth(age, 0, 3) * (1 - smooth(age, 6, 19))
    let face = normalize(eye - axis * 0.54)
    let x = normalize(cross(V3(0, 1, 0), face))
    let y = cross(face, x)
    let radius = size * (0.12 + 0.90 * (1 - (1 - travel) * (1 - travel)))
    let center = p - axis * (0.09 + 0.23 * travel)
    if fire > 0 {
      for i in 0..<7 {
        let a = Float(i) * 0.8976 + travel * 0.73
        func crest(_ u: Float) -> (V3, V3) {
          let angle = a + u * 0.89
          let ray = x * (0.54 * cos(angle)) + y * sin(angle)
          let lip = center + ray * (radius * (1 - 0.22 * travel * u))
          let width = (0.19 + 0.10 * cos(16 * a)) * size * (1 - u) * fire
          return (lip - ray * width, lip)
        }
        var prev = crest(0)
        for j in 1...7 {
          let next = crest(Float(j) / 7)
          ink.quad(prev.0, next.0, next.1, prev.1, V4(1, 0.24, 0.014, fire), V4(1, 1, 0.73, fire))
          prev = next
        }
      }
      ink.flare(center, eye, 1.5 * size, V4(1, 0.36, 0.016, 0.85 * fire), cross: false)
    }
    for i in 0..<32 {
      let f = Float(i)
      let t = age - 1.7 * Float(i % 7)
      let life = 14 + 5 * cos(f * 7.48)
      guard t > 0, t < life else { continue }
      let u = t / life
      let angle = f * 2.4
      let direction = side * cos(angle) + up * sin(angle) + axis * (0.16 + sin(f * 8))
      let reach = size * (1.38 + 0.49 * cos(13.2 * f))
      let head = center + direction * (reach * u * (2 - u)) - up * (0.42 * u * u)
      guard head.y > 0 else { continue }
      let tail = head - direction * (reach * (1 - u) * 0.30)
      let edge = cross(eye, direction) * (size * (1 - u) * 0.059)
      ink.quad(
        head, tail - edge, tail + edge, head, V4(1, 0.93, 0.59, 1 - u), V4(1, 0.23, 0.02, 1 - u))
    }
  }

}
