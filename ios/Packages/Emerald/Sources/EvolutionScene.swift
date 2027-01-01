import Foundation
import ImageIO
import MetalKit
import simd

// One metamorphosis from the first word to the last. Swift directs: it turns the cartridge's
// own frame count into acts, heartbeats, rings of air and camera moves. Evolution.metal paints.

private typealias V3f = SIMD3<Float>
private typealias V4f = SIMD4<Float>

private func ease(_ x: Float, _ lo: Float, _ hi: Float) -> Float {
  let t = min(1, max(0, (x - lo) / (hi - lo)))
  return t * t * (3 - 2 * t)
}
/// Fast away, long to settle.
private func burstOut(_ x: Float, _ lo: Float, _ hi: Float) -> Float {
  let t = min(1, max(0, (x - lo) / (hi - lo)))
  return 1 - pow(1 - t, 4)
}
private func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

struct EvolutionBody {
  var fit = SIMD4<Float>(1, 0, 0, 0)
  var pose = SIMD4<Float>(0, 1, 1, 1)
  var look = SIMD4<Float>.zero
}

/// Mirrors struct Frame in Evolution.metal.
struct EvolutionFrame {
  var clip = matrix_identity_float4x4
  var eye = SIMD4<Float>.zero, right = SIMD4<Float>.zero, up = SIMD4<Float>.zero, ahead = SIMD4<Float>.zero
  var lens = SIMD4<Float>.zero
  var cue = SIMD4<Float>.zero, mood = SIMD4<Float>.zero, beat = SIMD4<Float>.zero
  var style = SIMD4<Float>.zero, screen = SIMD4<Float>.zero, focus = SIMD4<Float>.zero
  var rings = (SIMD4<Float>(0, 0, 0, 1), SIMD4<Float>(0, 0, 0, 1), SIMD4<Float>(0, 0, 0, 1), SIMD4<Float>(0, 0, 0, 1))
  var accent = SIMD4<Float>.zero, second = SIMD4<Float>.zero, ground = SIMD4<Float>.zero
  var tip = SIMD4<Float>.zero, night = SIMD4<Float>.zero, dusk = SIMD4<Float>.zero
  var old = EvolutionBody(), new = EvolutionBody()
}

/// What the change is made of. Types share ten materials and keep their own colours.
struct EvolutionNature {
  enum Kind: Int { case leaf, ember, drop, spark, stone, frost, wisp, silk, feather, scale }
  let kind: Kind
  let accent, second, ground, tip, night, dusk: SIMD3<Float>
  /// Length of one flake in world units.
  let flake: Float

  init(type: Int) {
    func c(_ hex: Int) -> SIMD3<Float> {
      let v = SIMD3(Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) / 255
      return SIMD3(pow(v.x, 2.2), pow(v.y, 2.2), pow(v.z, 2.2))
    }
    func set(_ k: Kind, _ a: Int, _ s: Int, _ g: Int, _ t: Int, _ n: Int, _ d: Int, _ size: Float)
      -> (Kind, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, SIMD3<Float>, Float)
    { (k, c(a), c(s), c(g), c(t), c(n), c(d), size) }
    let v = switch type {
    case 10: set(.ember, 0xff5a1f, 0xffd27a, 0x4a3130, 0x8a5240, 0x2a1f3e, 0xffa477, 0.100)
    case 11: set(.drop, 0x37b7ff, 0xc9fbff, 0x3f7f86, 0x7fc4a0, 0x15305a, 0xffc9a0, 0.070)
    case 13: set(.spark, 0xffc21f, 0xfffbc4, 0x5f6a3c, 0xc9bf59, 0x20264f, 0xffc27a, 0.090)
    case 4: set(.stone, 0xf0a04a, 0xffe6a8, 0x7a5a3e, 0xc79a5e, 0x2b2748, 0xffb27a, 0.075)
    case 5: set(.stone, 0xffa24a, 0xffe9b0, 0x67605a, 0xa39a78, 0x262b4a, 0xffb98a, 0.080)
    case 8: set(.stone, 0x7fd0ff, 0xf2fcff, 0x525d68, 0x93a6a8, 0x1f2b4a, 0xffc9a6, 0.080)
    case 15: set(.frost, 0x7fe0ff, 0xf4ffff, 0x8fb0c6, 0xe6f7ff, 0x1a3565, 0xffc4c4, 0.080)
    case 14: set(.wisp, 0xff6fc4, 0xffe0f2, 0x54466e, 0xa887b8, 0x2b2160, 0xffa9b8, 0.105)
    case 7: set(.wisp, 0x9a6bff, 0xe2d4ff, 0x3f3a5e, 0x7f78a8, 0x1f1b4c, 0xe59ab8, 0.105)
    case 17: set(.wisp, 0xe0527a, 0xffcfae, 0x3a3546, 0x786d80, 0x1c1a38, 0xe8875e, 0.105)
    case 6: set(.silk, 0xc6e04a, 0xfff7c0, 0x4d6b35, 0xa4c25a, 0x1c2f4a, 0xffc98a, 0.110)
    case 3: set(.drop, 0xb45cff, 0xffc6ff, 0x54456a, 0x9684a6, 0x261c50, 0xffa0a8, 0.070)
    case 16: set(.scale, 0x5f7dff, 0xc6f6ff, 0x47606a, 0x83b09c, 0x1c2560, 0xffb27a, 0.080)
    case 2: set(.feather, 0x8fd0ff, 0xffffff, 0x5a8252, 0xa9cf86, 0x1c3464, 0xffcfa0, 0.105)
    case 1: set(.feather, 0xff7a3c, 0xffe3a6, 0x6e6a42, 0xbda766, 0x2a2650, 0xffa86a, 0.100)
    case 12: set(.leaf, 0x7ff24a, 0xfff2a0, 0x3d6b34, 0xa8d65a, 0x133552, 0xffc587, 0.078)
    default: set(.feather, 0xffd48a, 0xffffff, 0x64803f, 0xbfcf74, 0x1e3158, 0xffc79a, 0.095)
    }
    (kind, accent, second, ground, tip, night, dusk, flake) = v
  }
}

