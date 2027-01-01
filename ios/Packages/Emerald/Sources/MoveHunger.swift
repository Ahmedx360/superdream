import simd

// Stockpile, Spit Up and Swallow share one prop: a marble of stored nectar.
// Stockpile squeezes three out of the meadow and eats them. Spit Up brings
// them back too hot to hold and fires on the HP write. Swallow stirs them
// into one drop, drinks it, and the ground flowers. Local x runs toward the
// near sideline and y toward the opponent.
private struct Hunger {
  enum Act { case store, spit, drink }
  // Stockpile
  static let pressed: [Float] = [62, 84, 106]
  static let eaten: [Float] = [146, 158, 170]
  static let thud: Float = 184
  // Spit Up
  static let cough: [Float] = [34, 50, 66]
  static let fire: [Float] = [0, 5, 11]
  static let land: [Float] = [7, 13, 20]
  static let blow: [Float] = [0.40, 0.52, 1]
  static let rest: Float = 66
  // Swallow
  static let merge: Float = 64
  static let drop: Float = 106
  static let gulp: Float = 120
  static let bloom: Float = 142

  let act: Act
  let side, age, hit, clock: Float
  let knockout: Bool

  init?(_ beat: BattleBeat) {
    side = beat.side
    switch beat.move.rawValue {
    case "stockpile": act = .store
    case "spit up": act = .spit
    case "swallow": act = .drink
    default: return nil
    }
    if act == .spit {
      age = beat.performanceAge
      hit = beat.missed ? -1 : beat.impact
      knockout = beat.knockout && !beat.missed
      clock = Self.elapsed(age, held: beat.scriptMove != 0) + max(0, hit)
    } else {
      age = beat.age * (215 / beat.statusDuration)
      hit = -1
      knockout = false
      clock = age
    }
  }

  // The announcement crawls while a long health bar plays out. Undo that
  // easing so the marbles keep turning for the whole wait.
  private static func elapsed(_ age: Float, held: Bool) -> Float {
    guard held, age > 182 else { return age }
    let end = min(age, 212)
    let step = (end - 182) / 32
    var sum: Float = 182
    for i in 0..<32 {
      sum += step / (1 - 0.976 * smooth(182 + (Float(i) + 0.5) * step, 182, 202))
    }
    return sum + max(0, age - 212)
  }

  static func bump(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }
  static func hop(_ t: Float, _ a: Float, _ span: Float) -> Float {
    let u = min(1, max(0, (t - a) / span))
    return 4 * u * (1 - u)
  }
  static func ramp(_ t: Float, _ a: Float, _ b: Float) -> Float { min(1, max(0, (t - a) / (b - a))) }

  // An early write skips the build-up. Catch up over a few ticks.
  func soon(_ x: Float) -> Float { x + (1 - x) * smooth(hit, -1, 2) }
  // No write ever came: the marbles cool and go back down.
  var sour: Float { hit < 0 ? smooth(age, 214, 240) : 0 }
  var heat: Float { soon(smooth(age, 72, 168)) * (1 - sour) }
  var throb: Float {
    let x = (clock - 88).truncatingRemainder(dividingBy: 34)
    guard clock > 88, hit < 0 else { return 0 }
    return Self.bump(x, 0, 5, 7, 24) * (1 - smooth(age, 210, 214))
  }

  func cast() -> Pose {
    switch act {
    case .store: return hoard()
    case .spit: return heave()
    case .drink: return drink()
    }
  }

  // MARK: Bodies

  private func hoard() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = age
    let crouch = Self.bump(t, 2, 14, 16, 28)
    let inhale = Self.bump(t, 18, 40, 118, 134)
    let sway = sin(t * 0.075) * inhale
    p.tilt = 0.13 * crouch - 0.13 * inhale + 0.02 * sway
    p.action.x = 0.13 * crouch - 0.075 * inhale
    p.action.y = 0.30 * inhale
    p.yaw = 0.10 * sway
    for (i, at) in Self.pressed.enumerated() {
      // Bear down on each clod to squeeze it into glass.
      let press = Self.bump(t, at - 9, at - 1, at, at + 9)
      p.action.x += 0.12 * press
      p.tilt += 0.10 * press
      p.yaw += (i == 1 ? -0.09 : 0.09) * press
    }
    for (i, at) in Self.eaten.enumerated() {
      let gape = Self.bump(t, at - 12, at - 4, at - 2, at + 3)
      let down = Self.bump(t, at - 1, at + 3, at + 4, at + 12)
      p.tilt += -0.15 * gape + 0.12 * down
      p.action.x += -0.08 * gape + 0.17 * down
      p.position.y += 0.07 * gape - 0.05 * down
      p.flash += 0.20 * Self.bump(t, at - 1, at + 2, at + 3, at + 11)
      p.scale += (0.05 + 0.012 * Float(i)) * smooth(t, at, at + 7)
    }
    // Three marbles heavier. The last hop comes down like a boulder.
    p.lift = 0.17 * Self.hop(t, Self.thud - 11, 11)
    let thud = Self.bump(t, Self.thud - 1, Self.thud + 2, Self.thud + 4, Self.thud + 15)
    let jelly = sin((t - Self.thud) * 0.62) * Self.bump(t, Self.thud + 3, Self.thud + 6, Self.thud + 8, 211)
    p.action.x += 0.22 * thud - 0.06 * jelly
    p.action.z = 0.045 * jelly
    p.scale = 1 + (p.scale - 1) * (1 - smooth(t, 190, 212))
    return grounded(p)
  }

  private func heave() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let live = 1 - smooth(hit, 0, 4)
    let t = hit
    let queasy = Self.bump(age, 3, 22, 30, 44) * live
    p.action.x = 0.14 * queasy
    p.tilt = 0.13 * queasy
    p.action.z = 0.06 * sin(age * 0.42) * queasy
    for (i, at) in Self.cough.enumerated() {
      let draw = Self.bump(age, at - 13, at - 5, at - 4, at) * live
      let out = Self.bump(age, at - 3, at + 1, at + 3, at + 13) * live
      p.tilt += -0.16 * draw + 0.20 * out
      p.action.x += -0.08 * draw + 0.13 * out
      p.position.y += -0.07 * draw + 0.10 * out
      p.yaw += (i == 1 ? -0.08 : 0.08) * out
      p.lift += 0.06 * Self.hop(age, at - 2, 10) * live
    }
    // Reared back against the pressure with the cheeks full.
    let load = Self.bump(age, 80, 128, 216, 240) * live
    p.tilt += -0.20 * load - 0.05 * throb * load
    p.position.y += -0.15 * load - 0.035 * throb
    p.position.x += 0.012 * sin(clock * 1.35) * load * (0.4 + throb)
    p.action.x += 0.05 * load + 0.07 * throb * load
    p.scale += (0.07 + 0.03 * throb) * load
    // Three shots. Each kicks the user back, the last one skids it.
    for i in 0..<3 {
      let at = Self.fire[i], w = Self.blow[i]
      let snap = Self.bump(t, at - 1, at + 1.5, at + 2.5, at + 6 + 7 * w)
      p.tilt += 0.24 * snap * (0.6 + 0.4 * w)
      p.position.y += 0.15 * snap * w
      p.action.x += 0.10 * snap
      p.action.y += 0.7 * snap
    }
    let skid = Self.bump(t, 11, 18, 30, 62)
    p.position.y -= 0.24 * skid
    p.lift += 0.10 * Self.hop(t, 12, 9)
    let slump = Self.bump(t, 22, 30, 38, 60)
    let hiccup = Self.hop(t, 46, 9)
    p.tilt += 0.10 * slump - 0.08 * hiccup
    p.action.x += 0.10 * slump - 0.07 * hiccup
    p.lift += 0.055 * hiccup
    let back = Self.bump(age, 226, 238, 240, 258) * live
    p.action.x += 0.12 * back
    return grounded(p)
  }

  func receive() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard act == .spit, hit >= 0 else { return p }
    let t = hit
    for i in 0..<3 {
      let at = Self.land[i], w = Self.blow[i]
      let hurt = Self.bump(t, at - 0.5, at + 2, at + 3, at + 5 + 9 * w)
      p.tilt -= 0.27 * w * hurt
      p.yaw += (i == 1 ? -0.30 : 0.24) * w * hurt
      p.action.x += 0.15 * hurt
      p.action.z += (i == 1 ? 0.12 : -0.12) * w * hurt
      p.flash += 0.34 * w * Self.bump(t, at - 0.5, at + 1, at + 2, at + 9)
    }
    let last = Self.land[2]
    let shove = 0.12 * smooth(t, 7, 11) + 0.12 * smooth(t, 13, 17) + 0.36 * smooth(t, last, last + 10)
    p.position.y = -shove * (1 - smooth(t, 41, Self.rest - 2))
    p.lift = 0.27 * Self.hop(t, last, 14) + 0.07 * Self.hop(t, last + 14, 8)
    p.action.x += 0.20 * Self.bump(t, last + 12, last + 15, last + 17, last + 27)
    // Shake the goo off.
    let shake = sin((t - 44) * 1.05) * Self.bump(t, 43, 47, 53, 62)
    p.yaw += 0.13 * shake
    p.action.z += 0.06 * shake
    if knockout {
      p.flash += smooth(t, 34, 61)
      p.lift += 0.57 * smooth(t, 35, 78)
      p.scale *= 1 - smooth(t, 52, 78)
    }
    return grounded(p)
  }

  private func drink() -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    let t = age
    let crouch = Self.bump(t, 2, 13, 16, 27)
    let look = Self.bump(t, 22, 50, 112, 119)
    let gape = Self.bump(t, 98, 111, 115, 120)
    p.tilt = 0.17 * crouch - 0.21 * look - 0.09 * gape
    p.action.x = 0.17 * crouch - 0.06 * look - 0.08 * gape
    p.action.y = 0.25 * look + 0.5 * gape
    p.yaw = 0.06 * sin(t * 0.08) * look
    p.lift = 0.09 * Self.hop(t, 18, 13)
    // The whole drop goes down at once, and it takes three swallows.
    let down = Self.bump(t, Self.gulp - 1, Self.gulp + 3, Self.gulp + 5, Self.gulp + 15)
    p.tilt += 0.16 * down
    p.action.x += 0.24 * down
    for k in 0..<2 {
      p.action.x += 0.10 * Self.bump(t, Self.gulp + 8 + 8 * Float(k), Self.gulp + 12 + 8 * Float(k), Self.gulp + 13 + 8 * Float(k), Self.gulp + 20 + 8 * Float(k))
    }
    let glow = Self.bump(t, Self.bloom - 6, Self.bloom + 8, 178, 206)
    let proud = Self.bump(t, Self.bloom + 2, Self.bloom + 14, 180, 209)
    p.tilt -= 0.09 * proud
    p.action.x -= 0.075 * proud
    p.action.y += 0.45 * proud
    p.scale += 0.045 * proud
    p.lift += 0.21 * Self.hop(t, Self.bloom, 16) + 0.05 * Self.hop(t, Self.bloom + 16, 8)
    p.yaw += 0.09 * sin((t - 160) * 0.28) * Self.bump(t, 160, 168, 184, 202)
    p.flash = 0.16 * down + 0.26 * glow * (0.75 + 0.25 * sin(t * 0.16))
    return grounded(p)
  }

  // Field pitches and banks about the floor. Keep the low toes above it.
  private func grounded(_ pose: Pose) -> Pose {
    var p = pose
    let toe = 0.31 * abs(sin(p.tilt)) + 0.2 * abs(sin(p.action.z))
    p.lift += 0.62 * max(0, toe * (1 + 0.31 * p.action.x))
    return p
  }
}

