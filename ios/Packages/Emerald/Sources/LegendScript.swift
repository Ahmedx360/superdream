import simd

// Sootopolis, shot by shot. The cartridge’s own clock (Caldera.tick) says what
// happens. Every shot is a plain function of that clock, so the scene can stand
// still, skip or resume anywhere.
//
//   the lake       -162    0     both seen from the shore, small people in front
//   the duel          0  447     two blows in the cartridge, at 41…58 and 286
//   over the clouds 480  916     Rayquaza awake above the storm
//   the opening     917 1411     light falls through, it comes down inside it
//   the dive       1436 1591     head on, past the lens
//   between them   1614 2607     the coil, its roar at 1903, both give way
//   the lake       2609 2888     it goes back up. After that the sky clears

struct LegendLagoon {
  static let middle = L3(31, 0, 45.5), land = L3(25.6, 0, 45.2), deep = L3(37.0, 0, 45.4)
  static let basin = L4(31, 49, 14.2, 15.5)
  static let ceiling: Float = 17
}

/// The sea as the shader draws it (seaHeight in Legend.metal).
struct LegendSwell {
  static let waves: [L4] = [
    wave(0.35, 13.5, 0.62), wave(1.12, 9.2, 0.40), wave(-0.35, 6.4, 0.27),
    wave(1.75, 4.6, 0.17), wave(0.62, 3.1, 0.105), wave(-0.95, 2.2, 0.065),
  ]
  private static func wave(_ way: Float, _ long: Float, _ high: Float) -> L4 { L4(cos(way), sin(way), 2 * .pi / long, high) }
  static func height(_ p: L3, _ s: LegendState) -> Float {
    let b = LegendLagoon.basin, share = 1 - smooth(length(V2((p.x - b.x) / b.z, (p.z - b.y) / b.w)), 0.70, 1.10)
    let r = length(V2(p.x - s.hole.x, p.z - s.hole.y))
    let calm = s.calm > 0.01 ? 1 - 0.94 * (1 - smooth(r, s.calm - 3.5, s.calm)) : 1
    let t = s.seconds
    var h: Float = 0
    for (i, w) in waves.enumerated() {
      let i = Float(i), cross = -p.x * w.y + p.z * w.x
      let a = w.z * (p.x * w.x + p.z * w.y) - sqrt(4.2 * w.z) * t + i * 2.1 + 0.7 * sin(0.23 * cross + 0.31 * t + i)
      h += w.w * (2 * exp(1.35 * (sin(a) - 1)) - 0.78)
    }
    h *= s.waves * calm * share
    for q in s.rings where q.w != 0 {
      let x = (length(V2(p.x - q.x, p.z - q.y)) - q.z) / (0.55 + 0.09 * q.z)
      h += q.w * share * exp(-x * x) * (1 - 0.55 * x)
    }
    return h + s.level * share
  }
}

struct LegendEye {
  var eye = L3(31, 3, 60), look = L3(31, 3, 45)
  var fov: Float = 40, roll: Float = 0, shake: Float = 0
  /// What a narrow upright picture may add to the angle to keep the width.
  var wide: Float = 1.45
}

struct LegendState {
  var seconds: Float = 0
  var lens = LegendEye()
  // Actors. Nil is out of the picture.
  var land: LegendStand?, titan = LegendTitan(), glow: Float = 0.35
  var deep: LegendStand?, swim: (Float) -> KyogreRig.Scene = { _ in KyogreRig.Scene() }, blaze: Float = 0.2
  var sky: LegendSerpent?, gold: Float = 0.5
  // The place.
  var waves: Float = 1, level: Float = 0.85, calm: Float = 0
  var rings = [L4]()           // x, z, radius, height
  var rock: Float = 1, heat: Float = 0.8
  var hole = L4(31, 45.5, 0, 0)
  var ceiling = LegendLagoon.ceiling, roof = LegendLagoon.ceiling + 9, cover: Float = 0.62, above: Float = 0
  var bolt = L4(31, 18, 40, 0), flash: Float = 0
  var rain: Float = 1, mist: Float = 1, wind: Float = 1
  var dawn: Float = 0, sun = L4(normalize(L3(-0.45, 0.5, -0.7)), 0)
  var steam = [L4]()           // where, size in quarter tiles + strength below one
  var bursts = [Emitter](), crowns = [Emitter](), forks = [(L3, L3, Float, Float)]()
  /// How far the clouds have turned about the opening.
  var whirl: Float = 0
  /// How far the lens and the light are back at the player. `shore`: land south of it is out of the way.
  var home: Float = 0, shore: Float = 0, sea: Float = 1
  // The screen.
  var air = [(L3, Float, Float)]()  // rings of air: where, radius in heights of the picture, strength
  var lines: Float = 0, ink: Float = 0, blur: Float = 0, vignette: Float = 0.35
  var from: L3?
  var cover2 = L4.zero         // colour, amount
  var grade = L4.zero
  struct Emitter { var at = L4.zero, way = L4.zero, form = L4.zero }

  mutating func splash(_ at: L3, _ age: Float, power: Float, spread: Float, size: Float = 0.10, way: L3 = .zero, ember: Bool = false, seed: Float = 1) {
    guard age > 0, age < 3.4 else { return }
    bursts.append(Emitter(at: L4(at, age), way: L4(way, ember ? 1 : 0), form: L4(power, spread, size, seed)))
  }
  mutating func crown(_ at: L3, _ age: Float, life: Float = 1.7, radius: Float, height: Float, spread: Float, lean: L3 = .zero, seed: Float = 1) {
    guard age > 0, age < life else { return }
    crowns.append(Emitter(at: L4(at, age / life), way: L4(lean, 0), form: L4(radius, height, spread, seed)))
  }
  mutating func ring(_ at: L3, _ age: Float, height: Float, speed: Float = 7) {
    guard age > 0, age < 3 else { return }
    rings.append(L4(at.x, at.z, 0.4 + speed * age * (1 - 0.10 * age), height * exp(-age * 1.1)))
  }
  mutating func pulse(_ at: L3, _ age: Float, strength: Float, reach: Float = 1.1, life: Float = 0.75) {
    guard age > 0, age < life, air.count < 2 else { return }
    let u = age / life
    air.append((at, 0.02 + reach * (1 - (1 - u) * (1 - u)), strength * (1 - u) * (1 - u) * smooth(age, 0, 0.04)))
  }
  /// A discharge at `tick` that stays for a third of a second and flickers once.
  mutating func strike(_ now: Float, _ tick: Float, _ at: L3, _ power: Float = 1, seed: Float = 1) {
    let a = now - tick
    guard a >= 0, a < 26 else { return }
    let light = power * (exp(-a / 6) + 0.6 * exp(-abs(a - 9) / 3))
    if light > bolt.w { bolt = L4(at, light) }
    flash = max(flash, 0.75 * light)
    if a < 14 { forks.append((L3(at.x + 1.5, ceiling + 2, at.z - 1), at, min(1, light), seed + (a < 6 ? 0 : 7))) }
  }
}