/// Everything about the pair that the direction needs to know.
struct EvolutionCast {
  struct Fit {
    var scale: Float = 1, center = SIMD2<Float>.zero, height: Float = 1, base: Float = 0, radius: Float = 0.5
    var face = SIMD3<Float>(0, 0.7, 0.2)
  }
  var old = Fit(), new = Fit()
}

/// The cartridge advances every beat of the evolution.
struct EvolutionScore {
  /// Skin turns to flakes, feet to crown.
  var skin = SIMD2<Float>(34, 330)
  /// The whirl leaves the skin and closes to a cocoon round the old body.
  var weave = SIMD2<Float>(112, 430)
  /// It looks at its hands, then up into the whirl.
  var hands = SIMD2<Float>(-20, 104), up = SIMD2<Float>(186, 400)
  /// Each heartbeat moves the shadow inside on towards the new shape.
  var beats: [Float] = [482, 574, 658, 734, 800], length: Float = 56
  /// Held breath, one last beat, and out.
  var heart: Float = 910, burst: Float = 967
  let flight: Float = 62

}

/// One reveal: nobody sees the new body before the burst, only its shadow.
///
///   whole on the hill at dusk; the first flakes lift off its feet, it looks at its hands, the old cry
///   the whirl climbs past its eyes and closes round it: a cocoon of its own flakes
///   five heartbeats; the shadow inside changes shape, B still stops it
///   the wind dies, one more beat, held breath
///   burst, leap, sunrise, landing, slowly nearer to the face
///   the new cry, thrown back into the portrait
struct EvolutionShot {
  var frame = EvolutionFrame()
  var before = EvolutionAct(), after = EvolutionAct()
  var broken: Bool { frame.cue.w >= 0 }

  private struct Camera {
    var turn: Float, rise: Float, away: Float, aim: V3f, roll: Float = 0
    func toward(_ b: Camera, _ t: Float) -> Camera {
      Camera(turn: mix(turn, b.turn, t), rise: mix(rise, b.rise, t), away: mix(away, b.away, t),
             aim: aim + (b.aim - aim) * t, roll: mix(roll, b.roll, t))
    }
  }

  /// Impact holds: the first pictures after the burst barely move.
  private static func held(_ r: Float) -> Float { r < 7 ? r * 0.36 : r - 4.48 }