extension BattleBeat {
  func poseHunger(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let f = Hunger(self) else { return false }
    if !casting && (missed || f.act != .spit) { return true }
    let m = casting ? f.cast() : f.receive()
    let axis = casting ? forward : -forward
    let near = V2(-axis.y, axis.x) * side
    let ahead = casting ? axis : -axis
    p.position += near * m.position.x + ahead * m.position.y
    p.tilt += m.tilt
    p.yaw += m.yaw * side
    p.lift += m.lift
    p.action += m.action * SIMD4<Float>(1, 1, side, 1)
    p.flash += m.flash
    p.scale *= m.scale
    return true
  }
}

// MARK: - Solids

// Ink reads the actors' depth but never writes its own. Gather every lit
// triangle, drop the ones facing away and paint from the back.
private struct HungerForge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  struct Glaze {
    var dark, lit, shine: V
    var line: Float = 0.5
    static let honey = Glaze(dark: V(0.50, 0.12, 0.004), lit: V(0.50, 0.52, 0.05), shine: V(0.2, 0.4, 0.75))
    static let lava = Glaze(dark: V(0.62, 0.035, 0.008), lit: V(0.38, 0.36, 0.04), shine: V(0.1, 0.55, 0.7))
    static let nectar = Glaze(dark: V(0.015, 0.25, 0.12), lit: V(0.25, 0.70, 0.27), shine: V(0.7, 0.3, 0.5))
    static let leaf = Glaze(dark: V(0.035, 0.14, 0.018), lit: V(0.33, 0.53, 0.06), shine: V(0.2, 0.2, 0.1), line: 0)
    static let stem = Glaze(dark: V(0.04, 0.17, 0.03), lit: V(0.22, 0.46, 0.08), shine: .zero, line: 0.35)
    static let soil = Glaze(dark: V(0.10, 0.045, 0.018), lit: V(0.36, 0.22, 0.10), shine: V(0.1, 0.1, 0.08), line: 0.2)
    static let seed = Glaze(dark: V(0.42, 0.22, 0.05), lit: V(0.54, 0.50, 0.26), shine: V(0.1, 0.2, 0.3), line: 0.3)
    static let berry = Glaze(dark: V(0.32, 0.008, 0.04), lit: V(0.60, 0.08, 0.10), shine: V(0.3, 0.7, 0.7))
    static let rose = Glaze(dark: V(0.70, 0.14, 0.27), lit: V(0.30, 0.55, 0.45), shine: .zero, line: 0)
    static let cream = Glaze(dark: V(0.72, 0.52, 0.28), lit: V(0.28, 0.45, 0.52), shine: .zero, line: 0)
  }
  // Colours of a marble: the glass, where light leaves it, and the ribbon
  // folded into the middle.
  struct Brew {
    var deep, glass, glow, ribbon: V
    static let honey = Brew(
      deep: V(0.27, 0.055, 0.004), glass: V(0.86, 0.33, 0.015), glow: V(1, 0.76, 0.16),
      ribbon: V(1, 0.82, 0.36))
    static let lava = Brew(
      deep: V(0.30, 0.008, 0.006), glass: V(0.90, 0.11, 0.012), glow: V(1, 0.52, 0.06),
      ribbon: V(1, 0.88, 0.38))
    static let nectar = Brew(
      deep: V(0.004, 0.13, 0.075), glass: V(0.05, 0.60, 0.25), glow: V(0.62, 0.97, 0.26),
      ribbon: V(0.95, 1, 0.70))
    func mix(_ b: Brew, _ u: Float) -> Brew {
      Brew(
        deep: deep + (b.deep - deep) * u, glass: glass + (b.glass - glass) * u,
        glow: glow + (b.glow - glow) * u, ribbon: ribbon + (b.ribbon - ribbon) * u)
    }
  }
  struct Chip {
    let a, b, c: Vertex
    let depth: Float
  }
  let view, half, across, above: V
  static let sun = simd_normalize(V(-0.42, 0.82, 0.38))
  var chips = [Chip]()

  init(_ view: V) {
    self.view = view
    half = normalize(view + Self.sun)
    across = normalize(cross(V(0, 1, 0), view))
    above = cross(view, across)
    chips.reserveCapacity(7000)
  }

  func shade(_ n: V, _ g: Glaze, heat: Float = 0) -> C {
    let key = smooth(dot(n, Self.sun), -0.60, 0.92)
    let line = 1 - smooth(max(0, dot(n, view)), 0.08, 0.42)
    var c = g.dark + g.lit * key + g.shine * smooth(dot(n, half), 0.93, 0.985)
    c *= 1 - g.line * line
    c += (V(1, 0.90, 0.52) - c) * min(1, max(0, heat))
    return C(simd_clamp(c, .zero, V(repeating: 1)), 1)
  }

  mutating func face(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ bias: Float = 0) {
    guard dot(cross(b.position - a.position, c.position - a.position), view) > 1e-9 else { return }
    chips.append(
      Chip(a: a, b: b, c: c, depth: dot(a.position + b.position + c.position, view) + bias))
  }
  mutating func either(_ a: Vertex, _ b: Vertex, _ c: Vertex, _ bias: Float = 0) {
    face(a, b, c, bias)
    face(a, c, b, bias)
  }
  mutating func facet(_ a: V, _ b: V, _ c: V, _ core: V, _ g: Glaze) {
    var n = cross(b - a, c - a)
    guard length_squared(n) > 1e-14 else { return }
    n = normalize(n)
    let out = dot(n, a + b + c - core * 3) > 0
    let color = shade(out ? n : -n, g)
    let x = Vertex(position: a, color: color), y = Vertex(position: b, color: color)
    let z = Vertex(position: c, color: color)
    if out { face(x, y, z) } else { face(x, z, y) }
  }

  // Two pyramids on a shared waist: seeds, crumbs of soil, grass chips.
  mutating func shard(_ p: V, _ long: V, _ wide: V, _ g: Glaze) {
    guard length_squared(long) > 1e-8, length_squared(wide) > 1e-9 else { return }
    let deep = normalize(cross(long, wide)) * (length(wide) * 0.8)
    let ring = [wide, deep, -wide, -deep]
    for tip in [long, -long] {
      for i in 0..<4 { facet(p + ring[i], p + ring[(i + 1) % 4], p + tip, p, g) }
    }
  }

  // The mesh always faces the lens, so the outline stays round. `turn`
  // carries the ribbon round inside; `lump` leaves the surface a rough clod.
  mutating func marble(
    _ p: V, _ size: Float, _ brew: Brew, turn: simd_quatf, heat: Float = 0, along: V = V(0, 1, 0),
    pull: Float = 1, lump: Float = 0, fine: Bool = true
  ) {
    guard size > 0.006 else { return }
    let rows = fine ? 15 : 6, cuts = fine ? 44 : 14
    let slim = 1 / sqrt(pull)
    func stretch(_ d: V, _ k: Float, _ s: Float) -> V {
      let m = dot(d, along)
      return (d - along * m) * s + along * (m * k)
    }
    func bulk(_ q: V) -> Float {
      sin(5.1 * q.x + 1.7) * sin(4.3 * q.y) + 0.6 * sin(8.7 * q.z + 3 * q.x) * sin(7.9 * q.y + 1)
    }
    let inward = turn.inverse
    var old = [Vertex](), row = old
    for j in 0...rows {
      let b = powf(Float(j) / Float(rows), 0.86) * 1.78
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let d = view * cos(b) + (across * cos(a) + above * sin(a)) * sin(b)
        let q = inward.act(d)
        var n = normalize(stretch(d, 1 / pull, 1 / slim))
        var r: Float = 1
        if lump > 0.01 {
          let k = bulk(q)
          r += 0.17 * lump * k
          let e: Float = 0.06
          let u = cross(d, abs(d.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0))
          let v = cross(d, u)
          let gu = bulk(inward.act(normalize(d + u * e))) - k
          let gv = bulk(inward.act(normalize(d + v * e))) - k
          n = normalize(n - (u * gu + v * gv) * (0.17 * lump / e))
        }
        row.append(.init(position: p + stretch(d, pull, slim) * (size * r), color: glass(n, q, brew, heat, lump)))
      }
      if j > 0 {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          face(old[i], row[i], row[k])
          if j > 1 { face(row[k], old[k], old[i]) }
        }
      }
      old = row
    }
    // A window and a pinprick, cut as their own crisp shapes.
    let polish = (1 - lump) * (fine ? 0.93 : 0.85)
    guard polish > 0.05 else { return }
    let glint = normalize(half + above * 0.22 - across * 0.16)
    let gx = normalize(cross(above, glint)), gy = cross(glint, gx)
    func patch(_ x0: Float, _ y0: Float, _ w: Float, _ h: Float, _ alpha: Float) {
      let n = fine ? 18 : 8
      func rim(_ i: Int) -> Vertex {
        let a = Float(i) * (2 * .pi / Float(n))
        // A squircle, bent with the ball.
        let c = cos(a), s = sin(a)
        let k = 1 / powf(c * c * c * c + s * s * s * s, 0.25)
        let d = normalize(glint + gx * (x0 + w * c * k + 0.10 * s) + gy * (y0 + h * s * k - 0.12 * c * c))
        return .init(position: p + stretch(d, pull, slim) * (size * 1.012), color: C(1, 1, 0.96, alpha * (0.72 + 0.28 * s)))
      }
      let mid = normalize(glint + gx * x0 + gy * y0)
      let hub = Vertex(position: p + stretch(mid, pull, slim) * (size * 1.012), color: C(1, 1, 0.98, alpha))
      for i in 0..<n { either(hub, rim(i), rim(i + 1), 0.9 * size) }
    }
    patch(0, 0, 0.235, 0.15, polish)
    if fine { patch(0.30, -0.33, 0.055, 0.055, polish * 0.85) }
  }

  private func glass(_ n: V, _ q: V, _ brew: Brew, _ heat: Float, _ lump: Float) -> C {
    let up = dot(n, Self.sun)
    let facing = max(0, dot(n, view))
    // Light enters at the top left and gathers low on the far side.
    let caustic = smooth(-dot(n, normalize(Self.sun - view * 0.62)), -0.10, 0.86)
    var c = brew.deep + (brew.glass - brew.deep) * smooth(up, -0.75, 0.80)
    c += (brew.glow - c) * (0.88 * caustic)
    // The ribbon sits deep in the glass, so it swims against the surface.
    let deep = q * (0.60 + 0.40 * facing)
    let fold = sin(4.2 * deep.y + 2.3 * sin(2.6 * deep.x + 0.8) + 1.9 * sin(3.1 * deep.z))
    let band = smooth(fold, 0.42, 0.80) * smooth(facing, 0.14, 0.62)
    c += (brew.ribbon - c) * (0.66 * band)
    let vein = smooth(-fold, 0.70, 0.98) * smooth(facing, 0.2, 0.6)
    c *= 1 - 0.42 * vein
    c *= 0.34 + 0.66 * smooth(facing, 0.04, 0.40)
    // Sky along the upper edge.
    c += V(0.20, 0.26, 0.28) * (smooth(up, 0.35, 0.9) * (1 - smooth(facing, 0.24, 0.62)))
    let core = heat * smooth(facing, 0.25, 0.95)
    c += (V(1, 0.93, 0.60) - c) * min(0.86, core * (0.52 + 0.48 * band))
    if lump > 0 {
      let clod = V(0.13, 0.065, 0.028) + V(0.40, 0.27, 0.13) * smooth(up, -0.5, 0.9)
      let moss = V(0.07, 0.15, 0.02) + V(0.30, 0.46, 0.06) * smooth(up, -0.5, 0.9)
      let patchy = smooth(sin(6 * q.x + 2) + sin(7 * q.y - 1) + sin(5 * q.z), 0.1, 0.9)
      let rough = clod + (moss - clod) * patchy
      c += (rough - c) * lump
    }
    return C(simd_clamp(c, .zero, V(repeating: 1)), 1)
  }

  // A round section along a Catmull-Rom path.
  mutating func tube(
    _ path: [V], _ radii: [Float], _ ref: V, _ g: Glaze, cuts: Int = 8, steps: Int = 2,
    closed: Bool = false, heat: (Float) -> Float = { _ in 0 }
  ) {
    guard path.count > 1, radii.count == path.count else { return }
    let last = path.count - 1
    func at(_ s: Float) -> (V, Float) {
      let i = min(last - 1, max(0, Int(s)))
      let u = s - Float(i)
      let b = path[i], c = path[i + 1]
      let a = i > 0 ? path[i - 1] : closed ? path[last - 1] : b * 2 - c
      let d = i + 2 <= last ? path[i + 2] : closed ? path[1] : c * 2 - b
      let m = (c - a) * 0.5, n = (d - b) * 0.5
      let k = u * u * (3 - 2 * u), v = 1 - u
      return (b + (c - b) * k + m * (v * v * u) - n * (u * u * v), radii[i] + (radii[i + 1] - radii[i]) * u)
    }
    var x = ref
    var row = [Vertex](), old = row
    let count = last * steps
    for j in 0...count {
      let s = Float(j) / Float(steps)
      let (p, r) = at(s)
      let ahead = at(min(Float(last), s + 0.06)), back = at(max(0, s - 0.06))
      let run = ahead.0 - back.0
      guard length_squared(run) > 1e-12 else { continue }
      let z = normalize(run)
      if closed { x = ref }
      x -= z * dot(x, z)
      if length_squared(x) < 1e-6 { x = cross(z, abs(z.y) < 0.9 ? V(0, 1, 0) : V(1, 0, 0)) }
      x = normalize(x)
      let y = cross(z, x)
      let slope = max(-2.5, min(2.5, (ahead.1 - back.1) / length(run)))
      let warm = heat(s / Float(last))
      row.removeAll(keepingCapacity: true)
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let out = x * cos(a) + y * sin(a)
        row.append(.init(position: p + out * r, color: shade(normalize(out - z * slope), g, heat: warm)))
      }
      if !old.isEmpty {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          face(old[i], old[k], row[k])
          face(row[k], row[i], old[i])
        }
      }
      old = row
    }
  }

  // A creased, curling blade: leaves and petals.
  mutating func blade(
    _ p: V, _ along: V, _ side: V, _ long: Float, _ wide: Float, curl: Float, _ g: Glaze, tip: Float = 0.4
  ) {
    guard long > 0.004, wide > 0.001 else { return }
    let top = normalize(cross(side, along))
    var old: [V]? = nil
    let n = 5
    for j in 0...n {
      let u = Float(j) / Float(n)
      let bend = curl * u
      let spine = p + (along * (sin(bend + 0.001) / (curl + 0.001) * (abs(curl) < 0.01 ? 0 : 1) + (abs(curl) < 0.01 ? u : 0))
        + top * (curl * u * u * 0.5)) * long
      let w = wide * powf(sin(.pi * powf(min(0.985, u * 0.94 + 0.05), 1 - tip * 0.7)), 0.8)
      let lip = top * (w * 0.42)
      let now = [spine - side * w + lip, spine, spine + side * w + lip]
      if let o = old {
        for k in 0..<2 {
          var m = cross(o[k + 1] - o[k], now[k] - o[k])
          guard length_squared(m) > 1e-14 else { continue }
          m = normalize(m)
          let lit = dot(m, view) < 0 ? -m : m
          let a = shade(lit, g) * C(V(repeating: 0.72 + 0.28 * u), 1)
          let q = [o[k], o[k + 1], now[k + 1], now[k]].map { Vertex(position: $0, color: a) }
          either(q[0], q[1], q[2])
          either(q[0], q[2], q[3])
        }
      }
      old = now
    }
  }

  // A corona splash: one continuous scalloped sheet thrown up from a hit,
  // with a bead pinching off every point.
  mutating func crown(
    _ p: V, _ normal: V, _ radius: Float, _ height: Float, lobes: Int, seed: Float, fade: Float, _ g: Glaze
  ) {
    guard radius > 0.02, height > 0.01, fade > 0.02 else { return }
    let a0 = normalize(cross(normal, abs(normal.y) > 0.9 ? V(1, 0, 0) : V(0, 1, 0)))
    let b0 = cross(normal, a0)
    let cuts = lobes * 6, rows = 6
    func at(_ s: Float, _ a: Float) -> V {
      let phase = a * Float(lobes) * 0.5 + seed
      let peak = powf(abs(cos(phase)), 1.6)
      let vary = 0.80 + 0.24 * sin(2 * a + seed * 3) + 0.12 * sin(5 * a + seed)
      let rise = height * vary * (0.46 + 0.54 * peak)
      let r = radius * (0.42 + 0.60 * powf(s, 1.5)) * (1 + 0.10 * sin(3 * a + seed))
      return p + (a0 * cos(a) + b0 * sin(a)) * r + normal * (rise * s * (1.18 - 0.18 * s * s))
    }
    var old = [Vertex]()
    for j in 0...rows {
      let s = Float(j) / Float(rows)
      var row = [Vertex]()
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let q = at(s, a)
        var n = cross(at(s, a + 0.02) - at(s, a - 0.02), at(min(1, s + 0.02), a) - at(max(0, s - 0.02), a))
        n = length_squared(n) > 1e-14 ? normalize(n) : normal
        if dot(n, view) < 0 { n = -n }
        // Thin toward the lip, where the light comes straight through.
        row.append(.init(position: q, color: shade(n, g, heat: 0.26 * smooth(s, 0.55, 1) * fade)))
      }
      if !old.isEmpty {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          either(old[i], old[k], row[k])
          either(row[k], row[i], old[i])
        }
      }
      old = row
    }
    for i in 0..<lobes {
      let a = (Float(i) * .pi - seed) * 2 / Float(lobes)
      let tip = at(1, a), run = normalize(tip - at(0.85, a))
      let size = 0.040 * fade * (0.8 + 0.35 * sin(Float(i) * 2.3 + seed))
      tube(
        [tip - run * 0.05, tip + run * 0.02, tip + run * (0.055 + 0.03 * (1 - fade)), tip + run * (0.10 + 0.04 * (1 - fade))],
        [size * 0.75, size * 0.62, size * 1.25, 0.002], normal, g, cuts: 7, steps: 2)
    }
  }

  // A drop that has landed: a glossy dome with a scalloped foot.
  mutating func puddle(_ p: V, _ r: Float, _ seed: Float, _ g: Glaze) {
    guard r > 0.012 else { return }
    let cuts = 14, rows = 4
    var old = [Vertex]()
    for j in 0...rows {
      let b = Float(j) / Float(rows) * (.pi / 2)
      var row = [Vertex]()
      for i in 0..<cuts {
        let a = Float(i) * (2 * .pi / Float(cuts))
        let e = 1 + 0.18 * sin(3 * a + seed) * sin(b)
        let d = V(cos(a) * sin(b), cos(b), sin(a) * sin(b))
        row.append(.init(position: p + V(d.x * e, d.y * 0.36, d.z * e) * r, color: shade(normalize(V(d.x * 0.5, d.y, d.z * 0.5)), g)))
      }
      if j > 0 {
        for i in 0..<cuts {
          let k = (i + 1) % cuts
          either(old[i], old[k], row[k])
          either(row[k], row[i], old[i])
        }
      }
      old = row
    }
  }

  mutating func flower(_ p: V, _ lean: V, _ grow: Float, _ open: Float, _ size: Float, _ seed: Float, _ g: Glaze) {
    guard grow > 0.03 else { return }
    let up = normalize(V(0, 1, 0) + lean * 0.42)
    let high = size * 2.5 * grow
    let head = p + up * high + lean * (0.18 * high)
    tube([p, p + up * (high * 0.5) - lean * (0.06 * high), head], [size * 0.10, size * 0.085, size * 0.10], lean, .stem, cuts: 5, steps: 2)
    let side = normalize(cross(up, V(sin(seed * 5), 0.01, cos(seed * 5))))
    blade(p + up * (high * 0.22), normalize(side + up * 0.7), normalize(cross(side, up)), size * 1.1 * grow, size * 0.26 * grow, curl: -0.8, .leaf)
    // The bloom looks at the lens a little, as if to the sun.
    let face = normalize(up * 0.85 + view * 0.36 + lean * 0.40)
    let x = normalize(cross(V(0.2, 1, 0.1), face)), y = cross(face, x)
    for i in 0..<6 {
      let a = Float(i) * (.pi / 3) + seed
      let out = x * cos(a) + y * sin(a)
      let along = normalize(out * (0.10 + 0.95 * open) + face * (1.02 - 0.72 * open))
      let wide = normalize(cross(face, out))
      blade(head, along, wide, size * (0.55 + 0.55 * open) * grow, size * 0.43 * (0.5 + 0.5 * open) * grow, curl: 0.5 * open - 0.2, g, tip: 0.8)
    }
    let eye = size * 0.27 * open * grow
    if eye > 0.01 {
      marble(head + face * (size * 0.13), eye, .honey, turn: simd_quatf(angle: seed, axis: up), fine: false)
    }
  }

  mutating func paint(_ ink: inout BattleInk) {
    chips.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * chips.count)
    for c in chips {
      ink.vertices.append(c.a)
      ink.vertices.append(c.b)
      ink.vertices.append(c.c)
    }
  }
}

