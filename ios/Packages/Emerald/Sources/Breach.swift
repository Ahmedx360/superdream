import Meadow
import simd

/// A value through a list of moments, without a stop at any of them.
enum Curve {
  static func at(_ x: Float, _ k: [(Float, Float)]) -> Float {
    guard let first = k.first, let last = k.last, x > first.0 else { return k.first?.1 ?? 0 }
    guard x < last.0, let i = k.indices.dropLast().last(where: { k[$0].0 <= x }) else {
      return last.1
    }
    func slope(_ j: Int) -> Float {
      guard j > 0, j < k.count - 1 else { return 0 }
      let a = (k[j].1 - k[j - 1].1) / (k[j].0 - k[j - 1].0)
      let b = (k[j + 1].1 - k[j].1) / (k[j + 1].0 - k[j].0)
      return a * b <= 0 ? 0 : 2 * a * b / (a + b)
    }
    let h = k[i + 1].0 - k[i].0
    let t = (x - k[i].0) / h
    let u = t * t
    let v = u * t
    return (2 * v - 3 * u + 1) * k[i].1 + (v - 2 * u + t) * h * slope(i)
      + (3 * u - 2 * v) * k[i + 1].1 + (v - u) * h * slope(i + 1)
  }
  /// Rests at both ends, with no jerk leaving or arriving.
  static func glide(_ x: Float, _ a: Float, _ b: Float) -> Float {
    let t = min(1, max(0, (x - a) / (b - a)))
    return t * t * t * (t * (6 * t - 15) + 10)
  }
}

// Big water species met while surfing stay in the water: the beach moves up to
// them, and they surge out of it while the cartridge slides its picture in.
struct Breach {
  private static let water: Int32 = 11
  private static let large: Float = 1.7
  // The nose breaks the surface, the body stands clear, the tail comes down, afloat.
  private static let start: Float = 134, crest: Float = 180, slam: Float = 206, rest: Float = 250
  private(set) var active = false
  private var age: Float = 0
  private var shiny = false
  private var tall: Float = 1.12
  private var owner: UInt32?
  private var frame: UInt32 = 0

  mutating func advance(_ f: BattleFrame, strand: Bool) {
    let foe = f.battlers.1
    let mon = foe.mon
    shiny = SpeciesAppearance.isShiny(personality: mon.personality, trainerID: mon.trainerID)
    // Choose the staging once, before the opposing body can be hidden,
    // transformed or recalled. No later type change can move the shore.
    if owner != mon.personality {
      owner = mon.personality
      tall = Capture.height(mon.species)
      active =
        strand && !f.trainer && (f.terrain == 4 || f.terrain == 5)
        && (foe.type1 == Self.water || foe.type2 == Self.water) && tall > Self.large
      age = Self.start - 18
    } else if active {
      age += Float(min(12, f.frame &- frame))
    }
    frame = f.frame
  }

  /// Frames since the battle opened, nil on land or once the entrance is over.
  var clock: Float? { active && age < Self.rest + 90 ? age : nil }

  /// A fight resumed at a menu.
  mutating func settle() { age = max(age, Self.rest + 90) }

  private var sunk: Float { 0.225 * tall }
  /// Height of the body against its resting place in the water.
  private var height: Float {
    tall
      * Curve.at(
        age,
        [
          (128, -1.42), (134, -1.30), (150, -0.62), (166, -0.10), (180, 0.10), (196, 0.02),
          (210, -0.09), (228, 0.025), (246, 0), (262, 0),
        ])
  }
  private var burst: Float {
    max(
      0.95 * smooth(age, Self.start - 14, Self.start + 10)
        * (1 - smooth(age, Self.crest, Self.slam)),
      0.8 * smooth(age, Self.slam - 3, Self.slam + 14)
        * (1 - smooth(age, Self.slam + 20, Self.slam + 100)))
  }
  /// The day darkens over a big arrival, unless the shiny sweep owns the light.
  var dusk: Float {
    active && !shiny ? 0.72 * smooth(age, 92, 146) * (1 - smooth(age, 196, 262)) : 0
  }

  func stage(_ body: inout Pose) {
    guard active else { return }
    let swell = 0.03 * tall * sin(age * 0.045) * smooth(age, Self.rest, Self.rest + 60)
    body.lift += (height - sunk + swell) * body.scale
  }

  func uniform(
    _ event: Encounter, _ poses: [Int32: Pose], in environment: SurfaceEnvironment
  ) -> (V4, V4) {
    let rare = event.duel.rare.1.glow
    // Shore position must survive removal of the captured battler.
    let shift = environment.translation.y
    guard active || rare > 0, let p = poses[event.foeSlot] else {
      return (V4(shift, 0, 0, 0), .zero)
    }
    let foam = active ? smooth(age, Self.start - 46, Self.start - 8) * min(1, max(0, p.scale)) : 0
    return (
      V4(shift, foam, active ? burst : 0, rare * min(1, max(0, p.scale))),
      V4(lowHalf: Self.neck(event, p), highHalf: V2(sin(p.yaw), cos(p.yaw)))
    )
  }

