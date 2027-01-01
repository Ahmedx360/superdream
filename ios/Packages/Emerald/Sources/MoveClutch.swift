import simd

// Crush Claw hangs an open gauntlet over the target, shuts it on the HP
// write, wrings it a second time and tears four furrows out of the lawn.
// Fury Swipes is a scuffle on foot: both paws, five rakes, one last cross.
// The game writes HP once for a multi-hit move, so the whole flurry hangs
// off that write. A knockout keeps only the opener and the cross.
private struct Clutch {
  typealias V = BattleInk.V
  let claw, missed, knockout: Bool
  let side, age, h, wait, span: Float

  static let grip: Float = 6
  static let wring: Float = 18
  static let rip: Float = 25
  static let thrown: Float = 28
  static let landing: Float = 42

  init?(_ beat: BattleBeat) {
    switch beat.move.rawValue {
    case "crush claw": claw = true
    case "fury swipes": claw = false
    default: return nil
    }
    side = beat.side
    age = beat.performanceAge
    missed = beat.missed
    knockout = beat.knockout
    h = beat.missed ? -1 : beat.impact
    wait = 1 - smooth(beat.age, 214, 260)
    span = beat.clutchSpan
  }

  // Ticks from the HP write to each rake.
  var rakes: [Float] { knockout ? [6, 17] : [6, 13, 20, 27, 38] }
  var live: Float { 1 - smooth(h, 0, 5) }

  static func arc(_ t: Float, _ a: Float, _ b: Float) -> Float {
    let u = min(1, max(0, (t - a) / (b - a)))
    return 4 * u * (1 - u)
  }
  static func bump(_ t: Float, _ a: Float, _ b: Float, _ c: Float, _ d: Float) -> Float {
    smooth(t, a, b) * (1 - smooth(t, c, d))
  }

  // Local pose: x toward the near sideline, y down the lane.
  func caster() -> Pose {
    var p = claw ? grasp() : (missed ? whiff() : scuffle())
    p.lift = max(p.lift, 0) + MoveSculpt.footing(p)
    return p
  }

  // The body leads what the gauntlet does: reach up, haul down, wring, pull.
  private func grasp() -> Pose {
    let gather = Self.bump(age, 6, 34, 40, 66) * live
    let raise = smooth(age, 44, 104) * wait * live
    let strain = raise * sin((age - 104) * 0.11)
    let slam = Self.bump(h, 1, Self.grip, 13, 20)
    let twist = Self.bump(h, 14, Self.wring, 20, 26)
    let pull = Self.bump(h, 21, Self.rip + 2, 34, 50)
    let hop = Self.arc(h, 1, 8)
    let home = Self.arc(h, 38, 54)
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.12 * gather - 0.10 * raise + 0.06 * slam + 0.12 * twist - 0.34 * pull
    p.position.x = 0.05 * strain + 0.05 * twist
    p.tilt = 0.20 * gather - 0.23 * raise - 0.02 * strain + 0.25 * slam + 0.29 * twist - 0.21 * pull
    p.yaw = -0.16 * raise + 0.12 * slam + 0.36 * twist - 0.42 * pull
    p.action.x = 0.20 * gather + 0.17 * slam + 0.21 * twist + 0.12 * Self.bump(h, 30, 36, 38, 48)
    p.action.y = 0.9 * raise + slam + twist + 0.7 * pull
    p.action.z = 0.05 * strain + 0.09 * twist - 0.11 * pull
    p.lift = 0.09 * Self.arc(age, 38, 60) * live + 0.16 * hop + 0.13 * home
    if missed {
      let pass = Self.arc(age, 60, 104)
      p.tilt += 0.4 * pass
      p.position.y += 0.35 * pass
    }
    return p
  }

  private func whiff() -> Pose {
    var p = approach()
    let run = smooth(age, 58, 74) * (1 - smooth(age, 100, 132))
    let flail = run * sin((age - 58) * 0.42)
    p.position.y += 0.86 * run
    p.position.x += 0.12 * flail
    p.yaw += 0.62 * flail
    p.action.z -= 0.16 * flail
    p.action.y = max(p.action.y, abs(flail))
    p.lift += 0.10 * abs(cos((age - 58) * 0.42)) * run
    return p
  }

  // Two paws dragged through the grass, both sets of claws honed on each
  // other, then a stalk that swaps shoulders on every step.
  private func approach() -> Pose {
    let low = Self.bump(age, 4, 20, 62, 78)
    let scuff = Self.bump(age, 22, 27, 28, 38) - Self.bump(age, 42, 47, 48, 58)
    let hone = Self.bump(age, 74, 82, 100, 112)
    let grind = hone * sin((age - 76) * 0.42)
    let near = smooth(age, 108, 164) * wait
    let bank = sin((age - 108) * 0.112) * near
    var p = Pose(position: .zero, yaw: 0)
    p.position.y = -0.13 * low + 0.05 * abs(scuff) + 0.48 * near + 0.03 * abs(bank)
    p.position.x = 0.13 * bank
    p.tilt = 0.17 * low - 0.13 * hone + 0.07 * near
    p.yaw = 0.27 * scuff + 0.10 * grind + 0.24 * bank
    p.action.x = 0.15 * low + 0.05 * abs(grind) + 0.08 * near * (1 - abs(bank))
    p.action.y = abs(scuff) + 0.8 * hone + 0.55 * near
    p.action.z = 0.07 * scuff - 0.09 * bank
    p.lift = 0.05 * hone + 0.085 * abs(bank) * near
    return p
  }

  private func scuffle() -> Pose {
    let set = approach()
    let hits = rakes, last = hits[hits.count - 1]
    let away = smooth(h, last + 7, last + 21)
    var p = Pose(position: .zero, yaw: 0)
    // Whichever way the body faced on the write, it leaves from there.
    p.position = set.position * live
    p.yaw = set.yaw * live
    p.tilt = set.tilt * live
    p.action = set.action * live
    p.lift = set.lift * live
    let on = (1 - live) * (1 - away)
    var reach: Float = 0.80, sway: Float = 0, turn: Float = 0, hop: Float = 0
    var dip: Float = 0, swing: Float = 0
    for (i, at) in hits.enumerated() {
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      if i == hits.count - 1 {
        // Gather, leap, and bring both paws down together.
        let load = Self.bump(h, at - 7, at - 4, at - 3, at)
        let hit = Self.bump(h, at - 1, at + 1, at + 4, at + 10)
        reach += -0.22 * load + 0.24 * hit
        dip += -0.34 * load + 0.34 * hit
        hop += 0.36 * Self.arc(h, at - 6, at + 1)
        swing += hit + 0.6 * load
      } else {
        let hit = Self.bump(h, at - 4, at, at + 1, at + 5)
        sway += 0.23 * hand * hit
        turn -= 0.52 * hand * hit
        hop += 0.12 * Self.arc(h, at - 5, at + 1)
        dip += 0.09 * hit
        reach += 0.11 * hit + 0.03 * smooth(h, at - 4, at)
        swing += hit
      }
    }
    p.position.y += reach * on
    p.position.x += sway * on
    p.yaw += turn * on
    p.tilt += dip * on - 0.13 * Self.arc(h, last + 7, last + 21)
    p.action.x += (0.05 * swing + 0.17 * Self.bump(h, last, last + 2, last + 3, last + 9)) * on
    p.action.x += 0.16 * Self.bump(h, last + 18, last + 21, last + 22, last + 29)
    p.action.y += swing * on
    p.action.z -= 0.30 * turn * on
    p.lift += hop * on + 0.27 * Self.arc(h, last + 7, last + 21) + 0.10 * Self.arc(h, 0, 6)
    return p
  }