  init(_ page: EvolutionPage, layout: EvolutionLayout, cast: EvolutionCast, size: CGSize, reduced: Bool,
       score: EvolutionScore = EvolutionScore()) {
    let nature = EvolutionNature(type: Int(page.state.element))
    let stop = page.state.cancelled, done = page.state.transformed
    let T = page.clock
    let r = done ? Self.held(page.resolution) : -1
    let let0 = stop ? page.resolution : 0

    // Heartbeats.
    var growth: Float = 0, pulse: Float = 0
    for b in score.beats {
      let t = min(1, max(0, (T - b) / score.length))
      growth += (1 - pow(1 - t, 2.4)) / Float(score.beats.count)
      if T >= b - 7 { pulse = max(pulse, T < b ? ease(T, b - 7, b) * 0.7 : exp(-(T - b) / (score.length * 0.2))) }
    }
    let last = score.beats.last ?? score.heart, heart = score.heart
    if T >= heart - 6 { pulse = max(pulse, T < heart ? ease(T, heart - 6, heart) * 0.6 : 0.85 * exp(-(T - heart) / 9)) }
    if done { growth = 1; pulse = exp(-r / 9) }
    let quiet = ease(T, last + score.length * 0.4, heart - 4)
    let hush = done ? 1 - burstOut(r, 0, 26) : quiet * (stop ? 1 - ease(let0, 0, 40) : 1)
    let front: Float = done ? 1.2 : 1.2 * pow(max(0, min(1, (T - score.skin.x) / (score.skin.y - score.skin.x))), 1.5)
    let whirl: Float = done ? 1 : max(0, min(1, (T - score.weave.x) / (score.weave.y - score.weave.x)))
    let swirl = done ? 1.3 * exp(-r / 26)
      : ease(whirl, 0, 0.5) * (1 - 0.55 * ease(whirl, 0.8, 1)) * (1 - 0.93 * quiet) * (0.8 + 0.4 * pulse) * (1 - ease(let0, 0, 34))
    var glow = done ? 1.7 * exp(-r / 30) : 0.16 * ease(front, 0, 0.3) + 0.50 * ease(whirl, 0.1, 1) + 0.70 * pulse * ease(whirl, 0.9, 1)
    if !done { glow *= 1 - 0.50 * quiet
      let swell: Float = 1.5 * ease(T, heart - 6, heart), brim: Float = 0.5 * ease(T, heart + 3, score.burst)
      glow += swell * (0.35 + 0.65 * pulse) + brim
    }
    if stop { glow *= 1 - ease(let0, 0, 44) }
    let dawn = done ? 0.55 * burstOut(r, 0, 26) + 0.45 * ease(r, 14, 170) : 0
    let time = (T + (stop ? let0 : 0)) / 60

    // Acting.
    before.tick = Int(T + let0)
    after.tick = before.tick
    if T < 260 { before.cry = 30 + (T - 102) * 1.4 }
    if !done && !stop && !reduced {
      // It looks from hand to hand and sees its own skin turn, then up at the whirl.
      let hands = ease(T, score.hands.x, score.hands.x + 24) * (1 - ease(T, score.hands.y - 14, score.hands.y + 8))
      let up = ease(T, score.up.x, score.up.x + 26) * (1 - ease(T, score.up.y - 20, score.up.y))
      before.hands = hands
      let between: Float = 0.24 * hands * sin((T - 40) / 11), about: Float = 0.18 * up * sin(T / 16)
      before.look = SIMD2(0.44 * hands - 0.42 * up, between + about)
    }
    if done {
      after.leap = r < 74 ? r : nil
      if r > 206 { after.cry = 30 + (r - 206) * 1.4 }
    } else { after.leap = 0 }

    // The bodies.
    frame.old.fit = V4f(cast.old.scale, cast.old.center.x, cast.old.center.y, 0)
    frame.old.pose = V4f(0, 1 + 0.03 * pulse, 1 + 0.03 * pulse, cast.old.height)
    frame.old.look = V4f(stop ? front * (1 - ease(let0, 6, 46)) : front, stop ? 0.5 * (1 - ease(let0, 0, 40)) : 0, cast.old.base, 0)
    let arc: Float = min(1, max(0, (r - 1) / score.flight))
    let jump: Float = done ? sin(.pi * arc) : 0
    let land: Float = done ? sin(.pi * ease(r, 60, 84)) : 0
    // It jumps at the lens, out of the light.
    let reach: Float = done && !reduced ? 0.75 * ease(r, 2, 58) : 0
    let ahead0 = SIMD2<Float>(sin(0.67), cos(0.67)) * reach
    frame.new.fit = V4f(cast.new.scale, cast.new.center.x - ahead0.x / cast.new.scale, cast.new.center.y - ahead0.y / cast.new.scale, 0.68 * jump)
    frame.new.pose = V4f(0, 1 + 0.10 * jump - 0.09 * land + 0.03 * pulse, 1 - 0.05 * jump + 0.05 * land + 0.03 * pulse, cast.new.height)
    frame.new.look = V4f(0, done ? 0.85 * exp(-r / 8) : 0, cast.new.base, 0)
    // The cocoon grows with whoever is in it.
    let tall = mix(cast.old.height, cast.new.height, growth)
    let round = min(0.78, max(0.42, 0.95 * mix(cast.old.radius, cast.new.radius, growth)))
    let egg: Float = max(tall * 1.26, round * 2.0) * (1 + 0.02 * pulse)
    frame.focus = V4f(ahead0.x, done ? cast.new.height * 0.52 + 0.68 * jump : mix(cast.old.height * 0.52, egg * 0.46, ease(whirl, 0.3, 1)), ahead0.y,
                      done ? min(0.86, max(0.34, cast.new.radius)) : round * (1 + 0.03 * pulse))

    // Rings of air.
    var rings = [(Float, Float, Float)]()  // age, strength, reach
    func ring(_ at: Float, _ strength: Float, _ reach: Float, now: Float) {
      let age = now - at
      if age >= 0 && age < 62 { rings.append((age, strength, reach)) }
    }
    if T < 260 { ring(134, 0.30, 3.2, now: T); ring(152, 0.22, 3.2, now: T); ring(170, 0.16, 3.2, now: T) }
    if !done && !stop {
      for b in score.beats { ring(b, 0.30, 4.0, now: T) }
      ring(heart, 0.30, 4.0, now: T)
    }
    if done {
      ring(0, 1.35, 7.5, now: r); ring(7, 0.8, 6.2, now: r); ring(62, 0.46, 3.6, now: r)
      for i in 0..<4 { ring(233 + 13 * Float(i), 0.80 - 0.14 * Float(i), 5.0, now: r) }
    }
    if stop { ring(0, 0.38, 3.0, now: let0) }
    let shown = rings.suffix(4).map { age, strength, reach in
      V4f(0.12 + reach * (1 - exp(-age / 26)), strength * exp(-age / 19) * min(1, age / 3 + 0.3), 0, 0.10 + 0.0055 * age)
    }
    let none = V4f(0, 0, 0, 1)
    func at(_ i: Int) -> V4f { i < shown.count && !reduced ? shown[i] : none }
    frame.rings = (at(0), at(1), at(2), at(3))

    // Camera.
    let hs = cast.old.height, hn = cast.new.height
    let room = min(1.06, max(0.70, max(hn / 1.44, cast.new.radius / 1.0)))
    let portrait = Camera(turn: 0.46, rise: 0.05, away: 3.3 * room, aim: V3f(0, hn * 0.52, 0))
    let out: Float = 0.06  // where the burst finds the lens: the new outline reads best from the front
    func charging(_ T: Float) -> Camera {
      // 1. Whole and plain on the hill. Then round with the whirl and back, until the wall has closed over its eyes.
      let from: Float = 150
      let t = ease(T, from, score.weave.y + 6), wide = max(1, egg / 1.35)
      let called: Float = 0.14 * exp(-max(0, T - 134) / 16) * ease(T, 128, 134)
      let near = Camera(turn: 0.42, rise: 0.02, away: 1.62 + called, aim: V3f(0, hs * 0.50, 0))
      let far = Camera(turn: 0.86, rise: 0.05, away: 2.9 * wide, aim: V3f(0, egg * 0.50, 0), roll: 0)
      var lens = near.toward(far, t)
      lens.roll = 0.05 * sin(.pi * t)
      // 2. Slowly nearer. Every beat pulls, then nothing moves at all.
      let still = Camera(turn: out, rise: -0.01, away: 2.45 * wide, aim: V3f(0, egg * 0.52, 0))
      lens = lens.toward(still, ease(T, score.weave.y - 6, (last + heart) / 2))
      lens.away -= 0.16 * pulse * ease(whirl, 0.9, 1)
      return lens
    }
    var camera: Camera
    if done {
      // 3. Thrown back, low in the grass with the sun behind it. It comes closer than the lens expected.
      let fly = burstOut(r, 0, 30), there = V3f(ahead0.x, 0, ahead0.y)
      camera = Camera(turn: mix(out, 0.72, 0.5 * burstOut(r, 0, 26) + 0.5 * ease(r, 0, 44)), rise: mix(-0.01, -0.10, fly) + 0.07 * ease(r, 60, 104),
                      away: mix(2.6, 3.35, fly), aim: there * 0.55 + V3f(0, hn * 0.58 + 0.56 * jump, 0),
                      roll: 0.07 * exp(-r / 20) * sin(r * 0.6))
      // 4. On to the new face while it still catches its breath.
      let face = Camera(turn: 0.34, rise: -0.03, away: 2.0, aim: there + V3f(cast.new.face.x * 0.7, mix(hn * 0.5, cast.new.face.y, 0.8), cast.new.face.z * 0.7))
      camera = camera.toward(face, ease(r, 92, 206))
      if r > 230 {
        // 5. The cry throws the lens back into the portrait that the last words need.
        var wide = portrait
        wide.aim += there
        wide.turn += 0.10 * sin((r - 230) / 210)
        wide.away -= 0.12 * ease(r, 300, 620)
        camera = camera.toward(wide, 0.42 * burstOut(r, 230, 262) + 0.58 * ease(r, 232, 330))
      }
      if r < 40 {
        let shake = 0.030 * exp(-r / 9)
        camera.aim += V3f(sin(r * 2.3) * shake, cos(r * 2.9) * shake, 0)
      }
    } else {
      camera = charging(T)
      if stop {
        var rest = Camera(turn: 0.44, rise: 0.05, away: 2.7, aim: V3f(0, hs * 0.56, 0))
        rest.turn += 2 * .pi * ((camera.turn - rest.turn) / (2 * .pi)).rounded()
        camera = camera.toward(rest, ease(let0, 0, 62))
      }
    }
    if reduced {
      camera = Camera(turn: 0.46, rise: 0.05, away: 3.3, aim: V3f(0, hn * 0.5, 0))
      // Nothing flies and nothing leaps. The old body slowly turns to light, and when the light goes, the new one stands there.
      frame.old.look = V4f(0, 0.96 * ease(T, score.weave.x, score.beats[0]) * (stop ? 1 - ease(let0, 0, 60) : 1), cast.old.base, 0)
      frame.new.look.y = done ? 0.96 * (1 - ease(r, 4, 80)) : 0
      frame.new.fit.w = 0
      frame.new.pose = V4f(0, 1, 1, cast.new.height)
      after.leap = nil
    }
    let direction = V3f(sin(camera.turn) * cos(camera.rise), sin(camera.rise), cos(camera.turn) * cos(camera.rise))
    var eye = camera.aim + direction * camera.away
    // Never under the hill.
    eye.y = max(eye.y, 0.085 - 0.028 * (eye.x * eye.x + eye.z * eye.z))
    let ahead = simd_normalize(camera.aim - eye)
    let flat = simd_normalize(simd_cross(ahead, V3f(0, 1, 0)))
    let straight = simd_cross(flat, ahead)
    let right = flat * cos(camera.roll) + straight * sin(camera.roll)
    let up = straight * cos(camera.roll) - flat * sin(camera.roll)
    let focal: Float = 3.2
    let l = layout.lens
    let sx = l.z * focal, sy = l.w * focal
    // Clip space with the vanishing point in the clear part of the screen.
    let near: Float = 0.06, far: Float = 60
    let k = far / (far - near)
    func row(_ v: V3f) -> V4f { V4f(v, -simd_dot(v, eye)) }
    let rx = row(right) * sx, ry = row(up) * sy, rw = row(ahead)
    let rz = rw * k - V4f(0, 0, 0, k * near)
    frame.clip = simd_float4x4(rows: [rx + rw * l.x, ry + rw * l.y, rz, rw])
    frame.eye = V4f(eye, reduced ? 0 : time)
    frame.right = V4f(right, cast.new.radius)
    frame.up = V4f(up, cast.old.radius)
    frame.ahead = V4f(ahead, 0)
    frame.lens = V4f(l.x, l.y, sx, sy)
    frame.cue = V4f(front, growth, whirl, r)
    frame.mood = V4f(dawn, hush, glow, stop ? max(0.001, min(1, let0 / 72)) : 0)
    let ink: Float = !done || reduced ? 0 : page.resolution < 4 ? 1 : page.resolution < 7 ? 2 : 0
    // The wind's own clock runs on faster while it blows, without ever stepping back.
    let gale = ease(T, score.skin.x, score.burst) * (score.burst - max(0, score.skin.x)) / 320 + (done ? min(1.6, r / 40) : 0)
    frame.beat = V4f(reduced ? 0 : pulse, reduced ? 0 : swirl, ink, reduced ? 0 : time + gale)
    frame.style = V4f(Float(nature.kind.rawValue), egg, reduced ? 1 : 0, nature.flake)
    let open = ease(T, 0, 26)
    frame.screen = V4f(Float(size.width), Float(size.height), (reduced ? 1 : open) * 1.04, 0.34 + 0.30 * hush)
    frame.accent = V4f(nature.accent, 1)
    frame.second = V4f(nature.second, 1)
    frame.ground = V4f(nature.ground, 1)
    frame.tip = V4f(nature.tip, 1)
    frame.night = V4f(nature.night, 1)
    frame.dusk = V4f(nature.dusk, 1)
  }
}

