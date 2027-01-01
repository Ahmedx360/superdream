import simd

// The air around a rare arrival. The body works as a prism: shafts of split
// light turn slowly out of it while the wipe climbs. On the cartridge's own
// chime a halo opens and its ring of stars flies out as points of light.
struct RareBurst {
  private typealias V = SIMD3<Float>
  private typealias C = SIMD4<Float>

  static func paint(
    _ ink: inout BattleInk, since s: Float, at root: SIMD3<Float>, tall: Float, eye: SIMD3<Float>
  ) {
    let chime = RareArrival.chime
    guard s > 0, s < chime + 130 else { return }
    let heart = root + V(0, 0.42 * tall, 0)
    let view = normalize(eye - heart)
    let right = normalize(cross(V(0, 1, 0), view))
    let up = cross(view, right)
    func seed(_ i: Int, _ k: Float) -> Float {
      let v = sin(Float(i) * 12.9898 + k * 78.233) * 43758.547
      return v - v.rounded(.down)
    }
    func card(_ p: V, _ x: V, _ y: V, _ power: Float, _ kind: Float, _ extra: Float) {
      guard power > 0.004 else { return }
      func at(_ a: Float, _ b: Float) -> BattleInk.Vertex {
        BattleInk.Vertex(
          position: p + x * a + y * b, color: C(1, 1, 1, power), brush: C(a, b, kind, extra))
      }
      ink.vertices.append(contentsOf: [
        at(-1, -1), at(1, -1), at(1, 1), at(1, 1), at(-1, 1), at(-1, -1),
      ])
    }
    let climb = smooth(s, 4, RareArrival.sweep)
    let bang = s - chime
    let open = bang < 0 ? 0 : (1 - exp(-bang * 0.16)) * (1 - smooth(bang, 26, 104))

    // Shafts. Each is a card that starts in the body and spreads as it goes.
    for i in 0..<16 {
      let turn = 2 * .pi * (Float(i) + 0.7 * seed(i, 1)) / 16 + (i % 2 == 0 ? 1 : -1) * 0.0022 * s
      let long = tall * (0.75 + 0.85 * seed(i, 2)) * (0.45 * climb + 0.75 * open)
      let power =
        (0.34 * climb * (1 - smooth(bang, 0, 60)) + 0.95 * open) * (0.45 + 0.55 * seed(i, 3))
      guard long > 0.05 else { continue }
      let way = normalize(right * cos(turn) + up * sin(turn) + view * (0.5 * (seed(i, 4) - 0.5)))
      let side = normalize(cross(way, view))
      card(
        heart - view * 0.25 + way * (long * 0.5), side * (tall * (0.10 + 0.12 * seed(i, 5))),
        way * (long * 0.5), power, 118, seed(i, 6))
    }
    guard bang > 0 else { return }
    // The halo, thin and in the order of a rainbow.
    let ring = tall * (0.35 + 1.25 * (1 - exp(-bang * 0.055)))
    card(
      heart - view * 0.35, right * ring, up * ring,
      0.42 * smooth(bang, 0, 5) * (1 - smooth(bang, 6, 44)), 120, 0)
    // The stars leave in a ring and wind outwards, two flights of them.
    for i in 0..<30 {
      let flight = i % 2
      let t = bang - Float(flight) * 9 - 2 * seed(i, 7)
      let life: Float = 54 + 26 * seed(i, 8)
      guard t > 0, t < life else { continue }
      let go = 1 - exp(-t * 0.075)
      let turn = 2 * .pi * Float(i) / 30 + (flight == 0 ? 1.1 : -0.8) * go
      let out = tall * (0.22 + (flight == 0 ? 0.66 : 0.44) * go) * (0.9 + 0.2 * seed(i, 9))
      let p =
        heart + right * (cos(turn) * out * 1.15) + up
        * (sin(turn) * out * 0.92 - 0.00005 * t * t * tall)
        + view * (0.5 * tall * (0.35 + 0.4 * sin(turn * 2)))
      let size =
        tall * (0.045 + 0.10 * seed(i, 10) * seed(i, 10) * seed(i, 10)) * smooth(t, 0, 6)
        * (1 - smooth(t, life * 0.45, life))
      let lean = 0.35 * (seed(i, 11) - 0.5) + 0.004 * t
      let x = right * cos(lean) + up * sin(lean)
      let y = up * cos(lean) - right * sin(lean)
      card(p, x * size * 1.5, y * size * 2, 1.25, 119, seed(i, 12))
    }
  }

  /// A drop of water the light passes through.
  static func drop(
    _ ink: inout BattleInk, _ p: SIMD3<Float>, _ view: SIMD3<Float>, _ size: Float, _ power: Float,
    _ hue: Float
  ) {
    guard power > 0.02 else { return }
    let right = normalize(cross(V(0, 1, 0), view)) * size
    let up = normalize(cross(view, right)) * size
    func at(_ a: Float, _ b: Float) -> BattleInk.Vertex {
      BattleInk.Vertex(
        position: p + right * a + up * b, color: C(1, 1, 1, power), brush: C(a, b, 119, 1 + hue))
    }
    ink.vertices.append(contentsOf: [
      at(-1, -1), at(1, -1), at(1, 1), at(1, 1), at(-1, 1), at(-1, -1),
    ])
  }
}