  func receiver(_ h: Float) -> Pose {
    var p = Pose(position: .zero, yaw: 0)
    guard h > 0 else { return p }
    if claw { clenched(h, &p) } else { mauled(h, &p) }
    p.lift = max(p.lift, 0) + MoveSculpt.footing(p)
    if knockout {
      p.flash += smooth(h, 40, 66)
      p.lift += 0.55 * smooth(h, 42, 82)
      p.scale *= 1 - smooth(h, 56, 82)
    }
    return p
  }

  private func clenched(_ h: Float, _ p: inout Pose) {
    // Pinched taller than it is wide, shaken, then thrown out of the hand.
    let bite = Self.bump(h, Self.grip - 1, Self.grip + 1, Self.thrown - 3, Self.thrown)
    let shock = Self.bump(h, Self.grip - 1, Self.grip + 1, Self.grip + 2, Self.grip + 8)
    let crunch = Self.bump(h, Self.wring - 2, Self.wring, Self.wring + 2, Self.rip + 2)
    let shake = bite * sin(h * 1.9) * (0.4 + crunch)
    let u = min(1, max(0, (h - Self.rip) / (Self.landing - Self.rip)))
    let air = 4 * u * (1 - u)
    let flop = Self.bump(h, Self.landing - 2, Self.landing, Self.landing + 3, Self.landing + 8)
    let back = smooth(h, 50, 64)
    let out = u * (2 - u) * (1 - back)
    p.position.y = -0.62 * out + 0.02 * shake
    p.position.x = 0.10 * out
    p.lift = 0.10 * bite + 0.05 * crunch + 0.56 * air + 0.13 * Self.arc(h, 50, 64)
    p.tilt = -0.07 * bite + 0.10 * shock - 0.46 * air + 0.17 * flop
    p.yaw = 0.07 * shake + 0.66 * u * (1 - back)
    p.action.x = -0.11 * bite - 0.12 * crunch + 0.10 * shock + 0.26 * flop
    p.action.z = 0.05 * shake - 0.24 * air
    p.flash = 0.40 * shock + 0.46 * crunch
  }

  private func mauled(_ h: Float, _ p: inout Pose) {
    let hits = rakes, last = hits[hits.count - 1]
    let home = smooth(h, last + 15, last + 27)
    for (i, at) in hits.enumerated() {
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      if i < hits.count - 1 {
        let jolt = Self.bump(h, at - 0.5, at + 1.5, at + 2, at + 7)
        p.yaw += 0.36 * hand * jolt
        p.position.x -= 0.10 * hand * jolt
        p.position.y -= 0.055 * smooth(h, at, at + 4) * (1 - home) + 0.05 * jolt
        p.tilt -= 0.12 * jolt
        p.action.x += 0.10 * jolt
        p.action.z += 0.13 * hand * jolt
        p.lift += 0.055 * jolt
        p.flash += 0.26 * Self.bump(h, at - 0.5, at + 0.5, at + 1, at + 5)
      } else {
        let u = min(1, max(0, (h - at) / 12))
        let air = 4 * u * (1 - u)
        let flop = Self.bump(h, at + 10, at + 12, at + 13, at + 18)
        p.position.y -= 0.50 * u * (2 - u) * (1 - home)
        p.tilt += -0.40 * air + 0.15 * flop
        p.yaw -= 0.30 * air
        p.lift += 0.36 * air + 0.11 * Self.arc(h, at + 15, at + 27)
        p.action.x += 0.25 * flop + 0.14 * Self.bump(h, at - 0.5, at + 1, at + 1.5, at + 4)
        p.flash += 0.5 * Self.bump(h, at - 0.5, at + 1, at + 2, at + 8)
      }
    }
  }
}

extension BattleBeat {
  // Ticks of recovery after the HP write.
  var clutchSpan: Float { 68 }

  func poseClutch(_ p: inout Pose, forward: V2, casting: Bool) -> Bool {
    guard let m = Clutch(self) else { return false }
    if missed && !casting { return true }  // BattleBeat.apply owns the dodge.
    let d = casting ? m.caster() : m.receiver(m.h)
    let lane = casting ? forward : -forward
    let near = V2(-lane.y, lane.x) * side
    p.position += lane * d.position.y * (casting ? 1 : -1) + near * d.position.x
    p.lift += d.lift
    p.tilt += d.tilt
    p.yaw += d.yaw * side
    p.action += d.action * SIMD4<Float>(1, 1, side, 1)
    p.scale *= d.scale
    p.flash += d.flash
    return true
  }
}

// Everything solid goes through one far-to-near list, because ink tests the
// meadow's depth without writing its own. Forms carry a dark back-shell so
// they keep the same drawn outline as the creatures.
private struct Forge {
  typealias V = BattleInk.V
  typealias C = BattleInk.C
  typealias Vertex = BattleInk.Vertex
  struct Dye {
    var rgb: V
    var gloss: Float = 0
    var glow: Float = 0
    var alpha: Float = 1
  }
  private struct Face {
    let a, b, c: Vertex
    let depth: Float
  }
  static let soil = V(0.17, 0.078, 0.034)
  static let loam = V(0.40, 0.205, 0.092)
  static let grass = V(0.16, 0.36, 0.035)
  static let lime = V(0.55, 0.80, 0.115)
  static let sun = normalize(V(9, 19, -10))

  let view: V
  private let key, half: V
  private var faces = [Face]()

  init(_ view: V) {
    self.view = view
    key = normalize(Self.sun + view * 0.55)
    half = normalize(key + view)
    faces.reserveCapacity(6000)
  }

  mutating func add(_ a: V, _ b: V, _ c: V, _ x: C, _ y: C, _ z: C, push: Float = 0) {
    guard max(x.w, y.w, z.w) > 0.004 else { return }
    faces.append(
      Face(
        a: Vertex(position: a, color: x), b: Vertex(position: b, color: y),
        c: Vertex(position: c, color: z), depth: dot(view, a + b + c) + push))
  }
  mutating func paint(_ ink: inout BattleInk) {
    faces.sort { $0.depth < $1.depth }
    ink.vertices.reserveCapacity(ink.vertices.count + 3 * faces.count)
    for f in faces {
      ink.vertices.append(f.a)
      ink.vertices.append(f.b)
      ink.vertices.append(f.c)
    }
    faces.removeAll(keepingCapacity: true)
  }

  func lit(_ n: V, _ d: Dye) -> C {
    let wrap = smooth(0.5 + 0.5 * dot(n, key), 0.16, 0.95)
    let facing = max(0, dot(n, view))
    let edge = (1 - facing) * (1 - facing) * (1 - facing)
    let cool = V(0.72, 0.80, 1.06), warm = V(1.10, 1.02, 0.90)
    var c = d.rgb * (cool * (0.26 * (1 - wrap)) + warm * (0.24 + 0.86 * wrap))
    c += (V(0.62, 0.70, 0.62) * 0.22 + d.rgb * 0.35) * (edge * smooth(n.y, -0.5, 0.7))
    let shine = max(0, dot(n, half))
    c += V(1, 0.95, 0.84) * (d.gloss * (0.8 * smooth(shine, 0.965, 0.995) + 0.16 * smooth(shine, 0.78, 1)))
    c = c * (1 - d.glow) + d.rgb * d.glow
    return C(simd_min(c, V(repeating: 1)), d.alpha)
  }