// MARK: - From skin to skin

/// Points spread evenly over both skins and paired so that neighbours stay neighbours.
private struct EvolutionWeave {
  struct Mote {
    var p0 = MTLPackedFloat3(), n0 = MTLPackedFloat3(), p1 = MTLPackedFloat3(), n1 = MTLPackedFloat3()
    var c0 = SIMD4<UInt8>.zero, c1 = SIMD4<UInt8>.zero
    var j0 = SIMD4<UInt8>.zero, w0 = SIMD4<UInt8>.zero, j1 = SIMD4<UInt8>.zero, w1 = SIMD4<UInt8>.zero
    var order: Float = 0, seed: Float = 0
  }
  struct Point {
    var rest = V3f.zero, normal = V3f.zero, posed = V3f.zero
    var color = SIMD4<UInt8>.zero, joints = SIMD4<UInt8>.zero, weights = SIMD4<UInt8>(255, 0, 0, 0)
  }
  static let bits = 13
  static var count: Int { 1 << bits }

  struct Dice {
    var state: UInt64
    mutating func next() -> Float {
      state = state &* 6364136223846793005 &+ 1442695040888963407
      return Float(state >> 40) / Float(1 << 24)
    }
  }

  /// A small copy of the atlas, linear, for the colour of each flake.
  final class Paint {
    let side = 256
    var pixels = [UInt8](repeating: 255, count: 256 * 256 * 4)
    init(_ url: URL) {
      guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
        let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
        let space = CGColorSpace(name: CGColorSpace.sRGB)
      else { return }
      pixels.withUnsafeMutableBytes {
        guard let context = CGContext(data: $0.baseAddress, width: side, height: side, bitsPerComponent: 8,
          bytesPerRow: side * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return }
        context.clear(CGRect(x: 0, y: 0, width: side, height: side))
        context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
      }
    }
    func at(_ uv: SIMD2<Float>) -> SIMD4<Float> {
      let u = uv - SIMD2(floor(uv.x), floor(uv.y))
      let i = 4 * (min(side - 1, Int(u.y * Float(side))) * side + min(side - 1, Int(u.x * Float(side))))
      return SIMD4(Float(pixels[i]), Float(pixels[i + 1]), Float(pixels[i + 2]), Float(pixels[i + 3])) / 255
    }
  }

