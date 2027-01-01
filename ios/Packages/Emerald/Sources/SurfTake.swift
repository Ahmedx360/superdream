import Metal
import simd

// Surf, in one shot. The falls lean over, a wall of water stands up behind the user and
// lifts it, the lens glides down the barrel beside it, comes round to the target under
// the falling lip, and rises back to the fight while the water runs out over the floor.
struct SurfTake: Take {
  init() {}
  static func surface(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) -> TakeSurface? {
    SurfSea(device, library, samples: samples)
  }

  // The marks everything is laid out by, in frames before the blow.
  private static let gather: Float = -205, rise: Float = -160, away: Float = -172, barrel: Float = -92, lunge: Float = -40
  private static let back: Float = 84
  private static let height: Float = 5.4, reach: Float = 0.62

  /// The wave at this moment: where its crest stands, how high, how far it has broken.
  private struct Swell {
    var s, high, key: Float
    /// The top of the crest, as Surf.metal has it.
    var top: SIMD2<Float> {
      let x: [Float] = [0, 0, 0.22, 0.46, 0.62, 0.6], y: [Float] = [1, 1, 1, 0.92, 0.66, 0.25]
      let k = max(0, min(4.999, key)), i = Int(k), f = k - Float(i)
      return SIMD2(s + high * SurfTake.reach * (x[i] + (x[i + 1] - x[i]) * f), high * 1.1 * (y[i] + (y[i + 1] - y[i]) * f))
    }
  }
  private static func swell(_ c: Cue, _ k: Court) -> Swell {
    let h = c.hit
    // Up like a breath, slower and slower, then a fall that only gains.
    let up = Acting.curve(h, [(rise - 14, 0), (rise, 0.10), (rise + 26, 0.66), (rise + 44, 0.94), (barrel + 4, 1), (0, 1)])
    let run = Acting.curve(h, [(barrel - 10, 0), (barrel + 16, 0.35), (lunge, 1.35), (-16, 2.1), (0, k.gap - 2.4)])
    let key = h < 0 ? Acting.curve(h, [(rise - 14, 0.1), (rise + 4, 0.1), (rise + 40, 1.2), (barrel, 1.85), (barrel + 26, 2.35),
                                       (lunge, 2.45), (-16, 2.75), (0, 4)]) : 4 + smooth(h, 0, 18)
    return Swell(s: -3.1 + 0.5 * up + run + 3 * smooth(h, 0, 34),
                 high: height * (0.01 + 0.99 * up) * (1 - 0.55 * smooth(h, 0, 24)), key: key)
  }
  /// How far the user has run along the barrel, towards the audience positive.
  private static func ride(_ h: Float) -> Float { Acting.curve(h, [(rise, 0), (barrel - 26, -0.3), (barrel - 2, -1.9), (lunge - 12, 0.15), (lunge + 10, 0.1), (0, 0.85)]) }

  // MARK: Camera

  func shots(_ cue: Cue, _ court: Court) -> [Shot] {
    let wide = 1 + 0.25 * court.tall
    return [Shot(.open(0)) { c, k in
      // One path, in tiles from the user: past the mouth of the barrel, along with the
      // user inside it until its face is close, then low beside the target.
      let h = c.hit, w = Self.swell(c, k), g = k.gap
      let along = Acting.curve(h, [(Self.away, V3(5.2, 1.9, 4.2)), (Self.away + 48, V3(4.9, 1.25, 3.9)), (Self.barrel, V3(4.8, 1.45, w.s + 2.6)), (Self.lunge - 12, V3(3.5, 1.35, w.s + 2.4)), (0, V3(3.6, 1.2, w.s + 2.6))])
      let beside = Acting.curve(h, [(Self.lunge, V3(3.7, 0.75, g + 0.5)), (0, V3(4.0, 0.62, g + 0.9)), (20, V3(4.8, 1.25, g + 1.2)), (50, V3(5.1, 1.55, g + 1.3)), (Self.back, V3(5.4, 2.0, g + 0.9))])
      let seat = Self.mount(h, w), rider = V3(seat.x + 0.5 * smooth(h, Self.barrel - 20, Self.barrel), seat.y + 0.95, seat.z)
      let goal = Acting.curve(h, [(Self.lunge - 16, V3(-0.2, 2.6, g - 1.5)), (-20, V3(-0.2, 2.0, g - 1.1)), (0, V3(-0.1, 1.35, g - 0.6)), (18, V3(0, 0.95, g + 0.3)), (50, V3(-2.6, 1.35, g - 1.9 + 1.5 * k.tall)), (Self.back, V3(-2, 0.9, g - 1.8 + 1.0 * k.tall))])
      // The look goes round a little ahead of the lens.
      let pass = smooth(h, Self.lunge - 14, -8), turn = smooth(h, Self.lunge - 16, -12)
      var eye = along + (beside - along) * pass
      let look = rider + (goal - rider) * turn
      eye.x *= wide
      return Lens(eye: k.from(.user, eye), look: k.from(.user, look),
                  fov: Acting.curve(h, [(Self.away, 48), (Self.away + 48, 58), (Self.barrel + 10, 64), (Self.lunge, 62), (0, 58), (Self.back, 46)]) + 6 * k.tall,
                  roll: 0.14 * smooth(h, Self.barrel - 30, Self.barrel + 8) * (1 - smooth(h, Self.lunge - 18, -14)) - 0.05 * smooth(h, -20, 0) * (1 - smooth(h, 4, 40)),
                  shake: 0.16 * smooth(h, -5, 0) * (1 - smooth(h, 2, 26)))
    }]
  }