  // Sweep a closed section along a path. `cut` returns the section's local
  // half extents for a fraction and an angle, `dye` its paint.
  mutating func loft(
    _ path: [V], _ hint: V, _ sides: Int, outline: Float = 0.011, push: Float = 0,
    _ cut: (Float, Float) -> V2, _ dye: (Float, Float) -> Dye
  ) {
    let last = path.count - 1
    guard last > 1 else { return }
    var grid = [[V]](), spine = [V]()
    var across = hint
    for i in 0...last {
      let run = path[min(last, i + 1)] - path[max(0, i - 1)]
      let t = length_squared(run) > 1e-12 ? normalize(run) : spine.last ?? V(0, 1, 0)
      let flat = across - t * dot(across, t)
      let x = length_squared(flat) > 1e-9 ? normalize(flat) : across
      let y = cross(t, x)
      across = x
      spine.append(t)
      let f = Float(i) / Float(last)
      grid.append((0..<sides).map { j in
        let a = 2 * Float.pi * Float(j) / Float(sides)
        let r = cut(f, a)
        return path[i] + x * (r.x * cos(a)) + y * (r.y * sin(a))
      })
    }
    var normal = grid, color = [[C]](), shell = [[(V, C)]]()
    for i in 0...last {
      let f = Float(i) / Float(last)
      for j in 0..<sides {
        let u = grid[i][(j + 1) % sides] - grid[i][(j + sides - 1) % sides]
        let v = grid[min(last, i + 1)][j] - grid[max(0, i - 1)][j]
        var n = cross(u, v)
        let out = grid[i][j] - path[i]
        if length_squared(n) < 1e-14 { n = length_squared(out) > 1e-12 ? out : spine[i] * (i == 0 ? -1 : 1) }
        n = normalize(n)
        // Section winds the same way round everywhere.
        normal[i][j] = dot(n, out) < 0 && length_squared(out) > 1e-10 ? -n : n
      }
      let row = (0..<sides).map { dye(f, 2 * Float.pi * Float($0) / Float(sides)) }
      color.append((0..<sides).map { lit(normal[i][$0], row[$0]) })
      if outline > 0 {
        shell.append((0..<sides).map {
          (grid[i][$0] + normal[i][$0] * outline, C(row[$0].rgb * 0.10, color[i][$0].w * color[i][$0].w))
        })
      }
    }
    for i in 0..<last {
      for j in 0..<sides {
        let k = (j + 1) % sides
        let a = grid[i][j], b = grid[i][k], c = grid[i + 1][k], d = grid[i + 1][j]
        let n = cross(c - a, d - b)
        let away = normal[i][j] + normal[i][k] + normal[i + 1][k] + normal[i + 1][j]
        if dot(n, view) * dot(n, away) > 0 {
          add(a, b, c, color[i][j], color[i][k], color[i + 1][k], push: push)
          add(a, c, d, color[i][j], color[i + 1][k], color[i + 1][j], push: push)
        } else if outline > 0 {
          let (p, w) = shell[i][j], (q, x) = shell[i][k]
          let (r, y) = shell[i + 1][k], (s, z) = shell[i + 1][j]
          add(p, q, r, w, x, y, push: push - 0.04)
          add(p, r, s, w, y, z, push: push - 0.04)
        }
      }
    }
  }

  // A hooked horn: smoked root, growth rings, a polished ivory point.
  mutating func horn(
    _ path: [V], _ hint: V, _ width: Float, _ sides: Int, push: Float = 0,
    fade: (Float) -> Float = { _ in 1 }, heat: Float = 0
  ) {
    loft(path, hint, sides, outline: 0.009, push: push) { f, a in
      let taper = powf(max(0, 1 - f), 0.72) * (0.86 + 0.20 * sin(.pi * min(1, f * 1.9)))
      let ring = 1 + 0.028 * sin(f * 44) * (1 - f)
      return V2(0.80, 1.12) * (width * taper * ring)
    } _: { f, a in
      let ring = 0.5 + 0.5 * sin(f * 44 + 0.5 * sin(a * 2))
      let grain = 0.5 + 0.5 * sin(a * 6 + 3 * sin(f * 5))
      let root = V(0.075, 0.036, 0.026), bone = V(0.74, 0.55, 0.33), tip = V(0.97, 0.91, 0.76)
      var c = root + (bone - root) * smooth(f + 0.05 * grain, 0.05, 0.36)
      c += (tip - c) * smooth(f, 0.36, 0.86)
      c *= 1 - 0.20 * ring * (1 - smooth(f, 0.45, 0.8)) - 0.05 * grain
      c += (V(1, 0.62, 0.20) - c) * (heat * (0.9 - 0.4 * f))
      return Dye(rgb: c, gloss: 0.55 + 0.35 * f, glow: 0.6 * heat, alpha: fade(f))
    }
  }

  mutating func blade(_ p: V, _ along: V, _ across: V, _ tone: Float, _ alpha: Float) {
    let w = across * (0.12 * length(along) / max(0.0001, length(across)))
    let mid = p + along * 0.55
    let a = C(Self.grass * (0.62 * tone), alpha), b = C(Self.lime * (0.60 * tone), alpha)
    let c = C(Self.lime * tone, alpha)
    add(p - w, p + w, mid + w * 0.8, a, a, b)
    add(p - w, mid + w * 0.8, mid - w * 0.8, a, b, b)
    add(mid - w * 0.8, mid + w * 0.8, p + along, b, b, c)
  }

  // A torn divot: roots below, sward on top.
  mutating func clod(_ p: V, _ x: V, _ y: V, _ z: V, _ seed: Float, _ alpha: Float) {
    let n = 6
    var top = [V](), low = [V]()
    for i in 0..<n {
      let a = Float(i) * 2 * .pi / Float(n)
      let r = 0.80 + 0.27 * sin(seed * 3.1 + Float(i) * 2.3)
      let ray = x * (cos(a) * r) + z * (sin(a) * r)
      top.append(p + ray + y * 0.38)
      low.append(p + ray * 0.66 - y * (0.28 + 0.2 * sin(seed + Float(i) * 4)))
    }
    func tri(_ a: V, _ b: V, _ c: V, _ s: V, _ t: V) {
      facet(p, a, b, c, Dye(rgb: s, alpha: alpha), Dye(rgb: t, alpha: alpha))
    }
    let tip = p - y * 0.8, crown = p + y * 0.56
    for i in 0..<n {
      let j = (i + 1) % n
      let k = 0.85 + 0.28 * sin(seed * 5 + Float(i) * 1.9)
      tri(top[i], top[j], crown, Self.grass * k, Self.lime * 0.7)
      tri(top[i], top[j], low[i], Self.soil * k, Self.loam)
      tri(top[j], low[j], low[i], Self.loam * k, Self.loam)
      tri(low[i], low[j], tip, Self.loam * k, Self.soil)
      blade(top[i] * 0.8 + crown * 0.2, y * 0.75 + (top[i] - p) * 0.25, x + z * sin(seed + Float(i)), 0.9, alpha)
    }
  }

  // One outward face of a small closed solid around p.
  mutating func facet(_ p: V, _ a: V, _ b: V, _ c: V, _ s: Dye, _ t: Dye) {
    var n = cross(b - a, c - a)
    guard length_squared(n) > 1e-15 else { return }
    n = normalize(n)
    if dot(n, (a + b + c) / 3 - p) < 0 { n = -n }
    guard dot(n, view) > 0 else { return }
    add(a, b, c, lit(n, s), lit(n, s), lit(n, t))
  }

  // A chip with a cutting edge, for broken guard and broken slashes.
  mutating func chip(_ p: V, _ x: V, _ y: V, _ z: V, _ core: Dye, _ rim: Dye) {
    let a = p + x, b = p - x * 0.72, c = p + z * 0.62 + x * 0.12, d = p - z * 0.48 - x * 0.2
    let hi = p + y * 0.34 + x * 0.1, lo = p - y * 0.34
    for (m, n) in [(a, c), (c, b), (b, d), (d, a)] {
      facet(p, m, n, hi, rim, core)
      facet(p, m, n, lo, rim, core)
    }
  }