// Undo the live poses so launches and landed debris stay in the meadow.
private struct HungerStage {
  typealias V = BattleInk.V
  let base, mark, axis, near, view, right: V
  let up = V(0, 1, 0)
  let caster, victim: Pose

  init(_ f: Hunger, _ root: V, _ target: V, _ axis: V, _ view: V, _ right: V) {
    self.axis = axis
    self.view = view
    self.right = right
    near = cross(axis, V(0, 1, 0)) * f.side
    caster = f.cast()
    victim = f.receive()
    base = root - near * caster.position.x - axis * caster.position.y - V(0, caster.lift, 0)
    let yaw = (f.side > 0 ? Float(-0.927) : 2.215) + victim.yaw * f.side
    let forward = V(sin(yaw), 0, cos(yaw))
    let pivot = (V(0, cos(victim.tilt), 0) + forward * sin(victim.tilt)) * (0.52 * victim.scale)
    mark = target - pivot - near * victim.position.x + axis * victim.position.y - V(0, victim.lift, 0)
  }
  // A point up the front of the user, following its pose.
  func body(_ high: Float, _ out: Float) -> V {
    let p = caster
    let lean = high * sin(p.tilt) + out * cos(p.tilt)
    return base + near * p.position.x + axis * (p.position.y + lean)
      + up * (p.lift + high * cos(p.tilt) - out * sin(p.tilt))
  }
}