  // MARK: Bodies

  func act(_ role: Role, _ cue: Cue, _ court: Court) -> Act {
    role == .user ? rider(cue, court) : swept(cue)
  }

  private static func inside(_ h: Float) -> Float { smooth(h, barrel - 22, barrel + 10) }
  private static func out(_ h: Float) -> Float { smooth(h, lunge - 8, lunge + 18) }
  /// Where the wave has the user: lifted in its crest, down the face into the barrel,
  /// out from under the lip.
  private static func mount(_ h: Float, _ w: Swell) -> V3 {
    let top = w.top, up = smooth(h, rise + 2, rise + 40), dive = smooth(h, -26, 0)
    let crest = V3(ride(h), max(0, top.y * 0.62) * up, (top.x + 0.15) * up)
    let tube = V3(ride(h), 0.95 + 0.22 * sin((h - barrel) * 0.11), w.s + 1.55)
    let lip = V3(ride(h), max(0, top.y * (0.42 + 0.03 * dive)) - 1.9 * smooth(h, 0, 9), top.x + 0.40 + 1.05 * dive)
    let a = crest + (tube - crest) * inside(h)
    return a + (lip - a) * out(h)
  }
  private func rider(_ c: Cue, _ k: Court) -> Act {
    var a = Act()
    let h = c.hit
    a.body = k.userSpecies == 329 ? .own(h) : .attack(200 * c.progress, impact: c.landed ? min(37, h) : nil)
    guard h < 9 else {
      // It went down with the water and comes up out of it on its own mark.
      a.offset.y = -2.6 * (1 - smooth(h, 14, 40)) + 0.12 * Acting.arc(h, 36, 58)
      a.pitch = -0.20 * Acting.swell(h, 14, 32, 58)
      return a
    }
    let up = smooth(h, Self.rise + 2, Self.rise + 40), inside = Self.inside(h), out = Self.out(h)
    a.offset = Self.mount(h, Self.swell(c, k))
    a.scale = 1 + 0.75 * up + 0.25 * out
    a.pitch = Acting.curve(h, [(Self.rise, 0), (Self.rise + 24, -0.20), (Self.barrel - 12, 0.12), (Self.barrel + 14, 0.72), (Self.lunge, 0.62), (-18, 0.74), (0, 0.98), (9, 1.35)])
    a.turn = 1.05 * inside * (1 - out)
    a.bank = 0.22 * sin((h - Self.barrel) * 0.07) * inside * (1 - out)
    return a
  }

  /// The one who is hit sees it coming, and is pushed over the floor under the water.
  private func swept(_ c: Cue) -> Act {
    let h = c.hit
    guard h > 0 else {
      var a = Act()
      a.body = .hurt(-1)
      let sees = smooth(h, Self.lunge - 20, Self.lunge + 4), duck = smooth(h, -14, -2)
      a.pitch = -0.08 * smooth(h, Self.rise + 30, Self.barrel) - 0.24 * sees + 0.30 * duck
      a.offset = V3(0, 0.09 * (sees - duck), 0.20 * sees)
      a.squash = 0.12 * duck
      return a
    }
    var a = Acting.reel(c, from: 58)
    let home = c.knockout ? 0 : c.after(-2, 22), stay = 1 - home
    a.offset.z += (0.20 + 0.60 * (1 - exp(-h / 15))) * stay
    // It floats for a moment, rocks, and is set down.
    a.offset.y += 0.20 * Acting.swell(h, 2, 16, 40)
    a.pitch += stay * Acting.curve(h, [(0, 0.06), (9, -0.34), (26, 0.16), (42, -0.05), (56, 0), (400, 0)])
    a.bank += stay * Acting.curve(h, [(0, 0), (12, 0.20), (30, -0.13), (48, 0.04), (60, 0), (400, 0)])
    a.turn += stay * Acting.curve(h, [(0, 0), (34, 0.34), (400, 0.30)])
    a.squash += 0.14 * (1 - smooth(h, 0, 10)) + 0.10 * Acting.swell(h, 38, 45, 60)
    if a.flash == 0 { a.flash = 0.45 * (1 - smooth(h, 0, 9)) }
    if case .hurt = a.body { a.body = .hurt(12 * smooth(h, 0, 8) + 5 * smooth(h, 34, 46) + 20 * home) }
    if c.knockout, c.fall > 0 {
      // The legs go first, then it drops on its belly.
      a.body = .faint(17 + 73 * smooth(c.fall, 0, 60))
      a.bank += 0.22 * smooth(c.fall, 4, 20) - 1.25 * pow(smooth(c.fall, 0, 26), 2)
      a.offset.y += 0.10 * Acting.arc(c.fall, 0, 12)
    }
    return a
  }

