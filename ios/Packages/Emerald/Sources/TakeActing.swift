import simd

/// Performances any take can use. All of them are smooth functions of the clock,
/// so there is no seam between being hit, reeling, and standing up again.
enum Acting {
  /// 0, up to 1 at `peak`, and back to 0 at `end`, with a soft start and a soft end.
  static func swell(_ x: Float, _ start: Float, _ peak: Float, _ end: Float) -> Float {
    smooth(x, start, peak) * (1 - smooth(x, peak, end))
  }
  /// Leaves at full speed and settles, for anything that has just been struck.
  static func thrown(_ x: Float, _ length: Float) -> Float { x <= 0 ? 0 : 1 - exp(-3.2 * x / length) }
  /// The height of a throw, 0 at both ends and 1 in the middle.
  static func arc(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (x - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  /// A blow that rings out: up at once, then swinging down to nothing.
  static func ring(_ x: Float, _ period: Float, _ decay: Float) -> Float {
    x <= 0 ? 0 : sin(2 * .pi * x / period) * exp(-x / decay)
  }

  /// Winds up over the lead, lets go at the blow, holds the end pose, recovers.
  static func cast(_ c: Cue) -> Act {
    var a = Act()
    let wind = c.blow(-70, -14) * (1 - c.blow(-10, 0))
    let drive = c.blow(-10, 1) * (1 - c.blow(26, 62))
    a.pitch = -0.16 * wind + 0.20 * drive
    a.offset.z = -0.16 * wind + 0.30 * drive
    a.squash = 0.10 * wind
    a.body = .attack(200 * c.progress,
                     impact: c.hit >= 0 ? 12 * smooth(c.hit, 0, 10) + 26 * smooth(c.hit, 30, 66) : nil)
    return a
  }

  /// Runs smoothly through all keys and never past one. Equal keys hold still.
  static func curve(_ x: Float, _ keys: [(Float, Float)]) -> Float {
    curve(x, keys.map { ($0.0, V3($0.1, 0, 0)) }).x
  }
  static func curve(_ x: Float, _ keys: [(Float, V3)]) -> V3 {
    guard x > keys[0].0 else { return keys[0].1 }
    guard let i = keys.indices.dropLast().first(where: { x < keys[$0 + 1].0 }) else { return keys[keys.count - 1].1 }
    func rise(_ j: Int) -> V3 { (keys[j + 1].1 - keys[j].1) / (keys[j + 1].0 - keys[j].0) }
    // The slope at a key is the harmonic mean of its two sides, zero at a turn.
    func slope(_ j: Int) -> V3 {
      guard j > 0, j < keys.count - 1 else { return .zero }
      let a = rise(j - 1), b = rise(j)
      var m = V3.zero
      for n in 0..<3 where a[n] * b[n] > 0 { m[n] = 2 * a[n] * b[n] / (a[n] + b[n]) }
      return m
    }
    let d = keys[i + 1].0 - keys[i].0, u = (x - keys[i].0) / d
    let p = keys[i].1, q = keys[i + 1].1, uu = u * u, k = uu * (3 - 2 * u)
    return p + (q - p) * k + (slope(i) * (u * (1 - u) * (1 - u)) - slope(i + 1) * (uu * (1 - u))) * d
  }

  /// Dazed from `from` until the bar stops, then up again or down for good.
  /// Add the blow itself to it.
  static func reel(_ c: Cue, from: Float) -> Act {
    var a = Act()
    a.body = .hurt(-1)
    guard c.landed else { return a }
    let home = c.knockout ? 0 : c.after(-2, 22)
    let reel = smooth(c.hit, from - 14, from + 6) * (1 - home)
    let t = c.t
    a.pitch = reel * (0.13 + 0.055 * sin(t * 0.118) + 0.05 * ring(c.hit - from + 14, 46, 40))
    a.turn = reel * 0.10 * sin(t * 0.071 + 1)
    a.bank = reel * 0.075 * sin(t * 0.083)
    a.offset.x = 0.10 * reel * sin(t * 0.083)
    a.squash = reel * (0.06 + 0.025 * sin(t * 0.19))
    a.offset.y = c.knockout ? 0 : 0.10 * arc(c.rest, 0, 22)
    a.body = .hurt(12 * smooth(c.hit, 0, 12) + 25 * home)
    if c.knockout {
      let fall = c.fall
      if fall > 0 { a.body = .faint(12 + 78 * smooth(fall, 0, 60)) }
      let down = smooth(fall, 0, 26)
      a.bank += 1.25 * down * down
      a.squash += 0.10 * swell(fall, 20, 27, 40)
      a.flash = smooth(fall, 36, 58)
      a.scale = 1 - smooth(fall, 46, 66)
    }
    return a
  }

  /// Struck once at `from`: thrown back, one bounce, reeling for as long as the bar
  /// runs, then either up again or down for good.
  static func hurt(_ c: Cue, _ court: Court, from: Float = 0, force: Float = 1) -> Act {
    let h = c.hit - from
    let power = force * (0.55 + 0.75 * min(1, c.power * 1.4)), air = 22 + 10 * power
    var a = reel(c, from: from + air + 14)
    // Sees it coming, sinks back.
    let brace = smooth(h, -34, -6) * (1 - smooth(h, -2, 3))
    a.offset.z += 0.10 * brace
    a.pitch -= 0.09 * brace
    a.squash += 0.06 * brace
    guard h > 0 else { return a }
    let home = c.knockout ? 0 : c.after(-2, 22)
    a.offset.z += 0.95 * power * thrown(h, air + 12) * (1 - home)
    a.offset.y += 0.55 * power * arc(h, 0, air) + 0.10 * power * arc(h, air, air + 13)
    // Rolls back with the blow and swings past upright before it settles.
    let fling = smooth(h, 0, 7) * (1 - smooth(h, 10, air + 16))
    let crouch = swell(h, air - 3, air + 4, air + 22)
    a.pitch += -0.62 * power * fling + 0.20 * crouch
    a.turn += 0.34 * power * fling
    a.bank += 0.20 * power * fling
    a.squash += 0.20 * crouch
    if a.flash == 0 { a.flash = 0.75 * (1 - smooth(h, 1, 9)) }
    return a
  }
}