extension BattleInk {
  mutating func drawHunger(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let f = Hunger(beat) else { return false }
    guard !beat.missed, f.act == .spit ? f.hit < Hunger.rest - 1 && f.age < 262 : f.age < 213 else { return true }
    let stage = HungerStage(f, root, target, axis, view, right)
    var forge = HungerForge(view)
    switch f.act {
    case .store: stockpile(f.age, stage, &forge)
    case .spit: spitUp(f, stage, &forge)
    case .drink: swallow(f.age, stage, &forge)
    }
    forge.paint(&self)
    return true
  }

  // MARK: - Stockpile

  private func hoarded(_ i: Int, _ t: Float, _ s: HungerStage) -> V {
    let k = Float(i)
    let a = 0.75 + k * (2 * .pi / 3) + 0.013 * t + 3.4 * smooth(t, 88, 160) + 0.028 * max(0, t - 120)
    let r = 1.26 - 0.10 * smooth(t, 108, 140)
    let ring = s.base + s.axis * (cos(a) * r) + s.near * (sin(a) * r)
      + s.up * (0.80 + 0.15 * sin(a + 0.9) + 0.03 * sin(t * 0.09 + k * 2))
    let at = Hunger.eaten[i]
    let v = Hunger.ramp(t, at - 20, at)
    guard v > 0 else { return ring }
    // Up over the crown, then straight down the hatch.
    let over = s.body(2.02, 0.46), mouth = s.body(0.62, 0.05)
    let w = v * v * (3 - 2 * v)
    let first = ring + (over - ring) * smooth(v, 0, 0.72)
    let second = over + (mouth - over) * (w * w)
    return first + (second - first) * smooth(v, 0.30, 1)
  }