  mutating func divots(
    _ from: V, _ drive: V, _ t: Float, _ force: Float, count: Int, spread: Float, fade: Float,
    seed: Float
  ) {
    guard t > 0, fade > 0 else { return }
    let up = V(0, 1, 0), g: Float = 0.0145
    for i in 0..<count {
      let k = Float(i) + seed
      let a = k * 2.39996
      let time = t - 0.45 * Float(i % 4)
      guard time > 0 else { continue }
      let ray = normalize(V(cos(a), 0, sin(a)) * spread + drive)
      let vy = (0.075 + 0.07 * abs(sin(k * 3.7))) * force
      let vx = (0.030 + 0.045 * abs(cos(k * 5.3))) * force
      let land = 2 * vy / g, hop = 0.6 * land
      let s = min(time, land), u = min(1, max(0, (time - land) / hop))
      let y = max(0, s * (vy - 0.5 * g * s)) + 0.03 * force * 4 * u * (1 - u)
      let size = (0.034 + 0.052 * abs(sin(k * 7.9))) * force * smooth(time, 0, 2) * fade
      guard size > 0.003 else { continue }
      let spin = k + 0.22 * (s + 0.5 * hop * u) * (0.6 + abs(cos(k)))
      let y1 = up * cos(spin) + ray * sin(spin), x1 = ray * cos(spin) - up * sin(spin)
      let across = cross(up, ray)
      let p = from + ray * (0.08 + vx * (s + 0.4 * hop * u)) + up * (y + 0.6 * size)
      if i % 3 == 2 {
        blade(p, y1 * (size * 2.3), across * cos(spin) + x1 * sin(spin), 1.05, 1)
      } else {
        clod(p, x1 * size, y1 * size, across * size, k, 1)
      }
    }
  }
}

extension BattleInk {
  mutating func drawClutch(
    _ beat: BattleBeat, root: V, target: V, view: V, right: V, vertical: V, axis: V
  ) -> Bool {
    guard let m = Clutch(beat) else { return false }
    guard !beat.missed else { return true }
    let up = V(0, 1, 0)
    let near = cross(axis, up) * m.side
    // Undo both live poses to find the marks on the lawn.
    let c = m.caster(), r = m.receiver(m.h)
    let base = root - axis * c.position.y - near * c.position.x - up * (c.lift - 0.004)
    let yaw = (axis.x > 0 ? Float(-0.927) : 2.215) + r.yaw * m.side
    let lean = V(sin(yaw), 0, cos(yaw)) * (0.52 * r.scale * sin(r.tilt))
    let foot = target - lean + axis * r.position.y - near * r.position.x
    let mark = V(foot.x, base.y, foot.z)
    if m.claw {
      gauntlet(m, base, mark, axis, near, view)
    } else {
      flurry(m, base, root, mark, axis, near, view, right, vertical)
    }
    return true
  }

  // Dirt hangs low and thins out. Brush 11 is the soft, self-shadowed puff.
  private mutating func haze(
    _ p: V, _ drive: V, _ view: V, _ t: Float, _ force: Float, count: Int, seed: Float
  ) {
    guard t > 0, t < 24 else { return }
    let r = normalize(cross(V(0, 1, 0), view)), v = cross(view, r)
    for i in 0..<count {
      let k = Float(i) + seed
      let u = min(1, t / (17 + 6 * sin(k * 5)))
      let out = u * (2 - u)
      let ray = V(cos(k * 2.4), 0.12, sin(k * 2.4)) + drive
      let size = (0.10 + 0.22 * out) * force * (0.8 + 0.3 * sin(k * 7))
      let power = 0.42 * smooth(u, 0, 0.14) * (1 - smooth(u, 0.35, 1))
      sculptPuff(
        p + ray * (0.12 + 0.55 * out * force) + V(0, 0.5 * size, 0), r, v, size,
        V(0.70, 0.53, 0.34), power, k * 1.7 + 0.04 * t)
    }
  }

  // Trench, rolled shoulders and combed grass, cut from a to b.
  private mutating func furrow(
    _ a: V, _ b: V, _ from: Float, _ to: Float, _ wide: Float, _ alpha: Float, _ seed: Float,
    _ forge: inout Forge
  ) {
    guard to - from > 0.02, alpha > 0.004 else { return }
    let up = V(0, 1, 0)
    let run = b - a
    let across = normalize(cross(up, run))
    let steps = 18
    // Offset in widths, height, tone, coverage.
    let form: [(Float, Float, V, Float)] = [
      (-1.75, 0.004, Forge.grass, 0), (-1.28, 0.42, Forge.loam * 0.95 + Forge.grass * 0.25, 1),
      (-0.86, 0.62, Forge.loam * 1.25, 1), (-0.46, 0.05, Forge.soil * 0.75, 1),
      (0, 0, Forge.soil * 0.34, 1), (0.46, 0.05, Forge.soil * 0.75, 1),
      (0.86, 0.62, Forge.loam * 1.25, 1), (1.28, 0.42, Forge.loam * 0.95 + Forge.grass * 0.25, 1),
      (1.75, 0.004, Forge.grass, 0),
    ]
    func row(_ i: Int) -> [Vertex] {
      let f = Float(i) / Float(steps)
      let s = from + (to - from) * f
      let taper = powf(max(0, sin(.pi * min(1, max(0, 0.03 + 0.94 * f)))), 0.55)
      let w = wide * taper * (1 + 0.12 * sin(s * 23 + seed))
      let c = a + run * s + across * (0.018 * sin(s * 9 + seed * 2)) + up * 0.012
      return form.enumerated().map { q, k in
        let rough = 1 + 0.20 * sin(s * 41 + Float(q) * 2.7 + seed)
        let slope = q < 4 ? -across : across
        let n = normalize(up + slope * (q == 4 ? 0 : (q == 3 || q == 5 ? -0.9 : 0.5)))
        let key = 0.45 + 0.75 * max(0, dot(n, Forge.sun))
        return Vertex(
          position: c + across * (k.0 * w) + up * (k.1 * w * rough),
          color: C(k.2 * (key * rough), k.3 * alpha * min(1, taper * 1.6)))
      }
    }
    var last = row(0)
    for i in 1...steps {
      let next = row(i)
      for q in 0..<(form.count - 1) {
        vertices.append(contentsOf: [last[q], last[q + 1], next[q + 1], next[q + 1], next[q], last[q]])
      }
      last = next
    }
    let count = Int(46 * (to - from) * length(run))
    for i in 0..<max(0, count) {
      let k = Float(i) + seed * 13
      let f = (Float(i) + 0.5) / Float(count)
      let s = from + (to - from) * f
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      let w = wide * powf(max(0, sin(.pi * f)), 0.55)
      let p = a + run * s + across * (hand * w * (1.22 + 0.2 * sin(k * 3))) + up * (0.3 * w)
      let rise = across * (hand * (0.7 + 0.3 * sin(k * 5))) + up * 0.9 + normalize(run) * (0.35 * sin(k * 2.1))
      forge.blade(p, rise * (0.070 + 0.035 * sin(k * 1.7)), run, 0.78 + 0.25 * sin(k * 2.7), alpha)
    }
  }