  static func scatter(_ mesh: EvolutionMesh, _ palette: [simd_float4x4]) -> (points: [Point], low: V3f, high: V3f) {
    struct Corner { var p, n, posed: V3f; var uv: SIMD2<Float>; var tint: V3f; var j, w: SIMD4<UInt8> }
    var corners = [Corner](), triangles = [SIMD4<UInt32>]()  // three corners and the picture
    var areas = [Float](), total: Float = 0
    var low = V3f(repeating: .infinity), high = -low
    var paints = [Paint]()
    for part in mesh.parts {
      let base = UnsafeRawPointer(part.buffer.contents()), first = UInt32(corners.count)
      for i in 0..<part.vertices {
        let v = base + 20 * i
        func s(_ o: Int) -> Float { Float(v.loadUnaligned(fromByteOffset: o, as: Int16.self)) }
        func b(_ o: Int) -> Float { Float(v.load(fromByteOffset: o, as: UInt8.self)) }
        let p = V3f(s(0), s(2), s(4)) / 768, n = V3f(b(10), b(11), b(12)) - 128
        var joints = SIMD4<UInt8>.zero, weights = SIMD4<UInt8>(255, 0, 0, 0), posed = p
        if part.skin > 0 {
          let k = base + part.skin + 8 * i
          joints = k.loadUnaligned(as: SIMD4<UInt8>.self)
          weights = k.loadUnaligned(fromByteOffset: 4, as: SIMD4<UInt8>.self)
          var sum = V4f.zero, w: Float = 0
          for q in 0..<4 {
            let a = Float(weights[q])
            sum += palette[Int(joints[q])] * V4f(p, 1) * a
            w += a
          }
          posed = V3f(sum.x, sum.y, sum.z) / max(1, w)
        }
        let tint = V3f(b(14), b(15), b(16)) / 160
        corners.append(Corner(p: p, n: n, posed: posed, uv: SIMD2(s(6), s(8)) / 1024, tint: tint * tint, j: joints, w: weights))
      }
      for i in 0..<part.count / 3 {
        let t = (base + part.start + 12 * i)
        let a = t.load(as: UInt32.self) + first, b = t.load(fromByteOffset: 4, as: UInt32.self) + first
        let c = t.load(fromByteOffset: 8, as: UInt32.self) + first
        let pa = corners[Int(a)].posed, pb = corners[Int(b)].posed, pc = corners[Int(c)].posed
        let area = simd_length(simd_cross(pb - pa, pc - pa))
        guard area.isFinite, area > 1e-9 else { continue }
        for p in [pa, pb, pc] { low = simd_min(low, p); high = simd_max(high, p) }
        total += area
        areas.append(total)
        triangles.append(SIMD4(a, b, c, UInt32(paints.count)))
      }
      paints.append(Paint(part.image))
    }
    guard total > 0 else { return ([], .zero, .one) }
    var dice = Dice(state: 0x2545F4914F6CDD1D), points = [Point]()
    points.reserveCapacity(count)
    var tries = 0
    while points.count < count {
      tries += 1
      let want = (Float(points.count) + dice.next()) / Float(count) * total
      var lo = 0, hi = areas.count - 1
      while lo < hi { let m = (lo + hi) / 2; if areas[m] < want { lo = m + 1 } else { hi = m } }
      let t = triangles[lo]
      var u = dice.next(), v = dice.next()
      if u + v > 1 { u = 1 - u; v = 1 - v }
      let a = corners[Int(t.x)], b = corners[Int(t.y)], c = corners[Int(t.z)], w = 1 - u - v
      let uv = a.uv * w + b.uv * u + c.uv * v
      let ink = paints[Int(t.w)].at(uv)
      if ink.w < 0.45 && tries < count * 6 { continue }
      let near = w >= u && w >= v ? a : u >= v ? b : c
      func linear(_ x: Float) -> Float { pow(x, 2.2) }
      let paint = V3f(linear(ink.x), linear(ink.y), linear(ink.z)) * near.tint
      let bytes = simd_clamp(V3f(paint.x.squareRoot(), paint.y.squareRoot(), paint.z.squareRoot()) * 255, .zero, V3f(repeating: 255))
      points.append(Point(rest: a.p * w + b.p * u + c.p * v, normal: a.n * w + b.n * u + c.n * v,
                          posed: a.posed * w + b.posed * u + c.posed * v,
                          color: SIMD4(UInt8(bytes.x), UInt8(bytes.y), UInt8(bytes.z), 255), joints: near.j, weights: near.w))
    }
    return (points, low, high)
  }