  private mutating func stockpile(_ t: Float, _ s: HungerStage, _ forge: inout HungerForge) {
    let up = s.up
    let gold = C(1, 0.66, 0.16, 1)
    let draw = Hunger.bump(t, 14, 34, 104, 128)
    var glows = [C](repeating: .zero, count: 3)

    // The breath combs the meadow toward the user.
    if draw > 0.01 {
      for k in 0..<5 {
        let q = Float(k)
        let cycle = (t * 0.021 + q * 0.2).truncatingRemainder(dividingBy: 1)
        var path = [V](), width = [V]()
        for j in 0...16 {
          let u = min(1, max(0, cycle * 1.35 - 0.35 * (1 - Float(j) / 16)))
          let a = q * 1.2566 + 3.6 * u
          let r = 1.70 * (1 - u) * (1 - u) + 0.86
          let out = s.axis * cos(a) + s.near * sin(a)
          path.append(s.base + out * r + up * (0.07 + 0.62 * u * u))
          width.append((up * 0.8 - out * 0.4) * (0.055 * sin(.pi * Float(j) / 16)))
        }
        strip(path, width, C(1, 0.94, 0.66, 0.85 * draw * sin(.pi * cycle)), 1)
      }
    }

    for i in 0..<3 {
      let done = Hunger.pressed[i], ate = Hunger.eaten[i]
      let p = hoarded(i, t, s)
      // Everything loose in the grass: leaves, soil, seeds and berries.
      for k in 0..<20 {
        let q = Float(k)
        let begin = done - 50 + q * 1.3
        let u = (t - begin) / 27
        guard u > 0, u < 1 else { continue }
        let end = hoarded(i, begin + 27, s)
        let a = q * 2.39996 + Float(i) * 1.1
        let far = 1.45 + 0.50 * abs(sin(q * 3.7))
        let start = s.base + (s.axis * cos(a) + s.near * sin(a)) * far + up * 0.04
        let w = u * u * (1.6 - 0.6 * u)
        let lane = end - start
        let around = normalize(cross(up, lane) + up * 0.001)
        let swing = sin(.pi * u) * (1 - 0.4 * u)
        let at = start + lane * w + around * (0.52 * swing) + up * (0.30 * swing * abs(cos(q)))
        let grow = smooth(u, 0, 0.16) * (1 - 0.45 * smooth(u, 0.75, 1))
        let spin = t * 0.24 + q * 1.9
        let long = normalize(lane) * cos(spin) + up * sin(spin)
        let wide = normalize(cross(long, around) * cos(spin * 0.7) + around * sin(spin * 0.7))
        switch k % 6 {
        case 0, 3: forge.blade(at, long, wide, 0.25 * grow, 0.066 * grow, curl: 0.9, .leaf)
        case 1: forge.shard(at, long * (0.086 * grow), wide * (0.066 * grow), .soil)
        case 2: forge.marble(at, 0.070 * grow, .init(deep: V(0.22, 0.004, 0.02), glass: V(0.75, 0.03, 0.08), glow: V(1, 0.26, 0.18), ribbon: V(0.95, 0.2, 0.2)), turn: simd_quatf(angle: spin, axis: up), fine: false)
        case 4: forge.shard(at, long * (0.088 * grow), wide * (0.034 * grow), .seed)
        default: forge.blade(at, long, wide, 0.155 * grow, 0.072 * grow, curl: 0.7, k % 2 == 0 ? .cream : .rose, tip: 0.8)
        }
      }

      // A rough clod, pressed hard, pops into a marble.
      if t > done - 26 && t < ate {
        let gather = smooth(t, done - 26, done - 6)
        let press = Hunger.bump(t, done - 8, done - 1, done, done + 5)
        let pop = Hunger.bump(t, done, done + 3, done + 4, done + 15)
        let big = Hunger.bump(t, 112, 130, 200, 201)
        let v = Hunger.ramp(t, ate - 20, ate)
        let size = 0.205 * gather * (1 - 0.24 * press + 0.20 * pop) * (1 + 0.20 * big) * (1 - 0.42 * smooth(v, 0.80, 1))
        let step = hoarded(i, t + 0.5, s) - hoarded(i, t - 0.5, s)
        let speed = length(step)
        let turn = simd_quatf(angle: t * 0.055 + Float(i), axis: normalize(up + s.axis * 0.4))
          * simd_quatf(angle: Float(i) * 1.7, axis: V(1, 0, 0))
        forge.marble(
          p, size, .honey, turn: turn, heat: 0.60 * pop, along: speed > 0.001 ? step / speed : up,
          pull: 1 + min(0.24, 3 * max(0, speed - 0.05)) + 0.12 * press, lump: 1 - smooth(t, done - 3, done + 2))
        glows[i] = C(V(p.x, s.base.y + 0.12, p.z), 0.34 * gather * (1 - v))
        // The ring shows the squeeze from every side.
        let age = t - done
        if age > 0 && age < 18 {
          let u = age / 18
          ringed(p, normalize(s.view + up * 0.3), size + 0.52 * u * (2 - u), gold * C(1, 1, 1, 1.2 * (1 - u) * (1 - u)), s, 0.75)
        }
      }
      // What was squeezed out crumbles back to the grass.
      for k in 0..<9 {
        let q = Float(k)
        let time = t - done
        guard time > 0, time < 30 else { continue }
        let from = hoarded(i, done, s)
        let a = q * 2.39996
        let dir = s.axis * cos(a) + s.near * sin(a)
        let y = from.y + (0.012 + 0.018 * abs(sin(q * 3))) * time - 0.0022 * time * time
        guard y > s.base.y + 0.02 else { continue }
        let spin = time * 0.3 + q
        let shrink = 1 - smooth(time, 18, 30)
        forge.shard(
          V(from.x, y, from.z) + dir * (0.14 + 0.017 * time), (dir * cos(spin) + up * sin(spin)) * (0.05 * shrink),
          cross(dir, up) * (0.034 * shrink), .soil)
      }
      gulped(t - ate, i, s, &forge)
    }

    // Peak: honey threads chase the marbles round.
    let whirl = Hunger.bump(t, 100, 120, 138, 150)
    if whirl > 0.02 {
      for i in 0..<3 where t < Hunger.eaten[i] - 14 {
        var path = [V](), width = [Float]()
        for j in 0...11 {
          let u = Float(j) / 11
          path.append(hoarded(i, t - 13 * u, s))
          width.append(0.085 * whirl * powf(1 - u, 1.4) + 0.001)
        }
        forge.tube(path, width, up, .honey, cuts: 7, steps: 2) { 0.35 * (1 - $0) }
      }
    }

    // The landing, with all that weight behind it.
    let thud = t - Hunger.thud
    if thud > 0 && thud < 28 {
      let u = smooth(thud, 0, 24)
      ringed(s.base + up * 0.10, up, 0.80 + 1.05 * u, gold * C(1, 1, 1, 1.1 * (1 - u)), s)
      turfs(s.base, thud, 26, 1.25, &forge, from: 0.84)
    }
    // One contented burp.
    for k in 0..<6 {
      let q = Float(k)
      let u = (t - 189 - q * 1.4) / 15
      guard u > 0, u < 1 else { continue }
      let p = s.body(1.12, 0.86) + s.near * 0.34 + s.axis * (0.30 * u) + up * (0.52 * u) + s.right * (0.14 * sin(q * 2.4 + 3 * u))
      bubble(p, (0.045 + 0.028 * abs(sin(q * 4))) * smooth(u, 0, 0.3) * (1 + 0.5 * smooth(u, 0.86, 1)), C(1, 0.82, 0.42, 1 - smooth(u, 0.88, 1)), s)
    }
    if thud > 0 && thud < 26 {
      bend(s.axis, C(s.base + up * 0.08, 0.95 * (1 - smooth(thud, 3, 26))))
      illuminate(Impact(source: C(s.base + up * 0.15, thud + 1), impulse: C(-up, 0.6), tint: gold))
    } else {
      bend(-s.axis, C(s.base + up * 0.1, 0.62 * draw), glows[0], glows[1])
      let gulp = Hunger.eaten.last { t >= $0 }
      if let at = gulp, t - at < 12 {
        illuminate(Impact(source: C(s.body(0.8, 0.4), t - at + 1), impulse: C(s.axis, 0.45), tint: gold))
      } else {
        illuminate(Impact(tint: gold))
      }
    }
  }

  // The lump goes down: a honey hoop slides over the belly and lets go.
  private mutating func gulped(_ age: Float, _ i: Int, _ s: HungerStage, _ forge: inout HungerForge) {
    guard age > 0, age < 20 else { return }
    let u = age / 20
    hoop(s, 0.98 - 0.76 * smooth(u, 0, 0.9), 1.05 - 0.22 * smooth(u, 0, 0.8), 0.056 * sin(.pi * powf(u, 0.7)), Float(i) + age * 0.09, .honey, &forge)
    for k in 0..<7 {
      let q = Float(k)
      let v = min(1, age / (11 + 3 * abs(sin(q))))
      guard v < 1 else { continue }
      let a = q * 0.9 - 0.3
      let dir = s.up * (0.55 + 0.45 * sin(a)) + s.near * cos(a) * 0.7 + s.axis * 0.35
      let p = s.body(0.95, 0.34) + dir * (0.10 + 0.46 * v) - s.up * (0.42 * v * v)
      forge.marble(p, 0.040 * (1 - v * v), .honey, turn: simd_quatf(angle: q, axis: s.up), along: normalize(dir - s.up * v), pull: 1.35, fine: false)
    }
  }

  private func hoop(
    _ s: HungerStage, _ high: Float, _ r: Float, _ thick: Float, _ turn: Float, _ g: HungerForge.Glaze,
    _ forge: inout HungerForge
  ) {
    guard thick > 0.003 else { return }
    let p = s.caster
    let mid = s.body(high, 0)
    let tall = s.up * cos(p.tilt) + s.axis * sin(p.tilt)
    let fore = s.axis * cos(p.tilt) - s.up * sin(p.tilt)
    var path = [V](), width = [Float]()
    for j in 0...24 {
      let a = Float(j) * (2 * .pi / 24)
      let wave = 0.045 * sin(3 * a + turn * 2)
      path.append(mid + (fore * cos(a) + s.near * sin(a)) * r + tall * wave)
      width.append(thick * (1 + 0.34 * sin(2 * a + turn * 3)))
    }
    forge.tube(path, width, tall, g, cuts: 8, steps: 2, closed: true) { 0.22 + 0.22 * sin(12.566 * $0 + turn * 3) }
  }