  // Quick spokes of hot grit out of a point.
  private mutating func grit(
    _ p: V, _ drive: V, _ view: V, _ t: Float, _ force: Float, count: Int, seed: Float, _ hue: V
  ) {
    guard t >= 0, t < 15 else { return }
    for i in 0..<count {
      let k = Float(i) + seed
      let life = 9 + 6 * abs(sin(k * 3.1))
      guard t < life else { continue }
      let u = t / life
      let y = 1 - 2 * (Float(i) + 0.5) / Float(count)
      let ring = sqrt(max(0, 1 - y * y))
      let ray = normalize(V(ring * cos(k * 2.4), y, ring * sin(k * 2.4)) + drive * 0.7)
      let speed = (0.55 + 0.45 * abs(cos(k * 4.7))) * force
      func at(_ u: Float) -> V { p + ray * (speed * u * (2 - u)) - V(0, 0.34 * u * u, 0) }
      let head = at(u), tail = at(max(0, u - 0.17))
      guard head.y > 0.03 else { continue }
      let n = cross(head - tail, view)
      guard length_squared(n) > 1e-9 else { continue }
      let w = normalize(n) * (0.034 * (1 - 0.7 * u))
      strip([tail, head], [w, w], C(hue, 1 - smooth(u, 0.4, 1)), 2)
    }
  }

  // MARK: Crush Claw