struct LegendScript {
  let tick: Int, second: Bool, aspect: Float, quiet: Bool
  private var t: Float { Float(tick) }
  init(tick: Int, second: Bool, aspect: Float, quiet: Bool) {
    (self.tick, self.second, self.aspect, self.quiet) = (tick, second, aspect, quiet)
  }
  private func step(_ a: Float, _ b: Float) -> Float { smooth(t, a, b) }
  private func line(_ a: Float, _ b: Float) -> Float { min(1, max(0, (t - a) / (b - a))) }
  /// Slow away, then all at once.
  private func rush(_ a: Float, _ b: Float, _ k: Float = 3) -> Float { pow(line(a, b), k) }
  /// All at once, then slowly home.
  private func land(_ a: Float, _ b: Float, _ k: Float = 3) -> Float { 1 - pow(1 - line(a, b), k) }
  private func hump(_ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float { step(a, b) * (1 - step(c, d)) }
  private func mix(_ a: L3, _ b: L3, _ u: Float) -> L3 { a + (b - a) * u }
  private func since(_ tick: Float) -> Float { (t - tick) / 60 }

  static let last = (first: 380, second: 3522)
  /// Whether this moment belongs to the script at all. Before and after it the lake is only dressed.
  static func covers(_ tick: Int, second: Bool) -> Bool { second ? (-88..<3440).contains(tick) : (-88..<1290).contains(tick) }

  func state() -> LegendState {
    var s = LegendState()
    s.seconds = (t + 4000) / 60
    if second {
      switch t {
      case ..<447: duel(&s, blow: 246)
      case ..<917: above(&s)
      case ..<1434: opening(&s)
      case ..<1614: dive(&s)
      case ..<2609: between(&s)
      default: away(&s)
      }
    } else if t < 381 {
      duel(&s, blow: 246)
    } else {
      rounds(&s)
    }
    // It turns up to speed while Rayquaza comes down, and runs out after the roar.
    if second { s.whirl = 0.0042 * (max(0, t - 850) - max(0, t - 2100)) }
    s.home = second ? step(3020, 3430) : step(1240, 1290)
    if Self.covers(tick, second: second), !second || t < 2900 { s.shore = 55.3 }
    if second { s.sea = 1 - step(3150, 3440) }
    s.vignette *= 1 - s.home
    if quiet {
      (s.lens.shake, s.lens.roll, s.ink, s.blur, s.lines) = (0, 0, 0, 0, 0)
      s.flash *= 0.25
      s.bolt.w *= 0.4
      s.air = []
      s.cover2.w *= 0.3
    }
    // Nobody looks through a wave.
    if s.above == 0 {
      let way = normalize(L3(s.lens.look.x - s.lens.eye.x, 0, s.lens.look.z - s.lens.eye.z)), side = L3(-way.z, 0, way.x)
      var floor: Float = -9
      for i in 0..<6 { for k in -1...1 {
        let ahead = 0.65 * Float(i)
        floor = max(floor, LegendSwell.height(s.lens.eye + way * ahead + side * (0.5 * Float(k)), s) + 0.42 - 0.10 * Float(i))
      } }
      // Touches the crests softly.
      let gap = s.lens.eye.y - floor
      s.lens.eye.y = gap > 0.5 ? s.lens.eye.y : floor + 0.5 * exp((gap - 0.5) / 0.5)
    }
    return s
  }

  // MARK: Where they are when nothing special happens

  private func stand(_ s: inout LegendState, at: L3 = LegendLagoon.land, rise: Float = 1) {
    s.land = LegendStand(at: at + L3(0, 1.42 - 5.4 * (1 - rise), 0), yaw: .pi / 2, scale: 2)
    s.titan.clock = t
    s.titan.claw = 0.2
    s.titan.open = V2(0.12, 0.12)
    s.titan.sway = 0.5 * sin(t * 0.03)
  }
  private func float(_ s: inout LegendState, at: L3 = LegendLagoon.deep) {
    let y = LegendSwell.height(at, s)
    let nose = LegendSwell.height(at - L3(2.4, 0, 0), s), rear = LegendSwell.height(at + L3(2.4, 0, 0), s)
    let near = LegendSwell.height(at + L3(0, 0, 2), s), far = LegendSwell.height(at - L3(0, 0, 2), s)
    s.deep = LegendStand(at: L3(at.x, y + 0.15, at.z), yaw: -.pi / 2, pitch: atan2(rear - nose, 4.8) * 0.8, roll: atan2(near - far, 4) * 0.6,
                   scale: 2.5, pivot: L3(0, 0.72, 0))
    let c = t
    s.swim = { KyogreRig.Scene(clock: c - $0) }
  }
  private func vapour(_ s: inout LegendState, _ power: Float) {
    let a = LegendLagoon.land
    s.steam += [L4(a + L3(2.8, 0.5, 2.6), 6 + 0.42 * power), L4(a + L3(-3.4, 1.4, -2.6), 9 + 0.6 * power), L4(a + L3(0.6, 0.8, -4.0), 8 + 0.5 * power)]
  }

  // MARK: The duel

  private func duel(_ s: inout LegendState, blow: Float) {
    // Cuts: rising, leaping, the blow, the clouds.
    let leap: Float = 100, charge: Float = 183, up = blow + 38
    s.waves = 1.25
    s.strike(t, -89, L3(37, 6, 28), 1.2, seed: 33)
    s.strike(t, 60, L3(23, 6, 30), 1.1, seed: 3)
    s.strike(t, 141, L3(44, 5, 34), 0.9, seed: 11)
    s.strike(t, blow, L3(31, 3, 45), 1.4, seed: 5)
    s.strike(t, blow + 62, L3(24, 14, 38), 0.8, seed: 21)
    s.rock = step(-60, 70)
    s.heat = 0.55 + 0.5 * step(10, 60) + 0.8 * hump(blow - 40, blow - 4, blow + 4, blow + 60)
    vapour(&s, s.rock)
    stand(&s, rise: 0.25 + 0.75 * land(-70, 66))
    float(&s)
    s.glow = 0.3 + 0.7 * step(20, 66)
    if t < leap {
      // Low over the swell towards them, while the rock breaks the surface.
      let u = step(-88, leap)
      s.lens = LegendEye(eye: mix(L3(34.5, 1.3, 60), L3(30.4, 1.4, 53.2), u), look: mix(L3(30.6, 4.4, 45), L3(28.6, 3.9, 44.6), u), fov: 42, roll: -0.05 + 0.09 * u)
      s.lens.shake = 0.10 * hump(20, 50, 66, 100)
      let roar = hump(38, 60, 84, 106)
      s.titan.crouch = 0.8 * (1 - step(0, 52))
      s.titan.lean = 0.5 * (1 - step(4, 46)) - 0.35 * roar
      s.titan.nod = -0.45 * roar
      s.titan.jaw = roar
      s.titan.arm = V2(0.7, 0.7) * roar
      s.titan.open += V2(0.75, 0.75) * roar
      s.titan.claw = -0.4 * roar
      s.pulse(s.land!.at + L3(1.6, 5.2, 0), since(60), strength: 0.8)
      s.ring(LegendLagoon.land, since(24), height: 0.9)
      s.splash(LegendLagoon.land + L3(1.5, 0.6, 2.4), since(14), power: 8, spread: 3.2, size: 0.12, seed: 2)
      s.splash(LegendLagoon.land + L3(2.2, 0.8, 1.6), since(30), power: 6, spread: 2.4, size: 0.055, ember: true, seed: 5)
      s.crown(LegendLagoon.land, since(8), life: 1.8, radius: 4.0, height: 3.6, spread: 2.2, seed: 3)
    } else if t < charge {
      // Kyogre comes out of the sea, over the lens and back into it.
      let a = leap + 8, b = charge - 16, u = line(a, b), v = u * u * (3 - 2 * u) * 0.35 + u * 0.65
      let from = L3(41.5, -1.6, 39.5), to = L3(35.6, -0.6, 50.8)
      let at = mix(from, to, v) + L3(0, 8.6 * 4 * v * (1 - v), 0)
      let way = to - from, climb = 8.6 * 4 * (1 - 2 * v)
      let pitch = -atan2(climb, length(V2(way.x, way.z)))
      s.deep = LegendStand(at: at, yaw: atan2(way.x, way.z), pitch: pitch * 0.55, roll: 0.55 * sin(u * .pi) * (1 - 0.3 * u), scale: 2.5, pivot: L3(0, 0.72, 0))
      let c = t
      s.swim = { lag in
        let w = min(1, max(0, (c - lag * 1.6 - a) / (b - a)))
        return KyogreRig.Scene(clock: 40, stroke: 0.2, arch: 0.35 * sin(w * .pi), nod: -0.2 + 0.5 * w, jaw: 0.5 * smooth(w, 0.2, 0.4) * (1 - smooth(w, 0.7, 0.95)),
                               lift: 0.75 * sin(w * .pi) - 0.25, curl: 0.3 * sin(w * 5), sweep: 0.4 * w, splay: 0.4, fluke: 0.7 * cos(w * 4.2), crest: 0.8, ribbon: 0.7)
      }
      s.blaze = 0.9
      let eye = L3(32.0, 1.9, 56.4)
      s.lens = LegendEye(eye: eye, look: mix(L3(39.5, 2.0, 42), at + L3(0, -0.3, 0), step(leap, leap + 26)), fov: 50, roll: 0.10 - 0.16 * v)
      s.lens.shake = 0.25 * exp(-max(0, t - b) / 14) * step(b - 2, b)
      s.crown(from + L3(0, 1.0, 0), since(a + 6), life: 1.5, radius: 2.4, height: 5.4, spread: 2.0, lean: L3(-0.3, 0, 0.3), seed: 8)
      s.splash(from + L3(0, 1, 0), since(a + 4), power: 11, spread: 3, size: 0.13, way: L3(-3, 3, 4), seed: 9)
      // Water keeps running off it in the air.
      s.splash(at, 0.16 + 0.35 * u, power: 1.5, spread: 3.4, size: 0.10, way: way * 0.35, seed: 30 + (t / 7).rounded(.down))
      s.crown(to + L3(0, 0.6, 0), since(b - 4), life: 1.6, radius: 2.8, height: 6.4, spread: 2.8, seed: 12)
      s.splash(to + L3(0, 1, 0), since(b - 5), power: 12, spread: 4.5, size: 0.16, way: L3(0, 2, 3), seed: 13)
      s.ring(to, since(b - 2), height: 1.4)
    } else if t < up {
      // Over Groudon’s shoulder. It strikes down, Kyogre comes with the wave.
      let a = line(charge, blow), k = rush(charge + 18, blow, 2.2), after = max(0, t - blow)
      let give = land(blow, up, 2)
      var at = mix(L3(41.6, 0, 46.4), L3(33.4, 0, 45.4), k) + L3(1.6 * give, 0, 0)
      at.y = LegendSwell.height(at, s) + 0.4 + 2.2 * smooth(k, 0.45, 1) + 0.5 * give
      s.deep = LegendStand(at: at, yaw: -.pi / 2, pitch: -0.42 * smooth(k, 0.3, 1) - 0.35 * give, roll: 0.25 * k, scale: 2.5, pivot: L3(0, 0.72, 0))
      let c = t
      s.swim = { lag in
        let w = smooth(c - lag, blow - 30, blow - 2)
        return KyogreRig.Scene(clock: c * 1.6 - lag, stroke: 1 - w, arch: 0.35 * w, nod: -0.25 * w, jaw: 0.55 * w, lift: 0.7 * w, sweep: 0.3 * w, splay: 0.5 * w, fluke: 0.6 * sin((c - lag) * 0.22), crest: w)
      }
      s.blaze = 1
      let wind = hump(charge, blow - 16, blow - 9, blow), hit = land(blow - 9, blow + 2, 2) * (1 - 0.6 * step(blow + 12, up))
      s.titan.lean = -0.55 * wind + 0.95 * hit
      s.titan.twist = -0.75 * wind + 0.55 * hit
      s.titan.arm = V2(0.5 + 0.3 * wind + 0.2 * hit, 2.6 * wind + 1.05 * hit + 0.3)
      s.titan.open = V2(0.45, 0.8 * wind + 0.1)
      s.titan.claw = 0.15 + 0.4 * hit
      s.titan.jaw = max(0.35 * a, hit)
      s.titan.nod = -0.3 * wind + 0.1 * hit
      s.titan.crouch = 0.5 * wind + 0.35 * hit
      s.glow = 1
      s.lens = LegendEye(eye: mix(L3(21.2, 7.8, 49.6), L3(23.4, 6.3, 50.2), a), look: mix(L3(38.5, 1.6, 45.6), L3(33.6, 3.0, 45.0), smooth(a, 0.2, 1)), fov: 46 - 7 * k, roll: -0.06 - 0.06 * k)
      s.lens.eye += L3(-0.9, 0.7, 0.9) * give
      s.lens.shake = 0.5 * exp(-after / 9) * step(blow - 1, blow)
      s.lines = 0.75 * hump(charge + 22, blow - 8, blow + 3, blow + 14)
      s.from = L3(32, 3.4, 45.2)
      s.ink = (2..<7).contains(after) ? 1 : 0
      s.cover2 = L4(1, 0.98, 0.9, (blow..<blow + 2).contains(t) ? 0.85 : 0)
      let point = L3(31.6, 3.2, 45.2)
      s.pulse(point, since(blow + 3), strength: 1.3, reach: 1.5)
      s.pulse(point, since(blow + 13), strength: 0.8, reach: 1.5)
      s.ring(L3(31, 0, 45), since(blow), height: 2.0, speed: 9)
      s.crown(L3(31.4, 0.4, 45.2), since(blow), life: 1.7, radius: 1.8, height: 8.5, spread: 5, seed: 17)
      s.splash(point, since(blow), power: 13, spread: 7, size: 0.16, seed: 18)
      s.splash(point, since(blow), power: 11, spread: 7, size: 0.07, ember: true, seed: 19)
    } else {
      // Everything at once from far back, and then up into the clouds.
      let end: Float = second ? 447 : 381, u = step(up, up + 60), v = step(up + 34, end - 8)
      let base = LegendEye(eye: mix(L3(33.5, 2.8, 58.4), L3(32.6, 5.2, 60.5), u), look: mix(L3(31, 3.6, 45), L3(31, 5.0, 44), u), fov: 48)
      s.lens = base
      s.lens.look = mix(base.look, L3(29.5, 24, 45), v)
      s.lens.eye.y += 3.5 * v
      s.lens.shake = 0.12 * (1 - step(up, up + 40))
      s.ring(L3(31, 0, 45), since(blow), height: 2.0, speed: 9)
      s.crown(L3(31.4, 0.4, 45.2), since(blow), life: 1.9, radius: 1.8, height: 8.5, spread: 5, seed: 17)
      s.splash(L3(31.6, 3.2, 45.2), since(blow), power: 13, spread: 7, size: 0.16, seed: 18)
      s.titan.arm = V2(0.6, 0.6); s.titan.open = V2(0.6, 0.6); s.titan.jaw = 0.8 * (1 - step(up + 30, up + 70)); s.titan.nod = -0.3; s.titan.lean = -0.2
      s.glow = 0.9
      s.strike(t, end - 64, L3(27, 18, 36), 1.0, seed: 41)
      s.strike(t, end - 24, L3(35, 18, 38), 0.8, seed: 47)
      s.cover2 = L4(0, 0, 0, step(end - 14, end - 1))
    }
  }

  // MARK: Over the clouds

  private func above(_ s: inout LegendState) {
    s.above = 1
    (s.ceiling, s.roof, s.cover) = (16, 37, 0.70)
    (s.rain, s.mist, s.flash) = (0, 0, 0)
    s.sun = L4(normalize(L3(-0.66, 0.20, -0.72)), 0.8)
    s.gold = 0.55
    s.vignette = 0.28
    let dive = step(836, 912)
    if t < 652 {
      // The back of something enormous rolls through the top of the storm.
      let road = LegendTrack([L3(66, 18, 22), L3(57, 25, 26), L3(49, 33.0, 30), L3(42, 32.0, 34), L3(36, 28.0, 36.5), L3(30, 32.6, 38), L3(23, 34.5, 37), L3(15, 30, 33), L3(6, 23, 27)])
      let lead = 17 + 41 * line(484, 660)
      s.sky = LegendSerpent(track: road, head: lead, scale: 3.4, clock: t, wave: 0.35)
      s.sky!.act.crest = 0.35
      let u = step(480, 660)
      let far = road.point(lead - 5)
      s.lens = LegendEye(eye: mix(L3(41, 33.2, 45.5), L3(29.5, 33.6, 47.5), u), look: L3(far.x, 0.55 * far.y + 0.45 * 30, far.z), fov: 50, roll: 0.05 - 0.11 * u)
    } else if t < 800 {
      // Close: the head, and then the eye that finds what is below.
      let road = LegendTrack([L3(16, 20, 28), L3(20, 24, 33), L3(26, 28.0, 36), L3(31.5, 31.2, 38.2), L3(36, 32.6, 39.6), L3(41, 32, 40)])
      s.sky = LegendSerpent(track: road, head: 20 + 3.2 * land(646, 800, 2), scale: 3.4, clock: t, wave: 0.16)
      let look = step(716, 748)
      s.sky!.gaze = mix(L3(44, 34, 40), L3(37.6, 28.6, 49.5), look)
      s.sky!.act.jaw = 0.10 + 0.28 * step(752, 784)
      s.sky!.act.crest = 0.4 - 0.5 * step(752, 784)
      let u = step(652, 800)
      s.lens = LegendEye(eye: mix(L3(37.6, 30.0, 46.4), L3(36.6, 28.9, 45.8), u), look: mix(L3(31.9, 31.6, 38), L3(32.9, 31.8, 38.8), u), fov: 38, roll: -0.03 - 0.05 * u)
      s.gold = 0.5 + 0.9 * look
    } else {
      // It turns over and goes down. The clouds begin to turn with it.
      let road = LegendTrack([L3(20, 25, 30), L3(25, 30, 35), L3(30, 34, 40), L3(34, 36.2, 43), L3(36, 35, 47), L3(34, 31, 49), L3(31.5, 25.5, 46.5), L3(31, 14, 45.5), L3(31, 0, 45.5)])
      s.sky = LegendSerpent(track: road, head: 16 + 44 * rush(800, 917, 1.7), scale: 3.4, clock: t, wave: 0.25)
      s.sky!.act.jaw = 0.5 * step(822, 850)
      s.sky!.act.crest = 0.9 * dive
      s.hole.z = 4.4 * step(850, 912)
      s.lens = LegendEye(eye: mix(L3(37.5, 36.5, 60), L3(34, 40.5, 57), step(800, 917)), look: mix(L3(31, 33, 42), L3(31, 25, 46), step(820, 896)), fov: 46, roll: 0.10 * dive)
      s.lines = 0.35 * hump(866, 890, 917, 930)
    }
    s.cover2 = L4(0, 0, 0, max(1 - step(480, 500), step(903, 916)))
    if t < 480 { s.cover2.w = 1 }
  }

  // MARK: The opening

  private func opening(_ s: inout LegendState) {
    let open = step(930, 1010)
    s.hole = L4(31, 45.5, 5.2 * open, 0.95 * step(944, 1024))
    s.waves = 1.15 - 0.45 * open
    s.rain = 1 - 0.55 * open
    s.strike(t, 926, L3(22, 16, 38), 0.7, seed: 51)
    vapour(&s, 1)
    stand(&s)
    float(&s)
    s.glow = 0.55
    if t < 1062 {
      let u = step(917, 1062)
      s.lens = LegendEye(eye: mix(L3(35.4, 1.7, 60.5), L3(33.2, 1.9, 58.4), u), look: mix(L3(31, 9.5, 45), L3(31, 6.6, 45), u), fov: 56)
      s.titan.nod = -0.5 * step(980, 1040)
    } else if t < 1140 {
      // Groudon looks up into it.
      let u = step(1062, 1140), up = step(1070, 1108)
      s.titan.nod = 0.2 - 0.95 * up
      s.titan.lean = -0.25 * up
      s.titan.jaw = 0.35 * step(1100, 1130)
      s.titan.arm = V2(0.35, 0.35)
      s.lens = LegendEye(eye: mix(L3(34.6, 3.6, 51.4), L3(33.6, 4.0, 50.8), u), look: L3(27.4, 6.1, 45.2), fov: 38, roll: 0.03)
    } else if t < 1218 {
      // And Kyogre out of the water.
      let u = step(1140, 1218), up = step(1146, 1186)
      s.deep!.at.y += 1.5 * up
      s.deep!.pitch -= 0.55 * up
      let c = t
      s.swim = { lag in KyogreRig.Scene(clock: c - lag, stroke: 0.5, arch: 0.3 * up, nod: -0.4 * up, jaw: 0.25 * smooth(c - lag, 1180, 1204), lift: -0.15, crest: 0.8 * up) }
      s.splash(s.deep!.at + L3(-1.5, -0.8, 1), since(1150), power: 5, spread: 3, size: 0.10, seed: 55)
      s.lens = LegendEye(eye: mix(L3(30.0, 2.1, 51.2), L3(30.6, 2.4, 50.6), u), look: L3(35.6, 2.7, 45.4), fov: 40, roll: -0.04)
    } else {
      // Down inside the light, a thread at first.
      s.strike(t, 1300, L3(24, 17, 41), 0.8, seed: 61)
      s.strike(t, 1366, L3(38, 17, 47), 0.9, seed: 67)
      s.strike(t, 1408, L3(29, 17, 38), 1.0, seed: 71)
      s.forks = []
      s.flash *= 0.25
      s.sky = shaftSerpent(head: 22 + 48 * (0.55 * line(1218, 1434) + 0.45 * rush(1218, 1434, 2.4)))
      s.sky!.act.jaw = 0.65 * step(1392, 1424)
      let u = line(1218, 1434)
      s.lens = LegendEye(eye: L3(33.6, 2.0, 51.6), look: mix(L3(31.2, 19, 45.4), L3(31, 11.5, 45.5), smooth(u, 0.45, 1)), fov: 54 - 8 * u, roll: 0.16 * u)
      s.lines = 0.5 * step(1396, 1428)
      s.from = L3(31, 14, 45.5)
      s.lens.shake = 0.08 * step(1380, 1430)
    }
    s.cover2 = L4(0, 0, 0, 1 - step(917, 936))
  }
  /// Turns down through the middle of the opening.
  private func shaftSerpent(head: Float) -> LegendSerpent {
    var p = [L3(31, 62, 45.5), L3(31.5, 54, 45)]
    for i in 0..<15 {
      let a = Float(i) * 1.05 + 0.6, r = 3.3 - 0.06 * Float(i)
      p.append(L3(31 + r * cos(a), 47 - 2.75 * Float(i), 45.5 + r * sin(a)))
    }
    var s = LegendSerpent(track: LegendTrack(p), head: head, scale: 3, clock: t, wave: 0.2)
    s.hub = LegendLagoon.middle
    s.act.crest = 0.4
    return s
  }

  // MARK: The dive

  private func dive(_ s: inout LegendState) {
    s.hole = L4(31, 45.5, 5.6, 1.05)
    s.waves = 0.75
    s.rain = 0.4
    vapour(&s, 1)
    stand(&s)
    float(&s)
    s.titan.nod = -0.5
    let pass: Float = 1536
    let road = LegendTrack([L3(24, 46, 20), L3(25.5, 38, 26), L3(27.4, 29, 33), L3(29.6, 19.5, 40.5), L3(31.6, 10.5, 47.2), L3(33.2, 4.6, 52.6), L3(32.8, 2.3, 56.6), L3(28.5, 1.9, 57.0), L3(22.5, 2.6, 52.6), L3(20.4, 3.4, 45.6), L3(24, 4.2, 38.6), L3(31, 4.8, 36.6), L3(38, 5, 38.6), L3(43, 5, 45)])
    if t < pass {
      // Head on. The lens falls ahead of it and loses.
      let k = line(1434, pass), head = 12 + 34 * k
      s.sky = LegendSerpent(track: road, head: head, scale: 3, clock: t * 1.6, wave: 0.12)
      s.sky!.act.jaw = 0.10 + 0.42 * hump(1446, 1462, 1478, 1498)
      s.sky!.act.crest = 0.75
      s.sky!.act.reach = -0.5
      s.gold = 1.2
      let ahead = 5.2 - 3.3 * pow(k, 2.2)
      let nose = road.point(head), way = normalize(road.point(head + 0.6) - road.point(head - 0.6))
      let side = normalize(simd_cross(way, L3(0, 1, 0)))
      s.lens = LegendEye(eye: nose + way * ahead + side * (0.7 + 0.75 * k) + L3(0, 0.15 + 0.45 * k, 0), look: nose - way * (0.6 + 0.5 * k), fov: 44 + 10 * k, roll: 0.30 - 0.42 * k)
      s.lens.shake = 0.05 + 0.08 * k
      s.lines = 0.95 * step(1440, 1462)
      s.from = nose
      s.blur = 0.55 * k
      s.rain = 0
      s.roof = 46
      s.cover = 0.72
      s.hole.x = nose.x
      s.hole.y = nose.z
      s.hole.z = 6.4
      s.mist = 0
      s.pulse(nose, since(1464), strength: 1.1, reach: 1.4)
    } else {
      // It goes by at an arm’s length, scale after scale, and the lens whips round after it.
      let k = line(pass, 1614), head = 52.2 + 34 * (0.75 * k + 0.25 * k * k)
      s.sky = LegendSerpent(track: road, head: head, scale: 3, clock: t * 1.3, wave: 0.10)
      s.sky!.act.jaw = 0.35
      s.sky!.act.crest = 0.8
      s.sky!.act.reach = -0.5
      s.gold = 1
      let eye = L3(35.0, 2.6, 55.3)
      let early = road.point(min(head - 0.5, 53.4)), late = road.point(head - 6)
      s.lens = LegendEye(eye: eye, look: mix(early, late, step(pass + 2, pass + 36)), fov: 64, roll: -0.20 * hump(pass, pass + 14, pass + 26, 1610))
      s.lens.shake = 0.22 * hump(pass, pass + 10, pass + 30, 1610)
      s.blur = 0.35 * hump(pass, pass + 6, pass + 20, pass + 44)
      // Its wind opens the water.
      let low = road.point(head)
      s.rings.append(L4(low.x, low.z, 0.9, -0.55))
      for i in 0..<3 {
        let q = road.point(head - 1.2 - 3.2 * Float(i))
        if q.y < 7 { s.splash(L3(q.x, LegendSwell.height(q, s), q.z), 0.22 + 0.24 * Float(i), power: 7, spread: 3.4, size: 0.11, seed: 60 + Float(i)) }
      }
      s.pulse(L3(33.2, 4.6, 52.6), since(pass + 4), strength: 1.4, reach: 1.7)
      s.cover2 = L4(0.85, 1, 0.9, 0.35 * exp(-(t - pass) / 2.5))
    }
  }

  // MARK: Between them

  /// Once round the whole lagoon, then up its middle.
  private func ringRoad(_ turns: Int = 26) -> LegendTrack {
    var p = [L3(28.5, 1.9, 57.6), L3(22.2, 2.6, 55.4)]
    for i in 0..<turns {
      let a = Float.pi * 0.86 + Float(i) * 0.42, u = min(1, Float(i) / 16)
      let r = 9.4 - 5.9 * smooth(u, 0.3, 1)
      p.append(L3(31 + 1.08 * r * cos(a), 3.0 + 3.0 * u + 0.5 * sin(Float(i)), 45.5 + 0.86 * r * sin(a)))
    }
    return LegendTrack(p)
  }
  /// Upright over the water, coiled below and reared above. `turn` lets the coil run.
  private func throne(_ s: inout LegendState, height: Float, rear: Float, turn: Float) {
    var p = [L3]()
    for i in 0..<14 {
      let a = Float(i) * 0.62 + turn, u = Float(i) / 13
      let r = 3.7 - 1.7 * u
      p.append(L3(31 + r * cos(a), height + 0.6 + 2.6 * u, 45.2 + r * sin(a)))
    }
    let a = 13 * 0.62 + turn, last = L3(31 + 2 * cos(a), 0, 45.2 + 2 * sin(a))
    p.append(L3(mix(last, L3(31, 0, 45), 0.55).x, height + 4.3, mix(last, L3(31, 0, 45), 0.55).z))
    p.append(L3(31.7, height + 5.7, 44.4 - 0.6 * rear))
    p.append(L3(31.5 - 0.25 * rear, height + 7.2 + 0.35 * rear, 44.3 - 1.3 * rear))
    p.append(L3(30.7, height + 8.1 + 0.8 * rear, 45.3 - 1.7 * rear))
    p.append(L3(30.7, height + 7.9 + 1.0 * rear, 46.8 - 1.7 * rear))
    let road = LegendTrack(p)
    s.sky = LegendSerpent(track: road, head: road.length, scale: 3, clock: t, wave: 0.10)
    s.sky!.hub = L3(31, 0, 45.2)
  }

  private func between(_ s: inout LegendState) {
    let roar: Float = 1903, coil: Float = 1862
    s.hole = L4(31, 45.5, 5.6 + 3.4 * step(roar, 2100) + 0 * t, 1.05 + 0.15 * hump(roar, roar + 20, 2000, 2200))
    s.rain = 0.4 * (1 - step(roar, roar + 40))
    s.mist = 1 - 0.55 * step(roar, 2200)
    s.dawn = 0.16 * step(2262, 2609)
    s.calm = 24 * land(roar + 6, roar + 150, 2.4)
    s.waves = 0.85
    s.heat = 0.8 - 0.55 * step(2010, 2300)
    let sinkLand = step(2110, 2440), sinkDeep = step(2040, 2300)
    vapour(&s, 1 - 0.75 * sinkLand)
    stand(&s)
    float(&s)
    s.rock = 1 - 0.95 * step(2170, 2470)
    let shrink = land(roar + 4, roar + 60, 2)
    s.land!.at += L3(-0.8 * shrink - 1.6 * sinkLand, -5.6 * sinkLand * sinkLand, 0)
    s.titan.lean = -0.42 * shrink + 0.75 * step(2060, 2180)
    s.titan.nod = -0.2 * shrink + 0.6 * step(2060, 2180)
    s.titan.look = 0
    s.titan.crouch = 0.4 * shrink + 0.5 * step(2060, 2180)
    s.titan.arm = V2(1.3, 1.1) * shrink * (1 - step(2050, 2150))
    s.titan.open = V2(0.2, 0.2) + V2(0.3, 0.4) * shrink
    s.glow = 0.9 - 0.75 * step(2000, 2240)
    s.deep!.at += L3(0.9 * shrink + 1.5 * sinkDeep, -4.6 * sinkDeep * sinkDeep, 0)
    s.deep!.pitch += -0.22 * shrink * (1 - sinkDeep) + 0.6 * sinkDeep
    if sinkDeep > 0.02 { s.deep!.yaw -= 1.1 * step(2040, 2200) }
    s.blaze = 0.5 * (1 - step(1950, 2100))
    if t < 1850 {
      // Round the whole of it. Nobody inside the ring gets out.
      let road = ringRoad(), k = line(1614, 1850), head = 6 + 60 * (1 - pow(1 - k, 1.5))
      s.sky = LegendSerpent(track: road, head: min(head, road.length), scale: 3, clock: t * 1.2, wave: 0.22)
      s.sky!.hub = LegendLagoon.middle
      s.sky!.act.crest = 0.6
      s.sky!.act.jaw = 0.2
      let a = 1.25 - 0.95 * k, high = 3.6 + 4.6 * smooth(k, 0.1, 0.8)
      s.lens = LegendEye(eye: L3(31 + 15.6 * cos(a), high, 45.5 + 14.6 * sin(a)), look: L3(31, 3.6 + 0.6 * k, 45.2), fov: 50, roll: 0.10 * (1 - k))
      s.titan.nod = -0.15; s.titan.look = 0.5 * sin(k * 5); s.titan.twist = 0.3 * sin(k * 5)
      for i in 0..<4 {
        let q = road.point(head - 1 - 3.6 * Float(i))
        if q.y < 4.6 { s.splash(L3(q.x, LegendSwell.height(q, s), q.z), 0.2 + 0.24 * Float(i), power: 5, spread: 2.4, size: 0.10, seed: 70 + Float(i)) }
      }
    } else if t < 2010 {
      // The roar. In, held for a breath, and out.
      let inhale = hump(1856, 1894, 1897, 1904), out = hump(1899, 1906, 1968, 2000)
      throne(&s, height: 0.6 + 0.4 * inhale, rear: 1.25 * inhale - 1.0 * out, turn: 0.4 + t * 0.004)
      s.sky!.gaze = L3(31, 5.6 + 3 * inhale, 60)
      s.sky!.act.jaw = 0.05 + 0.70 * out + 0.03 * sin(t * 0.9) * out
      s.sky!.act.crest = -0.3 * inhale + 0.9 * out
      s.sky!.act.splay = 0.5 * out
      s.sky!.act.lift = 0.4 + 0.8 * out
      s.sky!.act.elbow = 0.6 * out
      s.sky!.act.claw = -0.35 * out
      s.gold = 0.6 + 0.4 * inhale + 1.3 * out
      let mouth = L3(30.8, 7.6, 48.8)
      if t < 1932 {
        let u = step(coil - 12, 1899)
        s.lens = LegendEye(eye: mix(L3(32.9, 5.0, 56.2), L3(32.2, 5.7, 52.0), u) + L3(0, -0.9, 1.6) * land(1903, 1913), look: mix(L3(31, 7.0, 45), L3(31, 8.0, 46), u) + L3(0, -0.4, 0) * land(1903, 1913), fov: 48, roll: 0.05 - 0.10 * u)
      } else {
        let u = step(1932, 2010)
        s.lens = LegendEye(eye: mix(L3(34.5, 2.6, 59.8), L3(35.5, 4.6, 62), u), look: L3(31, 5.3, 45), fov: 50)
      }
      s.lens.shake = 0.42 * out * (1 - 0.6 * step(1930, 1980))
      s.from = mouth
      s.lines = 0.7 * hump(1902, 1908, 1924, 1940)
      s.blur = 0.5 * hump(1902, 1906, 1912, 1931)
      s.ink = (1904..<1909).contains(t) ? 1 : 0
      for i in 0..<9 { s.pulse(mouth, since(1905 + 11 * Float(i)), strength: 1.5 - 0.10 * Float(i), reach: 1.5, life: 0.62) }
      s.ring(L3(31, 0, 46), since(1905), height: 1.7, speed: 8)
      s.ring(L3(31, 0, 46), since(1930), height: 1.1, speed: 8)
      s.crown(L3(31, 0.2, 45.4), since(1905), life: 1.4, radius: 4.2, height: 3.0, spread: 5.5, seed: 81)
      s.splash(L3(31, 0.9, 47), since(1905), power: 7, spread: 11, size: 0.12, seed: 82)
      s.grade = L4(0.86, 1.10, 0.96, out)
    } else {
      let rest = step(2010, 2060)
      throne(&s, height: 1.0 + 1.2 * step(2240, 2600) + 0.15 * sin(t * 0.03), rear: 0.2 + 0.15 * sin(t * 0.021), turn: 0.6 + t * 0.004)
      s.sky!.act.crest = 0.2 * (1 - rest)
      s.gold = 0.9 - 0.4 * step(2300, 2600)
      if t < 2140 {
        // Groudon gives way first with its eyes, then with its knees.
        let u = step(2010, 2140)
        s.sky!.gaze = LegendLagoon.land + L3(0, 5, 0)
        s.lens = LegendEye(eye: mix(L3(34.2, 6.4, 51.4), L3(33.4, 5.2, 51.0), u), look: mix(L3(26.6, 5.2, 45), L3(26.2, 4.0, 45), u), fov: 44)
      } else if t < 2262 {
        // Kyogre turns and is gone, the flukes last.
        let u = step(2140, 2262)
        s.sky!.gaze = LegendLagoon.deep + L3(0, 1, 0)
        s.lens = LegendEye(eye: mix(L3(32.6, 2.2, 53.0), L3(33.6, 2.0, 52.4), u), look: L3(38.0, 1.9, 45.0), fov: 46)
        s.ring(LegendLagoon.deep + L3(1, 0, 0), since(2196), height: 0.5, speed: 4)
        s.splash(LegendLagoon.deep + L3(1.6, 0.8, 0.4), since(2190), power: 5, spread: 2.6, size: 0.09, seed: 84)
      } else {
        // Quiet water, and what is left above it.
        let u = step(2262, 2609)
        s.sky!.gaze = mix(L3(31, 3, 58), L3(33, 9, 62), u)
        s.lens = LegendEye(eye: mix(L3(27.6, 1.6, 59.6), L3(29.4, 2.6, 61.6), u), look: mix(L3(31, 5.6, 45), L3(31, 7.0, 45), u), fov: 50)
      }
    }
  }

  // MARK: Back up, and daylight

  private func away(_ s: inout LegendState) {
    let go: Float = 2734
    s.dawn = 0.16 + 0.34 * step(go + 30, go + 120) + 0.50 * step(2820, 3140)
    s.hole = L4(31, 45.5, 9 + 34 * land(go + 24, go + 210, 2.4), 1.1 * (1 - step(2820, 3100)))
    s.cover = 0.62 * (1 - step(2800, 3300))
    s.sun = L4(normalize(L3(-0.45, 0.55, -0.55)), 0.85 * step(2700, 3000) * (1 - step(3100, 3400)))
    s.calm = 24
    s.waves = 0.8
    s.level = 0.85 - 0.80 * step(2700, 3200)
    (s.rain, s.mist) = (0, 0.4 * (1 - step(2700, 3000)))
    (s.rock, s.heat) = (0, 0)
    if t < 2900 {
      var p = [L3]()
      for i in 0..<16 {
        let a = Float(i) * 0.62 + 11.2, u = Float(i) / 15, r = 3.7 - 1.2 * u
        p.append(L3(31 + r * cos(a), 2.6 + 3.4 * u, 45.2 + r * sin(a)))
      }
      let q = p.last!
      p += [L3(q.x * 0.75 + 7.8, 8.4, q.z * 0.75 + 11.3), L3(31.4, 13, 45.4), L3(31.3, 21, 44.2), L3(30.6, 33, 42), L3(29.4, 50, 38.5), L3(28, 72, 34)]
      let road = LegendTrack(p)
      s.sky = LegendSerpent(track: road, head: 25 + 3 * step(2609, go) - 1.6 * hump(go - 26, go - 6, go, go + 6) + 72 * rush(go, 2880, 1.7), scale: 3, clock: t, wave: 0.14)
      s.sky!.hub = L3(31, 0, 45.2)
      s.sky!.act.crest = 0.8 * step(go, go + 14)
      s.gold = 0.6 + 0.8 * step(go - 20, go)
      let u = step(2609, go), v = step(go, 2850)
      s.lens = LegendEye(eye: mix(L3(36.5, 2.0, 57.5), L3(35.6, 1.8, 56.6), u), look: mix(L3(31, 6.8, 45), L3(30.6, 19, 43.6), v), fov: 50 + 6 * v, roll: 0.05 * v)
      if t > 2718 {
        // Straight past the lens and up, and the storm bursts open round it.
        let w = step(go, go + 34)
        s.lens = LegendEye(eye: L3(33.4, 2.0, 50.6), look: mix(L3(31, 7.4, 45.2), L3(30.4, 27, 42.4), w), fov: 58 + 6 * w, roll: -0.04 + 0.12 * w)
        s.lines = 0.5 * hump(go + 4, go + 16, go + 50, go + 80)
        s.from = L3(30.2, 34, 41.5)
        s.hole.w *= 0.2
        s.crowns = []
        s.mist = 0
        s.sun = L4(normalize(L3(-0.10, 0.94, -0.30)), 1.5 * step(go + 10, go + 60))
      }
      s.lens.shake = 0.22 * hump(go, go + 6, go + 14, go + 44)
      s.pulse(L3(31, 9, 45), since(go + 2), strength: 1.0, reach: 1.3)
      if t < 2700 || t > 2890 { s.crown(L3(31, 0.1, 45.2), since(go + 2), life: 1.5, radius: 2.6, height: 3.4, spread: 3.0, seed: 90) }
      s.ring(L3(31, 0, 45.2), since(go + 2), height: 0.9, speed: 6)
      s.splash(L3(31, 0.6, 45.2), since(go + 2), power: 7, spread: 5, size: 0.10, seed: 91)
    } else {
      // The town again, dripping, in the sun.
      let u = step(2900, 3420)
      s.lens = LegendEye(eye: mix(L3(27, 1.4, 53.5), L3(31, 6.0, 53), u), look: mix(L3(32, 6.5, 38), L3(34, 2.5, 36), u), fov: 52)
    }
  }

  // MARK: The three charges of the first visit

  private func rounds(_ s: inout LegendState) {
    let n = min(2, max(0, Int((t - 481) / 264))), start = 481 + 264 * Float(n), blow = start + 154, c = t
    s.strike(t, blow, L3(31, 3, 45), 1.3, seed: 5 + Float(n))
    s.strike(t, start + 60, L3(24, 6, 32), 0.7, seed: 60 + Float(n))
    vapour(&s, 1)
    stand(&s)
    float(&s)
    let k = rush(blow - 62, blow, 2.0), back = step(blow + 10, blow + 74), hit = land(blow - 8, blow + 2, 2) * (1 - back), wind = hump(blow - 62, blow - 18, blow - 9, blow)
    let close = k * (1 - back)
    s.land!.at.x += 0.9 * close
    s.deep!.at += L3(-3.0 * close, 1.6 * close, 0)
    s.deep!.pitch -= 0.4 * close
    s.swim = { lag in
      let w = smooth(c - lag, blow - 30, blow - 2) * (1 - smooth(c - lag, blow + 14, blow + 70))
      return KyogreRig.Scene(clock: c - lag, stroke: 1 - w, arch: 0.35 * w, nod: -0.25 * w, jaw: 0.55 * w, lift: 0.7 * w, splay: 0.5 * w, crest: w)
    }
    s.titan.lean = -0.5 * wind + 0.85 * hit
    s.titan.twist = -0.6 * wind + 0.5 * hit
    s.titan.arm = V2(0.4, 2.5 * wind + 1.0 * hit)
    s.titan.open = V2(0.3, 0.6 * wind + 0.1)
    s.titan.jaw = max(0.7 * wind, hit)
    s.glow = 0.5 + 0.5 * close
    // Another side each time.
    let u = line(start, start + 264)
    switch n {
    case 0: s.lens = LegendEye(eye: mix(L3(37, 2.4, 58.6), L3(33.4, 2.0, 55.4), smooth(u, 0, 0.6)), look: L3(31, 3.6, 45), fov: 46)
    case 1: s.lens = LegendEye(eye: mix(L3(24.4, 3.0, 57.4), L3(27.6, 2.2, 54.6), smooth(u, 0, 0.6)), look: L3(31.4, 3.4, 45), fov: 46)
    default: s.lens = LegendEye(eye: mix(L3(31, 9.5, 60.5), L3(31, 5.0, 57.5), smooth(u, 0, 0.6)), look: L3(31, 3.2, 45), fov: 46)
    }
    if t < 481 { s.lens = LegendEye(eye: L3(37, 2.4, 58.6), look: L3(31, 3.6, 45), fov: 46) }
    let after = max(0, t - blow)
    s.lens.shake = 0.4 * exp(-after / 10) * step(blow - 1, blow)
    s.ink = n == 2 && (1..<6).contains(t - blow) ? 1 : 0
    s.from = L3(31.6, 3.2, 45.2)
    s.lines = 0.5 * hump(blow - 20, blow - 6, blow + 3, blow + 14)
    s.pulse(L3(31.6, 3.2, 45.2), since(blow + 2), strength: 1.2, reach: 1.4)
    s.ring(L3(31, 0, 45), since(blow), height: 1.7, speed: 9)
    s.crown(L3(31.4, 0.4, 45.2), since(blow), life: 1.7, radius: 1.8, height: 7, spread: 4.6, seed: 17 + Float(n))
    s.splash(L3(31.6, 3.2, 45.2), since(blow), power: 12, spread: 7, size: 0.15, seed: 18 + Float(n))
    s.splash(L3(31.6, 3.2, 45.2), since(blow), power: 9, spread: 6, size: 0.06, ember: true, seed: 28 + Float(n))
  }
}