  // Torn grass and crumbs jump with the ground.
  private func turfs(_ p: V, _ age: Float, _ count: Int, _ power: Float, _ forge: inout HungerForge, from: Float = 0.42) {
    for k in 0..<count {
      let q = Float(k)
      let time = age - Float(k % 3)
      let y = time * (0.042 + 0.030 * abs(sin(q * 4))) * power - 0.0026 * time * time
      guard time > 0, y > 0 else { continue }
      let dir = V(cos(q * 2.4), 0, sin(q * 2.4))
      let spin = time * 0.26 + q
      let long = dir * cos(spin) + V(0, sin(spin), 0)
      let at = p + dir * (from + 0.032 * time * power) + V(0, y + 0.04, 0)
      if k % 3 == 0 {
        forge.shard(at, long * 0.045, cross(dir, V(0, 1, 0)) * 0.034, .soil)
      } else {
        forge.blade(at, long, cross(dir, V(0, 1, 0)), 0.15, 0.030, curl: 0.8, .leaf)
      }
    }
  }

  private mutating func bubble(_ p: V, _ r: Float, _ tint: C, _ s: HungerStage) {
    guard r > 0.004, tint.w > 0.01 else { return }
    let x = s.right * r, y = cross(s.view, s.right) * r
    func corner(_ u: Float, _ v: Float) -> Vertex {
      Vertex(position: p + x * u + y * v, color: tint, brush: C(u, v, 12, 0))
    }
    let a = corner(-1, -1), b = corner(1, -1), c = corner(1, 1), d = corner(-1, 1)
    vertices.append(contentsOf: [a, b, c, c, d, a])
  }

  private mutating func ringed(_ p: V, _ normal: V, _ r: Float, _ tint: C, _ s: HungerStage, _ thick: Float = 1) {
    guard tint.w > 0.01 else { return }
    let a = normalize(cross(normal, abs(normal.y) > 0.9 ? s.axis : s.up))
    let b = cross(normal, a)
    for part in 0..<3 {
      var path = [V](), width = [V]()
      for j in 0...18 {
        let t = (Float(j) / 18 * 1.12 + Float(part)) * 2.0944
        let out = a * cos(t) + b * sin(t)
        path.append(p + out * r)
        width.append((out * 0.6 + normal * 0.5) * ((0.075 + 0.03 * sin(3 * t)) * thick))
      }
      strip(path, width, tint, 1)
    }
  }

  // MARK: - Spit Up

  private func loaded(_ i: Int, _ f: Hunger, _ s: HungerStage) -> V {
    let k = Float(i)
    let pop = f.soon(smooth(f.age, Hunger.cough[i] - 2, Hunger.cough[i] + 15))
    let wind = 0.020 * f.clock + 0.05 * max(0, f.clock - 100) * smooth(f.clock, 100, 190)
    let a = k * (2 * .pi / 3) + 0.6 + wind
    let r = 0.33 - 0.07 * f.heat + 0.025 * f.throb
    let hub = muzzle(s) - s.axis * (0.06 * f.throb)
    let hold = hub + s.up * (sin(a) * r) + s.near * (cos(a) * r) + s.axis * (0.05 * sin(a * 2))
    let back = pop * (1 - f.sour)
    let gut = s.body(0.66, 0.06)
    return gut + (hold - gut) * back + s.up * (0.26 * sin(.pi * back) * (f.sour > 0 ? 0.4 : 1))
  }

  // Clear of the widest cheeks, on the side the lens can see.
  private func muzzle(_ s: HungerStage) -> V { s.body(1.04, 1.16) + s.near * 0.40 }

  // One tidy corkscrew down the lane, then into the breastbone.
  private func thrown(_ i: Int, _ t: Float, _ f: Hunger, _ s: HungerStage) -> V {
    let u = Hunger.ramp(t, Hunger.fire[i], Hunger.land[i])
    let from = loaded(i, f, s)
    let to = struck(i, s)
    let k = Float(i)
    let bow = sin(.pi * u)
    return from + (to - from) * (u * (0.72 + 0.28 * u))
      + (s.up * cos(k * 2.1 + 0.4) + s.near * sin(k * 2.1 + 0.4)) * (0.20 * bow)
  }
  private func struck(_ i: Int, _ s: HungerStage) -> V {
    let high: [Float] = [0.86, 0.44, 0.68], off: [Float] = [0.12, 0.05, 0.08]
    return s.mark - s.axis * (0.34 - 0.05 * Float(i)) + s.up * high[i] + s.near * off[i]
  }

  private mutating func spitUp(_ f: Hunger, _ s: HungerStage, _ forge: inout HungerForge) {
    let up = s.up
    let t = f.hit
    let ember = C(1, 0.40, 0.08, 1)
    let brew = HungerForge.Brew.honey.mix(.lava, f.heat)
    let glaze: HungerForge.Glaze = f.heat > 0.5 ? .lava : .honey
    var hot = [V]()
    // Rings turn a little to the lens, or side on they thin out to a line.
    let tipped = normalize(s.axis + s.view * 0.55)

    // Queasy ripples run out from under the user before anything comes up.
    for k in 0..<3 {
      let u = (f.age - 6 - 9 * Float(k)) / 22
      guard u > 0, u < 1, t < 0 else { continue }
      ringed(s.base + up * 0.09, up, 0.35 + 0.55 * u, C(1, 0.70, 0.22, 0.8 * (1 - u)), s, 0.7)
    }
    for i in 0..<3 {
      let k = Float(i)
      let w = Hunger.blow[i]
      let born = Hunger.cough[i]
      let flying = t >= Hunger.fire[i]
      let out = f.soon(smooth(f.age, born - 2, born + 13)) * (1 - f.sour)
      // Coughed out with a splash off the lips.
      let cough = f.age - born
      if t < 0 && cough > 0 && cough < 20 {
        let u = cough / 20
        ringed(s.body(0.90, 0.62), tipped, 0.14 + 0.44 * u, C(1, 0.74, 0.24, 1.1 * (1 - u)), s, 0.8)
        for j in 0..<8 {
          let q = Float(j) * 2.39996 + k
          let dir = s.axis * 0.75 + up * (0.55 * sin(q) + 0.25) + s.near * (0.6 * cos(q))
          let p = s.body(0.90, 0.52) + dir * (0.62 * u * (2 - u)) - up * (0.75 * u * u)
          forge.marble(p, 0.046 * (1 - u * u), .honey, turn: simd_quatf(angle: q, axis: up), along: normalize(dir - up * (1.4 * u)), pull: 1.4, fine: false)
        }
      }
      if out > 0.02 && t < Hunger.land[i] {
        let p = flying ? thrown(i, t, f, s) : loaded(i, f, s)
        let grown = 0.185 + (0.052 + 0.018 * k) * f.heat
        let kick = flying ? Hunger.bump(t, Hunger.fire[i], Hunger.fire[i] + 1, Hunger.fire[i] + 2, Hunger.fire[i] + 5) : 0
        let size = grown * out * (1 + 0.13 * f.throb + 0.12 * kick)
        let ride = flying ? normalize(thrown(i, t + 0.4, f, s) - thrown(i, t - 0.4, f, s) + s.axis * 0.001) : s.axis
        let turn = simd_quatf(angle: f.clock * (0.05 + 0.06 * f.heat) + k * 2, axis: normalize(s.axis + up * 0.5))
          * simd_quatf(angle: k * 1.3, axis: V(1, 0, 0))
        forge.marble(
          p, size, brew, turn: turn, heat: 0.20 * f.heat + 0.38 * f.throb + 0.45 * kick, along: ride,
          pull: flying ? 1.42 : 1 + 0.10 * sin(f.clock * 0.3 + k) * f.heat)
        if flying {
          wake(i, t, size, f, s, &forge)
          hot.append(p)
        }
      }
      // Lips of air roll back off the muzzle with every shot.
      let shot = t - Hunger.fire[i]
      if shot >= 0 && shot < 15 {
        let u = (shot + 1) / 16
        let lips = s.base + s.axis * (0.90 + 0.55 * u) + up * 0.98 + s.near * 0.34
        ringed(lips, tipped, 0.20 + (0.44 + 0.34 * w) * u, C(1, 0.62, 0.20, 1.35 * (1 - u)), s, 1.15)
        ringed(lips - s.axis * 0.16, tipped, 0.14 + (0.30 + 0.2 * w) * u, C(1, 0.86, 0.50, (1 - u)), s, 0.7)
      }
      splash(i, t - Hunger.land[i], f, s, &forge)
    }

    // Goo still ties the three together, stretched thinner as they spin up.
    let tie = f.soon(smooth(f.age, 80, 100)) * (1 - f.sour) * (1 - smooth(t, 0, 3))
    if tie > 0.03 {
      for i in 0..<3 {
        let a = loaded(i, f, s), b = loaded((i + 1) % 3, f, s)
        let sag = 0.05 * sin(f.clock * 0.23 + Float(i))
        let mid = (a + b) * 0.5
        let thin = 0.050 * tie * (1 - 0.35 * f.heat)
        forge.tube(
          [a, a + (mid - a) * 0.55 - up * sag * 0.5, mid - up * sag, b + (mid - b) * 0.55 - up * sag * 0.5, b],
          [0.10 * tie, thin * 1.1, thin * 0.7, thin * 1.1, 0.10 * tie], up, glaze, cuts: 7, steps: 3
        ) { 0.35 * f.heat + 0.3 * f.throb * abs(2 * $0 - 1) }
      }
    }
    // Pressure: grit is dragged off the ground toward the muzzle.
    let strain = smooth(f.age, 96, 140) * (1 - f.sour) * (1 - smooth(t, 0, 3))
    if strain > 0.02 {
      let hub = muzzle(s)
      for k in 0..<16 {
        let q = Float(k)
        let u = (f.clock / 30 + q * 0.0625 * 5).truncatingRemainder(dividingBy: 1)
        let a = q * 2.39996
        let dir = up * (0.8 * sin(a) - 0.1) + s.near * cos(a) + s.axis * (0.35 * cos(q))
        let p = hub + dir * (0.92 * (1 - u) * (1 - 0.35 * u) + 0.16)
        guard p.y > s.base.y + 0.04 else { continue }
        let r = 0.052 * sin(.pi * u) * strain
        forge.shard(p, normalize(dir) * (r * 1.5), normalize(cross(dir, s.axis + up * 0.1)) * (r * 0.42), k % 3 == 0 ? .soil : .lava)
      }
    }

    // Grass leans away from the shots, then out from where they end.
    let kicked = Hunger.bump(t, 0, 3, 12, 34)
    let last = Hunger.land[2]
    let boom = Hunger.bump(t, 6, 9, last + 5, 52)
    if t >= 0 {
      let head = hot.last ?? s.mark
      bend(
        s.axis, C(s.base + s.axis * 0.7 + up * 0.08, 0.8 * kicked),
        C(V(head.x, s.base.y + 0.10, head.z), 0.75 * boom),
        C(s.mark + up * 0.08 + s.axis * (0.9 * smooth(t, last, last + 20)), t < last ? 0 : 0.95 * boom))
    } else {
      let hub = muzzle(s)
      bend(-s.axis, C(V(hub.x, s.base.y + 0.10, hub.z), 0.24 * strain + 0.34 * f.throb * strain))
    }
    if let i = (0..<3).last(where: { t >= Hunger.land[$0] }) {
      illuminate(Impact(source: C(struck(i, s), t - Hunger.land[i] + 1), impulse: C(s.axis, 0.45 + 0.65 * Hunger.blow[i]), tint: ember))
    } else if t >= 0 {
      illuminate(Impact(source: C(s.base + s.axis + up * 0.9, t + 1), impulse: C(s.axis, 0.5), tint: ember))
    } else {
      illuminate(Impact(tint: ember))
    }
  }