  private mutating func gauntlet(
    _ m: Clutch, _ base: V, _ mark: V, _ axis: V, _ near: V, _ view: V
  ) {
    let up = V(0, 1, 0)
    let h = m.h, age = m.age
    let grip = Clutch.grip, wring = Clutch.wring, rip = Clutch.rip
    var forge = Forge(view)
    let brass = C(1, 0.55, 0.17, 1)

    // One plate at a time on the way in, wrist first on the way out.
    let made = max(smooth(age, 48, 118) * m.wait, smooth(h, 0, 4))
    let gone = smooth(h, 41, 58)
    let heal = 1 - smooth(h, m.span - 11, m.span - 2)
    let drop = smooth(h, 0, grip - 1)
    let bite = smooth(h, grip - 3, grip)
    let crunch = Clutch.bump(h, wring - 3, wring, rip - 2, rip + 1)
    let ease = Clutch.bump(h, grip + 4, wring - 4, wring - 3, wring - 1)
    let rake = smooth(h, rip - 2, rip + 8)
    let lift = smooth(h, rip + 8, rip + 26)
    let hold = smooth(h, grip, grip + 1) * (1 - smooth(h, rip - 2, rip))

    // Turn the hand three quarters on, so the thumb closes across the front.
    let heading = normalize(axis * 0.80 - near * 0.60)
    let beside = normalize(near * 0.80 + axis * 0.60)
    var fronts = [C.zero, C.zero, C.zero]
    let point = mark + up * 0.44 - axis * 0.1 + view * 0.22
    if h >= grip {
      let second = h >= wring - 1
      let t = second ? h - wring + 1 : h - grip
      let impulse = h >= rip ? normalize(axis + up * 0.5) : normalize(-up + axis * 0.2)
      illuminate(
        Impact(source: C(point, t + 1), impulse: C(impulse, second ? 0.94 : 0.66), tint: brass))
      let out = smooth(t, 0, 16)
      fronts[0] = C(mark + axis * (1.3 * out), 1 - out)
      fronts[1] = C(mark - axis * (1.2 * out), 1 - out)
      fronts[2] = C(mark - axis * (0.5 * rake), 0.7 * Clutch.bump(h, rip - 2, rip, rip + 8, rip + 20))
    } else {
      let brace = Clutch.bump(age, 14, 34, 40, 62) * m.live
      fronts[0] = C(base, 0.4 * brace)
      fronts[2] = C(mark, 0.5 * Clutch.arc(h, 0, grip))
      illuminate(Impact(tint: brass))
    }
    if fronts.contains(where: { $0.w > 0 }) { bend(axis, fronts[0], fronts[1], fronts[2]) }

    // Shadow of the hand on the lawn, tightening as it falls.
    let shade = 0.50 * made * (1 - lift) * (1 - gone)
    if shade > 0.004 {
      let wide = 0.86 - 0.30 * drop
      let c = mark - heading * (0.42 * rake) + up * 0.014
      let core = C(0.016, 0.020, 0.026, shade * (0.55 + 0.45 * drop)), clear = C(0.016, 0.020, 0.026, 0)
      for i in 0..<36 {
        func rim(_ i: Int) -> V {
          let a = Float(i) * .pi / 18
          return (heading * cos(a) + beside * (0.86 * sin(a))) * (wide * (1 + 0.10 * cos(5 * a)))
        }
        let p = rim(i), q = rim(i + 1)
        quad(c, c, c + q * 0.5, c + p * 0.5, core, core)
        quad(c + p * 0.5, c + q * 0.5, c + q, c + p, core, clear)
      }
    }

    // Finger tips decide where the furrows lie. Same layout as the hand.
    let size: Float = 1.10
    let angles: [Float] = [-1.02, -0.35, 0.33, 1.00]
    if h > rip - 2, heal > 0 {
      for (i, a) in angles.enumerated() {
        let k = Float(i)
        let lane = beside * (sin(a) * 0.56 * size)
        let start = mark + lane + heading * (0.46 * cos(a) + 0.13)
        let end = mark + lane * 1.10 - heading * (0.80 + 0.10 * sin(k * 2.3))
        let cut = smooth(h, rip - 2 + 0.4 * k, rip + 7 + 0.4 * k)
        furrow(start, end, 0, max(0.03, cut), 0.074, heal, k * 3 + 1, &forge)
        let head = start + (end - start) * cut
        forge.divots(
          head, -heading * 0.7 + up * 0.2, h - rip - 1 - k, 0.92, count: 9, spread: 0.8,
          fade: heal, seed: 20 * k)
      }
    }
    // Pocks where the points went in.
    forge.divots(mark, .zero, h - grip, 0.72, count: 15, spread: 1, fade: heal, seed: 90)

    // The hand itself.
    if made > 0.01, gone < 0.99 {
      let idle = made * (1 - drop)
      let hover = 1.86 + 0.05 * sin(age * 0.06) + 0.12 * (1 - m.wait)
      let low = 1.14 - 0.10 * crunch + 0.03 * ease
      let high = hover + 0.10 * Clutch.arc(h, 0, 3)
      let height = high + (low - high) * drop - 0.13 * rake * (1 - lift) + 1.15 * lift
      let shake = hold * 0.013 * sin(h * 2.1) + crunch * 0.012 * sin(h * 3.3)
      let at = mark + up * (height * size) + heading * (0.10 * drop - 0.80 * rake + shake) + beside * shake
      // Lean the wrist ahead of the pull so the points trail through the soil.
      let pitch = 0.10 * idle - 0.34 * rake * (1 - lift) + 0.10 * crunch - 0.26 * lift
      let twist = -0.30 * idle + 0.13 * crunch * sin(h * 1.4) + 0.16 * ease
      let turn = simd_quatf(angle: pitch, axis: normalize(cross(up, heading))) * simd_quatf(angle: twist, axis: up)
      let e = turn.act(heading), n = turn.act(beside), u = turn.act(up)
      let burnt = V(1, 0.50, 0.12)
      // q runs from the forearm (0) to the points (1).
      func veil(_ q: Float, _ a: Float) -> (Float, Float) {
        let grain = 0.05 * sin(q * 37 + a * 3) + 0.04 * sin(q * 61 - a * 5)
        let front = made * 1.32 - 0.02
        let grow = smooth(front - q + grain, 0, 0.17)
        let shed = smooth(q - 1.32 * gone + grain + 0.05, 0, 0.17)
        let x = gone > 0 ? min(grow, shed) : grow
        return (x, 4 * x * (1 - x))
      }
      func plate(_ c: V, _ gloss: Float, _ q: Float, _ a: Float) -> Forge.Dye {
        let (alpha, burn) = veil(q, a)
        return Forge.Dye(rgb: c + (burnt - c) * burn, gloss: gloss, glow: 0.8 * burn, alpha: alpha)
      }
      let lacquer = V(0.36, 0.026, 0.024), ridge = V(0.70, 0.085, 0.045), seam = V(0.055, 0.016, 0.020)
      let gilt = V(0.80, 0.46, 0.13)
      func enamel(_ f: Float, _ dorsal: Float, _ q: Float, _ a: Float) -> Forge.Dye {
        var c = lacquer + (ridge - lacquer) * smooth(dorsal, 0.15, 0.95)
        c *= 0.88 + 0.12 * sin(a * 9 + f * 17)
        c += (seam - c) * max(1 - smooth(f, 0.02, 0.16), smooth(f, 0.95, 1))
        let band = Clutch.bump(f, 0.78, 0.81, 0.89, 0.92)
        c += (gilt - c) * band
        return plate(c, 0.42 + 0.4 * band, q, a)
      }

      // Forearm: a narrow wrist under a heavy cuff, scaled above it.
      let top: Float = 1.0
      func bone(_ f: Float) -> V {
        at + u * ((top - f * (top + 0.10)) * size) - e * ((0.20 * f * (1 - f) + 0.10 * (1 - f)) * size)
      }
      forge.loft((0...34).map { bone(Float($0) / 34) }, e, 20) { f, a in
        let row = f * 9, step = row - floorf(row)
        let scale = f < 0.60 ? 0.017 * step : 0
        let cuff = 0.055 * Clutch.bump(f, 0.57, 0.61, 0.66, 0.70)
        let body = 0.20 - 0.055 * smooth(f, 0.1, 0.6) + 0.20 * smooth(f, 0.66, 0.87)
        let close = sqrt(max(0, 1 - powf(max(0, (f - 0.80) / 0.20), 2)))
        let knurl = f < 0.57 ? 0.010 * cos(5 * a + (Int(row) % 2 == 0 ? 0 : .pi)) : 0
        let r = (body + scale + cuff + knurl) * close * size
        return V2(r * 0.92, r * 1.12)
      } _: { f, a in
        let row = f * 9, step = row - floorf(row)
        let scute = 0.5 + 0.5 * cos(5 * a + (Int(row) % 2 == 0 ? 0 : .pi))
        let sleeve = 1 - smooth(f, 0.54, 0.58)
        let deep = V(0.15, 0.020, 0.022)
        var c = deep + (lacquer - deep) * (0.25 + 0.75 * step * scute)
        c += (lacquer + (ridge - lacquer) * (0.35 + 0.3 * smooth(f, 0.70, 0.86)) - c) * (1 - sleeve)
        let cuff = Clutch.bump(f, 0.565, 0.60, 0.665, 0.70)
        c += (gilt * (0.72 + 0.16 * cos(10 * a)) - c) * cuff
        c += (seam - c) * Clutch.bump(f, 0.68, 0.70, 0.705, 0.74)
        var d = plate(c, 0.30 + 0.45 * cuff, 0.42 * f, a)
        d.alpha *= smooth(f + 0.03 * sin(a * 5), 0.02, 0.26)
        return d
      }
      // A crest of spurs down the outer edge.
      for i in 0..<3 {
        let f = 0.20 + 0.13 * Float(i)
        let from = bone(f) - e * (0.15 * size)
        let long = (0.26 - 0.04 * Float(i)) * size
        let path = (0...7).map { s -> V in
          let q = Float(s) / 7
          return from - e * (long * 0.8 * q) + u * (long * (0.15 * q + 0.75 * q * q))
        }
        forge.horn(path, n, 0.052 * size, 9, fade: { _ in veil(0.42 * f, f).0 * smooth(f, 0.04, 0.26) })
      }

      let clench = -0.24 * Clutch.arc(h, 0, grip) * (1 - bite) + bite + 0.17 * crunch - 0.07 * ease
      for i in 0..<5 {
        let thumb = i == 4
        let a = thumb ? Float.pi : angles[i]
        let out = e * cos(a) + n * sin(a)
        let k = Float(i)
        // Fingers drum one after another while they wait.
        let drum = idle * (0.10 * sin(age * 0.075 - k * 0.85) + 0.05)
        var curl = clench + drum
        curl -= thumb ? 0.85 * rake : 0.24 * rake * (1 - lift)
        curl -= 0.5 * lift
        let long = (thumb ? 0.90 : [0.90, 1.0, 1.02, 0.92][i]) * size
        let bulk = (thumb ? 1.14 : 1) * size
        func ray(_ pitch: Float) -> V { out * cos(pitch) - u * sin(pitch) }
        let p0 = -0.16 + 0.88 * curl, p1 = p0 + 0.62 + 0.42 * curl, p2 = p1 + 0.28 + 0.18 * curl
        let seat = at + out * (0.15 * size) + u * (0.02 * size)
        let knuckle = seat + ray(p0) * (0.40 * long)
        let joint = knuckle + ray(p1) * (0.35 * long)
        let side = normalize(cross(u, out))
        for (j, (from, to, tilt, r0)) in [
          (seat, knuckle, p0, Float(0.118)), (knuckle, joint, p1, Float(0.104)),
        ].enumerated() {
          let dir = ray(tilt), back = cross(side, dir)
          let dorsalSign: Float = dot(back, u + out * 0.4) > 0 ? 1 : -1
          let path = (0...11).map { s -> V in
            let f = -0.16 + 1.26 * Float(s) / 11
            return from + (to - from) * f + back * (dorsalSign * 0.030 * bulk * sin(.pi * min(1, max(0, f))))
          }
          // The loft's x axis is `side`, so sin(angle) points off the back.
          let sense: Float = dot(cross(dir, side), back) * dorsalSign > 0 ? 1 : -1
          forge.loft(path, side, 14) { f, a in
            let end = sqrt(max(0, 1 - powf(max(0, 1 - f / 0.16), 2))) * sqrt(max(0, 1 - powf(max(0, (f - 0.90) / 0.10), 2)))
            let r = r0 * bulk * end * (0.84 + 0.26 * smooth(f, 0.35, 0.86) + 0.10 * Clutch.bump(f, 0, 0.12, 0.2, 0.4))
            let keel = max(0, sin(a) * sense)
            return V2(r, r * (0.92 + 0.26 * keel * keel * keel))
          } _: { f, a in
            enamel(f, sin(a) * sense, 0.40 + 0.19 * (Float(j) + f), a)
          }
        }
        // Spur on each knuckle.
        let spurAt = knuckle + (ray(p0 - 1.1)) * (0.085 * bulk)
        let spurDir = normalize(ray(p0 - 0.95))
        let spur = (0...6).map { s -> V in
          let f = Float(s) / 6
          return spurAt + spurDir * (0.17 * bulk * f) + ray(p0) * (0.05 * bulk * f * f)
        }
        forge.horn(spur, side, 0.042 * bulk, 8, fade: { _ in veil(0.6, k).0 })

        let hook = (0...13).map { s -> (V, Float) in
          let f = Float(s) / 13
          return (.zero, p2 + 0.95 * f)
        }
        var path = [joint - ray(p2) * (0.05 * long)]
        for s in 1...13 { path.append(path[s - 1] + ray(hook[s].1) * (0.53 * long / 13)) }
        forge.horn(
          path, side, 0.092 * bulk, 14, fade: { f in veil(0.80 + 0.2 * f, k).0 },
          heat: 0.35 * crunch)
      }
    }

    // The guard breaks on the second squeeze: grey plates off the target.
    let t = h - wring
    if t > 0, t < 34 {
      for i in 0..<22 {
        let k = Float(i)
        let time = t - 0.25 * Float(i % 5)
        guard time > 0 else { continue }
        let a = k * 2.4
        let ray = axis * cos(a) + near * sin(a)
        let vy = 0.060 + 0.060 * abs(sin(k * 3.3)), vx = 0.035 + 0.035 * abs(cos(k * 2.9))
        let from = mark + ray * 0.30 + up * (0.30 + 0.45 * abs(sin(k * 1.7)))
        let y = from.y + time * vy - 0.0060 * time * time
        guard y > 0.03 else { continue }
        let p = V(from.x, y, from.z) + ray * (vx * time)
        let s = (0.055 + 0.050 * abs(sin(k * 5.1))) * smooth(time, 0, 1.5) * (1 - smooth(time, 16, 30))
        let spin = simd_quatf(angle: k + 0.26 * time, axis: normalize(V(sin(k), 0.5, cos(k * 3))))
        let core = Forge.Dye(rgb: V(0.30, 0.42, 0.56), gloss: 0.5)
        let rim = Forge.Dye(rgb: V(0.80, 0.92, 1.0), gloss: 0.8)
        forge.chip(p, spin.act(V(s, 0, 0)), spin.act(V(0, s, 0)), spin.act(V(0, 0, s)), core, rim)
      }
    }
    forge.paint(&self)

    haze(mark, .zero, view, h - grip, 0.9, count: 9, seed: 2)
    haze(mark - heading * 0.55, -heading * 0.6, view, h - rip - 3, 1.15, count: 12, seed: 31)
    let gold = V(1, 0.56, 0.16)
    grit(point, .zero, view, h - grip, 0.85, count: 16, seed: 3, gold)
    grit(point, up * 0.4, view, h - wring + 1, 1.35, count: 30, seed: 50, gold)

    // Sparks drawn up out of the lawn into the plates, and shed at the end.
    let gather = Clutch.arc(age, 40, 126) * m.live, shed = Clutch.arc(h, 40, 62)
    if max(gather, shed) > 0.01 {
      let r = normalize(cross(up, view))
      for i in 0..<22 {
        let k = Float(i)
        let phase = (gather > shed ? age * 0.019 : h * 0.028) + k * 0.618
        let u = phase - floorf(phase)
        let a = k * 1.9 + 3 * sin(k * 7) + 1.6 * u
        let ray = axis * cos(a) + near * sin(a)
        let centre = mark - axis * (gather > shed ? 0 : 0.7)
        let p = centre + ray * (0.80 - 0.52 * u) + up * (0.15 + 2.0 * u)
        let w = r * (0.018 * sin(.pi * u))
        strip([p - up * 0.12 - ray * 0.03, p], [w, w], C(1, 0.50, 0.14, max(gather, shed)), 2)
      }
    }
  }