  /// Halve both clouds along the same axis again and again. What ends in the same corner is a pair.
  static func pair(_ a: [Point], _ b: [Point]) -> ([Int], [Int]) {
    func unit(_ points: [Point]) -> [V3f] {
      var lo = V3f(repeating: .infinity), hi = -lo
      for p in points { lo = simd_min(lo, p.posed); hi = simd_max(hi, p.posed) }
      let size = simd_max(hi - lo, V3f(repeating: 1e-4))
      return points.map { ($0.posed - lo) / size }
    }
    let axes = [1, 0, 2, 1, 0, 2, 1, 0, 2, 1, 0, 2, 1, 0]
    func order(_ places: [V3f]) -> [Int] {
      var ids = Array(places.indices), width = ids.count, level = 0
      while width > 1 {
        let axis = axes[level]
        for start in stride(from: 0, to: ids.count, by: width) {
          ids[start..<start + width].sort { places[$0][axis] < places[$1][axis] }
        }
        width /= 2
        level += 1
      }
      return ids
    }
    return (order(unit(a)), order(unit(b)))
  }
}

// MARK: - Renderer

/// All shaders of the scene. The first compile after an install takes most of a second, so the game has it done
/// in the background long before somebody evolves. The system keeps the result.
struct EvolutionPaint {
  let sky, hill, blade, body, flake, drift, petal, wind, inside, shade, bright, blur, lens: MTLRenderPipelineState

  static func warm() {
    DispatchQueue.global(qos: .background).asyncAfter(deadline: .now() + 6) {
      guard let device = MTLCreateSystemDefaultDevice(), let library = device.makeDefaultLibrary() else { return }
      _ = try? EvolutionPaint(device, library: library)
    }
  }

  init(_ device: MTLDevice, library: MTLLibrary) throws {
    let hdr = MTLPixelFormat.rgba16Float
    func pipeline(_ vertex: String, _ fragment: String, _ format: MTLPixelFormat = .rgba16Float, depth: Bool = true,
                  additive: Bool = false) throws -> MTLRenderPipelineState {
      guard let v = library.makeFunction(name: vertex), let f = library.makeFunction(name: fragment)
      else { throw EvolutionFailure.metal }
      let d = MTLRenderPipelineDescriptor()
      d.vertexFunction = v
      d.fragmentFunction = f
      if depth { d.depthAttachmentPixelFormat = .depth32Float }
      let attachment = d.colorAttachments[0]!
      attachment.pixelFormat = format
      if additive {
        attachment.isBlendingEnabled = true
        attachment.destinationRGBBlendFactor = .one
        attachment.destinationAlphaBlendFactor = .one
      }
      return try device.makeRenderPipelineState(descriptor: d)
    }
    sky = try pipeline("evoScreen", "evoSky", hdr)
    hill = try pipeline("evoHill", "evoGround", hdr)
    blade = try pipeline("evoBlade", "evoGrass", hdr)
    body = try pipeline("evoBody", "evoSkin", hdr)
    flake = try pipeline("evoFlake", "evoLeaf", hdr)
    drift = try pipeline("evoDrift", "evoLeaf", hdr)
    petal = try pipeline("evoPetal", "evoBud", hdr)
    wind = try pipeline("evoWind", "evoStroke", hdr, additive: true)
    inside = try pipeline("evoBody", "evoInside", .rgba8Unorm)
    shade = try pipeline("evoShade", "evoSpeck", .rgba8Unorm)
    bright = try pipeline("evoScreen", "evoBright", hdr, depth: false)
    blur = try pipeline("evoScreen", "evoBlur", hdr, depth: false)
    lens = try pipeline("evoScreen", "evoLens", .bgra8Unorm_srgb, depth: false)
  }
}

final class EvolutionRenderer {
  let queue: MTLCommandQueue
  let cast: EvolutionCast
  let source, target: EvolutionMesh
  private let motes: MTLBuffer
  private let actor: (EvolutionMesh, EvolutionAct) -> [simd_float4x4]
  private let paint: EvolutionPaint
  private let solid, reading, none: MTLDepthStencilState
  private var targets: [MTLTexture] = []
  private var depth, smallDepth: MTLTexture?