  // Three strands of goo wrung off the back of a marble in flight.
  private mutating func wake(
    _ i: Int, _ t: Float, _ size: Float, _ f: Hunger, _ s: HungerStage, _ forge: inout HungerForge
  ) {
    let since = t - Hunger.fire[i]
    guard since > 0.5 else { return }
    let long = min(since, 4.2)
    for k in 0..<3 {
      var path = [V](), width = [Float]()
      for j in 0...8 {
        let u = Float(j) / 8
        let p = thrown(i, t - long * u, f, s)
        let a = Float(k) * 2.0944 + t * 0.4 - 1.5 * u
        path.append(p + (s.up * cos(a) + s.near * sin(a)) * (size * 0.62 * (1 - 0.25 * u)))
        width.append(size * 0.24 * powf(1 - u, 1.3) + 0.001)
      }
      forge.tube(path, width, s.up, .lava, cuts: 7, steps: 2) { 0.65 * (1 - $0) }
    }
    let p = thrown(i, t, f, s), q = thrown(i, t - long * 1.1, f, s)
    let side = cross(p - q, s.view)
    if length_squared(side) > 1e-8 {
      let w = normalize(side) * (size * 1.7)
      strip([q, p], [w * 0.4, w], C(1, 0.42, 0.08, 0.75), 2)
    }
  }

  private mutating func splash(_ i: Int, _ age: Float, _ f: Hunger, _ s: HungerStage, _ forge: inout HungerForge) {
    guard age >= 0 else { return }
    let up = s.up
    let w = Hunger.blow[i]
    let hit = struck(i, s)
    let big = i == 2
    let out = normalize(-s.axis + up * (big ? 0.62 : 0.20) + s.near * 0.22)
    let life: Float = big ? 16 : 12
    if age < life {
      let u = (age + 1) / (life + 1)
      let open = 1 - (1 - u) * (1 - u)
      let fall = 1 - smooth(u, 0.46, 1)
      forge.crown(
        hit - s.axis * 0.02, out, (0.16 + 0.60 * open) * (0.52 + 0.48 * w), (0.18 + 0.48 * open) * (0.50 + 0.52 * w) * (0.06 + 0.94 * fall),
        lobes: big ? 13 : 9, seed: Float(i) * 1.9 + 0.4, fade: fall, .lava)
      if big && age < 13 {
        // A second, tighter crown stands up inside the first.
        let v = (age + 1) / 14
        forge.crown(hit, out, 0.10 + 0.30 * v, 0.72 * sin(.pi * min(1, v * 0.86 + 0.08)), lobes: 7, seed: 2.2, fade: 1 - smooth(v, 0.6, 1), .honey)
      }
    }
    let span: Float = big ? 20 : 13
    if age < span {
      let u = (age + 0.6) / (span + 0.6)
      ringed(hit - s.axis * (0.10 * u), normalize(s.axis + s.view * 0.45), 0.22 + (0.5 + 0.75 * w) * u * (2 - u), C(1, 0.46, 0.12, 1.4 * (1 - u) * (1 - u)), s, 0.8 + 0.7 * w)
      if big {
        ringed(s.mark + up * 0.10, up, 0.35 + 1.35 * u * (2 - u), C(1, 0.62, 0.20, 1.2 * (1 - u)), s, 1.2)
      }
    }
    if big { turfs(s.mark, age, 24, 1.25, &forge) }
    // Gobs arc out, slap down and sit shining in the grass.
    let count = big ? 19 : 8
    let floor = s.mark.y + 0.035
    for k in 0..<count {
      let q = Float(k) + Float(i) * 7.3
      let time = age - 0.3 * Float(k % 3)
      guard time > 0 else { continue }
      let a = q * 2.39996
      let dir = normalize(-s.axis * (0.25 + 0.45 * sin(q * 1.7)) + s.near * cos(a) + s.axis * (0.55 * sin(a)))
      let speed = (0.030 + 0.026 * abs(sin(q * 3.3))) * (0.7 + 0.45 * w)
      let rise = (0.030 + 0.072 * abs(cos(q * 1.9))) * (0.65 + 0.5 * w)
      let gravity: Float = 0.0088
      let drop = (rise + sqrt(rise * rise + 2 * gravity * (hit.y - floor))) / gravity
      let r = (0.030 + 0.066 * powf(abs(sin(q * 5.7)), 2)) * (0.75 + 0.35 * w)
      let start = hit + dir * 0.16
      let gone = 1 - smooth(f.hit, 44 + 4 * abs(sin(q)), 63)
      if time < drop {
        var p = start + dir * (speed * time)
        p.y += rise * time - 0.5 * gravity * time * time
        let v = dir * speed + up * (rise - gravity * time)
        let fast = length(v)
        forge.marble(p, r * smooth(time, 0, 2) * gone, k % 4 == 1 ? .honey : .lava, turn: simd_quatf(angle: q + time * 0.2, axis: up), heat: 0.4 * (1 - smooth(time, 0, 16)), along: v / fast, pull: 1 + min(0.55, 3.2 * fast), fine: false)
      } else {
        var p = start + dir * (speed * drop)
        p.y = floor - 0.01
        let rest = time - drop
        forge.puddle(p, r * (1.75 + 0.5 * smooth(rest, 0, 3) - 0.25 * smooth(rest, 3, 9)) * gone, q, k % 3 == 0 ? .honey : .lava)
      }
    }
  }

  // MARK: - Swallow

  private func stirred(_ i: Int, _ t: Float, _ s: HungerStage) -> V {
    let k = Float(i)
    let u = smooth(t, 15 + 5 * k, Hunger.merge)
    let hub = cup(t, s)
    let a = k * 2.0944 + 0.5 + 8.6 * u * u
    let r = 0.90 * sin(.pi * min(1, 0.12 + 0.88 * u)) * smooth(u, 0, 0.22)
    let gut = s.body(0.60, 0.05)
    return gut + (hub - gut) * smooth(u, 0.02, 0.86) + (s.axis * cos(a) + s.near * sin(a)) * r
  }
  private func cup(_ t: Float, _ s: HungerStage) -> V {
    let mouth = s.body(0.82, 0.24)
    let above = s.base + s.axis * 0.52 + s.up * (2.00 + 0.035 * sin(t * 0.10)) + s.view * 0.12
    let lift = 0.10 * Hunger.bump(t, Hunger.drop - 12, Hunger.drop - 2, Hunger.drop - 1, Hunger.drop + 5)
    let v = Hunger.ramp(t, Hunger.drop, Hunger.gulp)
    return above + s.up * lift + (mouth - above) * (v * v)
  }