  // MARK: Screen

  func screen(_ cue: Cue, _ court: Court) -> Screen {
    var s = Screen()
    let h = cue.hit
    // Out of the fight's own camera and back into it, without a cut.
    s.home = 1 - smooth(h, Self.away, Self.away + 46) * (1 - smooth(h, 38, Self.back))
    s.labels = max(1 - smooth(h, Self.away - 10, Self.away + 4), smooth(h, Self.back - 24, Self.back - 8))
    s.cast = h < Self.away + 6 || h > Self.back
    s.vignette = 0.25 * cue.blow(Self.barrel - 20, Self.barrel) * (1 - cue.blow(0, 20))
    s.wet = 0.35 * cue.blow(2, 8) * (1 - cue.blow(30, 60))
    let calm = 1 - cue.blow(-6, 20)
    s.scene = V2(cue.blow(Self.gather - 6, Self.rise) * calm, cue.blow(Self.gather + 2, Self.rise + 4) * (1 - cue.blow(Self.rise + 14, Self.rise + 44)))
    return s
  }

  // MARK: Water

  static func sea(_ c: Cue, _ k: Court, _ view: TakeView) -> WaterState {
    var s = WaterState()
    let h = c.hit, w = swell(c, k)
    s.clip = view.clip
    s.back = view.clip.inverse
    s.sun = view.sun
    s.eye = V4(view.eye, c.t / 60)
    s.user = V4(k.user, 5.42)
    s.target = V4(view.target.position.x, view.target.lift, view.target.position.y, h / 60)
    s.forward = V4(k.forward, k.gap)
    s.near = V4(k.near, k.aspect)
    s.wave = V4(w.s, w.high, w.key, c.blow(rise - 14, rise - 6) * (1 - c.blow(4, 20)))
    s.wave2 = V4(reach, 0.9, 0.35 + 0.65 * c.blow(barrel - 24, barrel), 9.5)
    if h < 0 {
      s.flood = V4(1, 7.6 - 7.9 * c.blow(gather, rise + 10), (0.060 + 0.15 * c.blow(barrel - 20, barrel)) * c.blow(gather - 2, gather + 8), 0.8)
    } else {
      s.flood = V4(2, 2.6 + 11 * (1 - exp(-h * 0.055)), (0.21 + 0.42 * Acting.swell(h, 0, 9, 44)) * exp(-0.055 * max(0, h - 40)), 1)
    }
    // The splash, and the bow of colours in what hangs in the air.
    s.burst = V4(h < 0 ? -1 : h / 60, 0.62, k.gap + 0.2, 0.5 * c.blow(16, 34) * (1 - c.blow(62, 90)))
    s.grade = V4(0.46, 0.86, 1.02, 0.45 * c.blow(barrel - 40, barrel) * (1 - c.blow(0, 36)))
    s.glass = V4(0, 0, h < 0 ? 0 : 1, h < 0 ? 0 : 0.05 * exp(-h * 0.08))
    s.more = V4(c.blow(2, 5) * (1 - c.blow(28, 64)), c.blow(44, 62) * (1 - c.after(30, 60)), 0, 0)
    // Its shadow runs ahead over the floor and up the target.
    s.more.z = h < 0 ? 0.6 + (k.gap + 3.6) * c.blow(lunge - 10, lunge + 18) + 2.6 * c.blow(rise + 20, barrel) : 0
    // Seven arcs leap from the falls to where the wall will stand.
    s.jet = V4(smooth(h, gather + 4, rise - 2), smooth(h, rise - 14, rise + 12), 0, 0)
    // Spray where the tail runs into the wall behind the user.
    let seat = mount(h, w)
    s.glare = V4(seat.x, seat.y + Acting.curve(h, [(barrel, 0.95), (-75, 0.9), (-66, 0.85), (-52, 0.8), (-44, 1.15), (-36, 1.6)]), 0, h < 0 ? inside(h) * (1 - c.blow(-47, -38)) : 0)
    return s
  }
}

final class SurfSea: TakeSurface {
  private let water: SurfWater
  init?(_ device: MTLDevice, _ library: MTLLibrary, samples: Int) {
    guard let w = SurfWater(device, library, samples: samples) else { return nil }
    water = w
  }
  var refracts: Bool { true }
  func encode(_ e: MTLRenderCommandEncoder, _ cue: Cue, _ court: Court, _ view: TakeView) {}
  func finish(_ cb: MTLCommandBuffer, picture: MTLTexture, depth: MTLTexture, _ cue: Cue, _ court: Court, _ view: TakeView) {
    guard cue.hit >= -207 else { return }
    water.draw(cb, picture, depth, SurfTake.sea(cue, court, view))
  }
}