  init(_ device: MTLDevice, root: URL, state: EvolutionState, library: MTLLibrary? = nil,
    targetShiny: Bool? = nil,
       actor: @escaping (EvolutionMesh, EvolutionAct) -> [simd_float4x4]) throws {
    guard let queue = device.makeCommandQueue(), let library = library ?? device.makeDefaultLibrary()
    else { throw EvolutionFailure.metal }
    self.queue = queue
    self.actor = actor
    paint = try EvolutionPaint(device, library: library)
    func depthState(_ compare: MTLCompareFunction, _ write: Bool) throws -> MTLDepthStencilState {
      let d = MTLDepthStencilDescriptor()
      d.depthCompareFunction = compare
      d.isDepthWriteEnabled = write
      guard let s = device.makeDepthStencilState(descriptor: d) else { throw EvolutionFailure.metal }
      return s
    }
    solid = try depthState(.lessEqual, true)
    reading = try depthState(.lessEqual, false)
    none = try depthState(.always, false)
    source = try EvolutionMesh(device, root: root, species: Int(state.source), shiny: state.shiny)
    target = try EvolutionMesh(
      device, root: root, species: Int(state.target), shiny: targetShiny ?? state.shiny)

    let rest = EvolutionAct(tick: 0)
    func prepare(_ mesh: EvolutionMesh, tall: Float, wide: Float) -> ([EvolutionWeave.Point], EvolutionCast.Fit) {
      let palette = actor(mesh, rest)
      let (points, low, high) = EvolutionWeave.scatter(mesh, palette)
      var fit = EvolutionCast.Fit()
      let size = high - low, half = max(size.x, size.z) / 2
      fit.scale = min(tall / max(0.01, high.y), wide / max(0.01, half))
      fit.center = SIMD2(low.x + high.x, low.z + high.z) / 2
      fit.height = high.y * fit.scale
      fit.base = min(low.y, high.y * 0.8) * fit.scale
      fit.radius = half * fit.scale
      var face = V3f(fit.center.x, high.y * 0.76, high.z * 0.6)
      let heads = ["Head", "Head_00", "head"]
      if let i = mesh.joints.firstIndex(where: { heads.contains($0.name) }) {
        // Between the joint and the top of what hangs on it.
        let q = palette[i] * V4f(mesh.joints[i].pivot, 1)
        let above = points.filter { p in p.posed.y > q.y && abs(p.posed.x - q.x) < size.x * 0.3 && p.posed.z > q.z - size.z * 0.1 }
        let top = above.isEmpty ? q.y : above.map(\.posed.y).sorted()[above.count * 3 / 4]
        face = V3f(q.x, (q.y + top) / 2, q.z)
      }
      fit.face = (face - V3f(fit.center.x, 0, fit.center.y)) * fit.scale
      return (points, fit)
    }
    // The step in size is the one of the Pokédex, kept within what one lens can hold.
    let step = source.stature > 0 && target.stature > 0 ? min(0.86, max(0.46, source.stature / target.stature)) : 0.65
    var (old, small) = prepare(source, tall: 1.44 * step, wide: 1.12 * max(0.6, step))
    let (new, large) = prepare(target, tall: 1.44, wide: 1.12)
    guard !old.isEmpty, !new.isEmpty else { throw EvolutionFailure.pack }
    // A long flat creature is fitted by its width, which may leave the small one towering over it.
    let less = min(1, large.height * 0.95 / small.height, large.radius * 0.85 / small.radius)
    if less < 1 {
      small = EvolutionCast.Fit(scale: small.scale * less, center: small.center, height: small.height * less, base: small.base * less,
                                radius: small.radius * less, face: small.face * less)
    }
    cast = EvolutionCast(old: small, new: large)
    let (from, to) = EvolutionWeave.pair(old, new)
    var dice = EvolutionWeave.Dice(state: 0x9E3779B97F4A7C15), list = [EvolutionWeave.Mote]()
    let top = max(0.01, large.height / large.scale), floor = large.base / large.scale
    for (i, j) in zip(from, to) {
      let a = old[i], b = new[j]
      var m = EvolutionWeave.Mote()
      func packed(_ v: V3f) -> MTLPackedFloat3 { MTLPackedFloat3Make(v.x, v.y, v.z) }
      m.p0 = packed(a.rest); m.n0 = packed(a.normal); m.p1 = packed(b.rest); m.n1 = packed(b.normal)
      m.c0 = a.color; m.c1 = b.color
      m.j0 = a.joints; m.w0 = a.weights; m.j1 = b.joints; m.w1 = b.weights
      m.seed = dice.next()
      m.order = 0.86 * min(1, max(0, (b.posed.y - floor) / (top - floor))) + 0.14 * dice.next()
      list.append(m)
    }
    guard let buffer = device.makeBuffer(bytes: list, length: list.count * MemoryLayout<EvolutionWeave.Mote>.stride,
                                         options: .storageModeShared) else { throw EvolutionFailure.metal }
    motes = buffer
  }