  // MARK: Fury Swipes

  private struct Stroke {
    let a, b, bow: V
    let lane: V
    let claws: Int
    func point(_ u: Float, _ lane: Float) -> V {
      a + (b - a) * u + bow * (4 * u * (1 - u)) + self.lane * lane
    }
  }

  private mutating func flurry(
    _ m: Clutch, _ base: V, _ root: V, _ mark: V, _ axis: V, _ near: V, _ view: V, _ right: V,
    _ vertical: V
  ) {
    let up = V(0, 1, 0)
    let h = m.h, age = m.age
    let hits = m.rakes, last = hits[hits.count - 1]
    var forge = Forge(view)
    let amber = C(1, 0.42, 0.10, 1)
    let across = dot(axis, right) >= 0 ? right : -right

    // Scuffs: each forepaw rips three short furrows, thrown out behind.
    var fronts = [C.zero, C.zero, C.zero]
    let worn = (1 - smooth(age, 150, 196)) * (1 - smooth(h, 0, 9))
    for (i, at) in [Float(25), 45].enumerated() {
      let hand: Float = i == 0 ? 1 : -1
      let t = age - at
      guard t > 0, worn > 0 else { continue }
      let spot = base + axis * 0.60 + near * (0.23 * hand)
      let cut = smooth(t, 0, 6)
      for j in -1...1 {
        let lane = near * (0.105 * Float(j))
        let start = spot + lane + axis * (0.10 - 0.04 * abs(Float(j)))
        furrow(
          start, start - axis * 0.52 + near * (0.05 * hand), 0, cut, 0.036, worn,
          Float(j) + 5 * hand, &forge)
      }
      forge.divots(
        spot - axis * 0.25, -axis * 1.4 + near * (0.4 * hand), t - 1, 0.66, count: 12, spread: 0.7,
        fade: worn * (1 - smooth(t, 44, 62)), seed: 30 * Float(i))
      if t < 26 { fronts[i] = C(spot - axis * (0.03 * t), 0.55 * Clutch.arc(t, 0, 26)) }
    }

    // Claws unsheathe beside each paw and are honed on each other.
    let drawn = max(Clutch.bump(age, 62, 78, 1000, 1001) * m.wait, smooth(h, 0, 2))
    let hone = Clutch.bump(age, 74, 82, 100, 112) * m.live
    let grind = sin((age - 76) * 0.42)
    let poise = drawn * (1 - smooth(h, 1, 5))
    if poise > 0.01 {
      let facing = m.caster()
      let turn = simd_quatf(angle: facing.yaw * m.side, axis: up)
      let e = turn.act(axis), n = turn.act(near)
      for hand: Float in [1, -1] {
        let apart = 0.40 - 0.31 * hone + 0.07 * hone * grind * hand
        let paw = root + n * (hand * apart) + e * (0.58 + 0.10 * hone)
          + up * (0.72 + 0.13 * hone * grind * hand + 0.05 * sin(age * 0.12 + hand))
        for j in -1...1 {
          let f = Float(j)
          let fan = n * (0.075 * f + 0.02 * hand) + up * (0.03 * (1 - abs(f)))
          let long = (0.36 - 0.045 * abs(f)) * poise
          let cross = -n * (hand * 0.62 * hone)
          let path = (0...10).map { s -> V in
            let u = Float(s) / 10
            return paw + fan * (1 + 0.7 * u) + (e + cross) * (long * u)
              + up * (long * (0.36 * u - 0.86 * u * u))
          }
          forge.horn(
            path, n, 0.042 * poise, 9, fade: { smooth($0, 0, 0.30) }, heat: 0.4 * hone * abs(grind))
        }
      }
    }

    // Strokes live in the picture plane, bowed out toward the lens.
    let heart = mark + up * 0.60 + view * 0.44 - across * 0.06
    func at(_ x: Float, _ y: Float) -> V { heart + across * x + vertical * y }
    func stroke(_ a: V2, _ b: V2, _ bow: Float, _ gap: Float) -> Stroke {
      let p = at(a.x, a.y), q = at(b.x, b.y)
      let n = normalize(cross(view, q - p))
      return Stroke(a: p, b: q, bow: n * bow + view * 0.16, lane: n * gap, claws: 3)
    }
    let plan: [[Stroke]] = [
      [stroke(V2(-0.60, 0.62), V2(0.50, -0.42), 0.17, 0.135)],
      [stroke(V2(0.66, 0.54), V2(-0.52, -0.36), -0.17, 0.135)],
      [stroke(V2(-0.66, -0.30), V2(0.62, 0.40), -0.15, 0.13)],
      [stroke(V2(0.70, 0.02), V2(-0.64, 0.10), -0.20, 0.13)],
      [
        stroke(V2(-0.78, 0.84), V2(0.74, -0.52), 0.16, 0.175),
        stroke(V2(0.78, 0.86), V2(-0.74, -0.50), -0.16, 0.175),
      ],
    ]
    let burst = last + 7
    var struck: (Float, V, V)?
    for (i, hit) in hits.enumerated() {
      let final = i == hits.count - 1
      let set = final ? plan[4] : plan[i]
      let t = h - hit
      let reach: Float = final ? 4.5 : 3.5
      guard t > -reach else { continue }
      for (w, s) in set.enumerated() {
        let run = normalize(s.b - s.a)
        if t >= 0 { struck = (t, s.point(0.5, 0), run) }
        for j in -1...1 {
          let lane = Float(j)
          let lag = 0.35 * abs(lane) + 0.5 * Float(w)
          let head = smooth(t - lag, -reach, 2)
          guard head > 0.02 else { continue }
          let seed = Float(i * 7 + w * 3 + j)
          let snap = h - (final ? burst : last) - 0.6 * Float((i * 3 + j + 9) % 5)
          gash(s, lane, head, t, snap, final, seed, view, 0.6 * Float(i) + 0.4 * Float(w), &forge)
          // The horn that is doing the cutting.
          let leave = 1 - smooth(t - lag, 1, 4)
          if leave > 0.01 {
            let tip = s.point(head, lane), before = s.point(max(0, head - 0.05), lane)
            let dir = length_squared(tip - before) > 1e-9 ? normalize(tip - before) : run
            let long: Float = final ? 0.44 : 0.34
            let path = (0...10).map { q -> V in
              let u = Float(q) / 10
              return tip - dir * (long * (0.62 - 0.72 * u)) + view * (0.03 + long * 0.62 * (1 - u) * (1 - u))
                + up * (0.10 * long * (1 - u))
            }
            forge.horn(
              path, normalize(cross(view, dir)), final ? 0.064 : 0.052, 10, push: 0.6 * Float(i) + 0.4 * Float(w) + 0.35,
              fade: { f in leave * smooth(head, 0.02, 0.2) * smooth(f, 0.02, 0.42) }, heat: 0.7)
          }
        }
      }
      if t >= 0 {
        let c = set[0].point(0.5, 0)
        let drive = normalize(set[0].b - set[0].a) * (final ? 0 : 1)
        grit(c, drive, view, t, final ? 1.35 : 0.72, count: final ? 30 : 13, seed: 17 * Float(i), V(1, 0.45, 0.12))
      }
    }

    if let (t, p, run) = struck {
      let final = h >= last
      illuminate(
        Impact(
          source: C(p - view * 0.2 - up * (final ? 0.16 : 0.24), t + 1),
          impulse: C(normalize(run + axis * 0.8), final ? 0.70 : 0.40),
          tint: amber))
      let out = smooth(t, 0, final ? 16 : 7)
      fronts[0] = C(mark + axis * (0.3 + 1.2 * out), (final ? 1 : 0.55) * (1 - out))
      fronts[1] = C(mark - axis * (0.7 * out), (final ? 0.8 : 0.3) * (1 - out))
    } else {
      illuminate(Impact(tint: amber))
    }
    // Skid marks from every push of the hind feet.
    if fronts.contains(where: { $0.w > 0 }) { bend(axis, fronts[0], fronts[1], fronts[2]) }

    let fade = 1 - smooth(h, m.span - 11, m.span - 2)
    forge.divots(mark - axis * 0.1, axis * 0.9, h - last, 0.88, count: 20, spread: 0.9, fade: fade, seed: 140)
    forge.paint(&self)
    if h < 0 {
      haze(base + axis * 0.3 + near * 0.23, -axis * 0.9, view, age - 26, 0.62, count: 7, seed: 5)
      haze(base + axis * 0.3 - near * 0.23, -axis * 0.9, view, age - 46, 0.62, count: 7, seed: 15)
      // Sparks where the two sets of horn meet.
      for i in 0..<3 {
        let beat = age - (79.7 + 7.48 * Float(i))
        let p = root + axis * 0.84 + up * 0.74
        grit(p, up * 0.8 + axis * 0.4, view, beat, 0.62, count: 13, seed: 9 * Float(i), V(1, 0.60, 0.22))
      }
    }
    for (i, hit) in hits.enumerated() {
      let hand: Float = i.isMultiple(of: 2) ? 1 : -1
      haze(mark - axis * 0.75 + near * (0.3 * hand), -axis * 0.4, view, h - hit + 2, 0.5, count: 4, seed: 40 + 9 * Float(i))
    }
    haze(mark + axis * 0.1, axis * 0.7, view, h - last, 1.1, count: 11, seed: 77)
  }