  private mutating func swallow(_ t: Float, _ s: HungerStage, _ forge: inout HungerForge) {
    let up = s.up
    let mint = C(0.30, 1, 0.42, 1)
    let gold = C(1, 0.78, 0.26, 1)
    let ripe = smooth(t, Hunger.merge + 6, 98)
    let brew = HungerForge.Brew.honey.mix(.nectar, ripe)

    // The stores come up again, circling closer as they climb.
    if t < Hunger.merge + 2 {
      for i in 0..<3 {
        let k = Float(i)
        let grow = smooth(t, 16 + 5 * k, 32 + 5 * k)
        let p = stirred(i, t, s)
        let step = stirred(i, t + 0.5, s) - stirred(i, t - 0.5, s)
        let fast = max(0.0001, length(step))
        let turn = simd_quatf(angle: t * 0.08 + k * 2, axis: normalize(up + s.axis * 0.3))
        forge.marble(p, 0.185 * grow, .honey, turn: turn, along: step / fast, pull: 1 + min(0.4, 3 * max(0, fast - 0.03)))
        guard t > 24 + 5 * k else { continue }
        var path = [V](), width = [Float]()
        for j in 0...12 {
          let u = Float(j) / 12
          path.append(stirred(i, t - 12 * u, s))
          width.append(0.105 * grow * powf(1 - u, 1.5) + 0.001)
        }
        forge.tube(path, width, up, .honey, cuts: 7, steps: 2) { 0.30 * (1 - $0) }
      }
    }
    // One great drop, turning from honey to green as it ripens.
    let whole = smooth(t, Hunger.merge - 7, Hunger.merge + 5)
    if whole > 0.02 && t < Hunger.gulp + 1 {
      let p = cup(t, s)
      let fall = Hunger.ramp(t, Hunger.drop, Hunger.gulp)
      let age = t - Hunger.merge
      let ring = age > 0 ? 0.17 * sin(age * 0.52) * exp(-age * 0.07) : 0
      let size = 0.385 * whole * (1 - 0.46 * smooth(fall, 0.62, 1))
      let turn = simd_quatf(angle: t * 0.042, axis: normalize(up + s.near * 0.35))
      forge.marble(
        p, size, brew, turn: turn, heat: 0.5 * Hunger.bump(t, 58, 64, 67, 84) + 0.12 * ripe, along: up,
        pull: 1 + ring + 0.55 * smooth(fall, 0.05, 0.7))
      // A stream of itself runs round it, shedding beads.
      let orbit = smooth(t, 72, 86) * (1 - smooth(t, Hunger.drop - 8, Hunger.drop + 1))
      if orbit > 0.03 {
        let tip = normalize(up + s.near * 0.42 + s.axis * 0.24)
        let x = normalize(cross(tip, s.axis)), y = cross(tip, x)
        for e in 0..<2 {
          var path = [V](), width = [Float]()
          for j in 0...20 {
            let u = Float(j) / 20
            let a = Float(e) * .pi + t * 0.115 - 2.5 * u * orbit
            let r = size * (1.52 + 0.06 * sin(3 * a))
            path.append(p + (x * cos(a) + y * sin(a)) * r + tip * (size * 0.10 * sin(2 * a)))
            width.append(0.052 * orbit * sin(.pi * powf(0.03 + 0.96 * u, 0.55)) + 0.001)
          }
          forge.tube(path, width, tip, .nectar, cuts: 8, steps: 2) { 0.32 * (1 - $0) }
        }
        for k in 0..<7 {
          let q = Float(k)
          let a = q * 0.9 + t * 0.08
          let r = size * (1.85 + 0.12 * sin(q * 2))
          forge.marble(p + (x * cos(a) + y * sin(a)) * r + tip * (0.05 * sin(q * 3 + t * 0.1)), (0.030 + 0.016 * abs(sin(q * 2))) * orbit, .nectar, turn: turn, fine: false)
        }
      }
      if age > 0 && age < 20 {
        let u = age / 20
        ringed(p, normalize(s.view + up * 0.35), 0.40 + 0.80 * u * (2 - u), gold * C(1, 1, 1, 1.3 * (1 - u) * (1 - u)), s)
      }
    }
    // Down in one, with a splash off the lips.
    let gulp = t - Hunger.gulp
    if gulp > -1 {
      if gulp < 17 {
        let u = (gulp + 1) / 18
        forge.crown(
          s.body(0.84, 0.28), normalize(up + s.axis * 0.35 + s.view * 0.12), 0.22 + 0.52 * u * (2 - u),
          0.56 * sin(.pi * min(1, 0.16 + 0.80 * u)), lobes: 10, seed: 0.7, fade: 1 - smooth(u, 0.55, 1), .nectar)
        for k in 0..<12 {
          let q = Float(k) * 2.39996
          let dir = s.axis * cos(q) + s.near * sin(q)
          let time = gulp + 1
          let p = s.body(0.95, 0.28) + dir * (0.16 + 0.040 * time) + up * (0.072 * time - 0.0044 * time * time)
          let v = dir * 0.040 + up * (0.072 - 0.0088 * time)
          forge.marble(p, 0.050 * (1 - smooth(u, 0.6, 1)), .nectar, turn: simd_quatf(angle: q, axis: up), along: normalize(v), pull: 1.4, fine: false)
        }
      }
      // Three hoops ride the swallow down to the ground.
      for k in 0..<2 {
        let u = (gulp - 10 * Float(k)) / 24
        guard u > 0, u < 1 else { continue }
        hoop(s, 0.98 - 0.86 * smooth(u, 0, 1), 0.92 - 0.26 * smooth(u, 0, 0.8), 0.062 * sin(.pi * powf(u, 0.65)), Float(k) * 2 + t * 0.07, .nectar, &forge)
      }
    }
    // Where it lands, the meadow wakes up.
    let bloom = t - Hunger.bloom
    if bloom > -4 {
      for k in 0..<3 {
        let u = (bloom + 4 - 11 * Float(k)) / 34
        guard u > 0, u < 1 else { continue }
        ringed(s.base + up * 0.10, up, 0.35 + 1.15 * u, C(0.36, 1, 0.40, 1.1 * (1 - u)), s, 1.1)
      }
      for k in 0..<15 {
        let q = Float(k)
        let a = q * 2.39996 + 0.4
        let out = s.axis * cos(a) + s.near * sin(a)
        let r = 0.86 + 0.66 * ((q * 0.618).truncatingRemainder(dividingBy: 1))
        let begin = 13 * (r - 0.78) + 2 * sin(q)
        let v = Hunger.ramp(bloom, begin, begin + 15)
        // Overshoot as it springs, then nod.
        let spring = smooth(v, 0, 1) * (1 + 0.28 * sin(.pi * v))
        let fold = 1 - smooth(t, 197 + 3 * abs(sin(q)), 212)
        let nod = 0.12 * sin(t * 0.10 + q)
        forge.flower(
          s.base + out * r, out * (0.65 + nod) + s.near * nod, spring * fold, smooth(bloom, begin + 7, begin + 20) * (0.3 + 0.7 * fold),
          0.105 + 0.035 * abs(sin(q * 2.7)), q, k % 5 < 3 ? .rose : .cream)
      }
      // Two vines of nectar climb the body and drip light on the way.
      let climb = Hunger.ramp(bloom, 0, 34), fade = 1 - smooth(bloom, 32, 56)
      if climb > 0 && fade > 0.02 {
        for e in 0..<2 {
          var path = [V](), width = [Float]()
          let head = smooth(climb, 0, 1), tail = smooth(bloom, 20, 58)
          for j in 0...30 {
            let u = tail + (head - tail) * Float(j) / 30
            let a = Float(e) * .pi + u * 7.4 + bloom * 0.035
            let r = 0.98 - 0.34 * u
            path.append(s.base + (s.axis * cos(a) + s.near * sin(a)) * r + up * (0.10 + 1.55 * u))
            width.append(0.050 * fade * powf(sin(.pi * (0.04 + 0.94 * Float(j) / 30)), 0.6))
          }
          forge.tube(path, width, up, e == 0 ? .nectar : .honey, cuts: 8, steps: 1) { 0.30 * $0 }
        }
      }
      for k in 0..<20 {
        let q = Float(k)
        let u = (bloom - q * 1.7) / 30
        guard u > 0, u < 1 else { continue }
        let a = q * 2.39996 + 1.6 * u
        let r = 0.78 + 0.42 * abs(sin(q * 1.3))
        let p = s.base + (s.axis * cos(a) + s.near * sin(a)) * r + up * (0.15 + 1.65 * u)
        if k % 3 == 0 {
          let long = up * cos(5 * u + q) + s.right * sin(5 * u + q)
          forge.blade(p, long, normalize(cross(long, s.view + s.right * 0.4)), 0.13 * sin(.pi * u), 0.052 * sin(.pi * u), curl: 0.6, k % 2 == 0 ? .rose : .cream, tip: 0.8)
        } else {
          forge.marble(p, 0.042 * sin(.pi * u), k % 3 == 1 ? .nectar : .honey, turn: simd_quatf(angle: q + 3 * u, axis: up), fine: false)
        }
      }
    }
    let wake = Hunger.bump(t, Hunger.bloom - 6, Hunger.bloom + 8, 172, 208)
    let spread = smooth(bloom, 0, 40)
    bend(
      s.axis, C(s.base + up * (0.10 + 0.5 * spread), max(0.80 * wake, 0.6 * Hunger.bump(t, Hunger.gulp, Hunger.gulp + 3, Hunger.gulp + 5, Hunger.gulp + 18))),
      C(s.base + up * 0.1, 0.4 * Hunger.bump(t, 4, 18, 40, 70)))
    if bloom >= 0 {
      illuminate(Impact(source: C(s.base + up * 0.55, min(bloom, 30) + 1), impulse: C(up, 0.85), tint: mint))
    } else if gulp >= 0 {
      illuminate(Impact(source: C(s.body(0.8, 0.3), gulp + 1), impulse: C(-up, 0.45), tint: mint))
    } else {
      illuminate(Impact(tint: mint))
    }
  }
}