  private func arrange(_ image: MTLTexture) -> Bool {
    if let first = targets.first, first.width == image.width, first.height == image.height { return true }
    func make(_ format: MTLPixelFormat, _ divide: Int) -> MTLTexture? {
      let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: max(1, image.width / divide),
                                                       height: max(1, image.height / divide), mipmapped: false)
      d.storageMode = .private
      d.usage = [.renderTarget, .shaderRead]
      return queue.device.makeTexture(descriptor: d)
    }
    // scene, inside of the bud, then the two blurs with a spare each
    targets = [make(.rgba16Float, 1), make(.rgba8Unorm, 2), make(.rgba16Float, 4), make(.rgba16Float, 4),
               make(.rgba16Float, 14), make(.rgba16Float, 14)].compactMap { $0 }
    depth = make(.depth32Float, 1)
    smallDepth = make(.depth32Float, 2)
    return targets.count == 6 && depth != nil && smallDepth != nil
  }

  func encode(_ shot: EvolutionShot, into image: MTLTexture) -> MTLCommandBuffer? {
    guard arrange(image), let command = queue.makeCommandBuffer() else { return nil }
    var frame = shot.frame, step = SIMD2<Float>.zero
    let reduced = frame.style.z > 0.5
    let old = actor(source, shot.before), new = actor(target, shot.after)
    func pass(_ color: MTLTexture, _ depth: MTLTexture?) -> MTLRenderCommandEncoder? {
      let d = MTLRenderPassDescriptor()
      d.colorAttachments[0].texture = color
      d.colorAttachments[0].loadAction = .clear
      d.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
      d.colorAttachments[0].storeAction = .store
      if let depth {
        d.depthAttachment.texture = depth
        d.depthAttachment.clearDepth = 1
        d.depthAttachment.loadAction = .clear
        d.depthAttachment.storeAction = .dontCare
      }
      guard let e = command.makeRenderCommandEncoder(descriptor: d) else { return nil }
      e.setVertexBytes(&frame, length: MemoryLayout<EvolutionFrame>.stride, index: 1)
      e.setFragmentBytes(&frame, length: MemoryLayout<EvolutionFrame>.stride, index: 1)
      return e
    }
    func actorPass(_ e: MTLRenderCommandEncoder, _ mesh: EvolutionMesh, _ palette: [simd_float4x4], new: Bool) {
      palette.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 3) }
      for part in mesh.parts {
        var who = SIMD2<UInt32>(new ? 1 : 0, part.skin > 0 ? 1 : 0)
        e.setVertexBytes(&who, length: 8, index: 4)
        e.setFragmentBytes(&who, length: 8, index: 4)
        e.setVertexBuffer(part.buffer, offset: 0, index: 0)
        e.setVertexBuffer(part.buffer, offset: part.skin, index: 2)
        e.setFragmentTexture(part.texture, index: 0)
        e.drawIndexedPrimitives(type: .triangle, indexCount: part.count, indexType: .uint32,
                                indexBuffer: part.buffer, indexBufferOffset: part.start)
      }
    }
    func flakes(_ e: MTLRenderCommandEncoder) {
      e.setVertexBuffer(motes, offset: 0, index: 0)
      old.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 2) }
      new.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 3) }
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 16, instanceCount: EvolutionWeave.count)
    }
    let dressed = frame.cue.x > 0.001 && (frame.cue.w < 0 || frame.cue.w < 420) && frame.mood.w < 1 && !reduced
    let closing = frame.cue.z > 0.45 && !shot.broken && frame.mood.w < 0.7 && !reduced
    let showOld = !shot.broken && (reduced || frame.cue.z < 1 || frame.mood.w > 0)
    let showNew = shot.broken

    if closing, let e = pass(targets[1], smallDepth) {
      e.setDepthStencilState(solid)
      e.setRenderPipelineState(paint.shade)
      e.setVertexBuffer(motes, offset: 0, index: 0)
      old.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 2) }
      new.withUnsafeBytes { e.setVertexBytes($0.baseAddress!, length: $0.count, index: 3) }
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: EvolutionWeave.count)
      e.endEncoding()
    }
    if frame.beat.z > 0, let e = pass(targets[1], smallDepth) {
      // The drawn frame at the burst needs the clean outline of who comes out.
      e.setDepthStencilState(solid)
      e.setRenderPipelineState(paint.inside)
      actorPass(e, target, new, new: true)
      e.endEncoding()
    }
    guard let e = pass(targets[0], depth) else { return nil }
    e.setDepthStencilState(solid)
    if showOld { e.setRenderPipelineState(paint.body); actorPass(e, source, old, new: false) }
    if showNew { e.setRenderPipelineState(paint.body); actorPass(e, target, new, new: true) }
    e.setFragmentTexture(targets[1], index: 1)
    if dressed { e.setRenderPipelineState(paint.flake); flakes(e) }
    if closing {
      e.setRenderPipelineState(paint.petal)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 4 * 14 * 6, instanceCount: 15)
    }
    if !reduced {
      e.setRenderPipelineState(paint.drift)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 16, instanceCount: 640)
    }
    e.setRenderPipelineState(paint.blade)
    e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 7, instanceCount: 15000)
    e.setRenderPipelineState(paint.hill)
    e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 146, instanceCount: 40)
    e.setDepthStencilState(reading)
    e.setRenderPipelineState(paint.sky)
    e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    if frame.beat.y > 0.01 {
      e.setRenderPipelineState(paint.wind)
      e.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 98, instanceCount: 14)
    }
    e.endEncoding()

    func filter(_ state: MTLRenderPipelineState, _ from: MTLTexture, _ to: MTLTexture, _ along: SIMD2<Float>) {
      guard let e = pass(to, nil) else { return }
      step = along / SIMD2(Float(from.width), Float(from.height))
      e.setRenderPipelineState(state)
      e.setFragmentBytes(&step, length: 8, index: 0)
      e.setFragmentTexture(from, index: 0)
      e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
      e.endEncoding()
    }
    filter(paint.bright, targets[0], targets[2], .zero)
    filter(paint.blur, targets[2], targets[3], SIMD2(1, 0))
    filter(paint.blur, targets[3], targets[2], SIMD2(0, 1))
    filter(paint.blur, targets[2], targets[5], SIMD2(3, 0))
    filter(paint.blur, targets[5], targets[4], SIMD2(0, 1.4))
    filter(paint.blur, targets[4], targets[5], SIMD2(1.4, 0))
    guard let out = pass(image, nil) else { return nil }
    out.setRenderPipelineState(paint.lens)
    out.setFragmentTexture(targets[0], index: 0)
    out.setFragmentTexture(targets[2], index: 1)
    out.setFragmentTexture(targets[5], index: 2)
    out.setFragmentTexture(targets[1], index: 3)
    out.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    out.endEncoding()
    return command
  }
}