  // A cut that stays open in the air: a lens of hot horn, bright along one
  // edge, cooling to ember until the last cross breaks the whole lattice.
  private mutating func gash(
    _ s: Stroke, _ lane: Float, _ head: Float, _ t: Float, _ crack: Float, _ final: Bool,
    _ seed: Float, _ view: V, _ push: Float, _ forge: inout Forge
  ) {
    let cool = smooth(t, 2, 12)
    let open = Clutch.bump(t, -3, 1, 2, 9)
    let fat: Float = final ? 0.060 : 0.040
    let hot = V(1, 0.95, 0.78), mid = V(1, 0.50, 0.12), ember = V(0.62, 0.10, 0.035)
    let body = mid + (ember - mid) * cool
    if crack <= 0 {
      let n = 22
      let path = (0...n).map { s.point(0.02 + (head - 0.02) * Float($0) / Float(n), lane) }
      let flat = normalize(cross(view, s.b - s.a))
      let width = fat * (1.12 * open + 0.42 * (1 - open))
      forge.loft(path, flat, 8, outline: 0.006, push: push) { f, a in
        let taper = powf(max(0, sin(.pi * min(1, 0.02 + 0.96 * f))), 0.8) * (0.55 + 0.6 * f)
        return V2(width * taper, width * 0.62 * taper)
      } _: { f, a in
        let edge = smooth(cos(a), -0.1, 0.9)
        var c = body * (0.55 + 0.45 * sin(.pi * f)) + (hot - body) * (edge * (1 - 0.55 * cool))
        c = simd_min(c, V(repeating: 1))
        return Forge.Dye(rgb: c, gloss: 0.5, glow: 0.85 - 0.45 * cool, alpha: 1)
      }
      let glow = open * (final ? 1 : 0.75)
      if glow > 0.02 {
        strip(path, path.map { _ in flat * (width * 2.4) }, C(1, 0.36, 0.07, 0.34 * glow), 1)
      }
    } else if crack < 19 {
      // Five splinters a cut, thrown off the picture plane, tumbling down.
      let up = V(0, 1, 0)
      for i in 0..<5 {
        let k = Float(i) + seed * 6.1
        let u = (Float(i) + 0.5) / 5
        let from = s.point(u, lane)
        let out = from - s.point(0.5, 0)
        let v = out * (0.045 + 0.03 * abs(sin(k * 2.7))) + view * (0.030 * sin(k * 4.1))
          + up * (0.030 + 0.035 * abs(cos(k * 1.9)))
        let p = from + v * (crack * (1 - 0.012 * crack)) - up * (0.0052 * crack * crack)
        guard p.y > 0.035 else { continue }
        let z = smooth(crack, 8, 19)
        let along = normalize(s.point(min(1, u + 0.05), lane) - s.point(max(0, u - 0.05), lane))
        let spin = simd_quatf(
          angle: crack * (0.12 + 0.20 * abs(sin(k))) * (i % 2 == 0 ? 1 : -1),
          axis: normalize(view + along * sin(k * 3) + up * cos(k * 5)))
        let grow = (0.75 + 0.6 * abs(sin(k * 3.3))) * (1 - z) * (final ? 1.25 : 1)
        let x = spin.act(along) * (0.145 * grow), y = spin.act(view) * (0.072 * grow)
        let w = spin.act(cross(view, along)) * (0.040 * grow)
        let c = body + (V(0.24, 0.035, 0.02) - body) * smooth(crack, 4, 18)
        forge.chip(
          p, x, y, w, Forge.Dye(rgb: c, gloss: 0.4, glow: 0.55 * (1 - z)),
          Forge.Dye(rgb: c * 0.45 + V(1, 0.62, 0.20) * 0.55, gloss: 0.6, glow: 0.7 * (1 - z)))
      }
    }
  }
}