  // Packs keep their origin near the tail. The neck stands well forward of it.
  static func neck(_ event: Encounter, _ p: Pose) -> V2 {
    let front = BattleStage.resting(
      event.foeSlot, event.foe.species, event.duel.costumes[event.foeSlot]
    ).front
    return p.position + V2(sin(p.yaw), cos(p.yaw)) * max(0, front - 1.45) * p.scale
  }

  // Sheets of water torn up by the surge, and the drops that fall from it.
  func paint(
    _ ink: inout BattleInk, _ event: Encounter, _ body: Pose, _ eye: SIMD3<Float>,
    in environment: SurfaceEnvironment
  ) {
    typealias V = SIMD3<Float>
    guard active, age > Self.start, age < 360, let level = environment.waterLevel else { return }
    let place = Self.neck(event, body)
    let root = V(place.x, level, place.y)
    let view = normalize(eye - root)
    var mesh = FloodSurface(view, root)
    let since = event.duel.rare.1.since ?? -1
    let lit = 1 - 0.55 * max(dusk, event.duel.rare.1.hush.dark)
    // Where the tail comes down, behind the body.
    let heel = root - V(sin(body.yaw), 0, cos(body.yaw)) * (1.75 * body.scale)
    func seed(_ i: Int, _ k: Float) -> Float {
      let v = sin(Float(i) * 12.9898 + k * 78.233) * 43758.547
      return v - v.rounded(.down)
    }
    for i in 0..<340 {
      // Water thrown up by the head, then streaming off the body as it climbs, then the tail's.
      let late = i % 5 > 2
      let born = late ? Self.slam + 8 * seed(i, 1) : Self.start + 44 * seed(i, 1) * seed(i, 7)
      let t = (age - born) / 60
      guard t > 0 else { continue }
      let a = 2 * .pi * seed(i, 2)
      let out = V(cos(a), 0, sin(a))
      let speed = 0.5 + 1.5 * seed(i, 3)
      let climb = tall * (1.15 + 1.35 * seed(i, 4) * (1 - 0.35 * seed(i, 3)))
      let v = out * speed + V(0, climb - 6.2 * t, 0)
      let p = (late ? heel : root) + out * (0.32 + speed * t) + V(0, climb * t - 3.1 * t * t, 0)
      guard p.y > level + 0.02 else { continue }
      let size = 0.011 + 0.028 * powf(seed(i, 5), 2.6)
      mesh.bead(
        p, normalize(v), size, 1.2 + 0.10 * length(v), smooth(t, 0, 0.05) * lit,
        foam: 0.35 + 0.5 * seed(i, 6))
      if since > 0, i % 3 == 0 {
        RareBurst.drop(
          &ink, p, view, 3.2 * size + 0.02, 0.9 * smooth(since, 6, 30) * smooth(t, 0, 0.1),
          seed(i, 13))
      }
    }
    // The crown: a thin wall of water thrown up all round, torn at its lip.
    for ring in 0..<2 {
      let t = (age - (ring == 0 ? Self.start - 3 : Self.slam - 2)) / (ring == 0 ? 58 : 40)
      guard t > 0, t < 1 else { continue }
      let rise = tall * (ring == 0 ? 0.62 : 0.34) * 4 * t * (1 - t)
      let wide = 0.40 + (ring == 0 ? 0.52 : 0.40) * (1 - (1 - t) * (1 - t))
      let light = FloodSurface.Light(view)
      mesh.grid(7, 72) { i, j in
        let h = Float(i) / 7
        let a = 2 * .pi * Float(j) / 72 + Float(ring)
        let tear =
          0.52 + 0.24 * sin(5 * a + 2 * Float(ring)) + 0.16 * sin(11 * a + 1.3) + 0.14
          * sin(23 * a + 0.4)
        let out = V(cos(a), 0, sin(a))
        let y = rise * h * max(0.1, tear)
        let r = wide + 0.34 * h * h * (0.4 + t) + 0.035 * sin(17 * a + 5 * h)
        let normal = normalize(
          out * 0.8 + V(0, 0.45 - 0.5 * h, 0) + V(-sin(a), 0, cos(a)) * 0.5 * cos(23 * a))
        let foam = min(1, 0.46 + 0.60 * h * h + 0.9 * smooth(t, 0.55, 1))
        let fade =
          (1 - smooth(h, 0.72, 1)) * (1 - smooth(t, 0.72, 1)) * smooth(t, 0, 0.08) * 0.80 * lit
        return FloodSurface.Vertex(
          position: (ring == 0 ? root : heel) + out * r + V(0, y, 0),
          color: light.water(normal, foam, fade))
      }
    }
    mesh.draw(&ink)
    // Fine mist hangs where the body came through.
    for i in 0..<14 {
      let t = (age - Self.start - 8 - 50 * seed(i, 8)) / 95
      guard t > 0, t < 1 else { continue }
      let a = 2 * .pi * seed(i, 9)
      let p =
        root + V(cos(a), 0, sin(a)) * (0.35 + 0.8 * t)
        + V(0, tall * (0.15 + 0.55 * seed(i, 10)) * (1 - (1 - t) * (1 - t)), 0)
      ink.arcLight(p, view, 0.30 + 0.45 * t, V4(0.80, 0.93, 1, 0.05 * sin(.pi * t) * lit))
    }
  }
}
